#!/usr/bin/env bash
# Builds the Arch package of a staged Linux bundle with makepkg, from
# linux/packaging/arch/PKGBUILD. Where makepkg is not installed it runs in an
# archlinux container, so any host with Docker can make it.
#
# Usage: scripts/package_linux_arch.sh <stage-dir> <version> <build> <out-file>
set -euo pipefail

STAGE="$(cd "${1:?stage dir}" && pwd)"
VERSION="${2:?version}"
BUILD="${3:?build number}"
OUT="${4:?output file}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
sed -e "s/@VERSION@/$VERSION/" -e "s/@BUILD@/$BUILD/" \
  "$ROOT/linux/packaging/arch/PKGBUILD" > "$work/PKGBUILD"
cp -a "$STAGE" "$work/stage"

if command -v makepkg >/dev/null 2>&1; then
  (cd "$work" && PKGDEST="$work/out" makepkg --nodeps --force --noconfirm)
elif command -v docker >/dev/null 2>&1; then
  # makepkg will not run as root, so the container builds as a user of its
  # own, and hands the package back through the mounted directory.
  docker run --rm -v "$work:/pkg" archlinux:base-devel bash -euc '
    useradd -m builder
    chown -R builder /pkg
    su builder -c "cd /pkg && PKGDEST=/pkg/out makepkg --nodeps --force --noconfirm"
    chown -R '"$(id -u):$(id -g)"' /pkg'
else
  echo "error: the Arch package needs makepkg, or Docker to run it in" >&2
  exit 1
fi

shopt -s nullglob
built=("$work"/out/begzar-*.pkg.tar.zst)
[[ ${#built[@]} -eq 1 ]] || { echo "error: makepkg produced no package" >&2; exit 1; }
mkdir -p "$(dirname "$OUT")"
cp "${built[0]}" "$OUT"
echo "$OUT"
