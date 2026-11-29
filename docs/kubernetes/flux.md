# Flux layout

Each cluster's Flux syncs `./kubernetes/clusters/<cluster>` from `main`. Per-cluster details are in [clusters.md](clusters.md).

```
kubernetes/
├─ clusters/
│  ├─ base/          apps-base + apps Kustomizations, global patches
│  └─ <cluster>/     ../base + apps path + substitution vars
├─ apps/
│  ├─ base/          on every cluster (apps-base)
│  └─ <cluster>/     on that cluster only (apps, after apps-base)
└─ components/       kustomize Components apps opt into
```

## Entry point

[`clusters/base/ks.yaml`](../../kubernetes/clusters/base/ks.yaml) defines two Flux Kustomizations:

- `apps-base`: `./kubernetes/apps/base`.
- `apps`: `dependsOn: apps-base`. Its path is set per cluster to `./kubernetes/apps/<cluster>`.

`clusters/<cluster>/kustomization.yaml` adds the substitution variables that every child Kustomization gets:

| Variable                     | hail-mary | eridani, stepien |
| ---------------------------- | --------- | ---------------- |
| `CLUSTER`                    | hail-mary | cluster name     |
| `MIROIR_DATA_REPLICAS`       | `"2"`     | `"1"`            |
| `MIROIR_CONTROLLER_REPLICAS` | 2         | 1                |

## Global patches

[`clusters/base/kustomization.yaml`](../../kubernetes/clusters/base/kustomization.yaml) patches `apps` and `apps-base` so every child Kustomization applies these:

- Every HelmRelease: CRDs `CreateReplace`, infinite install retries, `cleanupOnFail` on upgrade and rollback.
- HelmReleases without `lab.bwees/upgrade-rollback: disabled`: 3 upgrade retries, then roll back.
- HelmReleases without `lab.bwees/probe-defaults: disabled`: app-template probe defaults (liveness delay 60 s, 5 s timeouts) on `controllers.main.containers.main`.
- Every OCIRepository: select the Helm chart layer.

Opt-out annotations on a HelmRelease:

| Annotation                           | Use when                                                                 | Current users                                     |
| ------------------------------------ | ------------------------------------------------------------------------ | ------------------------------------------------- |
| `lab.bwees/upgrade-rollback: disabled` | The app migrates its database on start, so the old release can't run again. | immich, jellyfin                                 |
| `lab.bwees/probe-defaults: disabled` | The chart isn't app-template, or ships a strict values schema.            | flux-operator, cert-manager, multus, fenrir, zulip-demo |

Missing the probe opt-out on a strict-schema chart fails its upgrade. A NotReady HelmRelease then blocks every Kustomization that `dependsOn` it, without any error on those Kustomizations.

## App layout

```
apps/<base|cluster>/<namespace>/
├─ kustomization.yaml     namespace: <ns>, resources: namespace.yaml + <app>/ks.yaml ...
├─ namespace.yaml         only where the namespace is created (base owns networking, operators, monitoring, storage)
└─ <app>/
   ├─ ks.yaml             Flux Kustomization
   └─ app/                kustomization.yaml, ocirepository.yaml, helmrelease.yaml, extras
```

`ks.yaml` sets `path` to the `app/` dir, `targetNamespace`, `sourceRef: flux-system`, and optionally `dependsOn` (with namespace), `components` and `postBuild.substitute`. Example, [home-assistant](../../kubernetes/apps/hail-mary/smarthome/home-assistant/ks.yaml):

```yaml
dependsOn:
  - name: miroir-config
    namespace: storage
  - name: volsync
    namespace: storage
  - name: infisical
    namespace: secrets
components:
  - ../../../../../components/volsync
postBuild:
  substitute:
    APP: home-assistant
    VOLSYNC_CLAIM: home-assistant-config
```

Most apps use the bjw-s app-template chart.

### Base app with a cluster overlay

When a base app needs per-cluster config, base ships the shared part and each cluster adds a second Kustomization that includes it and patches it:

- envoy-gateway: base deploys the controller. `apps/<cluster>/networking/envoy-gateway` adds `envoy-gateway-config`, which includes `apps/base/networking/envoy-gateway/config` and sets the Gateway's `external-dns.kubernetes.io/target`.
- tailscale-operator: `apps/<cluster>/networking/tailscale-operator` adds `tailscale-operator-proxies` with the base ProxyGroup. hail-mary patches it to 2 replicas.

## Substitution

Flux `postBuild.substitute` replaces `${VAR}` in every manifest. Vars in use: `CLUSTER`, `APP`, `MIROIR_*`, `VOLSYNC_*`, `IOT_ADDRESS`.

A ConfigMap that holds `${...}` meant for the app at runtime needs `kustomize.toolkit.fluxcd.io/substitute: disabled`, or Flux blanks it. Current users: gatus config, bind9 `named.conf` (`$TTL`), fenrir games, the volsync heartbeat script.

## Components

| Component                                         | Adds                                                        | Vars                                  |
| ------------------------------------------------- | ----------------------------------------------------------- | ------------------------------------- |
| [`gpu`](../../kubernetes/components/gpu/)         | NFD + gpu-device-plugin. See [gpu.md](gpu.md).              | none                                  |
| [`postgres`](../../kubernetes/components/postgres/) | CNPG `Cluster` `${APP}-db`, 2 instances, 5Gi on `miroir`. No backups configured. | `APP`                  |
| [`volsync`](../../kubernetes/components/volsync/) | B2 and NAS restic ReplicationSources for one PVC. See [backups.md](../storage/backups.md). | `APP`, `VOLSYNC_CLAIM`, optional `VOLSYNC_*` |

## Flux itself

- [flux-operator](../../kubernetes/apps/base/flux-system/flux-operator/) installs a FluxInstance named `flux` ([fluxinstance.yaml](../../kubernetes/apps/base/flux-system/flux-instance/app/fluxinstance.yaml)): Flux 2.10.x, source/kustomize/helm/notification controllers, syncing `ssh://git@github.com/bwees/homelab` path `./kubernetes/clusters/${CLUSTER}` with pull secret `flux-system`.
- [github-webhook](../../kubernetes/apps/base/flux-system/github-webhook/): Receiver `github-receiver` reconciles the GitRepository on push. Public at `fluxhook-<cluster>.bwees.io/hook/`. The GitHub side is in [tofu](../tofu.md).
- [github-status](../../kubernetes/apps/base/flux-system/github-status/): posts a commit status per Kustomization, context `<cluster>/<namespace>/<name>`.
- Bootstrapping Flux on a new cluster: `mise run bootstrap <host>` ([`.mise/tasks/bootstrap`](../../.mise/tasks/bootstrap)).

## Renovate

[`renovate.json`](../../renovate.json) extends `home-operations/renovate-presets`:

- Minor and patch updates automerge. external-dns minors don't, because they have shipped breaking changes.
- Games on Whales images automerge digests.
- `eglantine-*` follows the `daily-YYYYMMDD` tags and merges only 08:00-11:59 UTC.
- Everything under `flux-system/` is grouped as `fluxcd`.
