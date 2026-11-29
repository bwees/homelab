# OpenTofu

[`tofu/`](../tofu/) manages everything outside the clusters. Credentials, the `tofu` alias
and the Infisical `opentofu` project are covered in [tofu/README.md](../tofu/README.md).

- Root module: [`tofu/config/`](../tofu/config/). Modules: [`tofu/modules/`](../tofu/modules/).
- State: R2 bucket `homelab-tofu-state` (S3 backend).
- Providers read their credentials from the root of the Infisical `opentofu` project at plan time ([`providers.tf`](../tofu/config/providers.tf)).
- CI: [`.github/workflows/tofu.yml`](../.github/workflows/tofu.yml) runs `tofu apply -auto-approve` on push to `main` when `tofu/**`, `mise.toml` or the workflow changes. It can also be run by hand.
- `local.clusters` in [`locals.tf`](../tofu/config/locals.tf) lists the clusters. Several modules create one resource per cluster from it.

## Modules

| Module              | Manages                                                                                                    |
| ------------------- | ---------------------------------------------------------------------------------------------------------- |
| `opwan`             | WireGuard tunnel "DFW Public" and its firewall (TCP 80/443 and ICMP only). Outputs the public IPv4.       |
| `dns`               | `*.bwees.io` A record to the opwan address. Static `bwees.dev` A records from [`dns.tf`](../tofu/config/dns.tf). |
| `api-tokens`        | Cloudflare tokens for cert-manager (both zones), external-dns (`bwees.dev`), UniFi DDNS (`bwees.dev`), Pages deploys. |
| `restic`            | B2 bucket `bwees-restic` and its key. Hidden files are deleted after a day so restic prunes free space.    |
| `tailscale`         | ACL (tags, grants, auto-approvers, Mullvad node attrs), MagicDNS, nameservers, operator OAuth client.     |
| `flux-webhooks`     | A GitHub push webhook per cluster to `https://fluxhook-<cluster>.bwees.io/hook/...`.                       |
| `infisical`         | The `homelab` project, `prod` environment, and a read-only universal-auth identity per cluster.          |
| `infisical-secrets` | Folders and tofu-generated secrets in `homelab`. Declared in [`secrets.tf`](../tofu/config/secrets.tf).    |

Notes:

- `flux-webhooks` computes the Receiver path the way notification-controller does: `sha256(token + "github-receiver" + "flux-system")`. The token goes to Infisical `/github-webhook/<cluster>`. No cluster read-back is needed.
- The opwan tunnel's private key is not in tofu. It lives in Infisical `/envoy-dfp` as `WIREGUARD_PRIVATE_KEY`.
- `restic` has `prevent_destroy` on the bucket.
- Infisical folder paths must be one or two kebab-case levels, and secret names UPPER_SNAKE_CASE. The module enforces both. Conventions: [secrets.md](secrets.md).

## Tailscale ACL

- Tags: `tag:ci`, `tag:nixos`, `tag:kube-operator`, `tag:kube-service`, and `tag:<cluster>` per cluster.
- ACL allows everything to everything. Grants add on top.
- Grant: `tag:hail-mary` may impersonate group `gatus-reader` through any `tag:kube-operator` API proxy. See [networking](networking/overview.md#monitoring-across-clusters).
- Auto-approve: exit nodes from `tag:nixos`, route `192.168.30.0/24`, and VIP services `svc:<cluster>-ingress` from `tag:kube-service`.
- Devices in `local.mullvad_nodes` get the `mullvad` attribute.
