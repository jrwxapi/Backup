#!/bin/sh
#
# user-update.sh - update per-user JavaScript toolchain packages.
#
# Runs as the OWNING USER (e.g. your login user), NOT root: node is managed by nvm
# under $HOME and pnpm is a standalone install under $HOME, so updating as
# root would create root-owned files and break the per-user install.
#
# Install from your own crontab, e.g.:
#   30 4 * * 0  $HOME/bin/user-update.sh >> "$HOME/.local/state/user-update.log" 2>&1

# Cron runs with a minimal environment, so set up PATH explicitly below.

# --- Make nvm-managed node/npm available -----------------------------------
export NVM_DIR="$HOME/.nvm"
if [ -s "$NVM_DIR/nvm.sh" ]; then
	# shellcheck source=/dev/null  # nvm.sh is external, not present at lint time
	. "$NVM_DIR/nvm.sh"
	# Select the default node so npm lands on PATH.
	nvm use --silent default >/dev/null 2>&1 \
		|| nvm use --silent node >/dev/null 2>&1 \
		|| true
fi

# --- pnpm ------------------------------------------------------------------
# The pnpm executable itself is an npm global (already on PATH via nvm above).
# But pnpm also requires its GLOBAL BIN dir ($PNPM_HOME/bin) on PATH for any
# '-g' operation, else it errors out. Make sure it exists and is on PATH.
export PNPM_HOME="$HOME/.local/share/pnpm"
mkdir -p "$PNPM_HOME/bin"
case ":$PATH:" in
	*":$PNPM_HOME/bin:"*) ;;
	*) PATH="$PNPM_HOME/bin:$PATH" ;;
esac
export PATH

echo "user-update: starting at $(date)"

# --- npm globals ------------------------------------------------------------
if command -v npm >/dev/null 2>&1; then
	echo "--- npm: updating global packages (within semver ranges) ---"
	npm update -g || echo "user-update: npm update -g failed" >&2

	echo "--- npm: outdated globals (major bumps to review by hand) ---"
	# npm outdated exits non-zero when anything is outdated; that's expected.
	npm outdated -g || true
else
	echo "user-update: npm not found, skipping" >&2
fi

# --- pnpm + pnpm globals ----------------------------------------------------
if command -v pnpm >/dev/null 2>&1; then
	# NOTE: 'pnpm self-update' is deliberately NOT run here. The standalone
	# @pnpm/exe updating itself while running has bricked the binary before
	# (replaced it with a blank stub). Update pnpm itself manually/via corepack.
	echo "--- pnpm: updating global packages (within semver ranges) ---"
	pnpm update -g || echo "user-update: pnpm update -g failed" >&2
else
	echo "user-update: pnpm not found, skipping" >&2
fi

echo "user-update: finished at $(date)"
