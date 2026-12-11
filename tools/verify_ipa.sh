#!/usr/bin/env bash
# Verifies an unsigned IPA produced by package_unsigned_ipa.sh.
# Portable checks run everywhere; codesign/lipo checks run only on macOS.
#
# Usage: tools/verify_ipa.sh <file.ipa> <expected-bundle-id>
set -euo pipefail

IPA="${1:?usage: verify_ipa.sh <file.ipa> <expected-bundle-id>}"
EXPECTED_ID="${2:?expected bundle id missing}"
fail() { echo "VERIFY FAILED: $*" >&2; exit 1; }
ok() { echo "  ok: $*"; }

[ -f "$IPA" ] || fail "$IPA not found"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
unzip -q "$IPA" -d "$WORK" || fail "not a valid zip archive"

echo "IPA: $IPA ($(du -h "$IPA" | cut -f1))"

TOP="$(ls -A "$WORK")"
[ "$TOP" = "Payload" ] || fail "archive root must contain only Payload/, found: $TOP"
ok "archive root is Payload/"

APPS=("$WORK"/Payload/*.app)
[ "${#APPS[@]}" -eq 1 ] && [ -d "${APPS[0]}" ] || fail "Payload must contain exactly one .app"
APP="${APPS[0]}"
ok "single app bundle: $(basename "$APP")"

read_plist() { python3 -I -c "import plistlib,sys; d=plistlib.load(open(sys.argv[1],'rb')); print(d.get(sys.argv[2],''))" "$APP/Info.plist" "$1"; }
BID="$(read_plist CFBundleIdentifier)"
[ "$BID" = "$EXPECTED_ID" ] || fail "bundle id '$BID' != expected '$EXPECTED_ID'"
ok "bundle id = $BID"
echo "  name: $(read_plist CFBundleDisplayName) | version: $(read_plist CFBundleShortVersionString)+$(read_plist CFBundleVersion) | min iOS: $(read_plist MinimumOSVersion)"

EXE="$(read_plist CFBundleExecutable)"
[ -n "$EXE" ] && [ -f "$APP/$EXE" ] || fail "main executable '$EXE' missing"
ok "executable present: $EXE"

# No signing material of any kind may be inside the package.
BAD="$(cd "$WORK" && find . \( -iname '*.mobileprovision' -o -iname '*.provisionprofile' -o -iname '*.p12' -o -iname '*.pfx' -o -iname '*.cer' -o -iname '*.pem' -o -iname '*.keystore' -o -iname '*.jks' -o -iname '.env' -o -iname 'key.properties' \) -print)"
[ -z "$BAD" ] || fail "signing/secret files found inside IPA: $BAD"
ok "no certificates, profiles, keys or env files inside the IPA"

if command -v lipo >/dev/null 2>&1; then
  ARCH="$(lipo -info "$APP/$EXE" 2>&1 || true)"
  echo "  $ARCH"
  echo "$ARCH" | grep -q arm64 || fail "executable has no arm64 slice"
  ok "arm64 executable"
else
  echo "  skipped: lipo not available (not macOS)"
fi

if command -v codesign >/dev/null 2>&1; then
  echo "  signature status of the shipped app:"
  codesign -dv "$APP" 2>&1 | sed 's/^/    /' || true
  # Re-sign smoke test on a COPY with an ad-hoc identity: proves the bundle
  # structure is intact and can be re-signed. The real certificate is yours.
  cp -R "$APP" "$WORK/resign.app"
  codesign --force --deep --sign - "$WORK/resign.app" >/dev/null 2>&1 || fail "ad-hoc re-sign of a copy failed"
  codesign --verify --deep --strict "$WORK/resign.app" 2>&1 || fail "re-signed copy does not verify"
  ok "bundle can be re-signed (ad-hoc smoke test on a copy; the IPA itself is untouched)"
else
  echo "  skipped: codesign not available (not macOS)"
fi
echo "IPA verification passed"
