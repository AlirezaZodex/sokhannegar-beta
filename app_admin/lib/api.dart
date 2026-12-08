import 'package:flutter/material.dart';
import 'package:sn_core/sn_core.dart';
import 'login.dart';

const String kApiBase = String.fromEnvironment('API_BASE', defaultValue: 'http://5.57.32.75:8000');
const String kAdminVersion = '1.0.0-beta';

class Adm {
  static final api = ApiClient(kApiBase, role: 'admin');
  static final nav = GlobalKey<NavigatorState>();

  /// Runs a request; on 401 (expired admin session) returns to the login screen.
  static Future<T?> run<T>(Future<T> Function() f, {BuildContext? ctx}) async {
    try {
      return await f();
    } on ApiError catch (e) {
      if (e.status == 401) {
        await api.signOut();
        nav.currentState?.pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const AdminLogin()), (r) => false);
      } else if (ctx != null && ctx.mounted) {
        toast(ctx, e.message == 'network' ? 'اتصال به سرور برقرار نشد' : e.message);
      }
      return null;
    }
  }
}
