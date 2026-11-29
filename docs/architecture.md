# Architecture

## Tools

| Layer              | Tool                       | Lives in                       | Applied by                          |
| ------------------ | -------------------------- | ------------------------------ | ----------------------------------- |
| Machines           | NixOS + disko              | [`nixos/`](../nixos/)          | `mise run nixos:switch`, by hand    |
| Apps               | k3s + Flux                 | [`kubernetes/`](../kubernetes/) | Flux, on push to `main`            |
| External services  | OpenTofu                   | [`tofu/`](../tofu/)            | GitHub Actions, on push to `main`   |
| Secrets            | Infisical + External Secrets | Infisical Cloud              | tofu (folders, generated values), UI (the rest) |
| Tooling            | mise                       | [`mise.toml`](../mise.toml), [`.mise/tasks/`](../.mise/tasks/) |              |

## Clusters

| Cluster   | Nodes                              | Purpose                    |
| --------- | ---------------------------------- | -------------------------- |
| hail-mary | grace, rocky, xenonite, astrophage | most services, NAS, public ingress |
| eridani   | eridani                            | family photos and media    |
| stepien   | stepien                            | Immich                     |

Details: [kubernetes/clusters.md](kubernetes/clusters.md).

## How a change ships

- `kubernetes/`: push to `main`. GitHub calls each cluster's Flux Receiver at `fluxhook-<cluster>.bwees.io`, Flux reconciles `kubernetes/clusters/<cluster>`, and posts a commit status per Kustomization.
- `tofu/`: push to `main` runs [`tofu.yml`](../.github/workflows/tofu.yml), which applies without review. Run `tofu plan` locally first.
- `nixos/`: nothing automatic. Run `mise run nixos:switch <host>`.
- Dependency updates: Renovate opens PRs; minor and patch updates automerge ([flux.md](kubernetes/flux.md#renovate)).

## Building blocks

- Storage: miroir (DRBD) block volumes, NFS from astrophage for bulk data. [storage/miroir.md](storage/miroir.md)
- Backups: volsync to B2 and the NAS, restic of the NAS pool to B2. [storage/backups.md](storage/backups.md)
- Ingress: Envoy Gateway per cluster on the tailnet; public traffic through opwan into envoy-dfp on hail-mary. [networking/overview.md](networking/overview.md)
- DNS: `bwees.dev` and `bwees.io` in Cloudflare, plus bind9 for the internal view of `bwees.io`.
- Certificates: cert-manager, Let's Encrypt DNS-01.
- Databases: CloudNative-PG via the `postgres` component.
- Monitoring: Gatus, Beszel. [kubernetes/monitoring.md](kubernetes/monitoring.md)

## mise tasks

| Task                                 | Does                                                      | Docs |
| ------------------------------------ | --------------------------------------------------------- | ---- |
| `nixos:anywhere <host> <ip>`         | Wipe and install a host                                   | [nixos.md](nodes/nixos.md#commands) |
| `nixos:switch <host>`                | Build on the host and switch                              | [nixos.md](nodes/nixos.md#commands) |
| `nixos:update`                       | Update flake inputs                                       |      |
| `bootstrap <host> [cluster]`         | Install Flux on a fresh k3s cluster                       | [`.mise/tasks/bootstrap`](../.mise/tasks/bootstrap) |
| `infisical:seed <host> [cluster]`    | Write the cluster's Infisical identity into `secrets/infisical-universal-auth` | [secrets.md](secrets.md) |
| `cluster:shutdown <cluster>`         | Snapshot etcd, suspend Flux, power off, NAS last          | [cluster-power.md](runbooks/cluster-power.md) |
| `cluster:startup <cluster>`          | Wait for nodes and volumes, resume Flux                   | [cluster-power.md](runbooks/cluster-power.md) |
| `tofu` (alias, in `tofu/`)           | tofu with credentials from Infisical                      | [tofu/README.md](../tofu/README.md) |
