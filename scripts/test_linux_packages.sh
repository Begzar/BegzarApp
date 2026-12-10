#!/usr/bin/env bash
# Installs each Linux package in a clean container of the distributions it is
# for, with the system's own package manager, and fails when any library the
# app or its bundled libraries load is missing there.
#
#   Debian 12                          the .deb
#   Ubuntu 22.04 (Linux Mint 21's)     the .deb
#   Ubuntu 24.04 (Linux Mint 22's)     the .deb
#   Arch                               the .pkg.tar.zst
#
# Usage: scripts/test_linux_packages.sh <dist-dir>   (needs Docker)
set -euo pipefail

DIST="$(cd "${1:?dist dir}" && pwd)"
shopt -s nullglob
debs=("$DIST"/*-Linux-x86_64.deb)
arch=("$DIST"/*-Linux-x86_64.pkg.tar.zst)
[[ ${#debs[@]} -eq 1 ]] || { echo "error: expected one .deb in $DIST" >&2; exit 1; }
[[ ${#arch[@]} -eq 1 ]] || { echo "error: expected one Arch package in $DIST" >&2; exit 1; }
deb="$(basename "${debs[0]}")"
pkg="$(basename "${arch[0]}")"

# Run inside the container once the package is installed: the command is on
# PATH, the launcher entry and an icon are where the desktop looks, and every
# library resolves.
readonly CHECK='
  set -e
  test -x "$(command -v begzar)"
  test -f /usr/share/applications/cloud.begzar.begzar.desktop
  test -f /usr/share/icons/hicolor/256x256/apps/begzar.png
  missing="$(LD_LIBRARY_PATH=/opt/begzar/lib ldd /opt/begzar/begzar /opt/begzar/lib/*.so | grep "not found" | sort -u || true)"
  if [ -n "$missing" ]; then echo "missing libraries:"; echo "$missing"; exit 1; fi
  echo "installed, every library resolves"
'

run() {
  local image="$1" install="$2"
  echo "==> $image"
  docker run --rm -v "$DIST:/dist:ro" "$image" bash -c "$install && $CHECK"
}

apt_install="export DEBIAN_FRONTEND=noninteractive; apt-get update -qq && apt-get install -y -qq --no-install-recommends '/dist/$deb' >/dev/null"
run debian:12 "$apt_install"
run ubuntu:22.04 "$apt_install"
run ubuntu:24.04 "$apt_install"
run archlinux:latest "pacman -Syu --noconfirm --needed >/dev/null && pacman -U --noconfirm '/dist/$pkg' >/dev/null"
