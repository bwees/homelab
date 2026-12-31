# Backups

This page shows each copy of the homelab data and where it is.

## Destinations

| Name      | Where                                                                                   | Who writes to it          |
| --------- | --------------------------------------------------------------------------------------- | ------------------------- |
| `nas`     | restic rest-server `restic.bwees.dev`, astrophage `/mnt/main/restic`                    | volsync on every cluster  |
| `b2`      | Backblaze B2 bucket `bwees-restic` (see [tofu/modules/restic](../tofu/modules/restic))  | volsync on every cluster  |
| `futo`    | FUTO Backups, through `volsync-futo-backups`                                            | volsync on hail-mary only |
| `eridani` | restic rest-server `restic.home.bwees.dev`, eridani Synology `/volume1/Brandon/backups` | volsync on hail-mary only |
| Immich    | FUTO Backups, through the Immich FUTO Backups integration                               | Immich on every cluster   |

The `nas`, `b2`, and `eridani` repositories are at `<destination>/<cluster>/<app>`. `<app>` is the Flux Kustomization name. The FUTO endpoints have the name `<cluster>_<namespace>_<app>-futo`.

## Storage classes

| Class                      | Copies                                                | Backed up                     |
| -------------------------- | ----------------------------------------------------- | ----------------------------- |
| `miroir`                   | 2 on hail-mary (on 2 nodes), 1 on eridani and stepien | Only with a backup component  |
| `miroir-local`             | 1                                                     | No VolSync backup             |
| `nas`                      | 1 directory on the cluster's NAS share                | No, by volsync. See below.    |
| `zfs-main`, `zfs-personal` | The astrophage ZFS mirror                             | Yes. These exist for backups. |
| `miroir-volsync-cache`     | 2 on hail-mary (on 2 nodes), 1 on eridani and stepien | No. Restic caches only.       |

`miroir-volsync-cache` keeps 2 copies on hail-mary on purpose. Do not set it to 1:

- A volume with 1 copy is local to one node, so the VolSync mover must run on that node.
- The mover also needs the snapshot clone. miroir puts the clone only on a node that has a copy of the app volume.
- After a node loss or a rebuild, the cache can be on a node with no copy of the app volume. The backup then stays Pending until you delete the cache PVC.
- Kubernetes does not let you change StorageClass parameters. To change the copy count, Flux must recreate the class, for example with the `kustomize.toolkit.fluxcd.io/force: enabled` annotation.

Each cluster has its own NAS:

- hail-mary: astrophage, ZFS pool `main` (2-disk mirror), share root `/mnt/main/homelab`.
- eridani: Synology `10.0.1.4`, `/volume1/Media`.
- stepien: Synology `10.0.0.80`, `/volume1/immich`.

## What goes where

| Data                                                 | Live copies            | nas                         | b2  | futo | eridani | Immich              |
| ---------------------------------------------------- | ---------------------- | --------------------------- | --- | ---- | ------- | ------------------- |
| hail-mary app volumes (`miroir`)                     | 2 miroir replicas      | Yes                         | Yes | Yes  |         |                     |
| Fenrir per-user disks                                | 1 on Xenonite SSD      |                             |     |      |         |                     |
| Shared game library in `main/homelab/games`           | ZFS mirror             |                             | Yes | Yes  |         |                     |
| eridani app volumes (`miroir`)                       | 1 miroir replica       | Yes                         | Yes |      |         |                     |
| `main/homelab` (NFS volumes, photos, Immich library) | ZFS mirror             |                             | Yes | Yes  |         | Immich library only |
| `main/personal/bwees`                                | ZFS mirror             |                             | Yes | Yes  | Yes     |                     |
| eridani Immich library                               | eridani Synology       |                             |     |      |         | Yes                 |
| stepien Immich library                               | stepien Synology       |                             |     |      |         | Yes                 |
| Immich databases                                     | CNPG on `miroir-local` | See [Databases](#databases) |     |      |         |                     |

Notes:

- The `nas` copy of a hail-mary app is in the same building as the app. The `nas` copy of an eridani app is off-site.
- `futo-backups-data` skips `futo`, because that app is the FUTO destination.
- The `homelab` backup skips `media/movies`, `media/tv`, and `media/downloads`. astrophage puts a `CACHEDIR.TAG` file in each one.
- `main/personal/bwees` does not go to `nas`, because the data is already on the NAS. `eridani` is its off-site copy that is not in the cloud.

### Databases

CNPG does not make backups. Immich writes a `pg_dump` file every night to `backups/` in its library. That file then follows the library to its destinations in the table above.

- hail-mary runs 2 database instances on different nodes. eridani and stepien run 1.
- Immich keeps the dumps for 14 days.

### Not backed up

- Fenrir keeps per-user disks on the Xenonite SSD. The shared game library stays on the NAS.
- Local caches, model caches, and the Whisper and Piper data.
- VM disks from CDI, for example `t3-system`.
- `gatus-data`, `bind9-data`, `mosquitto-data`, `zulip-demo-*`, and `qbittorrent-tailscale-state`.
- Movies, TV, and downloads on all NAS shares.
- The eridani and stepien Synology shares, other than the Immich libraries.

## Schedule and retention

| Destination | Time (UTC)        | Retention                              | Prune         |
| ----------- | ----------------- | -------------------------------------- | ------------- |
| `b2`        | 02:00             | 7 daily, 2 weekly, 2 monthly, 1 yearly | Every 7 days  |
| `nas`       | 03:30             | Same                                   | Every 7 days  |
| `eridani`   | 04:00             | Same                                   | Every 7 days  |
| `futo`      | 05:00             | Same                                   | Every 14 days |
| Immich      | About 03:30 local | Set in Immich                          | Set in Immich |

Sanoid also takes local ZFS snapshots of the personal data on astrophage. See [backups.nix](../nixos/bare-metal/hail-mary/astrophage/backups.nix).

## How a volume gets a backup

Flux manages each backup with the application. The storage class does not select a backup destination.

1. Add one component per destination to `spec.components` in the application's `ks.yaml`.
2. Select [B2](../kubernetes/components/volsync-b2), [NAS](../kubernetes/components/volsync-nas), or [FUTO](../kubernetes/components/volsync-futo).
3. Set `APP` to the repository name in `spec.postBuild.substitute`.
4. Set `VOLSYNC_CLAIM` to the PVC name.
5. Set `VOLSYNC_UID` and `VOLSYNC_GID` if the files need a different user or group. Both default to 1000.

See [Jellyfin](../kubernetes/apps/hail-mary/media/jellyfin/ks.yaml) for an application example.
The [NAS backups](../kubernetes/apps/hail-mary/storage/nas-backups/ks.yaml) use ZFS snapshots and separate cache volumes.
The [Eridani copy](../kubernetes/apps/hail-mary/storage/nas-backups/personal/eridani.yaml) has its own schedule.

Remove the component to stop a backup. Flux removes the job and its ExternalSecret. VolSync removes the cache.
Keep the remote repository for recovery.

## Monitoring

The `volsync-heartbeat` CronJob runs at 15 minutes past each hour on every cluster. It sends a result to the Gatus endpoint `backups/volsync-<cluster>`. The result fails when a ReplicationSource failed, or when it is more than 2 hours late. Gatus sends a Discord alert when a failure occurs, or when no result comes in for 2 hours.

The heartbeat does not monitor these items:

- The Immich FUTO Backups jobs.
- The Immich database dumps.
- Sanoid.
