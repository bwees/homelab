# Networking

Tailscale carries all private traffic between nodes and clients. Public traffic arrives on an
opwan address tunnelled into hail-mary, so no home router port is open.

## Domains

| Domain             | Use                         | Resolves to                                  | Reachable from     |
| ------------------ | --------------------------- | -------------------------------------------- | ------------------ |
| `*.bwees.dev`      | personal internal services  | the owning cluster's ingress tailnet IP      | tailnet            |
| `*.home.bwees.dev` | family services (eridani)   | same                                         | tailnet            |
| `*.stepien.bwees.dev` | stepien services         | same                                         | tailnet            |
| `*.bwees.io`       | public services             | opwan IP `72.244.89.3`                       | internet           |

Both zones are in Cloudflare. `bwees.dev` records resolve publicly even though they point at
tailnet or LAN addresses. That keeps DNS-01 working, so internal services get Let's Encrypt
certificates and there is no private CA.

## Request path

Internal (`*.bwees.dev`):

```
client (tailnet) → <cluster>-ingress VIP (Tailscale ProxyGroup) → envoy-ingress → app
```

Public (`*.bwees.io`):

```
internet → 72.244.89.3 (opwan) → WireGuard → envoy-dfp on hail-mary
  → TLS passthrough, resolve SNI via bind9 → <cluster>-ingress over tailnet → envoy-ingress → app
```

## Gateways

### envoy-ingress (every cluster)

Defined in [`apps/base/networking/envoy-gateway/config/`](../../kubernetes/apps/base/networking/envoy-gateway/config/).

- Gateway `networking/envoy-ingress`, listeners:
  - `http` :80, redirects to https.
  - `https` :443, cert `bwees-dev-tls`.
  - `https-public` :443, hostname `*.bwees.io`, cert `bwees-io-tls`.
- Service is ClusterIP, exposed on the tailnet as `<cluster>-ingress` through the ProxyGroup of the same name (L3 DNAT, so Envoy terminates TLS).
- A catch-all route answers unknown hosts with 421. Every cluster serves the same wildcard cert, so browsers reuse an HTTP/2 connection for hosts on another cluster; the 421 makes them retry on a new connection instead of getting a 404.
- HTTP/3 is on for tailnet clients. `public-client-tuning` strips `alt-svc` on `https-public`, because public traffic comes through a TCP-only passthrough.
- The cluster overlay sets `external-dns.kubernetes.io/target` to the ingress tailnet IP:

  | Cluster   | Ingress IP        |
  | --------- | ----------------- |
  | hail-mary | `100.92.76.110`   |
  | eridani   | `100.108.214.28`  |
  | stepien   | `100.123.110.122` |

Attaching an app:

```yaml
parentRefs:
  - name: envoy-ingress
    namespace: networking
hostnames:
  - app.bwees.dev   # tailnet only
  - app.bwees.io    # also public
```

Don't set `sectionName`; the hostname picks the listener. Add a `bwees.io` hostname only for
apps meant to be public.

### envoy-dfp (hail-mary)

[`apps/hail-mary/networking/envoy-dfp/`](../../kubernetes/apps/hail-mary/networking/envoy-dfp/) is the public front door.

- Own GatewayClass, EnvoyProxy and Gateway, all `envoy-dfp`. Listeners for `*.bwees.io`: `http` :80 (redirect) and `tls` :443 passthrough.
- TLSRoute to a `DynamicResolver` Backend: the SNI is resolved and the connection forwarded to it on 443. The owning cluster's envoy-ingress terminates TLS.
- Sidecar `opwan` runs `wg-quick` with config from Infisical `/envoy-dfp`. It holds `72.244.89.3/32` and redirects 80/443 to Envoy. Anything else arriving on the tunnel is dropped.
- `replicas: 1` on purpose. opwan routes to whichever peer handshook last, so two replicas fight over the tunnel.
- DNS is bind9 only (`10.43.148.53`), no fallback. The public wildcard points back at this proxy, so a fallback resolver would turn a bind9 outage into an SNI loop.

The tunnel, its firewall and the wildcard record are in [tofu](../tofu.md).

## DNS

| Writer               | Runs on   | Target                       | Zone        | Records point at                       |
| -------------------- | --------- | ---------------------------- | ----------- | -------------------------------------- |
| `external-dns`       | every cluster | Cloudflare               | `bwees.dev` | Gateway `external-dns.kubernetes.io/target` |
| `external-dns-bind`  | every cluster | hail-mary bind9 (RFC2136) | `bwees.io`  | `<cluster>-ingress.tail72746.ts.net`   |
| tofu `dns` module    |           | Cloudflare                   | both        | `*.bwees.io` → opwan, static `bwees.dev` A records |

- Both external-dns instances read HTTPRoutes on `envoy-ingress`. `external-dns` also reads Services with a hostname annotation (e.g. mosquitto's `mqtt.bwees.dev`).
- Both use `policy: sync` with `txtOwnerId: <cluster>`, so clusters don't prune each other's records.
- Opt a route or Gateway out with `external-dns.kubernetes.io/controller: none`.
- Static `bwees.dev` records for hosts outside any cluster live in [`tofu/config/dns.tf`](../../tofu/config/dns.tf) (`nas`, `p2s`).

### bind9 (hail-mary)

[`apps/hail-mary/networking/bind9/`](../../kubernetes/apps/hail-mary/networking/bind9/) holds the internal view of `bwees.io` that envoy-dfp uses to find the owning cluster.

- Service pinned to `10.43.148.53`, also on the tailnet as `dns` (`dns.tail72746.ts.net`), which is where external-dns-bind sends updates.
- One primary zone, `bwees.io`. Updates and transfers need TSIG key `external-dns` (Infisical `/bind9`).
- Recursion only for pod CIDR `10.42.0.0/16`, forwarded to CoreDNS.
- Zone data on a 256Mi PVC, not backed up. external-dns rebuilds it.

## Certificates

[cert-manager](../../kubernetes/apps/base/networking/cert-manager/) runs on every cluster with ClusterIssuer `letsencrypt` (ACME production, Cloudflare DNS-01, token from Infisical `/cert-manager`).

| Certificate     | Names                                                              |
| --------------- | ------------------------------------------------------------------ |
| `bwees-dev-tls` | `bwees.dev`, `*.bwees.dev`, `*.home.bwees.dev`, `*.stepien.bwees.dev` |
| `bwees-io-tls`  | `*.bwees.io`                                                       |

DNS-01 self-checks use only 1.1.1.1/1.0.0.1, because the bind9 view of `bwees.io` has no
`_acme-challenge` records.

## Tailscale

- Every NixOS host runs tailscaled ([`lib/tailscale.nix`](../../nixos/lib/tailscale.nix)). eridani and stepien are exit nodes; eridani also routes `10.0.1.0/24`.
- [petrova](petrova.md), the home router, routes the home VLANs and is an exit node.
- Tailnet policy, DNS and the operator OAuth client are in [tofu](../tofu.md#tailscale-acl).

### Operator

[tailscale-operator](../../kubernetes/apps/base/networking/tailscale-operator/) on every cluster:

- Hostname `tailscale-operator-<cluster>`, tags `tag:<cluster>`, `tag:kube-operator`. Proxies get `tag:<cluster>`, `tag:kube-service`.
- API server proxy on, with impersonation. Other clusters reach the API through `https://tailscale-operator-<cluster>.tail72746.ts.net`.
- ProxyGroup `<cluster>-ingress` (ingress type) backs the envoy-ingress VIP service `svc:<cluster>-ingress`. 2 replicas on hail-mary, 1 elsewhere.
- Other tailnet Services: bind9 (`dns`), Immich ML on hail-mary (`immich-ml`).

### Pods running tailscaled

flannel masquerades pod egress with `--random-fully`, which breaks NAT traversal and leaves
pods relay-only. hail-mary nodes import [`lib/tailscale-pod-nat.nix`](../../nixos/lib/tailscale-pod-nat.nix), which adds a plain MASQUERADE for pod UDP ahead of flannel's rule.

Pods that run their own tailscaled:

- `media/tailscale`: userspace tailscale, SOCKS5 on :1055 through an exit node, hostname `media-stack`.
- qbittorrent: tailscale sidecar.

### Monitoring across clusters

Gatus on hail-mary reads HTTPRoutes from eridani and stepien through their operator API proxies.
The connection leaves through the hail-mary node's tailscaled, so the tailnet identity is the
node. The tofu ACL grants `tag:hail-mary` the right to impersonate group `gatus-reader`, which
[gatus-reader](../../kubernetes/apps/base/monitoring/gatus-reader/) binds to read-only access to
routes and gateways. Every hail-mary node must carry `tag:hail-mary`.

Monitoring details: [monitoring.md](../kubernetes/monitoring.md).

## IoT VLAN (hail-mary)

Smart home apps sit directly on VLAN 30 (`192.168.30.0/24`) with macvlan.

- [`lib/iot-vlan.nix`](../../nixos/lib/iot-vlan.nix) creates `iot0` on grace, rocky and xenonite with no host address, and labels the node `lab.bwees/iot-vlan=true`.
- [multus](../../kubernetes/apps/hail-mary/networking/multus/) installs the macvlan and static CNI plugins. NetworkAttachmentDefinition `networking/iot` uses `master: iot0` with routes to `192.168.50.0/24` via `192.168.30.1` and to multicast.
- Pods take static addresses from `192.168.30.128/25`, outside the DHCP pool, and a fixed MAC:

  | App             | IP                                                |
  | --------------- | ------------------------------------------------- |
  | home-assistant  | `192.168.30.128`                                  |
  | music-assistant | `192.168.30.129`                                  |
  | matter-server   | `192.168.30.131`                                  |
  | mosquitto       | `192.168.30.130` (`IOT_ADDRESS` in its `ks.yaml`) |

A pod joins with `nodeSelector: lab.bwees/iot-vlan: 'true'` and:

```yaml
k8s.v1.cni.cncf.io/networks: |
  [{"name": "iot", "namespace": "networking", "interface": "iot0",
    "ips": ["192.168.30.x/24"], "mac": "02:..."}]
```

## Node network tuning

[`lib/network-tuning.nix`](../../nixos/lib/network-tuning.nix) and [`lib/tailscale.nix`](../../nixos/lib/tailscale.nix):

- BBR, 32 MiB max TCP buffers. Pods copy these at creation, so restart pods after a change.
- `rx-udp-gro-forwarding` on, `rx-gro-list` off on the default NIC. Envoy sets `prefer_gro` on its QUIC listener to match.
