// Visual review harness for the admin app (same approach as the user app): renders every admin page at
// several sizes against the in-memory fake backend and writes PNGs. Reviewed by eye; not a design verdict.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mishkat_admin/admin_app.dart';

import 'package:mishkat_shared/mishkat_shared.dart';

import '../admin_app_test.dart' show FakeBackend;

const String _tag = String.fromEnvironment('SHOT_TAG', defaultValue: 'admin');
const Map<String, List<double>> _devices = <String, List<double>>{
  'small-360x640': <double>[360, 640, 2],
  'medium-390x844': <double>[390, 844, 2],
  'tablet-768x1024': <double>[768, 1024, 1.5],
};
const List<String> _pages = <String>[
  'الأقسام والميزات والأزرار',
  'الثيمات والحركة',
  'النصوص',
  'المطوّر والصيانة والتحديث',
  'القراء والمحتوى والتراخيص',
  'الرسائل والإعلانات',
  'الإشعارات',
  'النسخ والاسترجاع',
  'سجل العمليات',
];

Future<void> _loadFont(String family, List<String> paths) async {
  final l = FontLoader(family);
  var any = false;
  for (final p in paths) {
    final f = File(p);
    if (f.existsSync()) {
      l.addFont(Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())));
      any = true;
    }
  }
  if (any) await l.load();
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 12; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await t.pump(const Duration(milliseconds: 150));
  }
}

Future<void> _snap(WidgetTester t, GlobalKey key, String device, String name) async {
  await _settle(t);
  await t.runAsync(() async {
    final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 1.0);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    final f = File('build/screenshots/$_tag/$device/$name.png')..createSync(recursive: true);
    f.writeAsBytesSync(data!.buffer.asUint8List());
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    const f = '../../packages/shared/fonts/IBMPlexSansArabic-';
    for (final fam in <String>['IBMPlexSansArabic', 'packages/mishkat_shared/IBMPlexSansArabic']) {
      await _loadFont(fam, <String>['${f}Regular.ttf']);
    }
    final root = Platform.environment['FLUTTER_ROOT'];
    if (root != null) await _loadFont('MaterialIcons', <String>['$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf']);
  });

  for (final e in _devices.entries) {
    testWidgets('admin screens @ ${e.key}', (t) async {
      t.view.physicalSize = Size(e.value[0] * e.value[2], e.value[1] * e.value[2]);
      t.view.devicePixelRatio = e.value[2];
      addTearDown(t.view.reset);
      final be = FakeBackend();
      be.messages.add({
        'id': 'm0', 'kind': 'message', 'type': 'info', 'title': 'رسالة تجريبية', 'body': 'نص الرسالة', 'imageUrl': '', 'linkUrl': '',
        'publishAt': 't', 'expiresAt': null, 'platforms': [], 'active': true, 'status': 'live',
      });
      be.pushes.add({'id': 'n0', 'title': 'تذكير', 'body': 'نص', 'platforms': ['android'], 'status': 'sent', 'sent': 3, 'failed': 0});
      final key = GlobalKey();
      final store = MemoryTokenStore();
      await t.pumpWidget(RepaintBoundary(key: key, child: MishkatAdminApp(api: AdminApi(baseUrl: 'https://api.test', tokens: store, client: be.client))));
      await _snap(t, key, e.key, '00-login');
      await t.enterText(find.byKey(const ValueKey('username')), 'owner');
      await t.enterText(find.byKey(const ValueKey('password')), 'Correct-Horse-9-Battery');
      await t.tap(find.byKey(const ValueKey('login')));
      await _settle(t);
      await _snap(t, key, e.key, '01-dashboard');
      var i = 2;
      for (final title in _pages) {
        await t.ensureVisible(find.text(title));
        await t.tap(find.text(title));
        await _settle(t);
        await _snap(t, key, e.key, '${i.toString().padLeft(2, '0')}-page-$i');
        final back = find.byType(BackButton);
        if (back.evaluate().isNotEmpty) {
          await t.tap(back.first);
        } else {
          await t.pageBack();
        }
        await _settle(t);
        i++;
      }
    });
  }
}
