import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:cybershield_mobile/core/offline/offline_scanner.dart';
import 'package:cybershield_mobile/core/offline/qr_parser_engine.dart';
import 'package:cybershield_mobile/core/offline/scam_rules_engine.dart';
import 'package:cybershield_mobile/core/offline/security_knowledge.dart';
import 'package:cybershield_mobile/core/offline/url_analysis_engine.dart';

String _tlv(String tag, String value) =>
    '$tag${value.runes.length.toString().padLeft(2, '0')}$value';

String _khqr({
  String name = 'SOK SHOP',
  String? amount = '10.00',
  String currency = '840',
  String account = 'sok_shop@bank',
}) {
  final body = '${_tlv('00', '01')}'
      '${_tlv('01', '12')}'
      '${_tlv('29', _tlv('00', account))}'
      '${_tlv('52', '5999')}'
      '${_tlv('53', currency)}'
      '${amount != null ? _tlv('54', amount) : ''}'
      '${_tlv('58', 'KH')}'
      '${_tlv('59', name)}'
      '${_tlv('60', 'Phnom Penh')}'
      '6304';
  return '$body${QrParserEngine.crc16(body)}';
}

void main() {
  late SecurityKnowledge knowledge;
  late ScamRulesEngine rules;
  late UrlAnalysisEngine urls;
  late OfflineScanner scanner;

  setUpAll(() {
    final jsonText = File('../shared/security_data.json').readAsStringSync();
    knowledge = SecurityKnowledge.fromJsonString(jsonText);
    rules = ScamRulesEngine(knowledge);
    urls = UrlAnalysisEngine(knowledge);
    scanner = OfflineScanner(knowledge);
  });

  group('Scam rules parity with backend/app/tests/test_engines.py', () {
    final positiveCases = <(String, String)>[
      ('Please send me the 6-digit code you just received', 'otp_request'),
      ('សូមផ្ញើលេខកូដ OTP មកខ្ញុំ', 'otp_request'),
      ('សូម\u200bផ្ញើ\u200bលេខ\u200bកូដ\u200bមក\u200bខ្ញុំ', 'otp_request'),
      ('Confirm your password to continue', 'credential_request'),
      ('ABA: your account has been suspended', 'bank_impersonation'),
      ('គណនីធនាគាររបស់អ្នកត្រូវបានផ្អាក', 'bank_impersonation'),
      ('Transfer \$500 immediately', 'urgent_payment'),
      ('អបអរសាទរ! អ្នកបានឈ្នះទូរសព្ទថ្មី', 'fake_prize'),
      ('Hiring! Work from home, \$80 per day, no experience', 'fake_job'),
      ('ការងារនៅផ្ទះ ចំណូល \$50 ក្នុងមួយថ្ងៃ', 'fake_job'),
      ('Police notice: pay the fine or face arrest', 'fake_government'),
      ('Crypto investment, guaranteed 20% daily profit', 'investment_scam'),
      ('វិនិយោគជាមួយយើង ធានាចំណេញ', 'investment_scam'),
      ('សូមដំឡើងកម្មវិធីនេះ delivery.apk', 'install_app'),
      ('កុំប្រាប់អ្នកណាអំពីរឿងនេះ', 'secrecy'),
    ];

    for (final (text, expected) in positiveCases) {
      test('detects $expected', () {
        final codes = rules.matchRules(text).map((h) => h['code']).toSet();
        expect(codes, contains(expected));
      });
    }

    final benignCases = <String>[
      'Your OTP is 123456. Never share this code with anyone.',
      'កុំចែករំលែកលេខកូដ OTP ទៅអ្នកណាឡើយ',
      'Hi, are we still meeting for lunch tomorrow at 12?',
      'ជំរាបសួរ តើថ្ងៃស្អែកអ្នកទំនេរទេ?',
      'ABA Bank opens at 8am on Monday',
    ];

    for (final text in benignCases) {
      test('ignores benign message: $text', () {
        expect(rules.matchRules(text), isEmpty);
      });
    }
  });

  test('score bands and noisy-OR combine', () {
    expect(
      [0, 24, 25, 49, 50, 74, 75, 100, null]
          .map(SecurityKnowledge.levelFor)
          .toList(),
      [
        'low',
        'low',
        'suspicious',
        'suspicious',
        'high',
        'high',
        'critical',
        'critical',
        'unknown',
      ],
    );
    expect(SecurityKnowledge.combine([50, 50]), 75);
    expect(SecurityKnowledge.combine([]), 0);
  });

  group('URL analysis parity', () {
    final urlCases = <(String, String)>[
      ('https://ababank-verify.example.top/login', 'url_brand_impersonation'),
      ('https://www.ababank.com.secure-login.xyz/', 'url_brand_impersonation'),
      ('https://аcleda.com/', 'url_brand_impersonation'),
      ('https://www.ababank.com@evil.example.com/', 'url_userinfo'),
      ('http://203.0.113.9/', 'url_ip_host'),
      ('http://3405803785/', 'url_ip_host'),
      ('https://bit.ly/abc', 'url_shortener'),
      ('https://files.example.com/app.apk', 'url_apk_download'),
      ('hxxps://prize[.]example[.]top/', 'url_suspicious_tld'),
    ];

    for (final (url, code) in urlCases) {
      test('flags $code on $url', () {
        final codes =
            urls.parseUrl(url).findings.map((f) => f['code']).toSet();
        expect(codes, contains(code));
      });
    }

    for (final url in const [
      'https://www.ababank.com/',
      'https://t.me/somechannel',
      'https://bakong.nbc.gov.kh/',
    ]) {
      test('official site not flagged: $url', () {
        final p = urls.parseUrl(url);
        expect(p.officialBrand, isNotNull);
        expect(p.findings, isEmpty);
      });
    }

    for (final bad in const [
      '',
      'javascript:alert(1)',
      'file:///etc/passwd',
      'http://',
      'http://localhost/',
      'a b',
      'http://[bad',
      'ftp://example.com',
    ]) {
      test('rejects invalid URL: $bad', () {
        expect(() => urls.parseUrl(bad), throwsA(isA<InvalidUrlException>()));
      });
    }

    test('extractUrls skips email and filenames', () {
      final found = urls.extractUrls(
        'mail me@example.com or see hxxps://bad[.]example[.]top/x, open report.pdf និងចូល evil-site.example.xyz/a។',
      );
      expect(
        found.map((p) => p.host).toList(),
        ['bad.example.top', 'evil-site.example.xyz'],
      );
    });

    test('lookupUrl drops secrets and defangs', () {
      final p = urls.parseUrl('https://user:pw@shop.example.com/a?token=SECRET#x');
      expect(p.lookupUrl, 'https://shop.example.com/a');
      expect(defangUrl(p.lookupUrl), 'hxxps://shop[.]example[.]com/a');
    });

    test('unknown URL returns unknown, never safe, and is labeled offline', () {
      final res = scanner.analyzeUrl('https://unknown-site-12345.example.org/');
      expect(res['risk_level'], 'unknown');
      expect(res['risk_score'], isNull);
      expect(res['offline'], isTrue);
    });
  });

  group('QR / KHQR parity', () {
    test('CRC-16 reference vector', () {
      expect(QrParserEngine.crc16('123456789'), '29B1');
    });

    test('valid KHQR USD and KHR', () {
      final r = QrParserEngine.parsePayment(_khqr());
      expect(r['format_valid'], isTrue);
      expect(r['checksum_valid'], isTrue);
      expect(r['is_khqr'], isTrue);
      expect(r['merchant_name'], 'SOK SHOP');
      expect(r['currency'], 'USD');
      expect(r['amount'], '10.00');
      expect(r['merchant_verified'], isFalse);

      final rKhr = QrParserEngine.parsePayment(_khqr(currency: '116'));
      expect(rKhr['currency'], 'KHR');
    });

    test('Khmer merchant name counts Unicode characters', () {
      final r = QrParserEngine.parsePayment(_khqr(name: 'ហាងសុខ'));
      expect(r['checksum_valid'], isTrue);
      expect(r['merchant_name'], 'ហាងសុខ');
    });

    test('tampered KHQR fails checksum and invalid format fails', () {
      final tampered = _khqr().replaceFirst('10.00', '90.00');
      expect(QrParserEngine.parsePayment(tampered)['checksum_valid'], isFalse);
      expect(QrParserEngine.parsePayment('000201999')['format_valid'], isFalse);
    });

    test('offline QR detects login QR and labels offline', () {
      final res = scanner.analyzeQr('tg://login?token=abc');
      expect(res['risk_level'], 'critical');
      expect(res['offline'], isTrue);
    });
  });

  group('Redaction & offline SHA-256 file check', () {
    test('redacts email, phone, card, OTP, Khmer digits, keeps clean URL', () {
      final out = redactSensitive(
        'I am dara@example.com, 012 345 678, card 4111 1111 1111 1111, OTP: 482913, see https://x.example.top/a?t=99 now',
      );
      for (final secret in const ['dara@', '345 678', '4111', '482913', 't=99']) {
        expect(out, isNot(contains(secret)));
      }
      expect(out, contains('https://x.example.top/a'));
      final kmOut = redactSensitive('លេខកូដ គឺ ៤៨២៩១៣');
      expect(kmOut, isNot(contains('៤៨២៩១៣')));
      expect(kmOut, isNot(contains('482913')));
    });

    test('computes SHA-256 and flags APK & double extension offline', () {
      final res = scanner.analyzeFileOffline(
        'invoice.pdf.apk',
        utf8.encode('test-payload'),
      );
      expect(res['offline'], isTrue);
      expect(
        (res['data'] as Map<String, dynamic>)['sha256'],
        OfflineScanner.computeSha256(utf8.encode('test-payload')),
      );
      final codes = (res['findings'] as List)
          .cast<Map<String, dynamic>>()
          .map((f) => f['code'])
          .toSet();
      expect(codes, containsAll(['file_apk', 'file_double_extension']));
    });
  });
}
