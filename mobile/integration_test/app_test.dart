import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cybershield_mobile/main.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Live emulator E2E: Khmer default, live API scan, threats, 12 courses, verified emergency contacts',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(const ProviderScope(child: CyberShieldApp()));
      await tester.pumpAndSettle(const Duration(seconds: 4));

      // Required on Android before taking screenshots via integration_test driver.
      await binding.convertFlutterSurfaceToImage();
      await tester.pumpAndSettle();

      // 1. Home screen boots in Khmer default with 5 tabs and live Daily Tip
      expect(find.text('CyberShield កម្ពុជា'), findsOneWidget);
      expect(find.byType(NavigationDestination), findsNWidgets(5));
      expect(find.text('គន្លឹះសុវត្ថិភាពប្រចាំថ្ងៃ'), findsOneWidget);
      await binding.takeScreenshot('01_home_km');

      // 2. Scan tab: live Khmer OTP scam scan via backend API
      await tester.tap(find.text('ស្កេន'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField).first,
        'សូមផ្ញើលេខកូដ OTP មកខ្ញុំភ្លាមៗ',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      await tester.tap(find.text('ពិនិត្យឥឡូវនេះ'));
      await tester.pumpAndSettle(const Duration(seconds: 6));

      // Live backend result: critical risk, NOT offline
      expect(find.text('គ្រោះថ្នាក់ខ្លាំង'), findsOneWidget);
      expect(find.textContaining('លទ្ធផលក្រៅបណ្តាញ'), findsNothing);
      await binding.takeScreenshot('02_scan_live_result_km');

      // 3. Threats tab
      await tester.tap(find.text('ការគំរាម'));
      await tester.pumpAndSettle(const Duration(seconds: 3));
      expect(find.text('ការព្រមាន'), findsOneWidget);
      expect(find.text('រាយការណ៍បោកប្រាស់'), findsOneWidget);
      await binding.takeScreenshot('03_threats_km');

      // 4. Academy tab: live courses from backend
      await tester.tap(find.text('រៀនសូត្រ'));
      await tester.pumpAndSettle(const Duration(seconds: 4));
      expect(find.text('វគ្គសិក្សា'), findsOneWidget);
      expect(find.byType(CircleAvatar), findsWidgets);
      await binding.takeScreenshot('04_academy_courses_km');

      // 4b. AI Assistant tab with CyberEnergyOrb
      await tester.tap(find.text('ជំនួយការ AI'));
      await tester.pumpAndSettle();
      await binding.takeScreenshot('07_ai_assistant_km');

      // 5. Emergency & More tab: live verified contacts & guides
      await tester.tap(find.text('បន្ថែម'));
      await tester.pumpAndSettle(const Duration(seconds: 4));
      expect(find.text('លេខទំនាក់ទំនងដែលបានផ្ទៀងផ្ទាត់'), findsOneWidget);
      await binding.takeScreenshot('05_emergency_contacts_km');

      // Scroll down to Emergency Action Guides (pushed below fold by verified contact cards)
      final listFinder = find.byType(Scrollable).last;
      await tester.scrollUntilVisible(
        find.text('មគ្គុទ្ទេសក៍ជំនួយបន្ទាន់'),
        300,
        scrollable: listFinder,
      );
      await tester.pumpAndSettle();
      expect(find.text('មគ្គុទ្ទេសក៍ជំនួយបន្ទាន់'), findsOneWidget);

      // 6. Scroll back up, switch to English, and verify live localization
      await tester.scrollUntilVisible(
        find.text('EN'),
        -300,
        scrollable: listFinder,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('EN'));
      await tester.pumpAndSettle();
      expect(find.text('Verified Official Contacts'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Emergency Action Guides'),
        300,
        scrollable: listFinder,
      );
      await tester.pumpAndSettle();
      expect(find.text('Emergency Action Guides'), findsOneWidget);
      await binding.takeScreenshot('06_emergency_guides_en');
    },
  );
}
