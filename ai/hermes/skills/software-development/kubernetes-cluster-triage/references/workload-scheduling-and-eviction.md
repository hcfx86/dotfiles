# Workload scheduling, node memory pressure and eviction (the cluster)

## Cluster shape that drives scheduling

- Control-plane nodes (`cp-node-*`) are 4GB servers; allocatable memory is about
  2.5GiB. `kube-apiserver` on each consumes roughly 1.2GB.
- Home nodes (`home-node-*`) have much more memory but lack the
  `csi.hetzner.cloud` node driver and are excluded by affinity for platform
  workloads. A PVC bound to `hcloud-volumes` can only run on Hetzner nodes.
- Flux-managed hooks and most control-plane add-ons carry a node affinity
  excluding home (`example.com/location NotIn home`), so the home nodes do not
  relieve pressure on `cp-node-*`.
- Aggregate namespace `ResourceQuota` objects are intentionally removed from
  `terraform-infra`; do not reintroduce them or advise raising a quota. The
  `default-limitrange` LimitRange (default requests/limits plus per-container max)
  and the `${environment}-platform` / `${environment}-application`
  PriorityClasses remain and should be kept. In the repo the per-namespace
  `quota` blocks have been renamed to `limit_range` (only the optional
  `container_max` remains) and the resources live in
  `foundation/limits.tf`. If the live cluster still has `namespace-quota` objects
  while Terraform state is being cleaned up, delete those ResourceQuota
  objects directly; pod security, LimitRange and PriorityClasses are untouched.

## Triage a Pending pod

```bash
kubectl -n NS describe pod POD | tail -25
kubectl get nodes -o custom-columns='NAME:.metadata.name,TAINTS:.spec.taints[*].key'
kubectl describe nodes | grep -E '^Name:|Allocated resources:|  cpu |  memory '
```

Decode each `FailedScheduling` clause:

- `node(s) had untolerated taint(s)` — check `MemoryPressure`, `DiskPressure`,
  cordons; do not assume it is a capacity problem.
- `Insufficient memory` — compare the pod's **request** with free allocated
  capacity on each node; a pod can be only tens of MiB short. Node-level
  actual memory is visible through the kubelet summary API:

  ```bash
  kubectl get --raw /api/v1/nodes/NODE/proxy/stats/summary \
    | python3 -c 'import json,sys; n=json.load(sys.stdin)["node"]["memory"]; print(round(n["availableBytes"]/1048576), "MiB available")'
  ```

- `csi.<driver> is not installed on the node` — the PVC's storage class is not
  mountable there. For Prometheus, `hcloud-volumes` means Hetzner nodes only;
  do not try to force it onto a home node.

## Stale MemoryPressure taint after eviction

Kubelet warm eviction thresholds on this stack: `evictionHard.memory.available`
200Mi, `evictionSoft.memory.available` 500Mi with a 1m30s grace period. Under
memory pressure it can evict a pod and leave the Node's `MemoryPressure`
condition (and `NoSchedule` taint) true with a stale `lastHeartbeatTime`, even
after available memory recovers. The condition then blocks the scheduler from
placing the replacement pod.

1. Confirm actual memory is healthy with the kubelet summary call above and
   read recent eviction decisions:

   ```bash
   talosctl -n NODE_IP logs kubelet --tail 300 \
     | grep -iE 'eviction manager|evicted successfully|memory pressure' | tail -20
   ```

2. Remove stale `Error`/`Completed`/evicted pods only after confirming the
   owning controller has a healthy replacement. This cleans up cgroups and
   avoids the eviction manager ranking dead pods.
3. Restart kubelet to refresh node status and clear the stale condition:

   ```bash
   talosctl -n NODE_IP service kubelet restart
   kubectl get node NODE -o jsonpath='{range .status.conditions[?(@.type=="MemoryPressure")]}{.status} {.lastHeartbeatTime}{"\n"}{end}'
   ```

   Kubelet restart leaves running containers alone; expect the condition to
   flip to `False` and the taint to disappear. Verify the Pending pod then
   schedules instead of assuming a node replacement is needed.

## Prometheus startup memory spike

Prometheus requests 768Mi and limits 1536Mi; replaying its WAL during startup
can push a 4GB control-plane node below the soft eviction threshold, so kubelet
evicts it repeatedly even when the steady-state working set is lower. Keep the
Go heap bounded by adding a container env patch in the kube-prometheus-stack
values:

```yaml
prometheus:
  prometheusSpec:
    containers:
      - name: prometheus
        env:
          - name: GOMEMLIMIT
            value: 700MiB
```

Render with `task render:kube-prometheus-stack`, merge to main, and let Flux
apply it. A live `kubectl patch prometheus ...` is useful only for a quick
test; if the repo main does not contain the change, Flux reverts it on the
next reconcile and the pod is evicted again.

## Pinning workloads to the home nodes only

When a workload must run on the home workers even when they are down (never
fall back to a Hetzner node), use a **required** node affinity, not a preferred
one:

```yaml
affinity:
  nodeAffinity:
    requiredDuringSchedulingIgnoredDuringExecution:
      nodeSelectorTerms:
        - matchExpressions:
            - key: example.com/location
              operator: In
              values:
                - home
```

With `required` the pod stays Pending while no home node is schedulable; that
is the intended behavior, not a bug to work around. In `<gitops-repo>` the
affinity belongs on every layer that can create pods, or a controller will
happily keep scheduling its children on the remote nodes:

- `components/12-local-storage/patches/deployment.yaml` for
  `local-path-provisioner` (it was preferred-only).
- ARC controller chart values (top-level `affinity:`) in both `09-build` and
  `13-agents`.
- ARC runner-set values: `listenerTemplate.spec.affinity` for listener pods
  and `template.spec.affinity` for runner pods (the runner template already
  had it in build/agents).
- `components/13-agents/manifests/hook-template.yaml`: add affinity inside the
  ConfigMap's `data.template.yaml` `spec`, which covers the job pod and every
  container-step Job pod created by the hooks.

Re-render with `task render:arc` and `task render:arc-agents`, build all
overlays with `kubectl kustomize`, merge, let Flux apply, then verify placement:

```bash
kubectl get pods -A -o custom-columns='NS:.metadata.namespace,N:.metadata.name,NODE:.spec.nodeName,STATUS:.status.phase' \
  | awk '($1=="build"||$1=="agents"||$1=="local-path-storage") && $4=="Running" && $3 !~ /^home-node-/'
```

No output means placement is correct. Remember `local-path-provisioner` is a
single replica pinned to home; if both home nodes are down new local-path PVCs
will not be provisioned.

## Which cluster workloads belong on home vs Hetzner

Default for expendable workloads: required home affinity (stay Pending during a
home outage) so they never consume the 4GB control-plane nodes. Already pinned
in `<gitops-repo>`:

- `build` and `agents`: ARC controllers, ARC listener templates, runner
  templates, and the agents hook template.
- `local-path-storage`: `local-path-provisioner`.
- `monitoring`: Prometheus operator, kube-state-metrics, blackbox-exporter,
  ipmi-exporter, snmp-exporter, unpoller (values/manifests under
  `components/08-monitoring`), plus Tempo (`tempo-values.yaml` top-level
  `affinity`).
- `logging`: `alloy-syslog-receiver` and Loki (`loki-values.yaml`
  `singleBinary.affinity`). Both Loki and Tempo use local-path PVCs, so they
  were already home-bound; making affinity required keeps it explicit.

Re-render the affected charts after changing these values:
`task render:alloy-syslog-receiver`, `task render:kube-prometheus-stack`,
`task render:blackbox-exporter`, `task render:loki`, `task render:tempo`.
When verifying placement, exclude DaemonSets (`alloy`, `cilium`,
`node-exporter`, `hcloud-csi-node`): they intentionally run on every node.

Keep on Hetzner unless the tradeoff is explicitly accepted:

- Prometheus and Grafana have `hcloud-volumes` PVCs (20Gi and 2Gi); they cannot
  attach on home nodes. Grafana is the better relocation candidate but needs
  its PVC migrated to local-path first. Prometheus is larger and was the
  memory-pressure culprit; keep its `GOMEMLIMIT` patch.
- Flux controllers are deliberately pinned `NotIn home` in
  `clusters/cluster/flux-system/kustomization.yaml` so a home outage cannot stop
  reconciliation. Moving them saves cp requests but loses GitOps reconciliation
  while home is down.
- External Secrets is deliberately pinned `NotIn home`; existing mounted
  secrets survive a home outage, but new ExternalSecrets and rotations fail.
- CoreDNS, Traefik, cloudflared, hcloud-ccm, hcloud-csi, internal-dns
  etcd/external-dns and Cilium operator are control-plane, DNS, public-ingress
  or node/volume-lifecycle dependencies; keep them on Hetzner.

## Flux reconciliation traps

- After merging a manifest/values fix, check the GitRepository status shows the
  new commit SHA before expecting Kustomizations to converge. If it still shows
  the previous SHA, force a source reconcile and wait:

  ```bash
  kubectl -n flux-system annotate gitrepository flux-system \
    reconcile.fluxcd.io/requestedAt="$(date +%s)" --overwrite
  kubectl -n flux-system get gitrepositories \
    -o jsonpath='{.items[0].status.artifact.revision}{"\n"}'
  ```

- Do not annotate multiple Kustomizations at once, even a handful that
  includes downstream components. While parents are still reconciling, children
  report dependency errors such as `dependency ... is not ready`; they recover
  on retry, but the output looks like a new outage. Annotate only the
  GitRepository and let Flux propagate, or trigger parents first and wait for
  each to report `True` before touching its children.
- A Kustomization can be Ready while a StatefulSet pod remains Pending
  (`monitoring` with Prometheus); health checks do not always cover every
  workload. Verify the actual pod status for anything you changed.
- Give Flux a moment after a rollout before diagnosing; pod ages and restarts
  distinguish an active rollout from a stable failure.