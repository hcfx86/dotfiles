---
name: kubernetes-cluster-triage
description: "Diagnose Flux, Cilium and cloud LB failures on live k8s."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [kubernetes, kubectl, flux, cilium, talos, hetzner, incident-response]
    category: software-development
    related_skills: [renovate-pr-triage, github]
---

# Live Kubernetes / Flux cluster triage

Diagnose a degraded running cluster: Flux Kustomization NotReady, pods not
Ready, LoadBalancer sync failures, or a Node whose cloud identity no longer
matches the real machine. Written for the cluster stack (Talos nodes, Flux GitOps,
Cilium with kube-proxy replacement, Hetzner CCM/CSI, Incus home workers), but
the procedure generalises.

Diagnose read-only first. Follow the shared change protocol: before any
mutation (deleting pods or nodes, restarting controllers, patching resources,
running `terraform apply`), present the proposed change and wait for explicit
approval. Local branches/commits for approved work are reported as usual.

## When to Use

- A Flux Kustomization is NotReady, or pods stay NotReady after a node restart,
  network outage, or dependency upgrade.
- A cloud LoadBalancer Service shows `SyncLoadBalancerFailed` / cannot resolve
  targets, or the CCM reports it cannot find a node's server.
- The user asks "why is the cluster broken" or "how do I fix the live cluster".

## Procedure

1. **Start at the GitOps layer, not at pod status.**

   ```bash
   kubectl get nodes -o wide
   kubectl get kustomizations -A
   kubectl get gitrepositories -A
   kubectl get helmreleases -A        # may be empty if apps are plain Kustomizations
   ```

   A Kustomization message like `dependency 'logging/logging' is not ready`
   means the listed component is a victim, not the cause: fix the parent. Check
   the `Applied revision` and `lastAttemptedRevision` against the GitRepository
   artifact and `git ls-remote origin`; a branch that exists only locally is
   not deployed, and a new merge can leave `Reconciliation in progress` for
   several minutes. A Kustomization with `wait: true` that started just before
   the GitRepository finished updating applies the *old* revision, then blocks
   in `Running health checks for revision <old>` (default 9m30s) if any object
   is unhealthy; the new revision is not attempted until that timeout expires.
   Forcing a reconcile during the active health check does not let it skip the
   wait: let the timeout expire, then annotate the Kustomization
   (`reconcile.fluxcd.io/requestedAt`) and confirm `lastAppliedRevision` moves
   to the new SHA. Do not diagnose during an active rollout without noting pod
   ages/restarts.

2. **Separate stale pods from live failures.** For every non-Running pod,
   check whether its Deployment/StatefulSet/DaemonSet is actually short of
   ready replicas. Old `Error`/`Completed` pods from a node replacement are
   leftovers when the controller shows ready replacements; they are not the
   incident. A DaemonSet showing `3/5` with two `Running` but `1/2` pods is a
   live failure.

3. **Follow the health check to the real object.** Read Kustomization
   conditions, then `kubectl -n NS describe pod ...` Events, then container
   logs. A readiness failure reports the probe URL/timeout; that tells you
   whether the app is down, the network path is broken, or the process accepted
   the connection but never answered.

4. **Read events across namespaces before guessing.**

   ```bash
   kubectl get events -A --sort-by=.lastTimestamp | tail -30
   kubectl -n NS get events --sort-by=.lastTimestamp
   ```

5. **Prove network paths with the right shell.** `/dev/tcp` is a bash feature;
   a container whose `sh` is dash/busybox ash makes every test fail. Always
   invoke `bash -c`, and check the binary exists first:

   ```bash
   kubectl -n NS exec POD -c CONTAINER -- bash -c '\
     for t in HOST1:PORT1 HOST2:PORT2; do
       h=${t%:*}; p=${t#*:}
       timeout 3 bash -c "echo > /dev/tcp/$h/$p" >/dev/null 2>&1 && echo "$t OK" || echo "$t FAIL"
     done'
   ```

   Test both directions (control-plane pod to home-node pod, and the reverse).
   A ClusterIP working only proves a local backend may have answered; test a
   specific remote pod IP too.

6. **Cilium checks.** Agents run as a DaemonSet with host networking, so
   `kubectl -n kube-system exec -c cilium-agent <pod> -- ...` gives a host-netns
   view. Key commands:

   ```bash
   kubectl -n kube-system get pods -l k8s-app=cilium -o wide
   kubectl -n kube-system exec -c cilium-agent <pod> -- cilium-dbg status --all-health
   kubectl -n kube-system exec -c cilium-agent <pod> -- cilium-dbg node list
   kubectl -n kube-system exec -c cilium-agent <pod> -- cilium-dbg endpoint list
   ```

   `Cluster health: N/N reachable` below total nodes points at stale tunnel
   state. On this stack Cilium VXLAN runs over Tailscale between Hetzner and
   home nodes; after a node reboot or Cilium rollout, agents can hold stale
   state until restarted. Home-node host routes live in Tailscale's policy
   table (`ip route show table all`, table 52), not the main table — an empty
   `ip route` for `100.64.0.0/10` or `<cluster-cidr>` is not proof there is no
   route. See `references/cilium-network-triage.md`.

7. **Cloud LB failures: correlate Node identity with the real machine.**
   Read the CCM logs:

   ```bash
   kubectl -n hcloud-ccm logs deploy/hcloud-cloud-controller-manager --tail=50
   kubectl -n INGRESS_NS get events --sort-by=.lastTimestamp
   ```

   An error `no matching server found for node 'NAME'` means the CCM looked up
   `node.spec.providerID` and the server ID does not exist. Compare every
   node's `spec.providerID` with the `csi.volume.kubernetes.io/nodeid`
   annotation (the CSI driver writes it from instance metadata, so it names
   the machine actually running kubelet). If they differ, the Node object is
   stale after a server replacement. `spec.providerID` is immutable; the fix
   is to delete the Node object and let the kubelet re-register, after which
   the CCM finds the server by name. Full recipe, including how to read the
   provider metadata from a hostNetwork pod: `references/cloud-node-identity.md`.

   CCM metadata errors for `incus://` nodes are expected noise when the cloud
   CCM does not manage those nodes; they are excluded from LBs.

8. **After connectivity is fixed, check for wedged processes.** A pod can stay
   `NotReady` after the network recovers because its app process got stuck in
   retry loops: the TCP port accepts connections but `GET /-/ready` never
   answers and the probe times out. Check from inside the pod with bash
   `/dev/tcp`, then delete the pod and let its controller recreate it. Do not
   wait for a process that has been stuck for hours to recover.

9. **Verify before handing back.** Expected end state:

   ```bash
   kubectl get kustomizations -A
   kubectl -n NS rollout status ds/NAME --timeout=180s
   kubectl get node NAME -o jsonpath='{.spec.providerID}{"\n"}'
   kubectl -n INGRESS_NS get svc NAME -w
   ```

10. **Scheduling and memory-pressure failures.** Read the Pending pod's
    `FailedScheduling` message: it names each blocker (`untolerated taint`,
    `Insufficient memory`, CSI driver not installed). Check node taints, summed
    requests vs node allocatable, and whether the pod's PVC storage class has
    a CSI driver on the candidate nodes. On this stack `hcloud-volumes` PVCs
    can only run on the 4GB Hetzner control-plane nodes, where kube-apiserver
    alone uses ~1.2GB; the home nodes have no Hetzner CSI and cannot host
    Prometheus. Compare requests exactly — `Insufficient memory` can be tens of
    MiB short. When kubelet evicts pods under memory pressure, a node's
    `MemoryPressure` condition can remain stale after memory recovers and the
    taint then blocks rescheduling; verify the condition's `lastHeartbeatTime`
    and real availability, then restart kubelet on that node with
    `talosctl -n IP service kubelet restart` to refresh it and clear the taint.
    For Prometheus startup spikes, cap the Go heap with `GOMEMLIMIT` through
    `prometheusSpec.containers`. When a workload must stay on the home workers
    even during a home outage, use required (not preferred) node affinity on
    every pod-producing layer; the ARC listener template, hook template and
    local-path provisioner are easy to miss. Full recipes in
    `references/workload-scheduling-and-eviction.md`.

## Pitfalls

- A Flux Kustomization can be `True` while a specific workload pod is Pending
  (for example `monitoring` healthy with Prometheus unschedulable); always
  check the pod's phase and scheduling events for the component you changed.
- Do not leave a live `kubectl patch` on a Flux-managed object as the fix: if
  the change is not merged into the GitOps repo main, the next reconcile
  reverts it. Merge first, then force the GitRepository reconcile
  (`reconcile.fluxcd.io/requestedAt`) and wait for `.status.artifact.revision`
  to show the new SHA. Do not annotate multiple Kustomizations at once, even a
  select few that include downstream components: parents still reconciling
  produce transient `dependency ... is not ready` failures across the tree
  that look like a new outage. Annotate only the GitRepository and wait, or
  trigger in strict dependency order.
- On cluster, aggregate namespace `ResourceQuota` objects were intentionally
  removed; workloads rely on their own requests/limits, the `default-limitrange`
  LimitRange, and the platform/application PriorityClasses. Do not suggest
  raising or reintroducing quotas.
- Do not trust a Deployment's old Ready pod while its new ReplicaSet is
  blocked; inspect Deployment conditions and events (`ReplicaFailure`,
  `Progressing=False`) to see why the rollout is not finishing.
- Do not trust `ip route` alone on a node with Tailscale: Tailscale installs
  policy rules (`ip rule`) and table 52 routes that `ip route` does not print.
- Do not test TCP with `sh -c 'echo > /dev/tcp/...'`; on images whose `sh` is
  not bash every target reports failure and you will misdiagnose a healthy
  network.
- External Secrets race: an ExternalSecret reconciled while its new
  SecretStore is still `Ready=False` fails with the generic `SecretStore
  "..." is not ready`, and with a 1h `refreshInterval` does not retry until the
  next periodic sync. With Flux `wait: true` that leaves the Kustomization
  health check stuck too. Once the store validates, force the consumer with
  `kubectl -n NS annotate externalsecret NAME force-sync=$(date +%s) --overwrite`
  and check its Ready condition; if it still fails, read the
  external-secrets controller logs for the real provider error (missing SSM key
  vs AccessDenied) instead of trusting the generic condition message.
- Do not `kubectl patch node` to fix `providerID`: validation rejects
  `spec.providerID` once set (`field cannot be modified once set`). Delete the
  Node object instead.
- Do not drain a control-plane node that owns local-path StatefulSets (etcd,
  Grafana) just to delete/recreate its Node object: draining strands the PVC
  on that node. Deleting the Node object leaves running pods alone and the
  kubelet re-registers within seconds.
- Do not assume the flux CLI is installed; the `kustomizations`, `gitrepositories`
  and `helmreleases` CRDs are readable with plain `kubectl`.

## Verification

Every claim about cluster state comes from a fresh `kubectl` read: Kustomization
Ready conditions, pod readiness, Cilium cluster health, and LB events. A fix is
only done when the dependent Kustomization goes Ready and the previously
failing event stops recurring.

## References

- `references/cilium-network-triage.md` — node/Tailscale route table, Cilium
  health and endpoint checks, restarting agents, wedged-pod probe recipe.
- `references/cloud-node-identity.md` — Hetzner metadata service, providerID vs
  CSI node ID, Node object replacement procedure and CCM verification.
- `references/workload-scheduling-and-eviction.md` — Pending-pod triage on the
  cluster nodes, stale MemoryPressure taints, kubelet restart, Prometheus
  GOMEMLIMIT, stale pods, and Flux forced reconciliation.
