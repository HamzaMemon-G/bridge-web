#!/usr/bin/env bash
# Install alongside a trusted copy of publish.sh, outside the web root.
set -euo pipefail
[[ "$(id -u)" != 0 ]] || exit 1
read -r wanted
[[ "$wanted" =~ ^[0-9a-f]{40}$ ]] || exit 2
export GIT_DIR="$HOME/bridge-web.git"
export BRIDGE_ROOT="${BRIDGE_ROOT:-/var/www/bridge}"
exec 8>"$HOME/.bridge-fetch.lock"
flock -n 8 || exit 3
git fetch --quiet --no-tags --depth=1 origin refs/heads/main
actual=$(git rev-parse --verify 'FETCH_HEAD^{commit}')
[[ "$wanted" == "$actual" ]] || { echo "Dispatch again from current main" >&2; exit 4; }
git update-ref --no-deref HEAD "$actual"
bash "$(dirname "$0")/publish.sh"
test "$(readlink "$BRIDGE_ROOT/current")" = "$BRIDGE_ROOT/releases/$actual"
