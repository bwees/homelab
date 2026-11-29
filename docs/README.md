# Docs

Start with [architecture.md](architecture.md).

## Kubernetes

- [flux.md](kubernetes/flux.md): repo layout, global patches, opt-out annotations, components, Renovate
- [clusters.md](kubernetes/clusters.md): hail-mary, eridani, stepien and what runs where
- [gpu.md](kubernetes/gpu.md): GPU labels, resources, placement
- [monitoring.md](kubernetes/monitoring.md): Gatus, Beszel, Flux commit statuses

## Nodes

- [nixos.md](nodes/nixos.md): flake, modules, k3s config, disk layouts, commands
- [hosts.md](nodes/hosts.md): per-host details, astrophage NAS
- [New host](../nixos/hosts/base/README.md): install steps

## Networking

- [overview.md](networking/overview.md): domains, gateways, public ingress, DNS, certificates, Tailscale, IoT VLAN
- [petrova.md](networking/petrova.md): home router, Tailscale subnet router

## Storage

- [miroir.md](storage/miroir.md): node groups, StorageClasses
- [backups.md](storage/backups.md): volsync, NAS, etcd

## Secrets and external services

- [secrets.md](secrets.md): Infisical projects, naming, adding a secret
- [tofu.md](tofu.md): what each tofu module manages
- [tofu/README.md](../tofu/README.md): tofu credentials

## Runbooks

- [cluster-power.md](runbooks/cluster-power.md): power a cluster off and on
- [join-hail-mary-node.md](runbooks/join-hail-mary-node.md): add a node to hail-mary
- [miroir-lvmthin-migration.md](runbooks/miroir-lvmthin-migration.md): hail-mary loopfile to lvmthin move, node rebuild steps
- [troubleshooting.md](runbooks/troubleshooting.md): known failure modes
- Bootstrapping Flux on a new cluster: `mise run bootstrap <host>` ([task](../.mise/tasks/bootstrap))
