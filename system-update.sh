#!/bin/sh
#
# system-update.sh - perform routine system package updates.
# Intended to be run as root, e.g. from a weekly cron job.

# Exit on error, treat unset variables as errors.
set -eu

# Don't prompt for input; cron has no interactive terminal.
export DEBIAN_FRONTEND=noninteractive

# Must run as root to manage packages.
if [ "$(id -u)" -ne 0 ]; then
	echo "system-update: must be run as root" >&2
	exit 1
fi

echo "system-update: starting at $(date)"

# Refresh the package index.
apt-get update

# Upgrade installed packages. full-upgrade (aka dist-upgrade) is required on
# a rolling distro like Kali: plain 'upgrade' holds back any package whose new
# version needs a new dependency or a removal, leaving the kernel, desktop and
# codec libraries permanently stale.
apt-get -y full-upgrade

# Remove packages that are no longer required.
apt-get -y autoremove

# Clean out the local package cache.
apt-get clean

echo "system-update: finished at $(date)"
