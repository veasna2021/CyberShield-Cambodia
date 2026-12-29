import 'package:unorm_dart/unorm_dart.dart' as unorm;

import 'security_knowledge.dart';

class ScamRulesEngine {
  ScamRulesEngine(this.knowledge);

  final SecurityKnowledge knowledge;

  static final RegExp _invisible = RegExp(r'[\u200b\u200c\u200d\u2060\ufeff\u00ad]');
  static final RegExp _spaces = RegExp(r'[ \t\u00a0]+');

  static String normalize(String text) {
    final nfkc = unorm.nfkc(text);
    return nfkc.replaceAll(_invisible, '').replaceAll(_spaces, ' ');
  }

  List<Map<String, dynamic>> matchRules(String text) {
    final normalized = normalize(text);
    final hits = <Map<String, dynamic>>[];

    for (final rule in knowledge.rules) {
      var subject = normalized;
      final negation = rule['negation'] as String?;
      if (negation != null && negation.isNotEmpty) {
        final negRe = RegExp(negation, caseSensitive: false, unicode: true);
        subject = subject.replaceAll(negRe, ' ');
      }

      final groups = (rule['groups'] as List).cast<List<dynamic>>();
      final evidence = <String>[];
      var allMatched = true;

      for (final group in groups) {
        RegExpMatch? match;
        for (final pat in group.cast<String>()) {
          final re = RegExp(pat, caseSensitive: false, unicode: true);
          match = re.firstMatch(subject);
          if (match != null) break;
        }
        if (match == null) {
          allMatched = false;
          break;
        }
        evidence.add(match.group(0)!.trim());
      }

      if (allMatched) {
        final ev = redactSensitive(evidence.join(' … '));
        final clipped = ev.length > 160 ? ev.substring(0, 160) : ev;
        hits.add({
          ...knowledge.finding(
            rule['code'] as String,
            evidence: clipped,
            weight: rule['weight'] as int,
            text: rule,
          ),
          'category': rule['category'],
        });
      }
    }
    return hits;
  }

  static int ruleScore(List<Map<String, dynamic>> hits) {
    return SecurityKnowledge.combine(hits.map((h) => h['weight'] as int));
  }

  static String mainCategory(List<Map<String, dynamic>> hits) {
    if (hits.isEmpty) return 'none';
    hits.sort((a, b) => (b['weight'] as int).compareTo(a['weight'] as int));
    return hits.first['category'] as String;
  }
}
