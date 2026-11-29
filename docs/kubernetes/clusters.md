# Clusters

| Cluster   | Nodes                              | Location              | Datastore      | miroir replicas | Purpose                    |
| --------- | ---------------------------------- | --------------------- | -------------- | --------------- | -------------------------- |
| hail-mary | grace, rocky, xenonite, astrophage | home                  | embedded etcd  | 2               | most services              |
| eridani   | eridani                            | parents' house        | SQLite         | 1               | family photos and media    |
| stepien   | stepien                            | grandparents' house   | SQLite         | 1               | Immich                     |

Every cluster runs `apps/base`: Flux, cert-manager, envoy-gateway, external-dns (Cloudflare and
bind9), tailscale-operator, external-secrets + Infisical store, CNPG, metrics-server, reloader,
miroir, snapshot-controller, volsync, gatus-reader, and the GPU component. Layout: [flux.md](flux.md).
Hosts: [nodes/hosts.md](../nodes/hosts.md).

## hail-mary

Four-node HA cluster. Every node is a k3s server and etcd member, so it survives one node down.
grace runs `clusterInit`; the others join through `https://192.168.50.110:6443`. The kubeconfig
on the nodes targets grace, so when grace is down use `--server https://rocky:6443`.

Cluster-only infra:

- networking: [bind9, envoy-dfp, multus](../networking/overview.md), ProxyGroup at 2 replicas.
- operators: descheduler (hourly, evicts for restarts, affinity, duplicates, spread, taints, low utilisation), pod-gc (deletes `Failed` pods every 5 min, including the `UnexpectedAdmissionError` pods the GPU plugin leaves after a reboot).
- monitoring: [Gatus, Beszel](monitoring.md).
- storage: restic rest-server for volsync on astrophage, dropla.

Apps:

| Namespace    | App               | Notes                                                                  |
| ------------ | ----------------- | ---------------------------------------------------------------------- |
| automation   | browser           | Headed Chromium for hermes, CDP exposed through socat                  |
| automation   | changedetection   | changedetection.io with its own sockpuppetbrowser                      |
| automation   | hermes            | hermes-agent                                                           |
| dev          | gitea             | `git.bwees.dev`, data on NAS NFS                                       |
| dev          | gitea-mirror      | mirrors GitHub repos into Gitea                                        |
| discord-bots | cah               | Cards Against Humanity bot                                             |
| gaming       | fenrir            | Wolf game streaming operator, pinned to xenonite, games on NAS NFS     |
| immich       | immich            | CNPG + vchord, library on NAS NFS, ML on xenonite (ROCm)               |
| media        | jellyfin          | QSV transcoding, media on NAS NFS                                      |
| media        | magpie            | plus a magpie-agent per GPU node                                       |
| media        | media-library     | NFS PV `nas.bwees.dev:/media`                                          |
| media        | pinchflat         | YouTube downloader, `podcasts.bwees.io`                                |
| media        | prowlarr, flaresolverr | indexers                                                          |
| media        | qbittorrent       | tailscale sidecar                                                      |
| media        | tailscale         | SOCKS5 proxy through an exit node (`media-stack`)                      |
| misc         | alloc, crosshatch | own apps                                                               |
| misc         | readme-stats      | `stats.bwees.io`                                                       |
| misc         | zulip-demo        | Zulip with postgres, rabbitmq, redis, memcached                        |
| misc         | zulu-notifyd      | APNs push notifications                                                |
| smarthome    | home-assistant, music-assistant, matter-server, mosquitto | on the [IoT VLAN](../networking/overview.md#iot-vlan-hail-mary) |
| smarthome    | wyoming-piper, wyoming-whisper | TTS/STT; whisper pinned to xenonite                       |

NAS-backed apps mount `nas.bwees.dev` (astrophage) over NFS. Powering off astrophage takes them down.
GPU placement: [gpu.md](gpu.md).

## eridani

Single node. Advertises `10.0.1.0/24` to the tailnet; its NFS server is `10.0.1.4`.

| Namespace | App           | Notes                                                          |
| --------- | ------------- | -------------------------------------------------------------- |
| immich    | immich        | `album.bwees.io`, `immich.home.bwees.dev`, library on `10.0.1.4` |
| media     | jellyfin      | GPU render                                                     |
| media     | media-library | NFS PV `10.0.1.4:/volume1/Media`                               |
| misc      | photoframe    | `frame.home.bwees.dev`                                         |

## stepien

Single node, IPv6 off.

| Namespace | App    | Notes                                                                                       |
| --------- | ------ | ------------------------------------------------------------------------------------------- |
| immich    | immich | `immich.stepien.bwees.dev`, `stepien-immich.bwees.io`, library on NFS `10.0.0.80`            |
