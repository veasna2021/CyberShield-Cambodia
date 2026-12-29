import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../config/app_config.dart';
import '../storage/secure_token_store.dart';

class ApiException implements Exception {
  ApiException({
    required this.code,
    required this.message,
    this.statusCode,
    this.details,
  });

  final String code;
  final String message;
  final int? statusCode;
  final dynamic details;

  @override
  String toString() => message;
}

class ApiClient {
  ApiClient({
    required this.tokenStore,
    String? baseUrl,
    Dio? dio,
  })  : _baseUrl = baseUrl ?? AppConfig.apiBaseUrl,
        _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: baseUrl ?? AppConfig.apiBaseUrl,
                connectTimeout: const Duration(seconds: 15),
                receiveTimeout: const Duration(seconds: 75),
                headers: const {'Accept': 'application/json'},
              ),
            ) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          if (options.extra['skipAuth'] != true) {
            final token = await tokenStore.getAccessToken();
            if (token != null && token.isNotEmpty) {
              options.headers['Authorization'] = 'Bearer $token';
            }
          }
          handler.next(options);
        },
        onError: (error, handler) async {
          final status = error.response?.statusCode;
          final req = error.requestOptions;
          if (status == 401 &&
              req.extra['skipAuth'] != true &&
              req.extra['retried'] != true) {
            final refreshed = await _serializedRefresh();
            if (refreshed) {
              final token = await tokenStore.getAccessToken();
              req.extra['retried'] = true;
              req.headers['Authorization'] = 'Bearer $token';
              try {
                final retryResp = await _dio.fetch<dynamic>(req);
                return handler.resolve(retryResp);
              } on DioException catch (e) {
                return handler.next(e);
              }
            }
          }
          handler.next(error);
        },
      ),
    );
  }

  final SecureTokenStore tokenStore;
  final String _baseUrl;
  final Dio _dio;

  // Single-flight refresh lock so parallel 401s never replay a single-use refresh token.
  Completer<bool>? _refreshLock;

  Future<bool> _serializedRefresh() async {
    if (_refreshLock != null) {
      return _refreshLock!.future;
    }
    final completer = Completer<bool>();
    _refreshLock = completer;
    try {
      final refreshToken = await tokenStore.getRefreshToken();
      if (refreshToken == null || refreshToken.isEmpty) {
        completer.complete(false);
        return false;
      }
      final bare = Dio(BaseOptions(baseUrl: _baseUrl));
      final res = await bare.post<Map<String, dynamic>>(
        '/auth/refresh',
        data: {'refresh_token': refreshToken},
      );
      final data = res.data?['data'] as Map<String, dynamic>?;
      if (data == null ||
          data['access_token'] == null ||
          data['refresh_token'] == null) {
        await tokenStore.clearTokens();
        completer.complete(false);
        return false;
      }
      await tokenStore.saveTokens(
        accessToken: data['access_token'] as String,
        refreshToken: data['refresh_token'] as String,
      );
      completer.complete(true);
      return true;
    } catch (_) {
      await tokenStore.clearTokens();
      completer.complete(false);
      return false;
    } finally {
      _refreshLock = null;
    }
  }

  ApiException _mapError(DioException e) {
    final data = e.response?.data;
    if (data is Map && data['error'] is Map) {
      final err = data['error'] as Map;
      return ApiException(
        code: (err['code'] as String?) ?? 'request_failed',
        message: (err['message'] as String?) ?? 'Request failed',
        statusCode: e.response?.statusCode,
        details: err['details'],
      );
    }
    if (e.type == DioExceptionType.connectionError ||
        e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout) {
      return ApiException(
        code: 'network_unavailable',
        message: 'Could not reach the CyberShield server',
      );
    }
    return ApiException(
      code: 'request_failed',
      message: e.message ?? 'Unexpected network error',
      statusCode: e.response?.statusCode,
    );
  }

  Future<T> _unwrap<T>(Future<Response<dynamic>> future) async {
    try {
      final res = await future;
      final body = res.data as Map<String, dynamic>;
      return body['data'] as T;
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<Map<String, dynamic>> _unwrapFull(
    Future<Response<dynamic>> future,
  ) async {
    try {
      final res = await future;
      return res.data as Map<String, dynamic>;
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  // --- Auth & Account ---
  Future<void> register({
    required String email,
    required String password,
    required String displayName,
    required String locale,
  }) async {
    await _unwrap<dynamic>(
      _dio.post(
        '/auth/register',
        data: {
          'email': email,
          'password': password,
          'display_name': displayName,
          'locale': locale,
          'accept_terms': true,
        },
        options: Options(extra: const {'skipAuth': true}),
      ),
    );
  }

  Future<void> verifyEmail({required String email, required String code}) async {
    final tokens = await _unwrap<Map<String, dynamic>>(
      _dio.post(
        '/auth/verify-email',
        data: {'email': email, 'code': code},
        options: Options(extra: const {'skipAuth': true}),
      ),
    );
    await tokenStore.saveTokens(
      accessToken: tokens['access_token'] as String,
      refreshToken: tokens['refresh_token'] as String,
    );
  }

  Future<void> login({
    required String email,
    required String password,
    String? totpCode,
  }) async {
    final body = <String, dynamic>{
      'email': email,
      'password': password,
      if (totpCode != null && totpCode.isNotEmpty) 'totp_code': totpCode,
    };
    final tokens = await _unwrap<Map<String, dynamic>>(
      _dio.post(
        '/auth/login',
        data: body,
        options: Options(extra: const {'skipAuth': true}),
      ),
    );
    await tokenStore.saveTokens(
      accessToken: tokens['access_token'] as String,
      refreshToken: tokens['refresh_token'] as String,
    );
  }

  Future<void> forgotPassword(String email) async {
    await _unwrap<dynamic>(
      _dio.post(
        '/auth/forgot-password',
        data: {'email': email},
        options: Options(extra: const {'skipAuth': true}),
      ),
    );
  }

  Future<void> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    await _unwrap<dynamic>(
      _dio.post(
        '/auth/reset-password',
        data: {'email': email, 'code': code, 'new_password': newPassword},
        options: Options(extra: const {'skipAuth': true}),
      ),
    );
  }

  Future<void> logout() async {
    try {
      await _dio.post('/auth/logout');
    } catch (_) {
      // ignore network failure on logout
    }
    await tokenStore.clearTokens();
  }

  Future<Map<String, dynamic>> getMe() =>
      _unwrap<Map<String, dynamic>>(_dio.get('/users/me'));

  Future<Map<String, dynamic>> updateMe({String? displayName, String? locale}) =>
      _unwrap<Map<String, dynamic>>(
        _dio.patch(
          '/users/me',
          data: {
            'display_name': ?displayName,
            'locale': ?locale,
          },
        ),
      );

  Future<void> deleteAccount({String? password}) async {
    await _unwrap<dynamic>(
      _dio.delete(
        '/users/me',
        data: {
          'confirm': 'DELETE',
          if (password != null && password.isNotEmpty) 'password': password,
        },
      ),
    );
    await tokenStore.clearTokens();
  }

  // --- Scans ---
  Future<Map<String, dynamic>> getScanOptions() =>
      _unwrap<Map<String, dynamic>>(_dio.get('/scan/options'));

  Future<Map<String, dynamic>> scanMessage({
    required String text,
    String source = 'other',
    bool allowExternalAi = false,
  }) =>
      _unwrap<Map<String, dynamic>>(
        _dio.post(
          '/scan/message',
          data: {
            'text': text,
            'source': source,
            'allow_external_ai': allowExternalAi,
          },
        ),
      );

  Future<String> ocrImage({
    required Uint8List bytes,
    required String filename,
  }) async {
    final form = FormData.fromMap({
      'consent': 'true',
      'image': MultipartFile.fromBytes(bytes, filename: filename),
    });
    final data = await _unwrap<Map<String, dynamic>>(
      _dio.post('/scan/message/ocr', data: form),
    );
    return (data['text'] as String?) ?? '';
  }

  Future<Map<String, dynamic>> scanUrl(String url) =>
      _unwrap<Map<String, dynamic>>(_dio.post('/scan/url', data: {'url': url}));

  Future<Map<String, dynamic>> scanQr(String payload) =>
      _unwrap<Map<String, dynamic>>(
        _dio.post('/scan/qr', data: {'payload': payload}),
      );

  Future<Map<String, dynamic>> scanHash({
    required String sha256,
    required String filename,
    required int size,
  }) =>
      _unwrap<Map<String, dynamic>>(
        _dio.post(
          '/scan/file/hash',
          data: {'sha256': sha256, 'filename': filename, 'size': size},
        ),
      );

  Future<Map<String, dynamic>> scanFileUpload({
    required Uint8List bytes,
    required String filename,
  }) async {
    final form = FormData.fromMap({
      'consent': 'true',
      'file': MultipartFile.fromBytes(bytes, filename: filename),
    });
    return _unwrap<Map<String, dynamic>>(_dio.post('/scan/file', data: form));
  }

  Future<Map<String, dynamic>> getScanResult(
    String scanId, {
    String? resultToken,
  }) =>
      _unwrap<Map<String, dynamic>>(
        _dio.get(
          '/scan/results/$scanId',
          options: Options(
            headers: {
              if (resultToken != null && resultToken.isNotEmpty)
                'X-Result-Token': resultToken,
            },
          ),
        ),
      );

  Future<List<Map<String, dynamic>>> getScanHistory({String? kind}) async {
    final data = await _unwrap<List<dynamic>>(
      _dio.get(
        '/scan/history',
        queryParameters: {
          'page_size': 50,
          'kind': ?kind,
        },
      ),
    );
    return data.cast<Map<String, dynamic>>();
  }

  Future<void> clearScanHistory() async {
    await _unwrap<dynamic>(_dio.delete('/scan/history'));
  }

  // --- Reports ---
  Future<Map<String, dynamic>> submitReport({
    required Map<String, dynamic> report,
    List<({String filename, Uint8List bytes})> files = const [],
  }) async {
    final form = FormData.fromMap({
      'report': jsonEncode(report),
      if (files.isNotEmpty)
        'files': files
            .map((f) => MultipartFile.fromBytes(f.bytes, filename: f.filename))
            .toList(),
    });
    return _unwrap<Map<String, dynamic>>(_dio.post('/reports', data: form));
  }

  Future<Map<String, dynamic>> trackReport({
    required String trackingId,
    String? trackingSecret,
  }) =>
      _unwrap<Map<String, dynamic>>(
        _dio.get(
          '/reports/${Uri.encodeComponent(trackingId.trim())}',
          options: Options(
            headers: {
              if (trackingSecret != null && trackingSecret.isNotEmpty)
                'X-Tracking-Secret': trackingSecret.trim(),
            },
          ),
        ),
      );

  Future<List<Map<String, dynamic>>> myReports() async {
    final data = await _unwrap<List<dynamic>>(_dio.get('/reports'));
    return data.cast<Map<String, dynamic>>();
  }

  // --- Threats, Alerts & Notifications ---
  Future<List<Map<String, dynamic>>> getAlerts({
    String? category,
    String? severity,
  }) async {
    final data = await _unwrap<List<dynamic>>(
      _dio.get(
        '/alerts',
        queryParameters: {
          'page_size': 30,
          if (category != null && category.isNotEmpty) 'category': category,
          if (severity != null && severity.isNotEmpty) 'severity': severity,
        },
      ),
    );
    return data.cast<Map<String, dynamic>>();
  }

  Future<List<Map<String, dynamic>>> getThreats({
    String? type,
    String? severity,
    String? q,
  }) async {
    final data = await _unwrap<List<dynamic>>(
      _dio.get(
        '/threats',
        queryParameters: {
          'page_size': 40,
          if (type != null && type.isNotEmpty) 'type': type,
          if (severity != null && severity.isNotEmpty) 'severity': severity,
          if (q != null && q.isNotEmpty) 'q': q,
        },
      ),
    );
    return data.cast<Map<String, dynamic>>();
  }

  Future<Map<String, dynamic>> getNotifications() =>
      _unwrapFull(_dio.get('/notifications'));

  Future<void> markNotificationsRead({String? id}) async {
    await _unwrap<dynamic>(
      _dio.post(
        '/notifications/read',
        queryParameters: {'id': ?id},
      ),
    );
  }

  Future<Map<String, dynamic>> getNotificationPreferences() =>
      _unwrap<Map<String, dynamic>>(_dio.get('/notifications/preferences'));

  Future<Map<String, dynamic>> setNotificationPreferences(
    Map<String, dynamic> prefs,
  ) =>
      _unwrap<Map<String, dynamic>>(
        _dio.put('/notifications/preferences', data: prefs),
      );

  // --- Academy & Assistant ---
  Future<List<Map<String, dynamic>>> getCourses() async {
    final data = await _unwrap<List<dynamic>>(_dio.get('/courses'));
    return data.cast<Map<String, dynamic>>();
  }

  Future<Map<String, dynamic>> getCourse(String courseId) =>
      _unwrap<Map<String, dynamic>>(_dio.get('/courses/$courseId'));

  Future<Map<String, dynamic>> completeLesson(String lessonId) =>
      _unwrap<Map<String, dynamic>>(_dio.post('/lessons/$lessonId/complete'));

  Future<Map<String, dynamic>> submitQuiz({
    required String quizId,
    required Map<String, int> answers,
  }) =>
      _unwrap<Map<String, dynamic>>(
        _dio.post(
          '/quizzes/submit',
          data: {'quiz_id': quizId, 'answers': answers},
        ),
      );

  Future<Map<String, dynamic>> getAcademyProgress() =>
      _unwrap<Map<String, dynamic>>(_dio.get('/academy/me'));

  Future<Map<String, dynamic>> getTodayTip() =>
      _unwrap<Map<String, dynamic>>(_dio.get('/tips/today'));

  Future<Map<String, dynamic>> chatAssistant({
    required List<Map<String, String>> messages,
    required String locale,
    required bool allowExternalAi,
  }) =>
      _unwrap<Map<String, dynamic>>(
        _dio.post(
          '/assistant/chat',
          data: {
            'messages': messages,
            'locale': locale,
            'allow_external_ai': allowExternalAi,
          },
        ),
      );

  // --- Emergency ---
  Future<List<Map<String, dynamic>>> getEmergencyContacts() async {
    final data = await _unwrap<List<dynamic>>(_dio.get('/emergency/contacts'));
    return data.cast<Map<String, dynamic>>();
  }

  Future<List<Map<String, dynamic>>> getEmergencyGuides() async {
    final data = await _unwrap<List<dynamic>>(_dio.get('/emergency/guides'));
    return data.cast<Map<String, dynamic>>();
  }
}
