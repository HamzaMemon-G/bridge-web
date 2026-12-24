#!/usr/bin/env bash
set -euo pipefail
umask 022
root=${BRIDGE_ROOT:-/var/www/bridge}
[[ "$root" = /* && "$root" != / ]] || exit 1
mkdir -p "$root/releases"
exec 9>"$root/.publish.lock"
flock -n 9 || { echo "Another deployment is running" >&2; exit 1; }
stage=$(mktemp -d "$root/.stage.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
switch_to() {
  ln -s "$1" "$stage/link"
  mv -Tf "$stage/link" "$root/current"
}
case "${1:-publish}" in
publish)
  cd "$(dirname "$0")/.."
  rev=$(git rev-parse --verify HEAD)
  dest="$root/releases/$rev"
  if [[ ! -d "$dest" ]]; then
    mkdir "$stage/site"
    for f in index.html style.css Splice.svg Standard.png Banana.png Potato.png inter-latin-wght-normal.woff2 robots.txt sitemap.xml LICENSE Inter-LICENSE.txt; do
      git show "HEAD:$f" > "$stage/site/$f"
      test -s "$stage/site/$f"
    done
    grep -q 'bridge.hamzamemon.me' "$stage/site/index.html"
    mv "$stage/site" "$dest"
  fi
  ;;
rollback)
  [[ "${2:-}" =~ ^[0-9a-f]{40}$ ]] || { echo "Supply a full previous commit ID" >&2; exit 1; }
  dest="$root/releases/$2"
  test -s "$dest/index.html"
  ;;
*) exit 2 ;;
esac
echo "Previous: $(readlink "$root/current" || true)"
switch_to "$dest"
echo "Serving: $dest"
