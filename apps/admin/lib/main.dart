import 'package:flutter/material.dart';
import 'package:mishkat_shared/mishkat_shared.dart';

import 'admin_app.dart';
import 'auth/secure_token_store.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(MishkatAdminApp(
    api: kApiBaseUrl.isEmpty ? null : AdminApi(baseUrl: kApiBaseUrl, tokens: SecureTokenStore()),
  ));
}
