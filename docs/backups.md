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
| `miroir`                   | 2 on hail-mary (on 2 nodes), 1 on eridani and stepien | Yes, by default               |
| `miroir-local`             | 1                                                     | No, with two exceptions below |
| `nas`                      | 1 directory on the cluster's NAS share                | No, by volsync. See below.    |
| `zfs-main`, `zfs-personal` | The astrophage ZFS mirror                             | Yes. These exist for backups. |

Each cluster has its own NAS:

- hail-mary: astrophage, ZFS pool `main` (2-disk mirror), share root `/mnt/main/homelab`.
- eridani: Synology `10.0.1.4`, `/volume1/Media`.
- stepien: Synology `10.0.0.80`, `/volume1/immich`.

## What goes where

| Data                                                 | Live copies            | nas                         | b2  | futo | eridani | Immich              |
| ---------------------------------------------------- | ---------------------- | --------------------------- | --- | ---- | ------- | ------------------- |
| hail-mary app volumes (`miroir`)                     | 2 miroir replicas      | Yes                         | Yes | Yes  |         |                     |
| hail-mary Fenrir game volumes, not Steam             | 1 miroir replica       | Yes                         | Yes | Yes  |         |                     |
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

- `miroir-local` volumes that are not Fenrir game volumes and do not have the opt-in label. Examples are caches, model caches, and the whisper and piper data.
- Steam game volumes. Steam downloads them again.
- VM disks from CDI, for example `t3-root`.
- PVCs with `backup.bwees.dev/enabled: 'false'`: `gatus-data`, `bind9-data`, `mosquitto-data`, `zulip-demo-*`, and `qbittorrent-tailscale-state`.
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

Two Kyverno GeneratingPolicies make the volsync objects from each PVC:

- [kubernetes/apps/base/storage/volsync/policy](../kubernetes/apps/base/storage/volsync/policy) makes `nas` and `b2`.
- [kubernetes/apps/hail-mary/storage/volsync-futo-backups/policy](../kubernetes/apps/hail-mary/storage/volsync-futo-backups/policy) makes `futo`.

A PVC gets a backup with no labels in two cases:

- The PVC is on `miroir`.
- The PVC has a `direwolf/app` label with a value other than `steam`. Fenrir makes these PVCs, so it cannot add the opt-in label.

Use these labels to change that:

| Label                                       | Effect                                |
| ------------------------------------------- | ------------------------------------- |
| `backup.bwees.dev/enabled: 'false'`         | No backup                             |
| `backup.bwees.dev/enabled: 'true'`          | Backup on a class other than `miroir` |
| `backup.bwees.dev/<nas\|b2\|futo>: 'false'` | Skip one destination                  |

The policy file lists the annotations for the mover user, group, and storage classes.

The `eridani` copy is not from a policy. It is a ReplicationSource in [nas-backups/personal/eridani.yaml](../kubernetes/apps/hail-mary/storage/nas-backups/personal/eridani.yaml).

The policies do not change or delete the objects that they made. This has two results:

- A `'false'` label that you add after the first backup does not stop the backup. Delete the ReplicationSources and ExternalSecrets for that destination yourself.
- When you delete a PVC, delete its ReplicationSources and ExternalSecrets yourself. If you do not, the heartbeat reports them as overdue.

## Monitoring

The `volsync-heartbeat` CronJob runs at 15 minutes past each hour on every cluster. It sends a result to the Gatus endpoint `backups/volsync-<cluster>`. The result fails when a ReplicationSource failed, or when it is more than 2 hours late. Gatus sends a Discord alert when a failure occurs, or when no result comes in for 2 hours.

The heartbeat does not monitor these items:

- The Immich FUTO Backups jobs.
- The Immich database dumps.
- Sanoid.
