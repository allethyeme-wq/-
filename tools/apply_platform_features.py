#!/usr/bin/env python3
"""Adds the platform declarations an app's features need (permissions, notification
receivers, desugaring, iOS usage strings) to the generated android/ and ios/ folders.
Usage: apply_platform_features.py <app-dir>   (reads <app-dir>/platform/features.json; no-op without it)
No signing settings, secrets or certificates are touched."""
import json, plistlib, re, sys
from pathlib import Path

def fail(m): raise SystemExit(f"apply_platform_features: {m}")

def android(app: Path, f: dict):
    manifest = app / "android/app/src/main/AndroidManifest.xml"
    t = manifest.read_text(encoding="utf-8")
    perms = "".join(f'    <uses-permission android:name="{p}"/>\n'
                    for p in f.get("androidPermissions", []) if f'android:name="{p}"' not in t)
    if perms:
        t, n = re.subn(r"(<manifest[^>]*>\s*\n)", lambda m: m.group(1) + perms, t, count=1)
        if n != 1: fail("<manifest> tag not found")
    if f.get("localNotifications") and "ScheduledNotificationReceiver" not in t:
        recv = ('        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver"/>\n'
                '        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">\n'
                '            <intent-filter>\n'
                '                <action android:name="android.intent.action.BOOT_COMPLETED"/>\n'
                '                <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>\n'
                '                <action android:name="android.intent.action.QUICKBOOT_POWERON"/>\n'
                '                <action android:name="com.htc.intent.action.QUICKBOOT_POWERON"/>\n'
                '            </intent-filter>\n'
                '        </receiver>\n')
        t, n = re.subn(r"(</application>)", lambda m: recv + "    " + m.group(1), t, count=1)
        if n != 1: fail("</application> not found")
    manifest.write_text(t, encoding="utf-8")
    if f.get("localNotifications"):
        g = next((p for p in (app / "android/app/build.gradle.kts", app / "android/app/build.gradle") if p.exists()), None)
        if g is None: fail("Gradle file not found")
        s = g.read_text(encoding="utf-8")
        kts = g.suffix == ".kts"
        if "oreLibraryDesugaring" not in s:
            flag = "isCoreLibraryDesugaringEnabled = true" if kts else "coreLibraryDesugaringEnabled true"
            s, n = re.subn(r"(compileOptions\s*\{)", lambda m: m.group(1) + "\n        " + flag, s, count=1)
            if n != 1: fail("compileOptions block not found")
            dep = 'coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")' if kts else "coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.4'"
            s += f"\ndependencies {{\n    {dep}\n}}\n"
            g.write_text(s, encoding="utf-8")

    if f.get("forceCompileSdk"):
        root = next((p for p in (app / "android/build.gradle.kts", app / "android/build.gradle") if p.exists()), None)
        if root is None: fail("root Gradle file not found")
        r = root.read_text(encoding="utf-8")
        if "forceCompileSdk" not in r:
            v = int(f["forceCompileSdk"])
            if root.suffix == ".kts":
                r += (f"\n// forceCompileSdk: plugins (e.g. flutter_quick_video_encoder) compile against an old SDK\n"
                      f"subprojects {{\n    if (name != \"app\") {{\n        val fix = Action<Project> {{\n"
                      f"            extensions.findByName(\"android\")?.let {{ e ->\n"
                      f"                e.javaClass.getMethod(\"compileSdkVersion\", Int::class.javaPrimitiveType).invoke(e, {v})\n"
                      f"            }}\n        }}\n        if (state.executed) fix.execute(this) else afterEvaluate(fix)\n    }}\n}}\n")
            else:
                r += (f"\n// forceCompileSdk\nsubprojects {{ sp ->\n    if (sp.name != 'app') {{\n"
                      f"        def fix = {{ if (sp.extensions.findByName('android')) {{ sp.android.compileSdkVersion {v} }} }}\n"
                      f"        if (sp.state.executed) fix() else sp.afterEvaluate(fix)\n    }}\n}}\n")
            root.write_text(r, encoding="utf-8")

def ios(app: Path, f: dict):
    info = app / "ios/Runner/Info.plist"
    with info.open("rb") as fh: d = plistlib.load(fh)
    if f.get("iosLocationWhenInUseText"):
        d["NSLocationWhenInUseUsageDescription"] = f["iosLocationWhenInUseText"]
    with info.open("wb") as fh: plistlib.dump(d, fh, fmt=plistlib.FMT_XML)
    if f.get("localNotifications"):
        ad = app / "ios/Runner/AppDelegate.swift"
        s = ad.read_text(encoding="utf-8")
        if "UNUserNotificationCenter" not in s:
            if "import UserNotifications" not in s:
                s = s.replace("import Flutter", "import Flutter\nimport UserNotifications", 1)
            s, n = re.subn(r"(didFinishLaunchingWithOptions[^{]*\{\n)",
                           lambda m: m.group(1) + "    UNUserNotificationCenter.current().delegate = self as? UNUserNotificationCenterDelegate\n", s, count=1)
            if n != 1: print("warning: AppDelegate didFinishLaunching not patched (foreground banners only)")
            ad.write_text(s, encoding="utf-8")

def main():
    app = Path(sys.argv[1]).resolve()
    cfg = app / "platform/features.json"
    if not cfg.exists(): print("no features.json - nothing to do"); return
    f = json.loads(cfg.read_text(encoding="utf-8"))
    android(app, f); ios(app, f)
    print(f"Applied platform features to {app.name}")

main()
