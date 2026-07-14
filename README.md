# Backup & system-maintenance scripts

A small set of POSIX `sh` scripts for a Linux workstation: mirror-style backups
with a deletion **grace period**, plus weekly system/user package updates.
Everything is plain `#!/bin/sh`, dependency-light, and `shellcheck`-clean.

## Scripts

| Script | Purpose |
|--------|---------|
| `backup.sh` | Mirrors `/Storage → /Backup` and `~ → /Storage/<user>` with `rsync`, and (optionally) to an offsite host over SSH. Deleted/overwritten files are moved to a dated **Graveyard** instead of being erased. |
| `backup-excludes.txt` | `rsync --exclude-from` list — cache/junk directories that should never be backed up (`.cache`, `Cache`, `__pycache__`, `.turbo`, npm `_cacache`, …). |
| `graveyard-prune.sh` | Deletes local Graveyard folders older than the grace period (default 21 days). |
| `system-update.sh` | `apt-get update && full-upgrade && autoremove && clean`. Run as **root**. |
| `user-update.sh` | Updates per-user JS toolchain globals (`npm`, `pnpm`). Run as **your user** (nvm/pnpm live under `$HOME`). |

## The Graveyard (deletion grace period)

`backup.sh` uses `rsync --backup --backup-dir=<mount>/Graveyard/<YYYY-MM-DD>/`,
so anything that would be deleted (or overwritten) from a mirror is **moved**
into a dated folder instead. `graveyard-prune.sh` later removes folders older
than `GRACE_DAYS`. Net effect: an accidental deletion is recoverable for ~3
weeks, then reclaimed automatically. Recover a file by copying it back out of
`/Backup/Graveyard/<date>/…`.

## Configuration

Edit the variables at the top of `backup.sh`:

- `STORAGE`, `BACKUP` — local mount points (primary and mirror).
- `REMOTE_HOST` — set to a DNS name/IP to enable the offsite mirror (empty = skip).
- `REMOTE_USER`, `REMOTE_PATH` — offsite account and destination path.
- `REMOTE_MAC` — MAC address for Wake-on-LAN; the box is woken and waited on
  before the offsite sync (needs the `wakeonlan` package).

`graveyard-prune.sh`: `GRACE_DAYS` and the `GRAVEYARDS` list.

## Example cron

```cron
# system update — as root (e.g. /etc/cron.d/system-update)
30 13 * * 0  root  /path/to/system-update.sh   >> /var/log/system-update.log 2>&1

# user crontab
30 12 * * 1  /path/to/user-update.sh      >> ~/logs/user-update.log 2>&1
30 11 * * 1,4 /path/to/backup.sh          >> ~/logs/backup.log 2>&1
0 14 * * 1   /path/to/graveyard-prune.sh  >> ~/logs/graveyard-prune.log 2>&1
```

## Requirements

`rsync`, GNU `coreutils` (`date -d`), and for the extras: `wakeonlan` (offsite
WoL), a passwordless SSH key (offsite, for unattended cron), `nvm`/`pnpm`
(`user-update.sh`). The offsite prune assumes GNU `date` on the remote host.

## License

MIT — see [LICENSE](LICENSE).
