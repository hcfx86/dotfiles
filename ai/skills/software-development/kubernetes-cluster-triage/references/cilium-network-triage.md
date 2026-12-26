# Cilium and node network triage

Commands run against the live cluster. Use a hostNetwork Cilium agent pod for
a node's host network namespace.

## Select an agent pod by node

```bash
kubectl -n kube-system get pods -l k8s-app=cilium -o wide
POD=$(kubectl -n kube-system get pods -l k8s-app=cilium -o wide \
  --no-headers | awk '$7=="NODE_NAME"{print $1}')
```

## Health and identity

```bash
kubectl -n kube-system exec -c cilium-agent "$POD" -- cilium-dbg status --all-health
kubectl -n kube-system exec -c cilium-agent "$POD" -- cilium-dbg node list
kubectl -n kube-system exec -c cilium-agent "$POD" -- cilium-dbg endpoint list
```

- `Cluster health: N/N reachable` below the node count means agents cannot
  reach each other. Agents may hold stale VXLAN tunnel state after a node
  reboot or a Cilium rollout; restarting the agents (rolling the DaemonSet or
  completing the Helm/Terraform upgrade rollout) clears it.
- `cilium-dbg endpoint list` shows endpoint status (`ready`) and labels; use it
  to confirm a specific pod has an endpoint and which node owns it.
- `cilium-dbg node list` shows each node's tunnel IP and pod CIDR. On this
  stack home nodes use their Tailscale `100.x` address as the node IP while
  Hetzner nodes use their private `<node-ip>` address.

## Host routes on a Tailscale-joined node

```bash
kubectl -n kube-system exec -c cilium-agent "$POD" -- bash -c '
  ip rule
  ip route show table all | grep -E "tailscale|10\.67|10\.96|10\.244|100\.64"
'
```

Tailscale installs policy rules (`ip rule` includes `lookup 52`) and puts
routes in table 52; plain `ip route` (main table) omits them. Do not conclude
a route is missing from the main table alone.

## Pod and host connectivity tests

Use bash, not `sh`:

```bash
kubectl -n NS exec POD -c CONTAINER -- bash -c '
  for t in 10.96.0.1:443 10.109.132.105:3100; do
    h=${t%:*}; p=${t#*:}
    timeout 3 bash -c "echo > /dev/tcp/$h/$p" >/dev/null 2>&1 \
      && echo "$t OK" || echo "$t FAIL"
  done'
```

Test a specific remote pod IP, not only a ClusterIP (a ClusterIP may be served
by a local backend). Test both directions between node groups.

## Wedged application after a network outage

If connectivity tests pass but a pod still reports probe timeouts:

```bash
kubectl -n NS describe pod POD | grep -A4 'Events:'
kubectl -n NS exec POD -c CONTAINER -- bash -c '
  exec 3<>/dev/tcp/127.0.0.1/12345
  printf "GET /-/ready HTTP/1.0\r\nHost: x\r\n\r\n" >&3
  timeout 4 cat <&3 | head -5'
```

An empty response while the TCP connect succeeds means the process is wedged.
Delete the pod and let its controller recreate it; do not wait for it.
