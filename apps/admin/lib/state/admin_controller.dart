import 'package:flutter/foundation.dart';
import 'package:mishkat_shared/mishkat_shared.dart';

/// All admin state and server calls. UI pages only read this and call methods.
class AdminController extends ChangeNotifier {
  AdminController(this.api);

  final AdminApi api;

  bool starting = true;
  bool busy = false;
  String? error;
  AdminProfile? profile;
  RemoteConfigSnapshot? server; // last saved version
  RemoteConfig? draft; // working copy being edited
  List<Announcement> messages = const <Announcement>[];
  PushOverview push = const PushOverview(notifications: <PushNotification>[], android: 0, ios: 0);
  List<ConfigVersionInfo> versions = const <ConfigVersionInfo>[];
  List<AuditEntry> audit = const <AuditEntry>[];

  bool get signedIn => profile != null;
  bool get dirty => server != null && draft != null && draft != server!.config;
  bool can(String permission) => profile?.can(permission) ?? false;

  static String describe(ApiException e) {
    switch (e.code) {
      case 'invalid_credentials':
        return 'اسم المستخدم أو كلمة المرور غير صحيحة';
      case 'rate_limited':
        return 'محاولات كثيرة، حاول بعد قليل';
      case 'network':
      case 'timeout':
        return 'تعذّر الاتصال بالخادم';
      case 'conflict':
        return 'تم تعديل الإعدادات من مكان آخر. حُدّثت النسخة، راجع تغييراتك ثم احفظ مجددًا';
      case 'forbidden':
        return 'لا تملك صلاحية لهذا الإجراء';
      case 'unauthorized':
      case 'token_expired':
      case 'invalid_token':
      case 'session_expired':
      case 'session_revoked':
      case 'token_reuse':
        return 'انتهت الجلسة، سجّل الدخول من جديد';
      default:
        final d = e.details;
        if (d is List && d.isNotEmpty) return d.join('\n');
        return e.message.isEmpty ? 'حدث خطأ غير متوقع' : e.message;
    }
  }

  Future<T?> _run<T>(Future<T> Function() body, {bool notify = true}) async {
    busy = true;
    error = null;
    if (notify) notifyListeners();
    try {
      return await body();
    } on ApiException catch (e) {
      error = describe(e);
      if (e.isUnauthorized && !e.isNetwork && e.code != 'invalid_credentials') {
        profile = null; // session is gone
      }
      return null;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> start() async {
    await _run(() async {
      profile = await api.restoreSession();
      if (profile != null) await _loadConfig();
    });
    starting = false;
    notifyListeners();
  }

  Future<bool> login(String username, String password) async {
    final ok = await _run(() async {
      profile = await api.login(username.trim(), password);
      await _loadConfig();
      return true;
    });
    return ok ?? false;
  }

  Future<void> logout() async {
    await api.logout();
    profile = null;
    server = null;
    draft = null;
    messages = const <Announcement>[];
    push = const PushOverview(notifications: <PushNotification>[], android: 0, ios: 0);
    versions = const <ConfigVersionInfo>[];
    audit = const <AuditEntry>[];
    error = null;
    notifyListeners();
  }

  Future<void> _loadConfig() async {
    server = await api.getConfig();
    draft = server!.config;
  }

  Future<void> reload() async {
    await _run(_loadConfig);
  }

  void edit(RemoteConfig Function(RemoteConfig current) change) {
    if (draft == null) return;
    draft = change(draft!);
    notifyListeners();
  }

  void discard() {
    if (server == null) return;
    draft = server!.config;
    error = null;
    notifyListeners();
  }

  /// Saves the draft as a new version. On a conflict the latest server version
  /// is loaded and the user's draft is kept so nothing is lost.
  Future<bool> save({String note = ''}) async {
    if (draft == null || server == null) return false;
    final mine = draft!;
    bool conflict = false;
    final ok = await _run(() async {
      try {
        server = await api.putConfig(mine, baseVersion: server!.version, note: note);
        draft = server!.config;
        return true;
      } on ApiException catch (e) {
        if (e.isConflict) {
          conflict = true;
          server = await api.getConfig();
          draft = mine;
        }
        rethrow;
      }
    });
    if (conflict) error = describe(ApiException(409, 'conflict', ''));
    return ok ?? false;
  }

  Future<void> loadVersions() async {
    final v = await _run(() => api.versions());
    if (v != null) versions = v;
    notifyListeners();
  }

  Future<bool> rollback(int toVersion) async {
    final ok = await _run(() async {
      server = await api.rollback(toVersion, note: 'استرجاع النسخة $toVersion');
      draft = server!.config;
      versions = await api.versions();
      return true;
    });
    return ok ?? false;
  }

  Future<void> loadMessages() async {
    final m = await _run(() => api.listMessages());
    if (m != null) messages = m;
    notifyListeners();
  }

  Future<bool> createMessage(Map<String, dynamic> fields) async {
    final ok = await _run(() async {
      await api.createMessage(fields);
      messages = await api.listMessages();
      return true;
    });
    return ok ?? false;
  }

  Future<bool> updateMessage(String id, Map<String, dynamic> patch) async {
    final ok = await _run(() async {
      await api.updateMessage(id, patch);
      messages = await api.listMessages();
      return true;
    });
    return ok ?? false;
  }

  Future<bool> deleteMessage(String id) async {
    final ok = await _run(() async {
      await api.deleteMessage(id);
      messages = await api.listMessages();
      return true;
    });
    return ok ?? false;
  }

  Future<void> loadPush() async {
    final p = await _run(() => api.listNotifications());
    if (p != null) push = p;
    notifyListeners();
  }

  Future<bool> createNotification(Map<String, dynamic> fields) async {
    final ok = await _run(() async {
      await api.createNotification(fields);
      push = await api.listNotifications();
      return true;
    });
    return ok ?? false;
  }

  Future<bool> sendNotification(String id) async {
    final ok = await _run(() async {
      await api.sendNotification(id);
      push = await api.listNotifications();
      return true;
    });
    return ok ?? false;
  }

  Future<void> loadAudit() async {
    final a = await _run(() => api.audit());
    if (a != null) audit = a;
    notifyListeners();
  }
}
