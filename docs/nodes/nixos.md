# NixOS

Every node runs NixOS from the flake in [`nixos/`](../../nixos/). Per-host details are in [hosts.md](hosts.md).

## Layout

- [`flake.nix`](../../nixos/flake.nix): one `nixosConfiguration` per host. Inputs are `nixos-unstable`, `nixos-26.05` (passed to modules as `pkgs-stable`) and disko.
- [`lib/utils.nix`](../../nixos/lib/utils.nix): `mkHost` builds an `x86_64-linux` system from disko, `lib/common.nix` and the host's `configuration.nix`.
- [`lib/`](../../nixos/lib/): shared modules. A host imports the ones it needs.
- [`hosts/<host>/`](../../nixos/hosts/) or `hosts/hail-mary/<host>/`: `configuration.nix` and `hardware-configuration.nix`.
- [`hosts/hail-mary/common.nix`](../../nixos/hosts/hail-mary/common.nix): shared by the four hail-mary nodes.
- [`hosts/base/`](../../nixos/hosts/base/): template for a new host. See [its README](../../nixos/hosts/base/README.md).

## Modules

Every host gets these through `lib/common.nix`:

| Module                | Does                                                                                          |
| --------------------- | --------------------------------------------------------------------------------------------- |
| `base-packages.nix`   | wget, btop, git, restic. Enables flakes.                                                      |
| `beszel.nix`          | Beszel agent, keyed to the hub on hail-mary.                                                  |
| `bwees.nix`           | `bwees` user, SSH keys (also on root), passwordless sudo, SSH password login off.             |
| `disk.nix`            | disko layout from `homelab.disk.*`. See [Disk layouts](#disk-layouts).                        |
| `garbage-collect.nix` | Daily nix GC of generations older than 7 days, store optimisation.                            |
| `network-tuning.nix`  | BBR and TCP buffers sized for a gigabit flow at 75 ms. Pods copy these at creation, so restart them after a change. |
| `tailscale.nix`       | tailscaled with server routing features. Turns on `rx-udp-gro-forwarding` on the default NIC. |

Opt-in modules:

| Module                  | Does                                                                                                                       |
| ----------------------- | -------------------------------------------------------------------------------------------------------------------------- |
| `k3s.nix`               | k3s server. See [k3s](#k3s).                                                                                               |
| `k3s-multinode.nix`     | Opens 6443, 2379, 2380, 10250 TCP and 8472 UDP (flannel) on the LAN.                                                       |
| `miroir.nix`            | Loads `loop` and `dm_thin_pool`. Labels the node `storage.miroir.home-operations.com/class` as `thin` (lvm layout) or `std`. |
| `miroir-drbd.nix`       | DRBD 9.3.3 kernel module, ports 7000-7999. Multi-node clusters only.                                                       |
| `tailscale-pod-nat.nix` | Masquerades pod UDP egress without `--random-fully`, so tailscaled in pods can hole-punch. See [networking](../networking/overview.md#tailscale). |
| `iot-vlan.nix`          | VLAN 30 link `iot0` on `homelab.iotVlan.parent`, no host address. Labels the node `lab.bwees/iot-vlan=true`.               |
| `amd-gpu.nix`           | amdgpu in initrd, 32-bit graphics.                                                                                         |
| `beszel-intel-gpu.nix`  | Gives the Beszel agent `intel_gpu_top` and `CAP_PERFMON`.                                                                  |

## k3s

[`lib/k3s.nix`](../../nixos/lib/k3s.nix) sets up every cluster the same way:

- `role = "server"` everywhere.
- Disabled: traefik, local-storage, metrics-server, servicelb, the helm controller. Flux installs replacements.
- `ImageVolume` feature gate on apiserver and kubelet.
- Kubelet config file: images unused for 7 days are GC'd, 120 s shutdown grace (60 s for critical pods). logind's inhibit delay is 130 s to fit it.
- etcd snapshots every 6 hours, 14 kept.
- Kubeconfig at `/etc/rancher/k3s/k3s.yaml`, readable by group `k3s` (`bwees` is a member).
- 6443 and 10250 open on `tailscale0`.
- `fluxcd` and `k9s` installed.

Kubelet fields with no `--kubelet-arg` equivalent (`imageMaximumGCAge`, `shutdownGracePeriod`) must go in the config file. Passing them as flags crash-loops k3s.

## Disk layouts

[`lib/disk.nix`](../../nixos/lib/disk.nix) builds the disko config from `homelab.disk`:

| Option       | Default | Meaning                                                      |
| ------------ | ------- | ------------------------------------------------------------ |
| `device`     | none    | Install disk. Use `/dev/disk/by-id/...` when other disks exist. |
| `layout`     | `btrfs` | `btrfs` or `lvm`.                                            |
| `subvolumes` | `{}`    | Extra btrfs subvolumes besides `@`, mapped to mountpoints.   |
| `flatRoot`   | false   | Mount the btrfs top level at `/` instead of `@`.             |
| `rootSize`   | `96G`   | Root LV size (`lvm` only).                                   |
| `etcdSize`   | `8G`    | etcd LV size (`lvm` only).                                   |

Both layouts start with a 2 MiB BIOS boot partition and a 300 MiB ESP at `/boot`. A 4 GiB swapfile lives at `/var/lib/swapfile`. btrfs mounts use `compress=zstd,noatime`.

`btrfs` (eridani, stepien): the rest of the disk is one btrfs partition with `@` at `/`. These hosts add `@miroir` at `/var/lib/miroir` for miroir's loopfiles.

`lvm` (hail-mary): the rest of the disk is one PV in VG `vg-miroir`:

```
vg-miroir
├─ root      96G   btrfs, @ at / (or flat with flatRoot)
├─ etcd      8G    xfs at /var/lib/rancher/k3s/server/db
└─ thinpool  rest  created by the miroir agent on first start
```

miroir derives the VG name from its pool, so `vg-miroir` can't change. The thin pool takes every free extent, so root and etcd can't grow without rebuilding the node. History and the rebuild procedure: [miroir-lvmthin-migration.md](../runbooks/miroir-lvmthin-migration.md).

## Commands

```bash
mise run nixos:anywhere <host> <ip> [user]  # wipe and install with nixos-anywhere (user defaults to root)
mise run nixos:switch <host> [user]         # build on the host and switch (user defaults to bwees)
mise run nixos:update                       # nix flake update
```

`nixos:switch` builds on the target host, not locally.

Generate a hardware config on a running machine:

```bash
nixos-generate-config --show-hardware-config --no-filesystems
```
