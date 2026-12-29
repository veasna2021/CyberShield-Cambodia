import 'dart:io';

import 'punycode.dart';
import 'security_knowledge.dart';

class InvalidUrlException implements Exception {
  InvalidUrlException(this.message);
  final String message;

  @override
  String toString() => 'InvalidUrlException: $message';
}

class ParsedUrl {
  ParsedUrl({
    required this.url,
    required this.scheme,
    required this.host,
    required this.port,
    required this.path,
    required this.query,
    required this.registrable,
    required this.suffix,
    required this.isIp,
    required this.userinfo,
    required this.unicodeHost,
    required this.findings,
    this.officialBrand,
  });

  final String url;
  final String scheme;
  final String host;
  final int? port;
  final String path;
  final String query;
  final String registrable;
  final String suffix;
  final bool isIp;
  final bool userinfo;
  final String unicodeHost;
  final List<Map<String, dynamic>> findings;
  final String? officialBrand;

  String get lookupUrl {
    final portPart = port != null ? ':$port' : '';
    final hostPart = host.contains(':') ? '[$host]' : host;
    final pathPart = path.isNotEmpty ? path : '/';
    return '$scheme://$hostPart$portPart$pathPart';
  }
}

class UrlAnalysisEngine {
  UrlAnalysisEngine(this.knowledge);

  final SecurityKnowledge knowledge;

  static final RegExp _candidateRe = RegExp(
    r'''\b(?:h(?:tt|xx)ps?(?::|\[:\])//[^\s<>"'`]+|(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?(?:\.|\[\.\]|\(\.\)))+[a-z]{2,24}(?::\d{2,5})?(?:/[^\s<>"'`]*)?)''',
    caseSensitive: false,
  );

  static const Set<String> _fileTlds = {
    'apk',
    'pdf',
    'docx',
    'xlsx',
    'exe',
    'jpg',
    'png',
    'txt',
    'php',
    'html',
    'js',
    'py',
  };

  static const Map<String, String> _confusable = {
    'а': 'a',
    'е': 'e',
    'о': 'o',
    'р': 'p',
    'с': 'c',
    'у': 'y',
    'х': 'x',
    'і': 'i',
    'ј': 'j',
    'ѕ': 's',
    'ԁ': 'd',
    'ɡ': 'g',
    'ο': 'o',
    'α': 'a',
    'ν': 'v',
    '0': 'o',
    '1': 'l',
    '3': 'e',
    '4': 'a',
    '5': 's',
    '7': 't',
  };

  static String _translateConfusable(String s) {
    final buf = StringBuffer();
    for (final rune in s.runes) {
      final ch = String.fromCharCode(rune);
      buf.write(_confusable[ch] ?? ch);
    }
    return buf.toString();
  }

  static String refang(String value) {
    var v = value.trim();
    v = v.replaceAll(RegExp(r'''^[<>"']+|[<>"']+$'''), '');
    v = v.replaceFirstMapped(
      RegExp(r'^h(?:xx|tt)p(s?)\[?:\]?//', caseSensitive: false),
      (m) => 'http${m.group(1) ?? ''}://',
    );
    return v
        .replaceAll('[.]', '.')
        .replaceAll('(.)', '.')
        .replaceAll('[dot]', '.')
        .replaceAll('[:]', ':');
  }

  static String? _parseIpv4Int(String host) {
    if (!RegExp(r'^(?:0x[0-9a-f]+|\d+)$', caseSensitive: false).hasMatch(host)) {
      return null;
    }
    final int? n = host.toLowerCase().startsWith('0x')
        ? int.tryParse(host.substring(2), radix: 16)
        : int.tryParse(host);
    if (n == null || n < 0 || n > 0xFFFFFFFF) return null;
    return '${(n >> 24) & 0xFF}.${(n >> 16) & 0xFF}.${(n >> 8) & 0xFF}.${n & 0xFF}';
  }

  static bool _isDomain(String host, String domain) {
    return host == domain || host.endsWith('.$domain');
  }

  (String, String) _extractSuffix(String host) {
    final multi = knowledge.multiSuffixes;
    for (final s in multi) {
      if (host == s) return (host, s);
      if (host.endsWith('.$s')) {
        final rest = host.substring(0, host.length - s.length - 1);
        final parts = rest.split('.');
        return ('${parts.last}.$s', s);
      }
    }
    final parts = host.split('.');
    if (parts.length < 2) return (host, '');
    final tld = parts.last;
    if (!RegExp(r'^[a-z]{2,24}$|^xn--[a-z0-9-]{2,}$').hasMatch(tld)) {
      return (host, '');
    }
    return ('${parts[parts.length - 2]}.$tld', tld);
  }

  ParsedUrl parseUrl(String value) {
    var raw = refang(value);
    if (raw.isEmpty ||
        raw.length > 4096 ||
        RegExp(r'[\s\x00-\x1f]').hasMatch(raw)) {
      throw InvalidUrlException('not a valid address');
    }

    var assumed = false;
    if (!raw.contains('://')) {
      // Reject schemes like javascript:alert(1) or mailto:a@b
      if (RegExp(r'^[a-z][a-z0-9+.-]*:', caseSensitive: false).hasMatch(raw) &&
          !RegExp(r'^[a-z0-9.-]+:\d+(?:/|$)', caseSensitive: false)
              .hasMatch(raw)) {
        throw InvalidUrlException('only web addresses can be checked');
      }
      raw = 'http://$raw';
      assumed = true;
    }

    final schemeIdx = raw.indexOf('://');
    final scheme = raw.substring(0, schemeIdx).toLowerCase();
    if (scheme != 'http' && scheme != 'https') {
      throw InvalidUrlException('only web addresses can be checked');
    }

    // Manual split so we handle non-ASCII hosts (e.g., Cyrillic аcleda.com) cleanly
    final rest = raw.substring(schemeIdx + 3);
    final authEndMatch = RegExp(r'[/?#]').firstMatch(rest);
    final netloc = authEndMatch == null ? rest : rest.substring(0, authEndMatch.start);
    final tail = authEndMatch == null ? '' : rest.substring(authEndMatch.start);
    if (netloc.isEmpty) throw InvalidUrlException('not a valid address');

    final hasUserinfo = netloc.contains('@');
    final hostPort = hasUserinfo ? netloc.substring(netloc.lastIndexOf('@') + 1) : netloc;
    if (hostPort.isEmpty) throw InvalidUrlException('not a valid address');

    String rawHost;
    int? port;
    if (hostPort.startsWith('[')) {
      final close = hostPort.indexOf(']');
      if (close == -1) throw InvalidUrlException('not a valid address');
      rawHost = hostPort.substring(1, close);
      final after = hostPort.substring(close + 1);
      if (after.isNotEmpty) {
        if (!after.startsWith(':')) throw InvalidUrlException('invalid port');
        port = int.tryParse(after.substring(1));
        if (port == null || port < 1 || port > 65535) {
          throw InvalidUrlException('invalid port');
        }
      }
    } else {
      final colon = hostPort.lastIndexOf(':');
      if (colon != -1) {
        rawHost = hostPort.substring(0, colon);
        port = int.tryParse(hostPort.substring(colon + 1));
        if (port == null || port < 1 || port > 65535) {
          throw InvalidUrlException('invalid port');
        }
      } else {
        rawHost = hostPort;
      }
    }

    final hashIdx = tail.indexOf('#');
    final beforeFrag = hashIdx == -1 ? tail : tail.substring(0, hashIdx);
    final qIdx = beforeFrag.indexOf('?');
    final path = qIdx == -1 ? beforeFrag : beforeFrag.substring(0, qIdx);
    final query = qIdx == -1 ? '' : beforeFrag.substring(qIdx + 1);

    var host = rawHost.replaceAll(RegExp(r'\.+$'), '').toLowerCase();
    var isIp = false;

    final intIpv4 = _parseIpv4Int(host);
    if (intIpv4 != null) {
      host = intIpv4;
      isIp = true;
    } else {
      final parsedIp = InternetAddress.tryParse(host);
      if (parsedIp != null) {
        host = parsedIp.address;
        isIp = true;
      } else {
        String unquoted;
        try {
          unquoted = Uri.decodeComponent(host);
        } catch (_) {
          unquoted = host;
        }
        try {
          host = PunycodeCodec.toAsciiDomain(unquoted);
        } catch (_) {
          throw InvalidUrlException('not a valid domain name');
        }
        if (!host.contains('.')) {
          throw InvalidUrlException('not a valid domain name');
        }
      }
    }

    final unicodeHost = isIp ? host : PunycodeCodec.toUnicodeDomain(host);
    final (registrable, suffix) = isIp ? (host, '') : _extractSuffix(host);
    if (!isIp && suffix.isEmpty) {
      throw InvalidUrlException('not a valid domain name');
    }

    final (official, imitated) = _brand(host, unicodeHost);
    final findings = <Map<String, dynamic>>[];

    void add(String code, [String? ev]) {
      findings.add(knowledge.finding(code, evidence: ev));
    }

    if (hasUserinfo) add('url_userinfo');
    if (isIp) add('url_ip_host', host);

    if (official != null && !hasUserinfo) {
      if (path.toLowerCase().endsWith('.apk')) add('url_apk_download');
    } else {
      if (imitated != null) add('url_brand_impersonation', imitated);
      if (host.contains('xn--')) add('url_punycode', host);
      if (knowledge.shorteners.any((s) => _isDomain(host, s))) {
        add('url_shortener', host);
      }
      final tld = host.split('.').last;
      if (knowledge.suspiciousTlds.contains(tld)) {
        add('url_suspicious_tld', '.$tld');
      }
      if (scheme == 'http' && !assumed) add('url_http');

      final lowerText = '$host$path'.toLowerCase();
      for (final w in knowledge.credentialWords) {
        if (lowerText.contains(w)) {
          add('url_credential_words', w);
          break;
        }
      }
      final labels = host.split('.');
      final regLabels = registrable.split('.');
      final dashCount = '-'.allMatches(host).length;
      if (!isIp &&
          (labels.length - regLabels.length >= 3 ||
              host.length > 60 ||
              dashCount >= 4)) {
        add('url_deep_subdomain');
      }
      final pctCount = RegExp(r'%[0-9a-fA-F]{2}').allMatches('$path$query').length;
      if (pctCount > 12 || path.contains('%25')) {
        add('url_heavy_encoding');
      }
      if (path.toLowerCase().endsWith('.apk') ||
          path.toLowerCase().endsWith('.xapk')) {
        add('url_apk_download');
      }
      if (port != null && !const {80, 443, 8080, 8443}.contains(port)) {
        add('url_odd_port', port.toString());
      }
    }

    return ParsedUrl(
      url: raw,
      scheme: scheme,
      host: host,
      port: port,
      path: path,
      query: query,
      registrable: registrable,
      suffix: suffix,
      isIp: isIp,
      userinfo: hasUserinfo,
      unicodeHost: unicodeHost,
      findings: findings,
      officialBrand: official,
    );
  }

  (String?, String?) _brand(String host, String unicodeHost) {
    for (final b in knowledge.brands) {
      final domains = (b['domains'] as List).cast<String>();
      if (domains.any((d) => _isDomain(host, d))) {
        return (b['name'] as String, null);
      }
    }
    final names = <String>{unicodeHost, _translateConfusable(unicodeHost)};
    for (final b in knowledge.brands) {
      final keywords = (b['keywords'] as List).cast<String>();
      final tokens = (b['tokens'] as List).cast<String>();
      for (final name in names) {
        final splitTokens = name.split(RegExp(r'[.\-_]'));
        if (keywords.any((k) => name.contains(k)) ||
            tokens.any((t) => splitTokens.contains(t))) {
          return (null, b['name'] as String);
        }
      }
    }
    return (null, null);
  }

  List<ParsedUrl> extractUrls(String text, {int limit = 5}) {
    final found = <String, ParsedUrl>{};
    for (final m in _candidateRe.allMatches(text)) {
      if (m.start > 0 && text[m.start - 1] == '@') continue;
      final value = m
          .group(0)!
          .replaceAll(RegExp(r'''[.,;:!?)\]}។»”']+$'''), '');
      if (!value.contains('://') && !value.contains('/')) {
        final lastDot = value.lastIndexOf('.');
        if (lastDot != -1 &&
            _fileTlds.contains(value.substring(lastDot + 1).toLowerCase())) {
          continue;
        }
      }
      try {
        final p = parseUrl(value);
        found.putIfAbsent(p.lookupUrl, () => p);
        if (found.length >= limit) break;
      } on InvalidUrlException {
        continue;
      }
    }
    return found.values.toList();
  }

  Map<String, dynamic> describe(ParsedUrl p) {
    return {
      'defanged_url': defangUrl(p.lookupUrl),
      'host': p.host.replaceAll('.', '[.]'),
      'registrable_domain': p.registrable.replaceAll('.', '[.]'),
      'uses_https': p.scheme == 'https',
      'unicode_host':
          p.unicodeHost != p.host ? p.unicodeHost.replaceAll('.', '[.]') : null,
      'official_brand': p.officialBrand,
    };
  }

  Map<String, dynamic> assessOffline(ParsedUrl p) {
    int? score;
    String confidence;
    if (p.findings.isNotEmpty) {
      score = SecurityKnowledge.combine(
        p.findings.map((f) => f['weight'] as int),
      );
      confidence = score >= 50 ? 'medium' : 'low';
    } else if (p.officialBrand != null) {
      score = 0;
      confidence = 'high';
    } else {
      // Unknown URLs NEVER return "safe" — always "unknown".
      score = null;
      confidence = 'low';
    }
    final category = score != null && score >= 25 ? 'phishing' : 'none';
    return knowledge.outcome(
      kind: 'url',
      score: score,
      confidence: confidence,
      category: category,
      findingList: p.findings,
      data: describe(p),
      sources: [
        {
          'name': 'Offline URL heuristics',
          'status': p.findings.isNotEmpty ? 'warning' : 'offline_only',
          'detail': 'Threat lists unavailable offline',
        },
      ],
      offline: true,
    );
  }
}
