import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

const String kSecurityDataAsset =
    'packages/cybershield_shared/security_data.json';

class SecurityKnowledge {
  SecurityKnowledge(this.raw);

  final Map<String, dynamic> raw;

  static SecurityKnowledge? _cached;

  static Future<SecurityKnowledge> load() async {
    if (_cached != null) return _cached!;
    final text = await rootBundle.loadString(kSecurityDataAsset);
    _cached = SecurityKnowledge(jsonDecode(text) as Map<String, dynamic>);
    return _cached!;
  }

  static SecurityKnowledge fromJsonString(String text) {
    return SecurityKnowledge(jsonDecode(text) as Map<String, dynamic>);
  }

  List<Map<String, dynamic>> get rules =>
      (raw['rules'] as List).cast<Map<String, dynamic>>();

  Map<String, dynamic> get findings => raw['findings'] as Map<String, dynamic>;

  Map<String, dynamic> get recommendations =>
      raw['recommendations'] as Map<String, dynamic>;

  Map<String, dynamic> get summaries =>
      raw['summaries'] as Map<String, dynamic>;

  Map<String, dynamic> get limitations =>
      raw['limitations'] as Map<String, dynamic>;

  List<Map<String, dynamic>> get brands =>
      (raw['brands'] as List).cast<Map<String, dynamic>>();

  List<String> get shorteners => (raw['shorteners'] as List).cast<String>();

  List<String> get suspiciousTlds =>
      (raw['suspicious_tlds'] as List).cast<String>();

  List<String> get credentialWords =>
      (raw['credential_words'] as List).cast<String>();

  List<String> get loginQrPrefixes =>
      (raw['login_qr_prefixes'] as List).cast<String>();

  List<String> get appLinkSchemes =>
      (raw['app_link_schemes'] as List).cast<String>();

  List<String> get multiSuffixes =>
      (raw['multi_suffixes'] as List).cast<String>();

  Map<String, dynamic> finding(
    String code, {
    String? evidence,
    int? weight,
    Map<String, dynamic>? text,
  }) {
    final base = text ?? (findings[code] as Map<String, dynamic>);
    return {
      'code': code,
      'weight': weight ?? (base['weight'] as int),
      'title': base['title'],
      'detail': base['detail'],
      'evidence': evidence,
    };
  }

  static String levelFor(int? score) {
    if (score == null) return 'unknown';
    if (score >= 75) return 'critical';
    if (score >= 50) return 'high';
    if (score >= 25) return 'suspicious';
    return 'low';
  }

  /// Noisy-OR combination: matches backend/app/services/knowledge.py exactly.
  static int combine(Iterable<int> weights) {
    var remaining = 1.0;
    for (final w in weights) {
      final clamped = w < 0 ? 0 : (w > 100 ? 100 : w);
      remaining *= 1 - clamped / 100.0;
    }
    return (100 * (1 - remaining)).round();
  }

  Map<String, dynamic> outcome({
    required String kind,
    required int? score,
    required String confidence,
    required String category,
    required List<Map<String, dynamic>> findingList,
    required Map<String, dynamic> data,
    List<Map<String, dynamic>>? sources,
    bool offline = true,
  }) {
    final level = levelFor(score);
    final sorted = List<Map<String, dynamic>>.from(findingList)
      ..sort((a, b) => (b['weight'] as int).compareTo(a['weight'] as int));
    final lims = <Map<String, dynamic>>[
      if (offline) limitations['offline'] as Map<String, dynamic>,
      limitations['heuristic'] as Map<String, dynamic>,
    ];
    return {
      'id': 'offline-${DateTime.now().microsecondsSinceEpoch}',
      'kind': kind,
      'status': 'completed',
      'analyzed_at': DateTime.now().toUtc().toIso8601String(),
      'offline': offline,
      'risk_level': level,
      'risk_score': score,
      'confidence': confidence,
      'category': category,
      'summary': summaries[level],
      'findings': sorted,
      'recommendations': recommendations[level],
      'limitations': lims,
      'data': data,
      'sources': sources ?? <Map<String, dynamic>>[],
      'ai': {
        'used': false,
        'provider': null,
        'model': null,
        'explanation': null,
      },
    };
  }
}

final RegExp _urlRe = RegExp(r'\b(?:https?|hxxps?)://\S+', caseSensitive: false);
final List<(RegExp, String)> _redactPatterns = [
  (RegExp(r'[\w.+-]+@[\w-]+\.[\w.-]+'), '[EMAIL]'),
  (RegExp(r'\b(?:\d[ -]?){13,19}\b'), '[CARD_OR_ACCOUNT]'),
  (RegExp(r'(?:\+?855|\b0)[ -]?\d{2}[ -]?\d{3}[ -]?\d{3,4}\b'), '[PHONE]'),
  (
    RegExp(
      r'\b(password|passcode|pin|otp|code|cvv|លេខកូដ|កូដ|លេខសម្ងាត់|ពាក្យសម្ងាត់)(\s*(?:is|:|=|គឺ)\s*)\S+',
      caseSensitive: false,
      unicode: true,
    ),
    r'$1$2[SECRET]',
  ),
  (RegExp(r'\b\d{9,}\b'), '[NUMBER]'),
  (
    RegExp(r'\b\d{4,8}\b(?!\s*(?:\$|usd|riel|khr|%|៛))', caseSensitive: false),
    '[CODE]',
  ),
];

const Map<String, String> _khmerDigits = {
  '០': '0',
  '១': '1',
  '២': '2',
  '៣': '3',
  '៤': '4',
  '៥': '5',
  '៦': '6',
  '៧': '7',
  '៨': '8',
  '៩': '9',
};

String redactSensitive(String text) {
  final translated = text.split('').map((c) => _khmerDigits[c] ?? c).join();
  final urls = <String>[];
  var out = translated.replaceAllMapped(_urlRe, (m) {
    final clean = m.group(0)!.split(RegExp(r'[?#]')).first;
    urls.add(clean);
    return '\x00${String.fromCharCode(0xE000 + urls.length - 1)}\x00';
  });
  for (final (pattern, repl) in _redactPatterns) {
    if (repl.contains(r'$1')) {
      out = out.replaceAllMapped(
        pattern,
        (m) => '${m.group(1)}${m.group(2)}[SECRET]',
      );
    } else {
      out = out.replaceAll(pattern, repl);
    }
  }
  for (var i = 0; i < urls.length; i++) {
    out = out.replaceAll(
      '\x00${String.fromCharCode(0xE000 + i)}\x00',
      urls[i],
    );
  }
  return out;
}

String defangUrl(String url) {
  final out = url.replaceFirstMapped(
    RegExp(r'^http', caseSensitive: false),
    (m) => 'hxxp',
  );
  final sepIdx = out.indexOf('://');
  final String head;
  final String sep;
  final String tail;
  if (sepIdx == -1) {
    head = '';
    sep = '';
    tail = out;
  } else {
    head = out.substring(0, sepIdx);
    sep = '://';
    tail = out.substring(sepIdx + 3);
  }
  final slashIdx = tail.indexOf('/');
  if (slashIdx == -1) {
    return '$head$sep${tail.replaceAll('.', '[.]')}';
  }
  final host = tail.substring(0, slashIdx);
  final path = tail.substring(slashIdx);
  return '$head$sep${host.replaceAll('.', '[.]')}$path';
}
