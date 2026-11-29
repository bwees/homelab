# Join a hail-mary node

A node needs two things to join: the NixOS config pointing it at grace, and the shared
cluster token. The token is a secret and is **not** in the repo. It lives at
`/etc/rancher/k3s/cluster-token` on each node and must be copied out of band.

1. **Provision the machine.** Follow [new host](../../nixos/hosts/base/README.md), placing
   the host under `nixos/hosts/hail-mary/<host>/` and importing `../common.nix`, then:

   ```bash
   mise run nixos:anywhere <host> <ip>
   ```

2. **Configure it as a joining server**, not a new cluster. Copy an existing node like
   `rocky`. [`common.nix`](../../nixos/hosts/hail-mary/common.nix) already sets
   `serverAddr` and `tokenFile` for any node without `clusterInit`.

   > Copying `grace`'s config verbatim is a trap: `clusterInit = true` makes the node
   > bootstrap its own separate cluster instead of joining hail-mary.

3. **Apply the config:**

   ```bash
   mise run nixos:switch <host>
   ```

   k3s will fail to start and log `Waiting for file "/etc/rancher/k3s/cluster-token"`.
   That's expected, the token isn't there yet.

4. **Seed the cluster token** from an existing node. This pipes host-to-host so the secret
   never touches local disk:

   ```bash
   ssh <user>@grace 'sudo cat /etc/rancher/k3s/cluster-token' \
     | ssh <user>@<host> 'sudo mkdir -p /etc/rancher/k3s \
         && sudo install -m 0600 -o root -g root /dev/stdin /etc/rancher/k3s/cluster-token'
   ```

5. **Restart k3s and confirm the node joins:**

   ```bash
   ssh <user>@<host> 'sudo systemctl restart k3s'
   ssh <user>@grace 'sudo k3s kubectl get nodes'
   ```

   The node should reach `Ready` within a few seconds and show up as an etcd member.

6. **Tag it in Tailscale** with `tag:hail-mary`. Gatus reads other clusters through that
   tag's grant ([tofu tailscale module](../../tofu/modules/tailscale/main.tf)), so every
   node needs it.
