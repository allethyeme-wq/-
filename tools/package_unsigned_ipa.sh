#!/usr/bin/env bash
# Packages the app built with `flutter build ios --release --no-codesign` into
# an UNSIGNED .ipa. The result cannot be installed until you sign it yourself
# (see docs/BUILD_AND_SIGNING.md). No certificate or profile is read or written.
#
# Usage: tools/package_unsigned_ipa.sh apps/mishkat [output-dir]
set -euo pipefail

APP_DIR="${1:?usage: package_unsigned_ipa.sh <app-dir> [output-dir]}"
OUT_DIR="${2:-dist}"
APP_DIR="$(cd "$APP_DIR" && pwd)"
mkdir -p "$OUT_DIR"
OUT_DIR="$(cd "$OUT_DIR" && pwd)"

IDENTITY="$APP_DIR/platform/app_identity.json"
[ -f "$IDENTITY" ] || { echo "missing $IDENTITY" >&2; exit 1; }

read_identity() { python3 -c "import json,sys; print(json.load(open(sys.argv[1], encoding='utf-8'))[sys.argv[2]])" "$IDENTITY" "$1"; }
NAME="$(read_identity outputBaseName)"
EXPECTED_ID="$(read_identity iosBundleId)"

APP_BUNDLE="$APP_DIR/build/ios/iphoneos/Runner.app"
[ -d "$APP_BUNDLE" ] || { echo "Runner.app not found at $APP_BUNDLE. Run: flutter build ios --release --no-codesign" >&2; exit 1; }

ACTUAL_ID="$(python3 - "$APP_BUNDLE/Info.plist" <<'PY'
import plistlib, sys
with open(sys.argv[1], "rb") as fh:
    print(plistlib.load(fh)["CFBundleIdentifier"])
PY
)"
if [ "$ACTUAL_ID" != "$EXPECTED_ID" ]; then
  echo "bundle id mismatch: app has '$ACTUAL_ID', identity expects '$EXPECTED_ID'" >&2
  exit 1
fi

for forbidden in embedded.mobileprovision; do
  if [ -e "$APP_BUNDLE/$forbidden" ]; then
    echo "warning: $forbidden found inside the app; this build is not purely unsigned" >&2
  fi
done

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$WORK/Payload"
cp -R "$APP_BUNDLE" "$WORK/Payload/Runner.app"

IPA="$OUT_DIR/${NAME}-unsigned.ipa"
rm -f "$IPA"
(cd "$WORK" && zip -qry "$IPA" Payload)

echo "Created $IPA"
echo "Bundle id: $ACTUAL_ID"
echo "NOTE: unsigned. It will not install until you sign it with your own certificate."
