# Power a cluster off and on

```bash
mise run cluster:shutdown <cluster> [user]
# power the NAS on first, then the rest
mise run cluster:startup <cluster>
```

Both tasks use the kubectl and flux context named after the cluster.

## Shutdown

[`.mise/tasks/cluster/shutdown`](../../.mise/tasks/cluster/shutdown):

1. Orders nodes with `lab.bwees/role=nas` last, then asks for confirmation.
2. Takes an etcd snapshot on the first etcd node, if the cluster has one.
3. Suspends the `flux-system` GitRepository and cordons every node.
4. Powers nodes off one at a time over SSH and waits until each stops answering.

## Startup

[`.mise/tasks/cluster/startup`](../../.mise/tasks/cluster/startup):

1. Waits for `/readyz`, then for every node to be `Ready` (15 min timeout).
2. Waits for every MiroirVolume to reach `Ready` (30 min timeout).
3. Stops if any volume reports split brain. Resolve it before going on.
4. Uncordons every node and resumes Flux.

If the task stopped on split brain, uncordon and resume by hand once it's fixed:

```bash
kubectl --context <cluster> uncordon <nodes>
flux --context <cluster> resume source git flux-system -n flux-system
```
