#!/usr/bin/env bash
# Linux release: an obfuscated x86_64 bundle with the engine, packaged three ways
# into dist/:
#
#   Begzar-<version>+<build>-Linux-x86_64.deb          Debian, Ubuntu, Linux Mint
#   Begzar-<version>+<build>-Linux-x86_64.pkg.tar.zst  Arch (scripts/package_linux_arch.sh)
#   Begzar-<version>+<build>-Linux-x86_64.tar.gz       any distribution, run in place
#
# Usage:
#   ./scripts/build_linux_release.sh                 build the engine too (needs Go)
#   ./scripts/build_linux_release.sh --skip-begzar   use the engine already in place
#                                                    (CI: scripts/fetch_engine.sh linux)
#   ./scripts/build_linux_release.sh --no-clean
#   ./scripts/build_linux_release.sh --no-arch       skip the Arch package (it needs
#                                                    makepkg, or Docker to run it in)
#
# The packages install the bundle in /opt/begzar, a `begzar` command, the
# launcher entry and its icons. Debug symbols go to build/debug-info/linux and
# never into dist/.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=release_hardening.sh
source "$ROOT/scripts/release_hardening.sh"
cd "$ROOT"

die() { release_hardening_die "$1"; }
step() { echo; echo "==> $1"; }
require_cmd() { command -v "$1" >/dev/null 2>&1 || die "$1 is required"; }

SKIP_BEGZAR=0
NO_CLEAN=0
NO_ARCH=0
SOURCE_CLI=""
for arg in "$@"; do
  case "$arg" in
    --skip-begzar) SKIP_BEGZAR=1 ;;
    --no-clean) NO_CLEAN=1 ;;
    --no-arch) NO_ARCH=1 ;;
    --source=*) SOURCE_CLI="${arg#--source=}" ;;
    *) die "Unknown argument '$arg'" ;;
  esac
done

[[ "$(uname -s)" == "Linux" ]] || die "A Linux release is built on Linux."
[[ "$(uname -m)" == "x86_64" ]] || die "The Linux release is built for x86_64, on x86_64."
require_cmd flutter
require_cmd dpkg-deb

VERSION_RAW="$(grep -E '^[[:space:]]*version:' pubspec.yaml | head -n1 | awk -F: '{print $2}' | tr -d '[:space:]')"
VERSION_NAME="${VERSION_RAW%%+*}"
VERSION_BUILD="${VERSION_RAW##*+}"
[[ "$VERSION_BUILD" != "$VERSION_RAW" ]] || VERSION_BUILD=0
[[ "$VERSION_NAME" =~ ^[0-9]+([.][0-9]+)*$ ]] || die "Unexpected version '$VERSION_RAW'"

STAMP="Begzar-${VERSION_NAME}+${VERSION_BUILD}-Linux-x86_64"
DIST_DIR="$ROOT/dist"
DEBUG_INFO_DIR="$ROOT/build/debug-info/linux"
BUNDLE="$ROOT/build/linux/x64/release/bundle"
STAGE="$ROOT/build/linux-package/stage"
PACKAGING="$ROOT/linux/packaging"

resolve_distribution_source linux github "$SOURCE_CLI"
echo "Begzar Linux release $VERSION_NAME+$VERSION_BUILD (source: $DISTRIBUTION_SOURCE_VALUE)"

if [[ "$SKIP_BEGZAR" -eq 0 ]]; then
  step "Building the engine"
  bash "$ROOT/begzar-engine/scripts/build_linux.sh"
fi

step "Choosing the private engine"
bash "$ROOT/scripts/use_engine.sh" private --no-pub-get
bash "$ROOT/scripts/verify_engine.sh" check linux

if [[ "$NO_CLEAN" -eq 0 ]]; then
  step "flutter clean"
  flutter clean
fi
step "flutter pub get"
flutter pub get

step "flutter build linux (obfuscated)"
mapfile -t HARDENING < <(release_flutter_hardening_args "$DEBUG_INFO_DIR" "$DISTRIBUTION_SOURCE_VALUE")
flutter build linux "${HARDENING[@]}"
verify_obfuscation_symbols "$DEBUG_INFO_DIR"

[[ -x "$BUNDLE/begzar" ]] || die "No executable in $BUNDLE"
[[ -f "$BUNDLE/lib/libbegzar_engine.so" ]] ||
  die "The bundle has no engine (lib/libbegzar_engine.so): it would launch and never connect."

# path_provider_android brings in the jni plugin, whose Linux CMake builds
# libdartjni.so wherever a JDK is installed, as it is on CI. That library links
# Java's libjvm.so, which a user's machine does not have, and nothing on Linux
# loads it: the plugin is there for Android alone.
rm -f "$BUNDLE/lib/libdartjni.so"

# Flutter leaves the AOT snapshot's symbol table in libapp.so, and with it the
# app's real names, which --obfuscate removed from the code.
step "Stripping the bundle's own libraries"
strip --strip-unneeded "$BUNDLE/lib/libapp.so" "$BUNDLE/begzar"
python3 "$ROOT/scripts/elf_sections.py" "$BUNDLE/lib/libapp.so" "$BUNDLE/lib/libbegzar_engine.so" ||
  die "A library in the bundle still carries symbols or DWARF."
assert_no_debug_symbols_in_tree "$BUNDLE" "Linux bundle"

step "Staging /opt/begzar, the command, the launcher entry and the icons"
rm -rf "$STAGE"
mkdir -p "$STAGE/opt/begzar" "$STAGE/usr/bin" "$STAGE/usr/share/applications" "$STAGE/usr/share/icons"
cp -a "$BUNDLE/." "$STAGE/opt/begzar/"
ln -s /opt/begzar/begzar "$STAGE/usr/bin/begzar"
install -m 0644 "$PACKAGING/cloud.begzar.begzar.desktop" "$STAGE/usr/share/applications/"
cp -a "$PACKAGING/icons/hicolor" "$STAGE/usr/share/icons/"
find "$STAGE" -type d -exec chmod 0755 {} +
find "$STAGE" -type f -exec chmod u+rw,go+r,go-w {} +

mkdir -p "$DIST_DIR"
rm -f "$DIST_DIR/$STAMP".*
PRODUCED=()

step "Packaging the .deb"
DEB_ROOT="$ROOT/build/linux-package/deb"
rm -rf "$DEB_ROOT"
mkdir -p "$DEB_ROOT/DEBIAN"
cp -a "$STAGE/." "$DEB_ROOT/"
installed_kb="$(du -sk "$STAGE" | awk '{print $1}')"
cat > "$DEB_ROOT/DEBIAN/control" <<CONTROL
Package: begzar
Version: ${VERSION_NAME}+${VERSION_BUILD}
Architecture: amd64
Maintainer: Begzar Team <info@begzar.xyz>
Installed-Size: ${installed_kb}
Depends: libgtk-3-0t64 | libgtk-3-0, libsecret-1-0, libstdc++6, libc6 (>= 2.35)
Recommends: gnome-keyring
Section: net
Priority: optional
Homepage: https://begzar.xyz
Description: Begzar VPN client
 Connects through Begzar's servers as a local proxy, and points the
 desktop's proxy settings at it while connected.
CONTROL
# The icon cache and the launcher menu follow /usr/share through dpkg's
# own triggers, so the package needs no maintainer scripts.
dpkg-deb --root-owner-group -Zxz --build "$DEB_ROOT" "$DIST_DIR/$STAMP.deb" >/dev/null
PRODUCED+=("$DIST_DIR/$STAMP.deb")

step "Packaging the portable archive"
PORTABLE="$ROOT/build/linux-package/portable"
rm -rf "$PORTABLE"
mkdir -p "$PORTABLE/Begzar"
cp -a "$BUNDLE/." "$PORTABLE/Begzar/"
tar --owner=0 --group=0 --numeric-owner -C "$PORTABLE" -czf "$DIST_DIR/$STAMP.tar.gz" Begzar
PRODUCED+=("$DIST_DIR/$STAMP.tar.gz")

if [[ "$NO_ARCH" -eq 0 ]]; then
  step "Packaging for Arch"
  bash "$ROOT/scripts/package_linux_arch.sh" "$STAGE" "$VERSION_NAME" "$VERSION_BUILD" "$DIST_DIR/$STAMP.pkg.tar.zst"
  PRODUCED+=("$DIST_DIR/$STAMP.pkg.tar.zst")
fi

step "Checking every package carries the engine"
# grep reads each listing to the end: one that stopped at the first match would
# leave the lister to die of SIGPIPE, which pipefail reads as no engine.
for file in "${PRODUCED[@]}"; do
  case "$file" in
    *.deb) dpkg-deb -c "$file" | grep '/opt/begzar/lib/libbegzar_engine.so$' >/dev/null ;;
    *.tar.gz) tar -tzf "$file" | grep '^Begzar/lib/libbegzar_engine.so$' >/dev/null ;;
    *.pkg.tar.zst) tar --zstd -tf "$file" | grep '^opt/begzar/lib/libbegzar_engine.so$' >/dev/null ;;
  esac || die "$(basename "$file") has no engine"
  echo "  $(basename "$file")"
done

# What the packages carry is the bundle and the package metadata; the
# packages themselves are compressed, so their bytes would hide nothing.
step "Scanning what the packages carry for machine identity"
assert_no_machine_identity "Linux release" "$ROOT" "$BUNDLE" "$DEB_ROOT/DEBIAN"

echo
echo "Linux release in $DIST_DIR:"
ls -l "${PRODUCED[@]}"
