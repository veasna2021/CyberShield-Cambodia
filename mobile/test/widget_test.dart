import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cybershield_mobile/core/network/api_client.dart';
import 'package:cybershield_mobile/core/storage/secure_token_store.dart';
import 'package:cybershield_mobile/main.dart';
import 'package:cybershield_mobile/providers/app_providers.dart';

class _OfflineFakeAdapter implements HttpClientAdapter {
  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    throw DioException.connectionError(
      requestOptions: options,
      reason: 'Simulated offline mode in widget test',
    );
  }
}

class _MemoryTokenStore extends SecureTokenStore {
  String? _access;
  String? _refresh;

  @override
  Future<String?> getAccessToken() async => _access;

  @override
  Future<String?> getRefreshToken() async => _refresh;

  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    _access = accessToken;
    _refresh = refreshToken;
  }

  @override
  Future<void> clearTokens() async {
    _access = null;
    _refresh = null;
  }
}

void main() {
  testWidgets(
    'CyberShield app boots in Khmer default, switches to English, and runs offline scam scan',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final dio = Dio(BaseOptions(baseUrl: 'http://offline.test/api/v1'))
        ..httpClientAdapter = _OfflineFakeAdapter();
      final store = _MemoryTokenStore();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            tokenStoreProvider.overrideWithValue(store),
            apiClientProvider.overrideWithValue(
              ApiClient(
                tokenStore: store,
                baseUrl: 'http://offline.test/api/v1',
                dio: dio,
              ),
            ),
          ],
          child: const CyberShieldApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Khmer default title and 5 navigation tabs
      expect(find.text('CyberShield កម្ពុជា'), findsOneWidget);
      expect(find.byType(NavigationDestination), findsNWidgets(5));
      expect(find.text('ទំព័រដើម'), findsOneWidget);
      expect(find.text('ស្កេន'), findsOneWidget);
      expect(find.text('ការគំរាម'), findsOneWidget);
      expect(find.text('រៀនសូត្រ'), findsOneWidget);
      expect(find.text('បន្ថែម'), findsOneWidget);

      // Switch to English and verify tab labels update
      await tester.tap(find.text('EN'));
      await tester.pumpAndSettle();
      expect(find.text('CyberShield Cambodia'), findsOneWidget);
      expect(find.text('Scan'), findsOneWidget);

      // Navigate to Scan tab and run an offline scam message analysis
      await tester.tap(find.text('Scan'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField).first,
        'Please send me the 6-digit OTP code immediately',
      );
      await tester.tap(find.text('Analyze Now'));
      await tester.pumpAndSettle();

      // Result must be labeled offline and detect high/critical risk
      expect(
        find.textContaining('Offline result'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Asks for an OTP or verification code'),
        findsOneWidget,
      );
    },
  );
}
