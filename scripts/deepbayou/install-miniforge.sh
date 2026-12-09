#!/bin/bash
# Install Miniforge3 (conda + mamba) on Deep Bayou OUTSIDE Spack and
# install its hand-written Lmod modulefile. Run on a db login node as a
# member of Admins (no sbatch needed: it only unpacks an installer).
#
# Usage (repo root):
#   scripts/deepbayou/install-miniforge.sh <version> [installer.sh]
#   e.g. scripts/deepbayou/install-miniforge.sh 26.5.3-0
# Without an installer path it downloads
#   https://github.com/conda-forge/miniforge/releases/download/<version>/Miniforge3-<version>-Linux-x86_64.sh
#
# Layout (both parents must be writable by Admins; the miniforge3 parent is
# created here inside the existing root:Admins 2775 install_tree root, the
# apps module root has to be created once by root):
#   software  $MINIFORGE_ROOT/<version>
#             (default /usr/local/packages/linux-rhel10-cascadelake/miniforge3: inside
#              the Spack install_tree root, next to the Spack-built packages.
#              Spack ignores directories it did not create; its own layout
#              is <name>/<version>-<hash7>, so a hash-less <version> dir
#              never collides.)
#   module    $APPS_MODULE_ROOT/miniforge3/<version>.lua
#             (default /usr/local/packages/Modules/modulefiles/lmod/apps,
#              must be listed in Lmod's .modulespath next to the Spack root)
set -euo pipefail

VERSION="${1:?usage: $0 <version> [installer.sh]}"
INSTALLER="${2:-}"
MINIFORGE_ROOT="${MINIFORGE_ROOT:-/usr/local/packages/linux-rhel10-cascadelake/miniforge3}"
APPS_MODULE_ROOT="${APPS_MODULE_ROOT:-/usr/local/packages/Modules/modulefiles/lmod/apps}"
REPO_ROOT="$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)"
TEMPLATE="$REPO_ROOT/modulefiles/deepbayou/lmod/miniforge3/template.lua"
PREFIX="$MINIFORGE_ROOT/$VERSION"

umask 002
mkdir -p "$MINIFORGE_ROOT" 2>/dev/null || true
for d in "$MINIFORGE_ROOT" "$APPS_MODULE_ROOT"; do
  [ -d "$d" ] && [ -w "$d" ] || { echo "Need a writable $d (root: mkdir, chown root:Admins, chmod 2775)" >&2; exit 2; }
done
[ -e "$PREFIX" ] && { echo "$PREFIX already exists - remove it first to reinstall" >&2; exit 2; }

if [ -z "$INSTALLER" ]; then
  INSTALLER="$(mktemp -d)/Miniforge3-$VERSION-Linux-x86_64.sh"
  curl -fL -o "$INSTALLER" \
    "https://github.com/conda-forge/miniforge/releases/download/$VERSION/Miniforge3-$VERSION-Linux-x86_64.sh"
fi

# -b: batch, no prompts, does NOT touch anyone's ~/.bashrc (no conda init).
bash "$INSTALLER" -b -p "$PREFIX"

# Site-wide conda settings for this installation. Users' own ~/.condarc
# still overrides. The base env is group-writable for Admins, so steer
# everyone's environments and package cache away from it explicitly.
cat > "$PREFIX/.condarc" <<'EOF'
channels:
  - conda-forge
auto_activate_base: false
envs_dirs:
  - ~/.conda/envs
pkgs_dirs:
  - ~/.conda/pkgs
EOF

mkdir -p "$APPS_MODULE_ROOT/miniforge3"
sed -e "s#@PREFIX@#$PREFIX#g" -e "s#@VERSION@#$VERSION#g" "$TEMPLATE" \
  > "$APPS_MODULE_ROOT/miniforge3/$VERSION.lua"
chgrp -R Admins "$PREFIX" "$APPS_MODULE_ROOT/miniforge3" 2>/dev/null || true
chmod -R g+w,o+rX "$PREFIX" "$APPS_MODULE_ROOT/miniforge3"

echo "Installed $PREFIX"
echo "Module: $APPS_MODULE_ROOT/miniforge3/$VERSION.lua"
"$PREFIX/bin/conda" --version
"$PREFIX/bin/python" --version
