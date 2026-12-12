#!/usr/bin/env bash
# Generates the android/ and ios/ platform folders for an app and applies that
# app's own identity. The platform folders are generated (not committed) so they
# always match the installed Flutter version.
#
# Usage: tools/bootstrap_platforms.sh apps/mishkat
set -euo pipefail

APP_DIR="${1:?usage: bootstrap_platforms.sh <app-dir>  (e.g. apps/mishkat)}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_DIR="$(cd "$APP_DIR" && pwd)"

command -v flutter >/dev/null 2>&1 || { echo "flutter is not installed or not on PATH" >&2; exit 1; }
command -v python3 >/dev/null 2>&1 || { echo "python3 is required" >&2; exit 1; }

PKG="$(sed -n 's/^name:[[:space:]]*//p' "$APP_DIR/pubspec.yaml" | head -1 | tr -d '[:space:]')"
[ -n "$PKG" ] || { echo "could not read package name from pubspec.yaml" >&2; exit 1; }

if [ -d "$APP_DIR/android" ] && [ -d "$APP_DIR/ios" ] && [ "${FORCE:-0}" != "1" ]; then
  echo "android/ and ios/ already exist in $APP_DIR (set FORCE=1 to regenerate)."
else
  TMP="$(mktemp -d)"
  trap 'rm -rf "$TMP"' EXIT
  flutter create --platforms=android,ios --org app.mishkat.generated --project-name "$PKG" "$TMP/$PKG" >/dev/null
  rm -rf "$APP_DIR/android" "$APP_DIR/ios"
  cp -R "$TMP/$PKG/android" "$APP_DIR/android"
  cp -R "$TMP/$PKG/ios" "$APP_DIR/ios"
fi

python3 "$HERE/apply_app_identity.py" "$APP_DIR"
python3 "$HERE/apply_platform_features.py" "$APP_DIR"
