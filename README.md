# Homelab

This repository houses the infrastructure configuration for my homelab. The entire stack is managed with GitOps, and the repository is the single source of truth for all configuration. The tools to accomplish this are:

- **NixOS** provisions and configures every machine. Updates are manually applied.
- **Kubernetes** (k3s) runs the applications, managed with Flux via GitOps.
- **OpenTofu** manages the external services used by the homelab (Cloudflare, Tailscale, and Infisical).

## NixOS

Every node runs NixOS, defined in [nixos/](nixos/). Each bare-metal host has its own directory under [nixos/bare-metal/](nixos/bare-metal/), and each VM has one under [nixos/vms/](nixos/vms/). Shared functionality lives in reusable modules under [nixos/lib/](nixos/lib/) (k3s, Tailscale, Docker, miroir/DRBD, Beszel, garbage collection, and so on). The [flake](nixos/flake.nix) wires each host configuration into a `nixosConfiguration`.

Nodes are partitioned with Disko and can be provisioned from scratch using nixos-anywhere. Once a machine is up, configuration changes are pushed with `nixos-rebuild switch`. Both of these are wrapped as mise tasks:

```bash
mise run nixos:anywhere <host> <ip>   # provision a new machine from scratch
mise run nixos:switch <host>          # apply configuration changes
```

See [nixos/README.md](nixos/README.md) for more detail on disk layout and hardware configuration.

## Kubernetes

Applications run on k3s clusters that are managed entirely through GitOps with Flux. When I push to `main`, Flux reconciles the cluster to match the repository.

The manifests in [kubernetes/](kubernetes/) are organized as:

- [kubernetes/clusters/](kubernetes/clusters/) - the Flux entrypoint for each cluster. This is what Flux watches and reconciles.
- [kubernetes/apps/](kubernetes/apps/) - the applications, grouped by cluster.
- [kubernetes/components/](kubernetes/components/) - reusable pieces (for example a PostgreSQL cluster and volsync backup config) that apps pull in.

I run several clusters, each with a different purpose:

- **eridani** - a small node at my parent's house.
- **hail-mary** - a multi-node HA cluster (grace, rocky, xenonite, astrophage) running the majority of my services.
- **stepien** - a small node at my grandparent's house, specifically for Immich.

A few things worth calling out about the cluster setup:

- **Storage** is handled by miroir, with volsync taking scheduled backups of persistent volumes.
- **Secrets** come from Infisical through External Secrets. See [docs/secrets.md](docs/secrets.md).
- **Databases** run on CloudNative-PG.
- **Ingress** is served through Envoy Gateway, with cert-manager issuing certificates.

## Networking

Tailscale is used for all private networking between nodes and clients. Public traffic arrives on a static address from opwan, carried over a WireGuard tunnel into a pod on hail-mary, so no home router port is opened.

I run two domains:

- `bwees.io` - public services, fronted by Cloudflare.
- `bwees.dev` - everything internal. `*.bwees.dev` is personal services and `*.home.bwees.dev` is family services.

Both zones live in Cloudflare. Kubernetes external-dns writes every `bwees.dev` record straight into the zone, so the names resolve publicly even though they point at addresses that are only reachable over Tailscale or on the LAN. That keeps DNS-01 available for real Let's Encrypt certificates on internal services, so there is no private CA to distribute.

`bwees.io` is the exception: its public wildcard points at the opwan address held by hail-mary's `envoy-dfp`, which forward-proxies by SNI over Tailscale to whichever cluster owns the hostname. It resolves those names from a split-horizon view in hail-mary's bind9, which every cluster's external-dns keeps up to date from its own routes.

## OpenTofu

The external services that live outside of Kubernetes are managed with OpenTofu in [tofu/](tofu/). This currently covers:

- **Cloudflare** - Zero Trust tunnels and the public DNS records that point at them.
- **Tailscale** - ACLs, DNS preferences, nameservers, and split DNS configuration.
- **Infisical** - the project, a read-only identity per cluster, and the secret folders. Generated secrets (such as API tokens) are written straight into it.
- **GitHub** - the Flux webhooks and a read-only deploy key per cluster. `mise run bootstrap` seeds both the Infisical identity and the deploy key into a new cluster.

State is stored in a Cloudflare R2 bucket, and all provider credentials are pulled from Infisical at plan/apply time.

## CI/CD

The [deploy workflow](.github/workflows/tofu.yml) runs on every push to `main` and applies the changes from OpenTofu. Flux automatically reconciles via webhooks from GitHub on push.
