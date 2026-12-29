import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cybershield_mobile/app/router.dart';
import 'package:cybershield_mobile/core/native/share_intent_channel.dart';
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
      reason: 'Offline test',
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
  testWidgets(
    '5-step citizen flow: Share Telegram scam -> auto-analyze -> Khmer risk explanation -> one-tap prefilled Report Scam',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);

      SharedPreferences.setMockInitialValues({});
      final dio = Dio(BaseOptions(baseUrl: 'http://offline.test/api/v1'))
        ..httpClientAdapter = _OfflineAdapter();
      final store = _MemTokens();

      final container = ProviderContainer(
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
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const CyberShieldApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Step 1 & 2: Simulate "Share to CyberShield KH" from Telegram
      const suspiciousMsg =
          'សូមផ្ញើលេខកូដ OTP មកខ្ញុំភ្លាមៗ ដើម្បីផ្ទៀងផ្ទាត់គណនី https://aba-verify.top/login';
      container.read(pendingShareProvider.notifier).state = SharedPayload(
        kind: 'text',
        text: suspiciousMsg,
        source: 'telegram',
      );
      container.read(routerProvider).go('/scan');
      await tester.pumpAndSettle();

      // Step 3 & 4: Auto-analyzed without pressing Analyze, auto-scrolled to Khmer plain-language risk assessment
      expect(find.text('គ្រោះថ្នាក់ខ្លាំង'), findsOneWidget);
      expect(find.text('ការពន្យល់ងាយយល់'), findsOneWidget);

      // Step 5: One-tap "Report This Scam" switches directly to Report Scam tab with prefilled fields
      final reportBtn = find.text('រាយការណ៍ការបោកប្រាស់នេះ');
      await tester.scrollUntilVisible(
        reportBtn,
        250,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(reportBtn);
      await tester.pumpAndSettle();

      expect(
        find.textContaining('ព័ត៌មានពីការស្កេនត្រូវបានបំពេញដោយស្វ័យប្រវត្តិ'),
        findsOneWidget,
      );
      expect(find.text('Telegram Scam'), findsOneWidget);
      expect(find.textContaining('https://aba-verify.top/login'), findsWidgets);
    },
  );
}
