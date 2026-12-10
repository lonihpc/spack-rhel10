#!/bin/bash
# Run AS ROOT after every Deep Bayou production install / module refresh /
# Miniforge update (and once now). Hands everything back to root:Admins so
# that:
#   - files written by the installing admin (owner fchen14 etc.) stop
#     counting against that person's /usr/local/packages quota - the quota
#     raise for a build is temporary, ownership by root is not;
#   - Admins can still maintain the tree (group rwX + setgid on dirs), and
#     everyone else can read/execute it.
#
# Usage:  sudo scripts/deepbayou/finalize-perms.sh            # fix + verify
#         sudo scripts/deepbayou/finalize-perms.sh --check    # verify only
set -uo pipefail

DIRS=(
  /usr/local/packages/linux-rhel10-cascadelake
  /usr/local/packages/Modules/modulefiles/lmod/linux-rhel10-cascadelake
  /usr/local/packages/Modules/modulefiles/tcl/linux-rhel10-cascadelake
  /usr/local/packages/Modules/modulefiles/lmod/apps
)
MODULESPATH_FILE=/usr/local/packages/Modules/modulefiles/lmod/.modulespath
GROUP=Admins

[ "$(id -u)" -eq 0 ] || { echo "run as root" >&2; exit 1; }
existing=()
for d in "${DIRS[@]}"; do [ -d "$d" ] && existing+=("$d") || echo "skip (missing): $d"; done

if [ "${1:-}" != "--check" ]; then
  # -h: change symlinks themselves, never follow them out of the tree.
  chown -hR root:"$GROUP" "${existing[@]}"
  # X: execute only on dirs and already-executable files.
  chmod -R u+rwX,g+rwX,o+rX,o-w "${existing[@]}"
  find "${existing[@]}" -type d -exec chmod g+s {} +
  if [ -f "$MODULESPATH_FILE" ]; then
    chown root:"$GROUP" "$MODULESPATH_FILE"; chmod 664 "$MODULESPATH_FILE"
  fi
fi

echo "== not owned by root (should be empty):"
find "${existing[@]}" ! -user root -print | head -20
echo "== not group $GROUP (should be empty):"
find "${existing[@]}" ! -group "$GROUP" -print | head -20
echo "== not world-readable (should be empty):"
find "${existing[@]}" ! -type l ! -perm -o+r -print | head -20
echo "== size:"
du -sh "${existing[@]}" 2>/dev/null
