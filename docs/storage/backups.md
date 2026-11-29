# Backups

| What                       | Tool                        | Where                                       | Schedule         |
| -------------------------- | --------------------------- | ------------------------------------------- | ---------------- |
| App PVCs                   | volsync (restic)            | B2 `bwees-restic` and NAS `restic.bwees.dev` | 02:00 B2, 03:30 NAS |
| NAS pool `main`            | restic (NixOS)              | B2 (`/etc/restic/credentials/restic.b2.env`) | 00:00, 12:00     |
| NAS `main/personal`        | sanoid ZFS snapshots        | local                                       | daily            |
| hail-mary etcd             | k3s etcd-snapshot           | each server node                            | every 6 h, 14 kept |

Not backed up: CNPG databases (the postgres component has no backup config), bind9 zone data
(rebuilt by external-dns), the eridani and stepien control planes, and the media/downloads
folders on the NAS.

## volsync

[`components/volsync`](../../kubernetes/components/volsync/) backs up one PVC to two restic repos:

| ReplicationSource | Repo                                           | Default schedule |
| ----------------- | ---------------------------------------------- | ---------------- |
| `${APP}-b2`       | `<B2 S3 endpoint>/bwees-restic/<cluster>/<app>` | `0 2 * * *`     |
| `${APP}-nas`      | `rest:https://restic.bwees.dev/<cluster>/<app>` | `30 3 * * *`    |

- Copy method `Snapshot` with VolumeSnapshotClass `miroir`. Prune every 7 days. Keep 7 daily, 2 weekly, 2 monthly, 1 yearly.
- Repo credentials: Infisical `/volsync/b2` (tofu-generated) and `/volsync/nas` (by hand).
- The NAS repo is [rest-server](../../kubernetes/apps/hail-mary/storage/restic/) pinned to astrophage, serving `/mnt/main/restic`.

Adding backups to an app, in its `ks.yaml`:

```yaml
dependsOn:
  - name: volsync
    namespace: storage
  - name: infisical
    namespace: secrets
components:
  - ../../../../../components/volsync   # depth depends on the app's path
postBuild:
  substitute:
    APP: myapp
    VOLSYNC_CLAIM: myapp-config
```

Optional variables and defaults:

| Variable                   | Default                |
| -------------------------- | ---------------------- |
| `VOLSYNC_SCHEDULE_B2`      | `0 2 * * *`            |
| `VOLSYNC_SCHEDULE_NAS`     | `30 3 * * *`           |
| `VOLSYNC_UID`, `VOLSYNC_GID` | `1000`               |
| `VOLSYNC_CACHE_CAPACITY`   | `2Gi`                  |
| `VOLSYNC_SNAPSHOTCLASS`    | `miroir`               |
| `VOLSYNC_PIT_STORAGECLASS` | `miroir-volsync-src`   |
| `VOLSYNC_STORAGECLASS`     | `miroir-volsync-cache` |

Set the UID/GID to whatever the app writes as (home-assistant uses 568).

### Heartbeat

[`apps/base/storage/volsync/heartbeat/`](../../kubernetes/apps/base/storage/volsync/heartbeat/) runs hourly at :15 on every cluster. It flags any ReplicationSource that failed or is more than 2 h past its next sync, and reports to Gatus endpoint `backups_volsync-<cluster>` on `status.bwees.dev`. Gatus alerts if no report arrives for 2 h.

The token is tofu-generated in Infisical `/gatus` (`VOLSYNC_HEARTBEAT_TOKEN`). Apply tofu before Gatus picks it up.

### Restore

The repo has no ReplicationDestination templates. A restore reads the same secrets the
sources use (`${APP}-restic-b2`, `${APP}-restic-nas`); each holds the full repo URL for `<cluster>/<app>`.

## NAS

[`astrophage/backups.nix`](../../nixos/hosts/hail-mary/astrophage/backups.nix):

- restic backs up `/mnt/main` from a recursive ZFS snapshot `main@restic-backup`, mounted in the service's private mount namespace. Snapshot and mounts are cleaned up after each run.
- Excluded: `homelab/media/{movies,tv,downloads}` and `restic` (the volsync NAS repo, already a backup).
- Retention: everything within 7 days, 2 weekly, 2 monthly, 1 yearly.
- `/etc/restic/credentials/restic.b2.env` is not in git.
- sanoid keeps 7 daily and 4 monthly snapshots of `main/personal`.

## etcd

[`lib/k3s.nix`](../../nixos/lib/k3s.nix) snapshots etcd every 6 hours and keeps 14, on the node.
`cluster:shutdown` takes one more before powering off.

Only hail-mary runs etcd. eridani and stepien are single servers without `clusterInit`, so k3s
uses its SQLite datastore and these snapshots don't happen. Their control plane is not backed up.
