/// Pure-Dart RFC 3492 Punycode & basic IDNA domain conversion for offline URL analysis.
class PunycodeCodec {
  static const int _base = 36;
  static const int _tMin = 1;
  static const int _tMax = 26;
  static const int _skew = 38;
  static const int _damp = 700;
  static const int _initialBias = 72;
  static const int _initialN = 128;
  static const int _delimiter = 0x2D; // '-'

  static int _adapt(int delta, int numPoints, bool firstTime) {
    var d = firstTime ? delta ~/ _damp : delta >> 1;
    d += d ~/ numPoints;
    var k = 0;
    while (d > ((_base - _tMin) * _tMax) ~/ 2) {
      d ~/= _base - _tMin;
      k += _base;
    }
    return k + ((_base - _tMin + 1) * d) ~/ (d + _skew);
  }

  static int _encodeDigit(int d) {
    return d + 22 + 75 * (d < 26 ? 1 : 0);
  }

  static int _decodeDigit(int cp) {
    if (cp >= 0x30 && cp <= 0x39) return cp - 0x30 + 26;
    if (cp >= 0x41 && cp <= 0x5A) return cp - 0x41;
    if (cp >= 0x61 && cp <= 0x7A) return cp - 0x61;
    return _base;
  }

  static String encode(String input) {
    final codePoints = input.runes.toList();
    final output = <int>[];
    for (final cp in codePoints) {
      if (cp < 0x80) output.add(cp);
    }
    var h = output.length;
    final b = h;
    if (b > 0) output.add(_delimiter);

    var n = _initialN;
    var delta = 0;
    var bias = _initialBias;

    while (h < codePoints.length) {
      var m = 0x7FFFFFFF;
      for (final cp in codePoints) {
        if (cp >= n && cp < m) m = cp;
      }
      delta += (m - n) * (h + 1);
      n = m;
      for (final cp in codePoints) {
        if (cp < n) {
          delta++;
        } else if (cp == n) {
          var q = delta;
          for (var k = _base;; k += _base) {
            final t = k <= bias
                ? _tMin
                : (k >= bias + _tMax ? _tMax : k - bias);
            if (q < t) break;
            output.add(_encodeDigit(t + (q - t) % (_base - t)));
            q = (q - t) ~/ (_base - t);
          }
          output.add(_encodeDigit(q));
          bias = _adapt(delta, h + 1, h == b);
          delta = 0;
          h++;
        }
      }
      delta++;
      n++;
    }
    return String.fromCharCodes(output);
  }

  static String decode(String input) {
    final output = <int>[];
    final basicEnd = input.lastIndexOf('-');
    var idx = 0;
    if (basicEnd > 0) {
      for (var i = 0; i < basicEnd; i++) {
        final cp = input.codeUnitAt(i);
        if (cp >= 0x80) throw const FormatException('Invalid punycode');
        output.add(cp);
      }
      idx = basicEnd + 1;
    }

    var n = _initialN;
    var i = 0;
    var bias = _initialBias;

    while (idx < input.length) {
      final oldi = i;
      var w = 1;
      for (var k = _base;; k += _base) {
        if (idx >= input.length) throw const FormatException('Truncated');
        final digit = _decodeDigit(input.codeUnitAt(idx++));
        if (digit >= _base) throw const FormatException('Invalid digit');
        i += digit * w;
        final t = k <= bias
            ? _tMin
            : (k >= bias + _tMax ? _tMax : k - bias);
        if (digit < t) break;
        w *= _base - t;
      }
      final outLen = output.length + 1;
      bias = _adapt(i - oldi, outLen, oldi == 0);
      n += i ~/ outLen;
      i %= outLen;
      output.insert(i++, n);
    }
    return String.fromCharCodes(output);
  }

  static final RegExp _asciiLabelRe = RegExp(r'^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$');

  static String toAsciiDomain(String domain) {
    final labels = domain.toLowerCase().split('.');
    final out = <String>[];
    for (final label in labels) {
      if (label.isEmpty) throw const FormatException('Empty label');
      final isAscii = label.runes.every((r) => r < 0x80);
      final encoded = isAscii ? label : 'xn--${encode(label)}';
      if (!_asciiLabelRe.hasMatch(encoded)) {
        throw const FormatException('Invalid domain label');
      }
      out.add(encoded);
    }
    return out.join('.');
  }

  static String toUnicodeDomain(String domain) {
    return domain.split('.').map((label) {
      if (label.startsWith('xn--')) {
        try {
          return decode(label.substring(4));
        } catch (_) {
          return label;
        }
      }
      return label;
    }).join('.');
  }
}
