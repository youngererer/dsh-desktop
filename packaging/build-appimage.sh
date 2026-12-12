#!/usr/bin/env bash
# Build a single-file AppImage for the DeepSeek Harness desktop app.
#
#   ./packaging/build-appimage.sh
#   ARCH=arm64 ./packaging/build-appimage.sh
#   VERSION=0.2.2~rc5-2 ./packaging/build-appimage.sh
#
# This reuses build-deb.sh for staging (`SKIP_BUILD=1`): the bundled Node.js,
# Electron, engine, packaging/electron-launcher and the per-ELF architecture
# verification are byte-identical to the .deb. Only the outer layout differs —
# an AppDir with an AppRun instead of a dpkg root.
#
# Sandbox: a mounted AppImage is read-only and normally `nosuid`, so it cannot
# carry a root-owned setuid chrome-sandbox. packaging/electron-launcher detects
# that and falls back to --no-sandbox with a notice. Ship the .deb when you
# want Chromium's SUID sandbox.
set -euo pipefail

ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)

case "${ARCH:-$(uname -m)}" in
  x86_64|amd64)  ARCH=amd64; APPIMAGE_ARCH=x86_64 ;;
  aarch64|arm64) ARCH=arm64; APPIMAGE_ARCH=aarch64 ;;
  *) echo "unsupported ARCH=$ARCH (use amd64 or arm64)" >&2; exit 1 ;;
esac

VERSION=${VERSION:-0.2.2~rc5-2}
FILE_VERSION=${VERSION//\~/-}          # 0.2.2-rc5-2, so the file name has no ~
CACHE=${CACHE:-$ROOT/cache}
APPDIR=$ROOT/build-appimage-$ARCH/DeepSeek_Harness.AppDir
OUT=$ROOT/dist/DeepSeek-Harness-${FILE_VERSION}-${ARCH}.AppImage
TOOL=$CACHE/appimagetool-$APPIMAGE_ARCH.AppImage

log() { printf '\n==> %s\n' "$*"; }
die() { echo "ERROR: $*" >&2; exit 1; }

log "Staging with build-deb.sh (SKIP_BUILD=1)"
ARCH=$ARCH VERSION=$VERSION SKIP_BUILD=1 "$ROOT/packaging/build-deb.sh"

STAGE=$ROOT/build-$ARCH/root
[ -d "$STAGE/opt/deepseek-harness" ] || die "staging tree missing: $STAGE"
[ -x "$STAGE/opt/deepseek-harness/app/launch.sh" ] || die "launcher missing in staging tree"

log "Assembling AppDir ($APPDIR)"
rm -rf "$APPDIR"
mkdir -p "$APPDIR"
cp -a "$STAGE/opt" "$APPDIR/opt"

cat > "$APPDIR/AppRun" <<'EOF'
#!/bin/sh
# AppImage entry point: hand over to the bundled launcher, which starts (or
# reuses) the local DSH server and opens the native window.
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
exec "$here/opt/deepseek-harness/app/launch.sh" "$@"
EOF
chmod 755 "$APPDIR/AppRun"

ICON=$STAGE/usr/share/icons/hicolor/256x256/apps/dsh-desktop.png
[ -f "$ICON" ] || die "256x256 icon missing: $ICON"
cp "$ICON" "$APPDIR/dsh-desktop.png"
cp "$ICON" "$APPDIR/.DirIcon"

cat > "$APPDIR/dsh-desktop.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=DeepSeek Harness
GenericName=AI Agent
Comment=DeepSeek Harness AI agent desktop app
Exec=AppRun
Icon=dsh-desktop
Terminal=false
Categories=Development;
StartupNotify=true
StartupWMClass=dsh-desktop
EOF
chmod 644 "$APPDIR/dsh-desktop.desktop"

log "Fetching appimagetool ($APPIMAGE_ARCH)"
# Build tool only, fetched on demand. Not checksum-pinned: if that bothers you,
# drop your own appimagetool-<arch>.AppImage into $CACHE and it will be used.
if [ ! -x "$TOOL" ]; then
  mkdir -p "$CACHE"
  curl -fsSL -o "$TOOL" \
    "https://github.com/AppImage/appimagetool/releases/download/continuous/appimagetool-$APPIMAGE_ARCH.AppImage" \
    || die "could not download appimagetool; place appimagetool-$APPIMAGE_ARCH.AppImage in $CACHE"
  chmod 755 "$TOOL"
fi

log "Packing $OUT"
mkdir -p "$ROOT/dist"
rm -f "$OUT"
# APPIMAGE_EXTRACT_AND_RUN avoids needing FUSE just to run the packer.
APPIMAGE_EXTRACT_AND_RUN=1 ARCH=$APPIMAGE_ARCH "$TOOL" --no-appstream "$APPDIR" "$OUT"

[ -f "$OUT" ] || die "appimagetool produced nothing at $OUT"
SIZE_MB=$(du -m "$OUT" | cut -f1)
[ "$SIZE_MB" -ge 100 ] || die "unexpectedly small AppImage (${SIZE_MB} MB)"

log "Done"
ls -lh "$OUT"
printf '\nInstall / run:\n'
printf '  chmod +x %s\n' "$(basename "$OUT")"
printf '  ./%s\n\n' "$(basename "$OUT")"
printf 'This build runs without Chromium'"'"'s SUID sandbox (AppImages cannot carry a\n'
printf 'setuid helper); build the .deb for the sandboxed variant.\n'
