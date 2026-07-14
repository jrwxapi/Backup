#!/bin/sh

#rsync [OPTION]... SRC [SRC]... rsync://[USER@]HOST[:PORT]/DEST
# -n = dry run
# --recursive -r
# --perms --times
# --size-only
# --delete
#STORAGE=/media/storage
#BACKUP=/media/backup
STORAGE=/Storage
BACKUP=/Backup
LOCAL_USER=$(id -un)           # current login; used for the ~ backup subdir and offsite user

# --- offsite (external) backup target ---------------------------------------
# Optional third copy of $STORAGE to a remote host over rsync+ssh, mirroring
# the local /Storage -> /Backup leg (same excludes, same dated Graveyard).
# Leave REMOTE_HOST empty to skip. Requires passwordless SSH key auth for cron.
REMOTE_HOST=""                 # DNS name or IP, e.g. backup.lan / 192.168.1.50
REMOTE_USER="$LOCAL_USER"
REMOTE_PATH="/Backup"          # destination dir on the remote host
REMOTE_MAC=""                  # MAC for Wake-on-LAN, e.g. aa:bb:cc:dd:ee:ff (needs 'wakeonlan')

# -n = dry run (removed: this now does a REAL sync)
# Cache/junk patterns live in an exclude file so names with spaces (e.g.
# "Code Cache") work without shell-quoting problems.
# --backup-dir (added per-leg below) MOVES orphaned/overwritten files into a
# dated "graveyard" instead of hard-deleting them, giving a recovery window.
# graveyard-prune.sh (separate weekly cron) removes graveyards >21 days old.
STAMP=$(date +%F)
# Resolve the directory this script lives in, so the exclude file is found
# wherever the repo is checked out (rather than hard-coded to ~/bin).
SCRIPT_DIR=$(cd -- "$(dirname -- "$0")" && pwd)
EXCLUDES="$SCRIPT_DIR/backup-excludes.txt"
OPTS="-rv --size-only --delete"

# storage -> backup; orphans -> /Backup/Graveyard/<date>/. The exclude both
# protects /Backup/Graveyard from --delete and skips copying /Storage/Graveyard.
# shellcheck disable=SC2086  # $OPTS must word-split into separate rsync flags
rsync $OPTS --exclude-from="$EXCLUDES" --backup-dir="$BACKUP/Graveyard/$STAMP" --exclude=/Graveyard/ $STORAGE/ $BACKUP/
#rsync $OPTS $STORAGE/bin/ $BACKUP/bin/
#rsync $OPTS $STORAGE/bin/ $BACKUP/bin/
#rsync $OPTS $STORAGE/Documents/ $BACKUP/Documents/
#rsync $OPTS $STORAGE/Pictures/ $BACKUP/Pictures/
#rsync $OPTS $STORAGE/Movies/ $BACKUP/Movies/
#rsync $OPTS --exclude="iTunes" $STORAGE/Music/ $BACKUP/Music/
#rsync $OPTS $STORAGE/TV/ $BACKUP/TV/
#rsync $OPTS $STORAGE/VM/ $BACKUP/VM/

# home -> storage; orphans -> /Storage/Graveyard/<date>/
# shellcheck disable=SC2086  # $OPTS must word-split into separate rsync flags
rsync $OPTS --exclude-from="$EXCLUDES" --backup-dir="$STORAGE/Graveyard/$STAMP" ~/ $STORAGE/$LOCAL_USER/
#rsync $OPTS ~/bin/ $STORAGE/bin/
#rsync $OPTS ~/Projects/ $STORAGE/$LOCAL_USER/Projects/

# --- offsite mirror: $STORAGE -> $REMOTE_USER@$REMOTE_HOST:$REMOTE_PATH -------
# Runs only when REMOTE_HOST is set. Wakes the box (if REMOTE_MAC set), waits
# for it to answer, then mirrors with the same options + a remote Graveyard.
if [ -n "$REMOTE_HOST" ]; then
	if [ -n "$REMOTE_MAC" ]; then
		echo "offsite: waking $REMOTE_HOST ($REMOTE_MAC) via WoL"
		if command -v wakeonlan >/dev/null 2>&1; then
			wakeonlan "$REMOTE_MAC" >/dev/null 2>&1
		elif command -v etherwake >/dev/null 2>&1; then
			etherwake "$REMOTE_MAC" >/dev/null 2>&1
		else
			echo "offsite: no WoL tool (install 'wakeonlan')" >&2
		fi
		# Wait up to ~2 min for the host to come online.
		i=0
		while [ "$i" -lt 24 ] && ! ping -c1 -W2 "$REMOTE_HOST" >/dev/null 2>&1; do
			sleep 5
			i=$((i + 1))
		done
	fi

	if ping -c1 -W2 "$REMOTE_HOST" >/dev/null 2>&1; then
		# shellcheck disable=SC2086  # $OPTS must word-split into separate rsync flags
		rsync $OPTS --exclude-from="$EXCLUDES" -e ssh \
			--backup-dir="$REMOTE_PATH/Graveyard/$STAMP" --exclude=/Graveyard/ \
			"$STORAGE/" "$REMOTE_USER@$REMOTE_HOST:$REMOTE_PATH/"

		# Prune the remote Graveyard (same 21-day window) while the host is
		# awake. Runs the cutoff logic remotely; assumes GNU date on the remote.
		echo "offsite: pruning remote Graveyard >21 days on $REMOTE_HOST"
		ssh "$REMOTE_USER@$REMOTE_HOST" 'sh -s' "$REMOTE_PATH/Graveyard" 21 <<'EOSSH'
set -eu
root=$1; grace=$2
[ -d "$root" ] || exit 0
cutoff=$(date -d "$grace days ago" +%s)
for d in "$root"/*/; do
	[ -d "$d" ] || continue
	name=$(basename "$d")
	case "$name" in
		[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]) ;;
		*) continue ;;
	esac
	de=$(date -d "$name" +%s 2>/dev/null) || continue
	[ "$de" -lt "$cutoff" ] && rm -rf -- "$d"
done
EOSSH
	else
		echo "offsite: $REMOTE_HOST unreachable, skipping offsite mirror" >&2
	fi
fi
