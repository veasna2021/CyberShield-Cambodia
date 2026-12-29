import 'dart:async';

import 'package:flutter/services.dart';

class SharedPayload {
  SharedPayload({
    required this.kind,
    this.text,
    this.filePath,
    this.source,
  });

  final String kind; // 'text' | 'image'
  final String? text;
  final String? filePath;
  final String? source; // 'telegram' | 'facebook' | 'messenger' | 'sms' | 'whatsapp' | 'email'
}

class ShareIntentChannel {
  ShareIntentChannel._();
  static final ShareIntentChannel instance = ShareIntentChannel._();

  static const MethodChannel _channel =
      MethodChannel('kh.cybershield.app/share');

  final StreamController<SharedPayload> _controller =
      StreamController<SharedPayload>.broadcast();

  Stream<SharedPayload> get stream => _controller.stream;

  void init() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onShare' && call.arguments is Map) {
        final map = Map<String, dynamic>.from(call.arguments as Map);
        _controller.add(
          SharedPayload(
            kind: (map['kind'] as String?) ?? 'text',
            text: map['text'] as String?,
            filePath: map['filePath'] as String?,
            source: map['source'] as String?,
          ),
        );
      }
    });
  }

  Future<SharedPayload?> consumeInitialShare() async {
    try {
      final res = await _channel.invokeMethod<dynamic>('getInitialShare');
      if (res is Map) {
        final map = Map<String, dynamic>.from(res);
        return SharedPayload(
          kind: (map['kind'] as String?) ?? 'text',
          text: map['text'] as String?,
          filePath: map['filePath'] as String?,
          source: map['source'] as String?,
        );
      }
    } on MissingPluginException {
      // Running in unit tests or unsupported platform
    } catch (_) {
      // Ignore platform channel errors
    }
    return null;
  }
}
