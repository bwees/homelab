# Homelab

Infrastructure for my homelab. Everything is in this repo:

- [nixos/](nixos/): NixOS config for every machine.
- [kubernetes/](kubernetes/): k3s apps, reconciled by Flux from `main`.
- [tofu/](tofu/): OpenTofu for Cloudflare, Tailscale, Infisical, Backblaze B2, opwan and GitHub webhooks.

Three clusters:

- **hail-mary**: four-node HA cluster at home (grace, rocky, xenonite, astrophage). Runs most services and the NAS.
- **eridani**: one node at my parents' house.
- **stepien**: one node at my grandparents' house, for Immich.

Docs are in [docs/](docs/README.md). Start with [docs/architecture.md](docs/architecture.md).
