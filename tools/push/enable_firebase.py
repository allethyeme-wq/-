#!/usr/bin/env python3
"""Enables Firebase push in a generated platform tree ONLY when the secrets exist.
Usage: enable_firebase.py apps/mishkat      env: GOOGLE_SERVICES_JSON_B64 (Android file, base64)
Does nothing (exit 0) when the secret is empty, so normal builds are unaffected. Never prints secret contents.
Untested against a real project: review the first run's log. iOS also needs GoogleService-Info.plist + signing (see docs)."""
import base64, os, re, shutil, subprocess, sys
from pathlib import Path

app = Path(sys.argv[1])
b64 = os.environ.get('GOOGLE_SERVICES_JSON_B64', '').strip()
if not b64:
    print('Firebase secrets not set: push stays disabled (NoPushTokenSource).'); sys.exit(0)
if not (app / 'android').exists(): sys.exit('run after tools/bootstrap_platforms.sh')

subprocess.check_call(['flutter', 'pub', 'add', 'firebase_core', 'firebase_messaging'], cwd=app)
shutil.copy(Path(__file__).with_name('push_source_firebase.dart.tpl'), app / 'lib/push/push_source.dart')
(app / 'android/app/google-services.json').write_bytes(base64.b64decode(b64))

def edit(paths, fn):
    p = next((x for x in paths if x.exists()), None)
    if p is None: sys.exit(f'missing {paths[0]}')
    s = p.read_text(encoding='utf-8'); n = fn(s, p.suffix == '.kts'); p.write_text(n, encoding='utf-8')

PLUGIN_VERSION = '4.4.2'
def settings(s, kts):
    if 'com.google.gms.google-services' in s: return s
    line = f'    id("com.google.gms.google-services") version "{PLUGIN_VERSION}" apply false\n' if kts else f'    id "com.google.gms.google-services" version "{PLUGIN_VERSION}" apply false\n'
    s2, n = re.subn(r'(plugins\s*\{\n)', lambda m: m.group(1) + line, s, count=1)
    if n != 1: sys.exit('settings.gradle plugins block not found')
    return s2
def appgradle(s, kts):
    if 'com.google.gms.google-services' in s: return s
    line = '    id("com.google.gms.google-services")\n' if kts else '    id "com.google.gms.google-services"\n'
    s2, n = re.subn(r'(plugins\s*\{\n)', lambda m: m.group(1) + line, s, count=1)
    if n != 1: sys.exit('app gradle plugins block not found')
    return s2
edit([app / 'android/settings.gradle.kts', app / 'android/settings.gradle'], settings)
edit([app / 'android/app/build.gradle.kts', app / 'android/app/build.gradle'], appgradle)
print('Firebase enabled for Android build.')
