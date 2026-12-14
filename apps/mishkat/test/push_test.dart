import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mishkat_app/push/push_registrar.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Src implements PushTokenSource {
  _Src(this.t);
  String? t;
  final StreamController<String> c = StreamController<String>.broadcast();
  @override
  Future<String?> token() async => t;
  @override
  Stream<String> get onRefresh => c.stream;
}

void main() {
  late SharedPreferences prefs;
  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    prefs = await SharedPreferences.getInstance();
  });

  PushRegistrar make(PushTokenSource s, List<String> log, {bool on = true, bool fail = false}) => PushRegistrar(
        source: s,
        prefs: prefs,
        enabled: () => on,
        platform: 'android',
        appVersion: '1.0.0',
        register: ({required String token, required String platform, required String appVersion}) async {
          if (fail) throw Exception('offline');
          log.add('$platform:$appVersion:$token');
        },
      );

  test('registers once per token; the same token is not re-sent', () async {
    final log = <String>[];
    final r = make(_Src('tok-1'), log);
    expect(await r.sync(), isTrue);
    expect(await r.sync(), isFalse);
    expect(log, <String>['android:1.0.0:tok-1']);
  });

  test('offline failure is retried on the next sync, token not marked as registered', () async {
    final log = <String>[];
    final s = _Src('tok-2');
    expect(await make(s, log, fail: true).sync(), isFalse);
    expect(prefs.getString('push.registeredToken'), isNull);
    expect(await make(s, log).sync(), isTrue);
    expect(log, hasLength(1));
  });

  test('dashboard switch off and no token source both mean nothing is sent', () async {
    final log = <String>[];
    expect(await make(_Src('tok-3'), log, on: false).sync(), isFalse);
    expect(await make(NoPushTokenSourceHolder.none(), log).sync(), isFalse);
    expect(log, isEmpty);
  });

  test('a rotated token is registered', () async {
    final log = <String>[];
    final s = _Src('old-token');
    final r = make(s, log)..listen();
    await r.sync();
    s.c.add('new-token');
    await Future<void>.delayed(Duration.zero);
    expect(log, <String>['android:1.0.0:old-token', 'android:1.0.0:new-token']);
  });
}

class NoPushTokenSourceHolder {
  static PushTokenSource none() => NoPushTokenSource();
}
