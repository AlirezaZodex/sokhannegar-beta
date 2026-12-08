import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class ApiError implements Exception {
  final int? status;
  final String message;
  ApiError(this.message, [this.status]);
  @override
  String toString() => message;
}

/// HTTP client with token storage. role = 'user' (refresh-token rotation) or 'admin' (re-login when expired).
class ApiClient {
  final String baseUrl;
  final String role;
  final Dio dio;
  final FlutterSecureStorage _store = const FlutterSecureStorage();
  String? _access;
  String? _refresh;
  void Function()? onSignedOut;
  Future<bool>? _refreshing;

  ApiClient(this.baseUrl, {this.role = 'user'})
      : dio = Dio(BaseOptions(baseUrl: baseUrl, connectTimeout: const Duration(seconds: 15), receiveTimeout: const Duration(seconds: 45), sendTimeout: const Duration(minutes: 5))) {
    dio.interceptors.add(InterceptorsWrapper(
      onRequest: (o, h) {
        if (_access != null) o.headers['Authorization'] = 'Bearer $_access';
        h.next(o);
      },
      onError: (e, h) async {
        if (e.response?.statusCode == 401 && role == 'user' && _refresh != null && e.requestOptions.extra['retried'] != true && !e.requestOptions.path.contains('/auth/')) {
          final ok = await (_refreshing ??= _doRefresh().whenComplete(() => _refreshing = null));
          if (ok) {
            final r = e.requestOptions..extra['retried'] = true;
            r.headers['Authorization'] = 'Bearer $_access';
            try {
              return h.resolve(await dio.fetch(r));
            } catch (_) {}
          } else {
            await signOut();
            onSignedOut?.call();
          }
        }
        h.next(e);
      },
    ));
  }

  String get key => role == 'admin' ? 'sn_admin_' : 'sn_user_';
  bool get signedIn => _access != null;

  Future<void> load() async {
    _access = await _store.read(key: '${key}access');
    _refresh = await _store.read(key: '${key}refresh');
  }

  Future<void> setTokens(String access, String? refresh) async {
    _access = access;
    _refresh = refresh;
    await _store.write(key: '${key}access', value: access);
    if (refresh != null) await _store.write(key: '${key}refresh', value: refresh);
  }

  Future<void> signOut() async {
    final r = _refresh;
    _access = null;
    _refresh = null;
    await _store.delete(key: '${key}access');
    await _store.delete(key: '${key}refresh');
    if (r != null && role == 'user') {
      try {
        await dio.post('/api/auth/logout', data: {'refresh_token': r});
      } catch (_) {}
    }
  }

  Future<bool> _doRefresh() async {
    try {
      final r = await Dio(BaseOptions(baseUrl: baseUrl)).post('/api/auth/refresh', data: {'refresh_token': _refresh});
      await setTokens(r.data['access_token'], r.data['refresh_token']);
      return true;
    } catch (_) {
      return false;
    }
  }

  String _msg(DioException e) {
    final d = e.response?.data;
    if (d is Map && d['detail'] != null) {
      final x = d['detail'];
      return x is String ? x : 'Invalid request';
    }
    if (e.type == DioExceptionType.connectionError || e.type == DioExceptionType.connectionTimeout) return 'network';
    return e.message ?? 'error';
  }

  Future<T> _wrap<T>(Future<Response> Function() f) async {
    try {
      final r = await f();
      return r.data as T;
    } on DioException catch (e) {
      throw ApiError(_msg(e), e.response?.statusCode);
    }
  }

  Future<dynamic> get(String p, {Map<String, dynamic>? q}) => _wrap<dynamic>(() => dio.get(p, queryParameters: q));
  Future<dynamic> post(String p, [Object? data]) => _wrap<dynamic>(() => dio.post(p, data: data));
  Future<dynamic> put(String p, Object? data) => _wrap<dynamic>(() => dio.put(p, data: data));
  Future<dynamic> patch(String p, Object? data) => _wrap<dynamic>(() => dio.patch(p, data: data));
  Future<dynamic> delete(String p) => _wrap<dynamic>(() => dio.delete(p));

  /// Multipart upload streaming from disk (never loads the file in memory).
  Future<dynamic> upload(String p, Map<String, dynamic> fields, Map<String, String> files, {void Function(double)? onProgress, CancelToken? cancel}) async {
    final form = FormData.fromMap(fields);
    for (final e in files.entries) {
      form.files.add(MapEntry(e.key, await MultipartFile.fromFile(e.value, filename: e.value.split(RegExp(r'[\\/]')).last)));
    }
    return _wrap<dynamic>(() => dio.post(p, data: form, cancelToken: cancel, onSendProgress: (a, b) {
          if (b > 0) onProgress?.call(a / b);
        }));
  }

  Future<void> download(String url, String savePath, {void Function(double)? onProgress, CancelToken? cancel}) async {
    try {
      await dio.download(url, savePath, cancelToken: cancel, onReceiveProgress: (a, b) {
        if (b > 0) onProgress?.call(a / b);
      });
    } on DioException catch (e) {
      throw ApiError(_msg(e), e.response?.statusCode);
    }
  }
}
