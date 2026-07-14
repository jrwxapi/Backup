#!/bin/sh
#
# graveyard-prune.sh - delete backup "graveyard" folders older than the grace
# period. backup.sh moves orphaned/overwritten files into dated dirs named
# YYYY-MM-DD under each graveyard root; this prunes ones past GRACE_DAYS.
#
# Runs as the owning user from cron, after the weekly backups.
# NOTE: the offsite/remote Graveyard is pruned by backup.sh over ssh right
# after the offsite mirror (while that host is awake), not here.

set -eu

GRACE_DAYS=21
GRAVEYARDS="/Storage/Graveyard /Backup/Graveyard"

# Cutoff as an epoch; dirs whose date is strictly older than this are removed.
cutoff_epoch=$(date -d "$GRACE_DAYS days ago" +%s)

echo "graveyard-prune: starting $(date) (grace=${GRACE_DAYS}d, cutoff=$(date -d "@$cutoff_epoch" +%F))"

for root in $GRAVEYARDS; do
	[ -d "$root" ] || { echo "  $root: absent, skipping"; continue; }
	for d in "$root"/*/; do
		[ -d "$d" ] || continue                 # no matches -> literal glob
		name=$(basename "$d")
		# Only touch strict YYYY-MM-DD directories; leave anything else alone.
		case "$name" in
			[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]) ;;
			*) echo "  skip non-dated: $d"; continue ;;
		esac
		# Parse the folder's own date; skip if it won't parse.
		d_epoch=$(date -d "$name" +%s 2>/dev/null) || { echo "  unparseable: $d"; continue; }
		if [ "$d_epoch" -lt "$cutoff_epoch" ]; then
			echo "  pruning $d"
			rm -rf -- "$d"
		fi
	done
done

echo "graveyard-prune: finished $(date)"
