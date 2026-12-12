#!/bin/sh
# Sanity checks for the sandbox fix. Run from the repository root on a
# Debian/Ubuntu box, after ./packaging/build-deb.sh has produced a .deb.
#
#   ./packaging/verify-sandbox.sh [path/to/package.deb]
#
# What it can check without root:
#   * shell syntax of the launcher and the build script
#   * the archive really contains electron.bin + chrome-sandbox, and what mode
#     chrome-sandbox ships with
#   * postinst sets root:root 4755
#   * the launcher's three decision paths (fallback / refuse / forced)
set -eu

fail=0
ok()   { echo "  ok    $*"; }
bad()  { echo "  FAIL  $*"; fail=1; }
note() { echo "  note  $*"; }

echo "== shell syntax"
sh -n packaging/electron-launcher && ok "packaging/electron-launcher parses" \
  || bad "packaging/electron-launcher has a syntax error"
if command -v bash >/dev/null 2>&1; then
  for f in packaging/build-deb.sh packaging/build-appimage.sh; do
    bash -n "$f" && ok "$f parses" || bad "$f has a syntax error"
  done
fi
if command -v shellcheck >/dev/null 2>&1; then
  shellcheck -s sh packaging/electron-launcher && ok "shellcheck clean" \
    || note "shellcheck reported something (review it)"
fi

echo "== launcher behaviour (no root needed)"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cp packaging/electron-launcher "$tmp/electron"
chmod 755 "$tmp/electron"
printf '#!/bin/sh\necho "    electron.bin got: $*"\n' > "$tmp/electron.bin"
chmod 755 "$tmp/electron.bin"
: > "$tmp/chrome-sandbox"
chmod 755 "$tmp/chrome-sandbox"     # deliberately NOT setuid

echo "  helper is 0755, not setuid:"
"$tmp/electron" /opt/deepseek-harness/app 2>&1 | sed 's/^/   /'

if DSH_DESKTOP_REQUIRE_SANDBOX=1 "$tmp/electron" app >/dev/null 2>&1; then
  bad "DSH_DESKTOP_REQUIRE_SANDBOX=1 should refuse to start"
else
  ok "DSH_DESKTOP_REQUIRE_SANDBOX=1 refuses to start"
fi

echo "  DSH_DESKTOP_NO_SANDBOX=1:"
DSH_DESKTOP_NO_SANDBOX=1 "$tmp/electron" app 2>&1 | sed 's/^/   /'

if [ "$(id -u)" = "0" ]; then
  echo "  helper setuid root (running as root):"
  chown root:root "$tmp/chrome-sandbox"
  chmod 4755 "$tmp/chrome-sandbox"
  args=$("$tmp/electron" app 2>&1 | sed 's/^/   /')
  echo "$args"
  case "$args" in
    *--no-sandbox*) bad "setuid helper present but --no-sandbox was still passed" ;;
    *)              ok "setuid helper present -> sandbox kept" ;;
  esac
else
  note "run this script as root to exercise the setuid branch too"
fi

DEB=${1:-}
[ -n "$DEB" ] || DEB=$(ls -1t dist/deepseek-harness-desktop_*.deb 2>/dev/null | head -1 || true)
if [ -z "$DEB" ] || [ ! -f "$DEB" ]; then
  note "no .deb found in dist/, skipping archive checks"
  [ "$fail" = 0 ] && echo "== all checks passed (archive checks skipped)"
  exit "$fail"
fi

echo "== archive: $DEB"
dpkg-deb -c "$DEB" | grep -q 'electron/electron.bin' \
  && ok "electron.bin is in the package" || bad "electron.bin missing"
dpkg-deb -c "$DEB" | grep -q 'electron/chrome-sandbox' \
  && ok "chrome-sandbox is in the package" || bad "chrome-sandbox missing"
mode=$(dpkg-deb -c "$DEB" | awk '$6 ~ /electron\/chrome-sandbox$/ {print $1}')
echo "  chrome-sandbox mode in the archive: ${mode:-unknown} (0755 expected; postinst raises it)"

ctl=$(mktemp -d)
dpkg-deb -e "$DEB" "$ctl"
grep -q 'chown root:root' "$ctl/postinst" && ok "postinst chowns the helper" \
  || bad "postinst does not chown the helper"
grep -q 'chmod 4755' "$ctl/postinst" && ok "postinst sets 4755" \
  || bad "postinst does not set 4755"
grep -q '^Homepage: ' "$ctl/control" && ok "control has a Homepage" \
  || note "no Homepage field (optional)"

x=$(mktemp -d)
dpkg-deb -x "$DEB" "$x"
if head -1 "$x/opt/deepseek-harness/electron/electron" | grep -q '^#!/bin/sh'; then
  ok "installed electron is the launcher, not the ELF"
else
  bad "installed electron is not the launcher"
fi
if grep -q 'electron.bin "$@"' "$x/opt/deepseek-harness/electron/electron"; then
  ok "launcher execs electron.bin without forcing --no-sandbox"
fi

echo "== installed system (when the package is installed)"
if [ -f /opt/deepseek-harness/electron/chrome-sandbox ]; then
  stat -c '  %n  %U:%G %a' /opt/deepseek-harness/electron/chrome-sandbox
else
  note "package not installed yet: sudo dpkg -i '$DEB' && sudo apt install -f"
fi

echo
if [ "$fail" = 0 ]; then
  echo "== all checks passed"
else
  echo "== failures above"
fi
exit "$fail"
