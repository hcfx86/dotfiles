# Cloud node identity (Hetzner CCM/CSI)

Symptom: the cloud controller manager logs
`failed to get instance metadata: no matching server found for node 'NAME'`
and Services of type LoadBalancer fail with
`failed to resolve cloud private targets`.

## Diagnose

```bash
# providerID is set by the CCM when the Node object is first created
kubectl get nodes -o json | python3 -c '
import json,sys
for n in json.load(sys.stdin)["items"]:
    print(n["metadata"]["name"],
          "providerID=", n["spec"].get("providerID"),
          "csi=", n["metadata"].get("annotations",{}).get("csi.volume.kubernetes.io/nodeid"))'
```

When a cloud server is replaced but the Kubernetes Node object is reused, the
old Node object keeps its original `spec.providerID`; the CSI driver on the
new machine writes the current server ID into the
`csi.volume.kubernetes.io/nodeid` annotation. If the two IDs differ, the CCM
looks up a server that no longer exists.

Confirm the machine actually running kubelet by querying the provider metadata
from a hostNetwork pod on that node (Cilium agent pods are hostNetwork):

```bash
kubectl -n kube-system exec -c cilium-agent "$POD" -- bash -c '
  exec 3<>/dev/tcp/169.254.169.254/80
  printf "GET /hetzner/v1/metadata HTTP/1.0\r\nHost: metadata\r\n\r\n" >&3
  timeout 4 cat <&3' | head -20
```

The response includes `instance-id`, `hostname` and `public-ipv4`. Compare that
`instance-id` with the Node object's `providerID` and CSI annotation.

## Fix

`spec.providerID` cannot be patched once set:

```
The Node "NAME" is invalid: spec.providerID:
Invalid value: null: field cannot be modified once set
```

Delete the Node object so the kubelet re-registers it with an empty
`providerID`; the CCM then resolves the server by node name and writes the
correct ID:

```bash
kubectl delete node NAME
# the kubelet re-registers within seconds
kubectl get node NAME -o wide
kubectl get node NAME -o jsonpath='{.spec.providerID}{"\n"}'
# expect hcloud://<instance-id>
```

Do not drain the node first if it hosts local-path StatefulSets (etcd, Grafana):
draining makes their node-affine PVCs unschedulable. Deleting the Node object
leaves running pods alone. If the kubelet does not re-register, restart it on
Talos with `talosctl -n NODE_IP service kubelet restart`.

## Verify

```bash
kubectl -n hcloud-ccm logs deploy/hcloud-cloud-controller-manager -f | grep -iE 'traefik|NAME'
kubectl -n INGRESS_NS get events --sort-by=.lastTimestamp
kubectl -n INGRESS_NS get svc NAME -w
```

Once the target resolves, the `SyncLoadBalancerFailed` events stop and the
Service reconciles. The CCM still logs instance-metadata errors for Incus home
nodes (`incus://...` provider IDs); those nodes are intentionally excluded from
cloud load balancers, so that noise is expected.
