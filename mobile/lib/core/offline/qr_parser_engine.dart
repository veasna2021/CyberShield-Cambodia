import 'dart:convert';

import 'security_knowledge.dart';

class QrFormatError implements Exception {
  QrFormatError(this.message);
  final String message;
}

class QrParserEngine {
  static const Map<String, String> currencies = {'840': 'USD', '116': 'KHR'};

  /// CRC-16/CCITT-FALSE over UTF-8 bytes. Matches Python qr_parser.crc16.
  static String crc16(String data) {
    var crc = 0xFFFF;
    for (final byte in utf8.encode(data)) {
      crc ^= byte << 8;
      for (var i = 0; i < 8; i++) {
        crc = (crc & 0x8000) != 0
            ? ((crc << 1) ^ 0x1021) & 0xFFFF
            : (crc << 1) & 0xFFFF;
      }
    }
    return crc.toRadixString(16).toUpperCase().padLeft(4, '0');
  }

  /// Parses EMVCo TLV using Unicode code units / characters (runes) so Khmer
  /// merchant names count characters identically to Python `len(value)`.
  static Map<String, String> parseTlv(String data) {
    final chars = data.runes.map((r) => String.fromCharCode(r)).toList();
    final out = <String, String>{};
    var i = 0;
    while (i < chars.length) {
      if (i + 4 > chars.length) throw QrFormatError('malformed field');
      final tag = chars.sublist(i, i + 2).join();
      final lenStr = chars.sublist(i + 2, i + 4).join();
      if (!RegExp(r'^[0-9]{2}$').hasMatch(tag) ||
          !RegExp(r'^[0-9]{2}$').hasMatch(lenStr)) {
        throw QrFormatError('malformed field');
      }
      final length = int.parse(lenStr);
      if (i + 4 + length > chars.length || out.containsKey(tag)) {
        throw QrFormatError('malformed field');
      }
      out[tag] = chars.sublist(i + 4, i + 4 + length).join();
      i += 4 + length;
    }
    return out;
  }

  static bool looksLikeEmv(String payload) => payload.startsWith('000201');

  static Map<String, dynamic> parsePayment(String payload) {
    Map<String, String> tags;
    try {
      tags = parseTlv(payload);
    } on QrFormatError {
      return {
        'format_valid': false,
        'checksum_valid': false,
        'errors': ['malformed'],
        'is_khqr': false,
      };
    }

    const requiredTags = {
      '52': 'merchant_category',
      '53': 'currency',
      '58': 'country',
      '59': 'merchant_name',
      '60': 'merchant_city',
      '63': 'checksum',
    };
    final errors = <String>[
      for (final e in requiredTags.entries)
        if (!tags.containsKey(e.key)) e.value,
    ];

    final checksum = tags['63'] ?? '';
    final checksumValid = payload.length >= 8 &&
        payload.substring(payload.length - 8, payload.length - 4) == '6304' &&
        crc16(payload.substring(0, payload.length - 4)) ==
            checksum.toUpperCase();

    Map<String, dynamic>? account;
    String? scheme;
    for (final tag in const ['29', '30']) {
      if (tags.containsKey(tag)) {
        try {
          final sub = parseTlv(tags[tag]!);
          if ((sub['00'] ?? '').contains('@')) {
            scheme = tag == '29' ? 'khqr_individual' : 'khqr_merchant';
            account = {
              'bakong_account': sub['00'],
              'merchant_id': sub['01'],
              'acquiring_bank': sub['02'],
            };
          }
        } on QrFormatError {
          errors.add('account');
        }
      }
    }

    var hasAccountTag = false;
    for (var i = 2; i < 52; i++) {
      if (tags.containsKey(i.toString().padLeft(2, '0'))) {
        hasAccountTag = true;
        break;
      }
    }
    if (!hasAccountTag) errors.add('account');

    String? amount = tags['54'];
    if (amount != null && !RegExp(r'^\d{1,13}(\.\d{0,2})?$').hasMatch(amount)) {
      errors.add('amount');
      amount = null;
    }

    var expired = false;
    if (tags.containsKey('99')) {
      try {
        final exp = parseTlv(tags['99']!)['01'];
        if (exp != null && exp.isNotEmpty) {
          final ms = int.parse(exp);
          expired = ms < DateTime.now().toUtc().millisecondsSinceEpoch;
        }
      } catch (_) {
        // ignore
      }
    }

    final method = tags['01'];
    final curCode = tags['53'] ?? '';
    return {
      'format_valid': errors.isEmpty,
      'checksum_valid': checksumValid,
      'errors': errors,
      'is_khqr': scheme != null,
      'scheme': scheme ?? 'emvco',
      'merchant_name': tags['59'],
      'merchant_city': tags['60'],
      'country': tags['58'],
      'currency': currencies[curCode] ?? (curCode.isEmpty ? null : curCode),
      'amount': amount,
      'qr_type': method == '12' ? 'dynamic' : 'static',
      'account': account,
      'expired': expired,
      'merchant_verified': false,
    };
  }

  static Map<String, dynamic> assessPaymentOffline(
    SecurityKnowledge knowledge,
    String payload,
  ) {
    final info = parsePayment(payload);
    final findings = <Map<String, dynamic>>[];
    if (info['checksum_valid'] != true) {
      findings.add(knowledge.finding('qr_crc_invalid'));
    }
    if (info['format_valid'] != true) {
      findings.add(
        knowledge.finding(
          'qr_format_invalid',
          evidence: (info['errors'] as List).join(', '),
        ),
      );
    }
    if (info['expired'] == true) {
      findings.add(knowledge.finding('qr_expired'));
    }
    if (findings.isEmpty) {
      findings.add(
        knowledge.finding(
          'qr_payment_unverified',
          evidence: info['merchant_name'] as String?,
        ),
      );
    }
    return knowledge.outcome(
      kind: 'qr',
      score: SecurityKnowledge.combine(
        findings.map((f) => f['weight'] as int),
      ),
      confidence: 'medium',
      category: 'none',
      findingList: findings,
      data: {'payload_type': 'payment', 'payment': info},
      sources: [
        {
          'name': 'Offline EMVCo/KHQR parser',
          'status': 'ok',
          'detail': 'Structure verified locally',
        },
      ],
      offline: true,
    );
  }
}
