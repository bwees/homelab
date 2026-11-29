# Hosts

All hosts are x86_64 NixOS. Module details are in [nixos.md](nixos.md).

| Host       | Cluster   | LAN IP           | Disk                       | GPU        | Notes                                     |
| ---------- | --------- | ---------------- | -------------------------- | ---------- | ----------------------------------------- |
| grace      | hail-mary | `192.168.50.110` | `lvm`, `/dev/nvme0n1`      | Intel      | `clusterInit`, IoT VLAN on `enp1s0`        |
| rocky      | hail-mary | `192.168.50.111` | `lvm`, `/dev/sda`          | Intel      | IoT VLAN on `enp1s0`                       |
| xenonite   | hail-mary | `192.168.50.106` | `lvm`, `/dev/nvme0n1`      | AMD        | IoT VLAN on `enp6s0`                       |
| astrophage | hail-mary | `192.168.50.4`   | `lvm` flat root, by-id SSD | Intel      | NAS, label `lab.bwees/role=nas`            |
| eridani    | eridani   |                  | `btrfs`, `/dev/sda`        | Intel      | Exit node, advertises `10.0.1.0/24`        |
| stepien    | stepien   |                  | `btrfs`, `/dev/nvme0n1`    | Intel      | Exit node, IPv6 off (ISP issues)           |

Every host except astrophage blacklists `simpledrm` on the kernel command line so the real GPU driver owns the display.

## hail-mary nodes

[`hosts/hail-mary/common.nix`](../../nixos/hosts/hail-mary/common.nix) gives every node:

- k3s server, multinode ports, miroir + DRBD, `tailscale-pod-nat.nix`.
- NetworkManager, `America/Chicago`.
- Token file `/etc/rancher/k3s/cluster-token`. Not in git, copied by hand when a node joins.
- `serverAddr = https://192.168.50.110:6443` unless the node sets `clusterInit` (only grace does).

All four are etcd members, so the cluster tolerates one node down. Joining a node: [join-hail-mary-node.md](../runbooks/join-hail-mary-node.md).

## astrophage (NAS)

ZFS pool `main` plus the boot SSD. The pool imports at boot through `boot.zfs.extraPools`, which depends on the fixed `networking.hostId`. Auto scrub and trim are on.

Shares ([`shares.nix`](../../nixos/hosts/hail-mary/astrophage/shares.nix)):

- `/mnt/main/homelab` is owned by `homelab` (uid/gid 1000), the id every hail-mary pod runs as. Subfolders: `dropla`, `games`, `gitea`, `media`, `photos`.
- NFS exports `/mnt/main/homelab` to `192.168.50.0/24` and the tailnet (`100.64.0.0/10`), squashed to 1000:1000. Fixed ports 4000-4002.
- SMB shares `personal` (`/mnt/main/personal/bwees`) and `homelab` (forced to the `homelab` user), both for `bwees`. Samba passwords are set by hand with `smbpasswd -a`.
- wsdd and avahi advertise the shares to Windows and macOS.
- `bwees` is uid 3000 here.
- `nas.bwees.dev` points at `192.168.50.4` ([tofu `dns.tf`](../../tofu/config/dns.tf)).

Backups of the pool: [backups.md](../storage/backups.md#nas).

## eridani and stepien

Single-node clusters at family homes, `America/New_York`. Both use the `btrfs` layout with miroir loopfiles in `@miroir` and run the `std` miroir node group.
