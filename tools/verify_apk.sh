#!/usr/bin/env bash
# Verifies a built APK: package id, ABIs, signature info and absence of secrets.
#
# Usage: tools/verify_apk.sh <file.apk> <expected-application-id>
set -euo pipefail

APK="${1:?usage: verify_apk.sh <file.apk> <expected-application-id>}"
EXPECTED_ID="${2:?expected application id missing}"
fail() { echo "VERIFY FAILED: $*" >&2; exit 1; }
ok() { echo "  ok: $*"; }

[ -f "$APK" ] || fail "$APK not found"
echo "APK: $APK ($(du -h "$APK" | cut -f1))"
unzip -tq "$APK" >/dev/null || fail "corrupt zip archive"
ok "archive integrity"

BT=""
if [ -n "${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}" ]; then
  SDK="${ANDROID_HOME:-$ANDROID_SDK_ROOT}"
  BT="$(ls -d "$SDK"/build-tools/* 2>/dev/null | sort -V | tail -1 || true)"
fi

if [ -n "$BT" ] && [ -x "$BT/aapt2" ]; then
  BADGING="$("$BT/aapt2" dump badging "$APK")"
  PKG="$(printf '%s\n' "$BADGING" | sed -n "s/^package: name='\([^']*\)'.*/\1/p" | head -1)"
  [ "$PKG" = "$EXPECTED_ID" ] || fail "package '$PKG' != expected '$EXPECTED_ID'"
  ok "applicationId = $PKG"
  printf '%s\n' "$BADGING" | grep -E "^(package:|application-label:|sdkVersion:|targetSdkVersion:)" | sed 's/^/  /'
else
  echo "  skipped: aapt2 not found"
fi

LIBS="$(unzip -Z1 "$APK" | grep '^lib/' | cut -d/ -f2 | sort -u | tr '\n' ' ')"
echo "  native ABIs: ${LIBS:-none}"
echo "$LIBS" | grep -q 'arm64-v8a' || fail "no arm64-v8a libraries"
ok "arm64-v8a present"

BAD="$(unzip -Z1 "$APK" | grep -iE '\.(jks|keystore|p12|pfx|pem|mobileprovision)$|(^|/)(key\.properties|\.env)$' || true)"
[ -z "$BAD" ] || fail "secret/signing files inside the APK: $BAD"
ok "no keys, keystores or env files inside the APK"

if [ -n "$BT" ] && [ -x "$BT/apksigner" ]; then
  "$BT/apksigner" verify --verbose --print-certs "$APK" 2>&1 | grep -E "^(Verifies|Verified using|Signer #1 certificate (DN|SHA-256))" | sed 's/^/  /' || fail "APK signature does not verify"
  ok "APK signature verifies (release builds without key.properties use Flutter's debug key; fine for testing)"
else
  echo "  skipped: apksigner not found"
fi
echo "APK verification passed"
