import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';

import 'app/router.dart';
import 'core/native/share_intent_channel.dart';
import 'core/theme/app_theme.dart';
import 'providers/app_providers.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  ShareIntentChannel.instance.init();
  runApp(const ProviderScope(child: CyberShieldApp()));
}

class CyberShieldApp extends ConsumerStatefulWidget {
  const CyberShieldApp({super.key});

  @override
  ConsumerState<CyberShieldApp> createState() => _CyberShieldAppState();
}

class _CyberShieldAppState extends ConsumerState<CyberShieldApp> {
  StreamSubscription<SharedPayload>? _shareSub;
  bool _unlocked = true;

  @override
  void initState() {
    super.initState();
    _initShareHandling();
    _checkBiometricGate();
  }

  Future<void> _initShareHandling() async {
    final initial = await ShareIntentChannel.instance.consumeInitialShare();
    if (initial != null && mounted) {
      _handleShare(initial);
    }
    _shareSub = ShareIntentChannel.instance.stream.listen(_handleShare);
  }

  void _handleShare(SharedPayload payload) {
    ref.read(pendingShareProvider.notifier).state = payload;
    ref.read(routerProvider).go('/scan');
  }

  Future<void> _checkBiometricGate() async {
    final enabled = ref.read(biometricLockProvider);
    if (!enabled) return;
    setState(() => _unlocked = false);
    final auth = LocalAuthentication();
    try {
      final ok = await auth.authenticate(
        localizedReason: 'Unlock CyberShield Cambodia',
      );
      if (mounted) setState(() => _unlocked = ok);
    } catch (_) {
      if (mounted) setState(() => _unlocked = true);
    }
  }

  @override
  void dispose() {
    _shareSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(localeProvider);
    final themeMode = ref.watch(themeModeProvider);
    final router = ref.watch(routerProvider);

    if (!_unlocked) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: themeMode,
        home: Scaffold(
          body: Center(
            child: FilledButton.icon(
              onPressed: _checkBiometricGate,
              icon: const Icon(Icons.fingerprint),
              label: const Text('Unlock CyberShield'),
            ),
          ),
        ),
      );
    }

    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      title: 'CyberShield Cambodia',
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      locale: Locale(locale),
      supportedLocales: const [Locale('km'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: router,
    );
  }
}
