# Troubleshooting

Known failure modes, each with where it is handled in the repo.

## Flux

- **Kustomizations stuck behind a NotReady HelmRelease.** A chart with a strict values schema rejects the injected probe defaults and its upgrade fails. Everything that `dependsOn` it stops without an error of its own. Annotate the HelmRelease `lab.bwees/probe-defaults: disabled`. See [flux.md](../kubernetes/flux.md#global-patches).
- **App wedged after a failed upgrade.** Rolling back an app that already migrated its database leaves it unable to start. Annotate `lab.bwees/upgrade-rollback: disabled`.
- **`${VAR}` blank in a running app's config.** Flux substituted it. Annotate the ConfigMap `kustomize.toolkit.fluxcd.io/substitute: disabled`.
- **Renovate external-dns minor PR.** Not automerged on purpose. Read the release notes first; minors have broken things before.

## k3s and nodes

- **k3s crash-loops after adding a kubelet option.** Fields like `imageMaximumGCAge` and `shutdownGracePeriod` only exist in the kubelet config file, not as `--kubelet-arg`. Add them to the config in [`lib/k3s.nix`](../../nixos/lib/k3s.nix).
- **k3s ignores flags after one with a space.** systemd splits `ExecStart` on spaces. Quote the value, as the etcd snapshot cron is.
- **New hail-mary node logs `Waiting for file "/etc/rancher/k3s/cluster-token"`.** Expected until the token is copied. See [join-hail-mary-node.md](join-hail-mary-node.md).
- **New node bootstrapped its own cluster.** It has `clusterInit = true`. Only grace sets it.
- **Pods stuck in `UnexpectedAdmissionError` after a reboot.** The GPU plugin wasn't ready when they were admitted. pod-gc deletes `Failed` pods every 5 minutes on hail-mary.
- **Sysctl change has no effect in pods.** Pods copy network sysctls at creation. Restart them.

## Storage

- **`cluster:startup` stopped on split brain.** Resolve it on the listed MiroirVolumes, then uncordon and resume Flux by hand. See [cluster-power.md](cluster-power.md).
- **Every DRBD adjust fails on a rebuilt node.** Duplicate DRBD minors from stale status. Clear `status.perNode.<node>.drbdMinor` before the node boots. See step 6 of [miroir-lvmthin-migration.md](miroir-lvmthin-migration.md#per-node-cutover).
- **Volume reformatted or blank after staging on a new node.** Keep a new or rebuilt node cordoned until every MiroirVolume is `Ready`.
- **Unreplicated volumes come back blank after a rebuild.** volsync caches and clones: delete the PVCs and volsync recreates them. Real single-replica data must be restored.
- **Released PVs pile up.** The `miroir` class uses `Retain`. Patch a PV to `Delete` to remove it and its data.

## Networking

- **Subnet-routed TCP through petrova at ~45 KB/s.** tailscaled GRO packets dropped by UniFi's fast path. Check the drop-in after every firmware update. See [petrova.md](../networking/petrova.md).
- **Tailscale in a pod only uses DERP.** flannel's `--random-fully` masquerade. hail-mary nodes fix it with [`lib/tailscale-pod-nat.nix`](../../nixos/lib/tailscale-pod-nat.nix); other clusters don't have it.
- **Browser shows 421 Misdirected Request.** It reused an HTTP/2 connection for a host on another cluster. It retries on its own; a persistent 421 means no route matches the host on the cluster that answered.
- **All public `*.bwees.io` sites down.** Check envoy-dfp (1 replica, WireGuard sidecar) and bind9 on hail-mary. envoy-dfp has no fallback resolver.
- **Public names missing in bind9.** Check external-dns-bind on the owning cluster; it reaches bind9 at `dns.tail72746.ts.net`.
- **Gatus can't read eridani or stepien routes.** The hail-mary node lacks `tag:hail-mary`, or the operator API proxy is down on the target cluster.
