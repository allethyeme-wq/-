import 'push_registrar.dart';

/// The push token source used by the app. In normal builds this is [NoPushTokenSource].
/// When the CI secrets for Firebase exist, tools/push/enable_firebase.py replaces this file with the
/// Firebase implementation (tools/push/push_source_firebase.dart.tpl) before building. Nothing else changes.
PushTokenSource createPushSource() => NoPushTokenSource();
