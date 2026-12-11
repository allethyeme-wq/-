#!/usr/bin/env python3
"""Applies an app's own identity (ids and display names) to the generated
android/ and ios/ platform folders.

Usage: apply_app_identity.py <app-dir>
Reads <app-dir>/platform/app_identity.json. Never touches signing settings and
never writes certificates or secrets.
"""
import json
import plistlib
import re
import sys
from pathlib import Path
from xml.sax.saxutils import escape


def fail(msg: str) -> None:
    raise SystemExit(f"apply_app_identity: {msg}")


def load_identity(app: Path) -> dict:
    path = app / "platform" / "app_identity.json"
    if not path.exists():
        fail(f"{path} not found")
    ident = json.loads(path.read_text(encoding="utf-8"))
    for key in ("applicationId", "iosBundleId", "androidLabel", "iosDisplayName", "outputBaseName"):
        if not ident.get(key):
            fail(f"identity key '{key}' is missing")
    pattern = re.compile(r"^[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z][A-Za-z0-9_]*)+$")
    if not pattern.match(ident["applicationId"]):
        fail("applicationId is not a valid reverse-domain id")
    if not re.match(r"^[A-Za-z0-9.-]+$", ident["iosBundleId"]):
        fail("iosBundleId may contain only letters, digits, '.' and '-'")
    return ident


def patch_android(app: Path, ident: dict) -> None:
    gradle = next(
        (p for p in (app / "android/app/build.gradle.kts", app / "android/app/build.gradle") if p.exists()),
        None,
    )
    if gradle is None:
        fail("android/app/build.gradle(.kts) not found; run flutter create first")
    text = gradle.read_text(encoding="utf-8")
    new_id = ident["applicationId"]
    text, n = re.subn(r'(applicationId\s*=?\s*)"[^"]*"', lambda m: f'{m.group(1)}"{new_id}"', text, count=1)
    if n != 1:
        fail("applicationId entry not found in the Gradle file")
    gradle.write_text(text, encoding="utf-8")

    manifest = app / "android/app/src/main/AndroidManifest.xml"
    if not manifest.exists():
        fail("AndroidManifest.xml not found")
    mtext = manifest.read_text(encoding="utf-8")
    label = escape(ident["androidLabel"], {'"': "&quot;"})
    mtext, n = re.subn(r'android:label="[^"]*"', lambda m: f'android:label="{label}"', mtext, count=1)
    if n != 1:
        fail("android:label not found in AndroidManifest.xml")
    manifest.write_text(mtext, encoding="utf-8")


def patch_ios(app: Path, ident: dict) -> None:
    pbx = app / "ios/Runner.xcodeproj/project.pbxproj"
    if not pbx.exists():
        fail("ios/Runner.xcodeproj/project.pbxproj not found; run flutter create first")
    text = pbx.read_text(encoding="utf-8")
    found = re.findall(r"PRODUCT_BUNDLE_IDENTIFIER = ([^;]+);", text)
    runner_ids = {i.strip() for i in found if not i.strip().endswith(".RunnerTests")}
    if len(runner_ids) != 1:
        fail(f"expected exactly one Runner bundle id, found {sorted(runner_ids)}")
    old = runner_ids.pop()
    pbx.write_text(text.replace(old, ident["iosBundleId"]), encoding="utf-8")

    info = app / "ios/Runner/Info.plist"
    if not info.exists():
        fail("ios/Runner/Info.plist not found")
    with info.open("rb") as fh:
        data = plistlib.load(fh)
    data["CFBundleDisplayName"] = ident["iosDisplayName"]
    with info.open("wb") as fh:
        plistlib.dump(data, fh, fmt=plistlib.FMT_XML)


def main() -> None:
    if len(sys.argv) != 2:
        fail("usage: apply_app_identity.py <app-dir>")
    app = Path(sys.argv[1]).resolve()
    ident = load_identity(app)
    patch_android(app, ident)
    patch_ios(app, ident)
    print(f"Applied identity {ident['applicationId']} (Android) / {ident['iosBundleId']} (iOS) to {app.name}")


if __name__ == "__main__":
    main()
