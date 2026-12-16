// The admin app's own state layer (AdminController) against the real backend + PostgreSQL.
//   flutter test integration/admin_controller_e2e_test.dart --dart-define=E2E_API=http://127.0.0.1:3912
import 'package:flutter_test/flutter_test.dart';
import 'package:mishkat_admin/state/admin_controller.dart';
import 'package:mishkat_shared/mishkat_shared.dart';

const String api = String.fromEnvironment('E2E_API');

void main() {
  if (api.isEmpty) {
    test('E2E_API not set: skipped', () {}, skip: 'Run with --dart-define=E2E_API=http://host:port');
    return;
  }

  test('dashboard flow: login → toggle section/button/text → save → user API sees it → rollback', () async {
    final controller = AdminController(AdminApi(baseUrl: api, tokens: MemoryTokenStore()));
    final pub = PublicApi(baseUrl: api);
    expect(await controller.login('owner', 'Correct-Horse-9-Battery'), isTrue);
    expect(controller.can('config:write'), isTrue);
    final startVersion = controller.server!.version;

    controller.edit((c) => c.withSection('hifz', false).withButton('adhkar.share', false).withText('developer.title', 'عنوان من الإدارة'));
    expect(controller.dirty, isTrue);
    expect(await controller.save(note: 'admin-controller e2e'), isTrue);
    expect(controller.dirty, isFalse);

    final seen = (await pub.fetchConfig()).snapshot!;
    expect(seen.version, startVersion + 1);
    expect(seen.config.sectionEnabled('hifz'), isFalse);
    expect(seen.config.buttonVisible('adhkar.share'), isFalse);
    expect(seen.config.text('developer.title', fallback: ''), 'عنوان من الإدارة');

    await controller.loadMessages();
    expect(await controller.createMessage(<String, dynamic>{'title': 'من لوحة الإدارة', 'body': 'نص', 'type': 'info'}), isTrue);
    expect((await pub.fetchMessages(platform: 'android', appVersion: '1.0.0')).map((m) => m.title), contains('من لوحة الإدارة'));
    for (final m in controller.messages.where((m) => m.title == 'من لوحة الإدارة').toList()) {
      expect(await controller.deleteMessage(m.id), isTrue);
    }

    await controller.loadVersions();
    expect(await controller.rollback(startVersion), isTrue);
    final back = (await pub.fetchConfig()).snapshot!.config;
    expect(back.sectionEnabled('hifz'), isTrue);
    expect(back.buttonVisible('adhkar.share'), isTrue);
    await controller.loadAudit();
    expect(controller.audit, isNotEmpty);
  });
}
