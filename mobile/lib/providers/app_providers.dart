import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/l10n/app_strings.dart';
import '../core/native/share_intent_channel.dart';
import '../core/network/api_client.dart';
import '../core/offline/offline_scanner.dart';
import '../core/offline/security_knowledge.dart';
import '../core/storage/local_db.dart';
import '../core/storage/secure_token_store.dart';
import '../models/scan_models.dart';

final tokenStoreProvider = Provider<SecureTokenStore>((ref) {
  return SecureTokenStore();
});

final apiClientProvider = Provider<ApiClient>((ref) {
  return ApiClient(tokenStore: ref.watch(tokenStoreProvider));
});

final localDbProvider = Provider<LocalDb>((ref) => LocalDb.instance);

final offlineScannerProvider = FutureProvider<OfflineScanner>((ref) async {
  final knowledge = await SecurityKnowledge.load();
  return OfflineScanner(knowledge);
});

class LocaleNotifier extends StateNotifier<String> {
  LocaleNotifier() : super('km') {
    _load();
  }

  static const _key = 'cs_locale';

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_key);
    if (saved == 'km' || saved == 'en') {
      state = saved!;
    }
  }

  Future<void> setLocale(String locale) async {
    state = locale;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, locale);
  }
}

final localeProvider = StateNotifierProvider<LocaleNotifier, String>((ref) {
  return LocaleNotifier();
});

final stringsProvider = Provider<AppStrings>((ref) {
  return AppStrings(ref.watch(localeProvider));
});

class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  ThemeModeNotifier() : super(ThemeMode.dark) {
    _load();
  }

  static const _key = 'cs_theme';

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_key);
    if (saved == 'light') state = ThemeMode.light;
    if (saved == 'dark') state = ThemeMode.dark;
    if (saved == 'system') state = ThemeMode.system;
  }

  Future<void> setMode(ThemeMode mode) async {
    state = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      mode == ThemeMode.light
          ? 'light'
          : (mode == ThemeMode.dark ? 'dark' : 'system'),
    );
  }
}

final themeModeProvider =
    StateNotifierProvider<ThemeModeNotifier, ThemeMode>((ref) {
  return ThemeModeNotifier();
});

class BiometricLockNotifier extends StateNotifier<bool> {
  BiometricLockNotifier() : super(false) {
    _load();
  }

  static const _key = 'cs_biometric_lock';

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    state = prefs.getBool(_key) ?? false;
  }

  Future<void> setEnabled(bool value) async {
    state = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, value);
  }
}

final biometricLockProvider =
    StateNotifierProvider<BiometricLockNotifier, bool>((ref) {
  return BiometricLockNotifier();
});

class AuthNotifier extends StateNotifier<AsyncValue<UserProfile?>> {
  AuthNotifier(this._api, this._tokens) : super(const AsyncValue.loading()) {
    restoreSession();
  }

  final ApiClient _api;
  final SecureTokenStore _tokens;

  Future<void> restoreSession() async {
    final token = await _tokens.getAccessToken();
    final refresh = await _tokens.getRefreshToken();
    if ((token == null || token.isEmpty) &&
        (refresh == null || refresh.isEmpty)) {
      state = const AsyncValue.data(null);
      return;
    }
    try {
      final me = await _api.getMe();
      state = AsyncValue.data(UserProfile.fromJson(me));
    } catch (_) {
      state = const AsyncValue.data(null);
    }
  }

  Future<void> login(String email, String password, {String? totp}) async {
    await _api.login(email: email, password: password, totpCode: totp);
    final me = await _api.getMe();
    state = AsyncValue.data(UserProfile.fromJson(me));
  }

  Future<void> verifyEmail(String email, String code) async {
    await _api.verifyEmail(email: email, code: code);
    final me = await _api.getMe();
    state = AsyncValue.data(UserProfile.fromJson(me));
  }

  Future<void> logout() async {
    await _api.logout();
    state = const AsyncValue.data(null);
  }

  Future<void> deleteAccount({String? password}) async {
    await _api.deleteAccount(password: password);
    state = const AsyncValue.data(null);
  }
}

final authProvider =
    StateNotifierProvider<AuthNotifier, AsyncValue<UserProfile?>>((ref) {
  return AuthNotifier(
    ref.watch(apiClientProvider),
    ref.watch(tokenStoreProvider),
  );
});

class ReportDraft {
  const ReportDraft({
    required this.category,
    required this.description,
    this.suspiciousUrl,
    this.attachmentFilename,
    this.attachmentBytes,
  });

  final String category;
  final String description;
  final String? suspiciousUrl;
  final String? attachmentFilename;
  final Uint8List? attachmentBytes;
}

final pendingShareProvider = StateProvider<SharedPayload?>((ref) => null);
final reportPrefillProvider = StateProvider<ReportDraft?>((ref) => null);
