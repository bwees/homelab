# Monitoring

Everything runs on hail-mary and watches all three clusters.

| Tool         | Where                   | Watches                                          |
| ------------ | ----------------------- | ------------------------------------------------ |
| Gatus        | `status.bwees.dev`      | every HTTPRoute, node pings, backup heartbeats   |
| Beszel       | `beszel.bwees.dev`      | host metrics from the agent on every NixOS host  |
| github-status | GitHub commit statuses | Flux Kustomization health per cluster           |

## Gatus

[`apps/hail-mary/monitoring/gatus/`](../../kubernetes/apps/hail-mary/monitoring/gatus/).

- Three gatus-sidecar containers write one config file each, one per cluster, from that cluster's HTTPRoutes on `envoy-ingress`.
  - hail-mary: in-cluster ServiceAccount `gatus-reader`.
  - eridani, stepien: kubeconfigs pointing at `https://tailscale-operator-<cluster>.tail72746.ts.net`. Access works through the tailnet grant described in [networking](../networking/overview.md#monitoring-across-clusters).
- Static checks in [`config/`](../../kubernetes/apps/hail-mary/monitoring/gatus/app/config/): node pings, outside sites, and the `backups` group (volsync heartbeats, see [backups.md](../storage/backups.md#heartbeat)).
- Alerts go to Discord. Webhook and heartbeat token come from Infisical `/gatus`.
- The config ConfigMap has substitution disabled, so `${GATUS_*}` reaches Gatus intact.

Route annotations:

| Annotation                                    | Effect                                                     |
| --------------------------------------------- | ---------------------------------------------------------- |
| none                                          | Route is checked. The Gateway's own annotation sets group `<cluster>` and Discord alerts. |
| `gatus.home-operations.com/endpoint: \|` (YAML) | Override fields, e.g. `name:` or `conditions: ['[STATUS] == 401']` for apps behind auth. |
| `gatus.home-operations.com/enabled: 'false'`  | Skip the route.                                            |

## Beszel

Hub: [`apps/hail-mary/monitoring/beszel/`](../../kubernetes/apps/hail-mary/monitoring/beszel/), data backed up by volsync.
Agents: [`lib/beszel.nix`](../../nixos/lib/beszel.nix) on every host, with `intel_gpu_top` on Intel GPU hosts ([`lib/beszel-intel-gpu.nix`](../../nixos/lib/beszel-intel-gpu.nix)).

## Flux commit statuses

[github-status](../../kubernetes/apps/base/flux-system/github-status/) on every cluster posts a status per Kustomization to `bwees/homelab`, with context `<cluster>/<namespace>/<name>`. The Alert lists namespaces explicitly; add a new namespace there or its Kustomizations won't report.
