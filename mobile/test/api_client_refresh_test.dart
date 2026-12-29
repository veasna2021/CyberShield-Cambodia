import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:cybershield_mobile/core/network/api_client.dart';
import 'package:cybershield_mobile/core/storage/secure_token_store.dart';

class _InMemoryStore extends SecureTokenStore {
  _InMemoryStore({this.access, this.refresh});

  String? access;
  String? refresh;

  @override
  Future<String?> getAccessToken() async => access;

  @override
  Future<String?> getRefreshToken() async => refresh;

  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    access = accessToken;
    refresh = refreshToken;
  }

  @override
  Future<void> clearTokens() async {
    access = null;
    refresh = null;
  }
}

void main() {
  test('ApiClient serializes parallel 401 refreshes into a single /auth/refresh call',
      () async {
    var refreshCalls = 0;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      if (req.uri.path == '/api/v1/auth/refresh') {
        refreshCalls += 1;
        await Future<void>.delayed(const Duration(milliseconds: 50));
        req.response.headers.contentType = ContentType.json;
        req.response.write(
          jsonEncode({
            'data': {
              'access_token': 'fresh-access',
              'refresh_token': 'fresh-refresh',
              'token_type': 'bearer',
              'expires_in': 900,
            },
          }),
        );
        await req.response.close();
        return;
      }

      final auth = req.headers.value('authorization');
      if (auth != 'Bearer fresh-access') {
        req.response.statusCode = 401;
        req.response.headers.contentType = ContentType.json;
        req.response.write(
          jsonEncode({
            'error': {'code': 'invalid_token', 'message': 'Expired'},
          }),
        );
        await req.response.close();
        return;
      }

      req.response.headers.contentType = ContentType.json;
      req.response.write(
        jsonEncode({
          'data': {'id': 'u1', 'email': 'test@example.com'},
        }),
      );
      await req.response.close();
    });

    try {
      final store = _InMemoryStore(access: 'expired', refresh: 'single-use-1');
      final api = ApiClient(
        tokenStore: store,
        baseUrl: 'http://127.0.0.1:${server.port}/api/v1',
      );

      final results = await Future.wait([
        api.getMe(),
        api.getMe(),
        api.getMe(),
      ]);

      expect(refreshCalls, 1);
      expect(store.access, 'fresh-access');
      expect(store.refresh, 'fresh-refresh');
      for (final r in results) {
        expect(r['email'], 'test@example.com');
      }
    } finally {
      await server.close(force: true);
    }
  });
}
