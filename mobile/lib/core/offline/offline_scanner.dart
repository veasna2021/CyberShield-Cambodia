import 'package:crypto/crypto.dart';

import 'qr_parser_engine.dart';
import 'scam_rules_engine.dart';
import 'security_knowledge.dart';
import 'url_analysis_engine.dart';

class OfflineScanner {
  OfflineScanner(this.knowledge)
      : rules = ScamRulesEngine(knowledge),
        urls = UrlAnalysisEngine(knowledge);

  final SecurityKnowledge knowledge;
  final ScamRulesEngine rules;
  final UrlAnalysisEngine urls;

  static const Set<String> _execExts = {
    'exe',
    'dll',
    'scr',
    'bat',
    'cmd',
    'ps1',
    'vbs',
    'js',
    'hta',
    'msi',
    'sh',
  };

  Map<String, dynamic> analyzeMessage(String text) {
    final hits = rules.matchRules(text);
    final extracted = urls.extractUrls(ScamRulesEngine.normalize(text));
    final assessedUrls = extracted.map(urls.assessOffline).toList();

    final findings = hits
        .map((h) => Map<String, dynamic>.from(h)..remove('category'))
        .toList();

    Map<String, dynamic>? worst;
    for (final u in assessedUrls) {
      final score = (u['risk_score'] as int?) ?? 0;
      if (worst == null || score > ((worst['risk_score'] as int?) ?? 0)) {
        worst = u;
      }
    }

    if (worst != null) {
      final defanged = (worst['data'] as Map<String, dynamic>)['defanged_url'];
      for (final f in (worst['findings'] as List).cast<Map<String, dynamic>>()) {
        findings.add({...f, 'evidence': f['evidence'] ?? defanged});
      }
    }

    final weights = <int>[
      ...hits.map((h) => h['weight'] as int),
      if (worst != null && (worst['risk_score'] as int?) != null)
        worst['risk_score'] as int,
    ];
    int? base = weights.isNotEmpty ? SecurityKnowledge.combine(weights) : null;
    var category = ScamRulesEngine.mainCategory(hits);
    final confidence = hits.length >= 2 || (base ?? 0) >= 75
        ? 'high'
        : (hits.isNotEmpty || base != null ? 'medium' : 'low');

    if (base == null && text.trim().length >= 20 && assessedUrls.isEmpty) {
      base = 5;
    }
    if (category == 'none' && worst != null && ((worst['risk_score'] as int?) ?? 0) >= 25) {
      category = 'phishing';
    }

    return knowledge.outcome(
      kind: 'message',
      score: base,
      confidence: confidence,
      category: category,
      findingList: findings,
      data: {
        'urls': assessedUrls
            .map(
              (u) => {
                'defanged_url':
                    (u['data'] as Map<String, dynamic>)['defanged_url'],
                'risk_level': u['risk_level'],
                'risk_score': u['risk_score'],
              },
            )
            .toList(),
      },
      sources: [
        {
          'name': 'Offline scam rules',
          'status': hits.isNotEmpty ? 'match' : 'no_match',
          'detail': 'Local rule engine',
        },
      ],
      offline: true,
    );
  }

  Map<String, dynamic> analyzeUrl(String rawUrl) {
    final parsed = urls.parseUrl(rawUrl);
    return urls.assessOffline(parsed);
  }

  Map<String, dynamic> analyzeQr(String payload) {
    final text = payload.trim();
    final lower = text.toLowerCase();

    if (QrParserEngine.looksLikeEmv(text)) {
      return QrParserEngine.assessPaymentOffline(knowledge, text);
    }
    if (knowledge.loginQrPrefixes.any((p) => lower.startsWith(p))) {
      return knowledge.outcome(
        kind: 'qr',
        score: 85,
        confidence: 'high',
        category: 'social_engineering',
        findingList: [knowledge.finding('qr_login_token')],
        data: {'payload_type': 'login'},
        offline: true,
      );
    }
    final scheme = lower.contains(':') ? lower.split(':').first : '';
    if (const {'javascript', 'data', 'vbscript', 'file'}.contains(scheme)) {
      return knowledge.outcome(
        kind: 'qr',
        score: 70,
        confidence: 'high',
        category: 'phishing',
        findingList: [knowledge.finding('url_dangerous_scheme', evidence: scheme)],
        data: {'payload_type': 'script'},
        offline: true,
      );
    }
    if (knowledge.appLinkSchemes.contains(scheme)) {
      return knowledge.outcome(
        kind: 'qr',
        score: 45,
        confidence: 'medium',
        category: 'malicious_app',
        findingList: [knowledge.finding('qr_app_link', evidence: scheme)],
        data: {'payload_type': 'app_link'},
        offline: true,
      );
    }
    try {
      final p = urls.parseUrl(text);
      final res = urls.assessOffline(p);
      return {
        ...res,
        'kind': 'qr',
        'data': {...(res['data'] as Map<String, dynamic>), 'payload_type': 'url'},
      };
    } on InvalidUrlException {
      // fall through
    }

    final kind = lower.startsWith('wifi:')
        ? 'wifi'
        : (lower.startsWith('begin:vcard') || lower.startsWith('mecard:')
            ? 'contact'
            : 'text');

    if (kind == 'text' && text.length >= 20) {
      final res = analyzeMessage(text);
      return {
        ...res,
        'kind': 'qr',
        'data': {
          ...(res['data'] as Map<String, dynamic>),
          'payload_type': 'text',
        },
      };
    }
    return knowledge.outcome(
      kind: 'qr',
      score: null,
      confidence: 'low',
      category: 'none',
      findingList: [],
      data: {'payload_type': kind},
      offline: true,
    );
  }

  static String computeSha256(List<int> bytes) {
    return sha256.convert(bytes).toString();
  }

  String _detectMagicType(List<int> bytes) {
    if (bytes.length >= 2 && bytes[0] == 0x4D && bytes[1] == 0x5A) return 'pe';
    if (bytes.length >= 4 &&
        bytes[0] == 0x7F &&
        bytes[1] == 0x45 &&
        bytes[2] == 0x4C &&
        bytes[3] == 0x46) {
      return 'elf';
    }
    if (bytes.length >= 4 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return 'png';
    }
    if (bytes.length >= 3 &&
        bytes[0] == 0xFF &&
        bytes[1] == 0xD8 &&
        bytes[2] == 0xFF) {
      return 'jpeg';
    }
    if (bytes.length >= 5 &&
        bytes[0] == 0x25 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x44 &&
        bytes[3] == 0x46 &&
        bytes[4] == 0x2D) {
      return 'pdf';
    }
    if (bytes.length >= 4 && bytes[0] == 0x50 && bytes[1] == 0x4B) return 'zip';
    return 'unknown';
  }

  Map<String, dynamic> analyzeFileOffline(String filename, List<int> bytes) {
    final hash = computeSha256(bytes);
    final lower = filename.toLowerCase();
    final findings = <Map<String, dynamic>>[];

    final parts = lower.split('.');
    final ext = parts.length >= 2 ? parts.last : '';
    final detected = _detectMagicType(bytes);

    if (parts.length >= 3 &&
        const {'apk', 'xapk', ..._execExts}.contains(ext)) {
      findings.add(knowledge.finding('file_double_extension', evidence: filename));
    }
    if ((detected == 'pe' || detected == 'elf') &&
        ext.isNotEmpty &&
        !const {'exe', 'dll', 'msi', 'com', 'scr', 'bin', 'so'}.contains(ext)) {
      findings.add(
        knowledge.finding('file_type_mismatch', evidence: '.$ext -> $detected'),
      );
    }
    if (lower.endsWith('.apk') || lower.endsWith('.xapk')) {
      findings.add(knowledge.finding('file_apk', evidence: filename));
    } else if ((ext.isNotEmpty && _execExts.contains(ext)) ||
        detected == 'pe' ||
        detected == 'elf') {
      findings.add(
        knowledge.finding(
          'file_executable',
          evidence: ext.isNotEmpty ? ext : detected,
        ),
      );
    }

    final int? score = findings.isNotEmpty
        ? SecurityKnowledge.combine(findings.map((f) => f['weight'] as int))
        : null;

    return knowledge.outcome(
      kind: 'file',
      score: score,
      confidence: findings.isNotEmpty ? 'medium' : 'low',
      category: (score ?? 0) >= 50 ? 'malicious_app' : 'none',
      findingList: findings,
      data: {
        'filename': filename,
        'size': bytes.length,
        'sha256': hash,
        'uploaded': false,
      },
      sources: [
        {
          'name': 'Offline SHA-256 & filename check',
          'status': 'offline_only',
          'detail': 'ClamAV and threat lists require connectivity',
        },
      ],
      offline: true,
    );
  }
}
