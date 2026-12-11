import test from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { existsSync, mkdirSync, mkdtempSync, readFileSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const repo = resolve(dirname(fileURLToPath(import.meta.url)), '..', '..');
const run = (cmd, args, opts = {}) => spawnSync(cmd, args, { encoding: 'utf8', ...opts });

function fakeApp({ withIdentity = true } = {}) {
  const dir = mkdtempSync(join(tmpdir(), 'mishkat-app-'));
  mkdirSync(join(dir, 'platform'), { recursive: true });
  if (withIdentity) {
    writeFileSync(join(dir, 'platform', 'app_identity.json'), JSON.stringify({
      appName: 'اختبار', applicationId: 'app.test.user', iosBundleId: 'app.test.user',
      androidLabel: 'اختبار "x" & y', iosDisplayName: 'اختبار', outputBaseName: 'Test-User',
    }));
  }
  mkdirSync(join(dir, 'android/app/src/main'), { recursive: true });
  writeFileSync(join(dir, 'android/app/build.gradle.kts'),
    'android {\n  namespace = "app.mishkat.generated.fake"\n  defaultConfig {\n    applicationId = "app.mishkat.generated.fake"\n  }\n}\n');
  writeFileSync(join(dir, 'android/app/src/main/AndroidManifest.xml'),
    '<manifest>\n  <application android:label="fake_app" android:icon="@mipmap/ic_launcher">\n  </application>\n</manifest>\n');
  mkdirSync(join(dir, 'ios/Runner.xcodeproj'), { recursive: true });
  mkdirSync(join(dir, 'ios/Runner'), { recursive: true });
  writeFileSync(join(dir, 'ios/Runner.xcodeproj/project.pbxproj'), [
    'PRODUCT_BUNDLE_IDENTIFIER = app.mishkat.generated.fakeApp;',
    'PRODUCT_BUNDLE_IDENTIFIER = app.mishkat.generated.fakeApp.RunnerTests;',
    'PRODUCT_BUNDLE_IDENTIFIER = app.mishkat.generated.fakeApp;',
  ].join('\n'));
  writeFileSync(join(dir, 'ios/Runner/Info.plist'),
    '<?xml version="1.0" encoding="UTF-8"?>\n<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">\n<plist version="1.0"><dict><key>CFBundleName</key><string>fake</string></dict></plist>\n');
  return dir;
}

test('apply_app_identity patches Android and iOS identity, keeps namespace', () => {
  const dir = fakeApp();
  const r = run('python3', [join(repo, 'tools/apply_app_identity.py'), dir]);
  assert.equal(r.status, 0, r.stderr);
  const gradle = readFileSync(join(dir, 'android/app/build.gradle.kts'), 'utf8');
  assert.match(gradle, /applicationId = "app\.test\.user"/);
  assert.match(gradle, /namespace = "app\.mishkat\.generated\.fake"/);
  const manifest = readFileSync(join(dir, 'android/app/src/main/AndroidManifest.xml'), 'utf8');
  assert.match(manifest, /android:label="اختبار &quot;x&quot; &amp; y"/);
  const pbx = readFileSync(join(dir, 'ios/Runner.xcodeproj/project.pbxproj'), 'utf8');
  assert.equal((pbx.match(/PRODUCT_BUNDLE_IDENTIFIER = app\.test\.user;/g) || []).length, 2);
  assert.match(pbx, /PRODUCT_BUNDLE_IDENTIFIER = app\.test\.user\.RunnerTests;/);
  const plist = readFileSync(join(dir, 'ios/Runner/Info.plist'), 'utf8');
  assert.match(plist, /CFBundleDisplayName/);
  assert.match(plist, /اختبار/);
});

test('apply_app_identity rejects invalid identities and missing files', () => {
  const dir = fakeApp();
  writeFileSync(join(dir, 'platform', 'app_identity.json'), JSON.stringify({
    applicationId: 'not valid', iosBundleId: 'a.b', androidLabel: 'x', iosDisplayName: 'x', outputBaseName: 'x',
  }));
  assert.notEqual(run('python3', [join(repo, 'tools/apply_app_identity.py'), dir]).status, 0);
  const none = fakeApp({ withIdentity: false });
  assert.notEqual(run('python3', [join(repo, 'tools/apply_app_identity.py'), none]).status, 0);
});

function fakeBuiltIos(dir, bundleId) {
  const app = join(dir, 'build/ios/iphoneos/Runner.app');
  mkdirSync(app, { recursive: true });
  writeFileSync(join(app, 'Info.plist'),
    `<?xml version="1.0" encoding="UTF-8"?>\n<plist version="1.0"><dict><key>CFBundleIdentifier</key><string>${bundleId}</string></dict></plist>\n`);
  writeFileSync(join(app, 'Runner'), 'binary');
}

test('package_unsigned_ipa builds a Payload/Runner.app archive without signing material', () => {
  const dir = fakeApp();
  fakeBuiltIos(dir, 'app.test.user');
  const out = mkdtempSync(join(tmpdir(), 'mishkat-out-'));
  const r = run('bash', [join(repo, 'tools/package_unsigned_ipa.sh'), dir, out]);
  assert.equal(r.status, 0, r.stderr);
  const ipa = join(out, 'Test-User-unsigned.ipa');
  assert.ok(existsSync(ipa));
  const listing = run('unzip', ['-l', ipa]).stdout;
  assert.match(listing, /Payload\/Runner\.app\/Info\.plist/);
  assert.doesNotMatch(listing, /mobileprovision|\.p12|_CodeSignature/);
  assert.match(r.stdout, /unsigned/i);
});

test('package_unsigned_ipa refuses a bundle id that does not match the app identity', () => {
  const dir = fakeApp();
  fakeBuiltIos(dir, 'com.other.app');
  const out = mkdtempSync(join(tmpdir(), 'mishkat-out-'));
  const r = run('bash', [join(repo, 'tools/package_unsigned_ipa.sh'), dir, out]);
  assert.notEqual(r.status, 0);
  assert.match(r.stderr, /mismatch/);
});

test('package_unsigned_ipa fails clearly when the iOS build is missing', () => {
  const dir = fakeApp();
  const r = run('bash', [join(repo, 'tools/package_unsigned_ipa.sh'), dir, tmpdir()]);
  assert.notEqual(r.status, 0);
  assert.match(r.stderr, /Runner\.app not found/);
});

test('the real app identities are distinct (two independent apps)', () => {
  const u = JSON.parse(readFileSync(join(repo, 'apps/mishkat/platform/app_identity.json'), 'utf8'));
  const a = JSON.parse(readFileSync(join(repo, 'apps/admin/platform/app_identity.json'), 'utf8'));
  assert.notEqual(u.applicationId, a.applicationId);
  assert.notEqual(u.iosBundleId, a.iosBundleId);
  assert.notEqual(u.outputBaseName, a.outputBaseName);
  const upub = readFileSync(join(repo, 'apps/mishkat/pubspec.yaml'), 'utf8');
  const apub = readFileSync(join(repo, 'apps/admin/pubspec.yaml'), 'utf8');
  assert.match(upub, /^name: mishkat_app$/m);
  assert.match(apub, /^name: mishkat_admin$/m);
});

test('repository guards: no secrets or signing files are tracked', () => {
  const ignore = readFileSync(join(repo, '.gitignore'), 'utf8');
  for (const pattern of ['*.p12', '*.mobileprovision', '*.keystore', '*.jks', 'key.properties', '.env']) {
    assert.ok(ignore.split('\n').includes(pattern), `.gitignore must ignore ${pattern}`);
  }
});

// ---------- verify_ipa.sh (portable checks) ----------
function makeIpa({ extra = [], bundleId = 'app.test.user', withExe = true } = {}) {
  const root = mkdtempSync(join(tmpdir(), 'mishkat-ipa-'));
  const app = join(root, 'Payload/Runner.app');
  mkdirSync(app, { recursive: true });
  writeFileSync(join(app, 'Info.plist'),
    `<?xml version="1.0" encoding="UTF-8"?>\n<plist version="1.0"><dict><key>CFBundleIdentifier</key><string>${bundleId}</string><key>CFBundleExecutable</key><string>Runner</string></dict></plist>\n`);
  if (withExe) writeFileSync(join(app, 'Runner'), 'bin');
  for (const f of extra) writeFileSync(join(app, f), 'x');
  const out = join(root, 'a.ipa');
  const z = run('zip', ['-qry', out, 'Payload'], { cwd: root });
  assert.equal(z.status, 0, z.stderr);
  return out;
}

test('verify_ipa accepts a well-formed unsigned IPA', () => {
  const r = run('bash', [join(repo, 'tools/verify_ipa.sh'), makeIpa(), 'app.test.user']);
  assert.equal(r.status, 0, r.stderr + r.stdout);
  assert.match(r.stdout, /IPA verification passed/);
});

test('verify_ipa rejects wrong bundle id, missing executable and signing material', () => {
  const v = (ipa, id = 'app.test.user') => run('bash', [join(repo, 'tools/verify_ipa.sh'), ipa, id]);
  assert.notEqual(v(makeIpa(), 'other.id').status, 0);
  assert.notEqual(v(makeIpa({ withExe: false })).status, 0);
  const withProfile = v(makeIpa({ extra: ['embedded.mobileprovision'] }));
  assert.notEqual(withProfile.status, 0);
  assert.match(withProfile.stderr, /signing\/secret files/);
  assert.notEqual(v(makeIpa({ extra: ['cert.p12'] })).status, 0);
});
