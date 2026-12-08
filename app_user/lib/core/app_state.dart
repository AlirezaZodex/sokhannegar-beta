import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sn_core/sn_core.dart';
import 'config.dart';
import 'models.dart';
import 'strings.dart';

class AppState extends ChangeNotifier {
  static final AppState I = AppState._();
  AppState._();
  final api = ApiClient(kApiBase, role: 'user');
  final store = ProjectStore();
  late SharedPreferences prefs;
  String name = '';
  String email = '';
  String? avatarPath;
  Map<String, dynamic>? ad;

  Future<void> init() async {
    prefs = await SharedPreferences.getInstance();
    Tr.en = kEn;
    Tr.lang.value = prefs.getString('lang') ?? 'fa';
    avatarPath = prefs.getString('avatar');
    if (avatarPath != null && !File(avatarPath!).existsSync()) avatarPath = null;
    await api.load();
    await store.load();
  }

  Future<void> setLang(String l) async {
    Tr.lang.value = l;
    await prefs.setString('lang', l);
  }

  Future<bool> fetchMe() async {
    try {
      final m = await api.get('/api/auth/me');
      name = m['name'];
      email = m['email'];
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> authenticate(String path, Map<String, dynamic> body) async {
    final r = await api.post(path, body);
    await api.setTokens(r['access_token'], r['refresh_token']);
    name = r['user']['name'];
    email = r['user']['email'];
    notifyListeners();
  }

  Future<void> signOut() async {
    await api.signOut();
    name = '';
    email = '';
    notifyListeners();
  }

  Future<void> loadAd() async {
    try {
      final r = await api.get('/api/app/ads/active');
      ad = r['ad'] as Map<String, dynamic>?;
    } catch (_) {
      ad = null;
    }
    notifyListeners();
  }

  Future<void> setAvatar(String src) async {
    final dir = await getApplicationDocumentsDirectory();
    final dst = '${dir.path}/avatar_${DateTime.now().millisecondsSinceEpoch}.jpg';
    await File(src).copy(dst);
    if (avatarPath != null) {
      try {
        await File(avatarPath!).delete();
      } catch (_) {}
    }
    avatarPath = dst;
    await prefs.setString('avatar', dst);
    notifyListeners();
  }

  String friendlyError(Object e) {
    final m = e.toString();
    if (m == 'network') return Tr.t('اتصال به سرور برقرار نشد. اینترنت را بررسی کنید.');
    return m;
  }
}
