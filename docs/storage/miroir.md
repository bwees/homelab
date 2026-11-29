# miroir

[miroir](https://github.com/home-operations/miroir) provides block volumes replicated with DRBD.
Config: [`apps/base/storage/miroir/`](../../kubernetes/apps/base/storage/miroir/). Node side:
[`lib/miroir.nix`](../../nixos/lib/miroir.nix), [`lib/miroir-drbd.nix`](../../nixos/lib/miroir-drbd.nix).

## Node groups

A node's label `storage.miroir.home-operations.com/class` picks its `MiroirNodeGroup` ([`topology.yaml`](../../kubernetes/apps/base/storage/miroir/config/topology.yaml)). `lib/miroir.nix` sets it from the disk layout.

| Group  | Backend                                 | Nodes                  |
| ------ | --------------------------------------- | ---------------------- |
| `std`  | loopfiles in `/var/lib/miroir` (btrfs `@miroir`) | eridani, stepien |
| `thin` | lvmthin pool `thinpool` in `vg-miroir`  | hail-mary nodes        |

Both name their pool `default`, so StorageClasses don't care which backend a node uses.
k3s only applies `--node-label` when a node registers. Changing a node's group needs a
`kubectl label --overwrite` too, and the MiroirNode's `miroir.home-operations.com/node-group`
label moved. Details: [miroir-lvmthin-migration.md](../runbooks/miroir-lvmthin-migration.md).

## StorageClasses

All use ext4, `WaitForFirstConsumer` and allow expansion.

| Class                  | Default | Reclaim | Replicas                  | Use                          |
| ---------------------- | ------- | ------- | ------------------------- | ---------------------------- |
| `miroir`               | yes     | Retain  | `MIROIR_DATA_REPLICAS`    | app data                     |
| `miroir-volsync-src`   |         | Delete  | 1                         | volsync point-in-time copies |
| `miroir-volsync-cache` |         | Delete  | `MIROIR_DATA_REPLICAS`    | restic cache                 |

- `MIROIR_DATA_REPLICAS` is 2 on hail-mary and 1 on the single-node clusters.
- The cache class is replicated so the mover isn't pinned to one node while the source sits on another.
- `Retain` means deleting a PVC leaves a Released PV and its data. Patch the PV's reclaim policy to `Delete` to remove it.
- VolumeSnapshotClass `miroir` (deletion `Delete`) is what volsync snapshots with. [snapshot-controller](../../kubernetes/apps/base/storage/snapshot-controller/) runs on every cluster.

Volume state: `kubectl get miroirvolumes -A`. `cluster:startup` waits for every volume to be `Ready` and stops on split brain ([cluster-power.md](../runbooks/cluster-power.md)).

## hail-mary specifics

- DRBD 9.3.3 from LINBIT, ports 7000-7999 open on every node.
- Every node is in the `thin` group. Pool sizes and layout: [nodes/nixos.md](../nodes/nixos.md#disk-layouts).
- A full thin pool freezes every volume in it. The pools aren't overcommitted today; keep it that way.
- fenrir has its own class, `miroir-games` (1 replica, Retain), since game pods only run on xenonite.
