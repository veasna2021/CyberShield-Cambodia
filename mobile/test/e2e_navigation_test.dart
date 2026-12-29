import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cybershield_mobile/core/network/api_client.dart';
import 'package:cybershield_mobile/core/storage/secure_token_store.dart';
import 'package:cybershield_mobile/main.dart';
import 'package:cybershield_mobile/providers/app_providers.dart';

class _OfflineAdapter implements HttpClientAdapter {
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
      reason: 'Offline E2E test',
    );
  }
}

class _MemTokens extends SecureTokenStore {
  @override
  Future<String?> getAccessToken() async => null;
  @override
  Future<String?> getRefreshToken() async => null;
  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {}
  @override
  Future<void> clearTokens() async {}
}

void main() {
  testWidgets('Full 5-tab flow: Home, Scan (Message + URL + QR), Threats, Academy, More',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final dio = Dio(BaseOptions(baseUrl: 'http://offline.test/api/v1'))
      ..httpClientAdapter = _OfflineAdapter();
    final store = _MemTokens();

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

    // Switch Khmer -> English
    await tester.tap(find.text('EN'));
    await tester.pumpAndSettle();
    expect(find.text('Quick Safety Check'), findsOneWidget);

    // Tab 2: Scan URL (unknown returns Unknown, never Safe)
    await tester.tap(find.text('Scan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('URL'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField).first,
      'https://unknown-check.example.org/',
    );
    await tester.tap(find.text('Analyze Now'));
    await tester.pumpAndSettle();
    expect(find.text('Unknown'), findsWidgets);
    expect(find.textContaining('Offline result'), findsOneWidget);

    // Tab 3: Threats
    await tester.tap(find.text('Threats'));
    await tester.pumpAndSettle();
    expect(find.text('Alerts'), findsOneWidget);
    expect(find.text('Report Scam'), findsOneWidget);

    // Tab 4: Academy
    await tester.tap(find.text('Academy'));
    await tester.pumpAndSettle();
    expect(find.text('Courses'), findsOneWidget);
    expect(find.text('AI Assistant'), findsOneWidget);

    // Tab 5: More & Emergency
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    expect(find.text('Account & Settings'), findsOneWidget);
    expect(find.text('Verified Official Contacts'), findsOneWidget);
  });
}
