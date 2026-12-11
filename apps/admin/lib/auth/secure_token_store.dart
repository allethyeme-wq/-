import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:mishkat_shared/mishkat_shared.dart';

/// Keeps the admin session in the platform keychain / keystore.
/// Nothing is ever written to plain preferences or to the repository.
class SecureTokenStore implements TokenStore {
  SecureTokenStore([FlutterSecureStorage? storage])
      : _s = storage ?? const FlutterSecureStorage(aOptions: AndroidOptions(encryptedSharedPreferences: true));

  static const _kAccess = 'admin_access_token';
  static const _kRefresh = 'admin_refresh_token';
  final FlutterSecureStorage _s;

  @override
  Future<AdminTokens?> read() async {
    final a = await _s.read(key: _kAccess);
    final r = await _s.read(key: _kRefresh);
    return a == null || r == null ? null : AdminTokens(accessToken: a, refreshToken: r);
  }

  @override
  Future<void> write(AdminTokens tokens) async {
    await _s.write(key: _kAccess, value: tokens.accessToken);
    await _s.write(key: _kRefresh, value: tokens.refreshToken);
  }

  @override
  Future<void> clear() async {
    await _s.delete(key: _kAccess);
    await _s.delete(key: _kRefresh);
  }
}
