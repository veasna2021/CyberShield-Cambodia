import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/aurora_widgets.dart';
import '../../providers/app_providers.dart';

class MoreScreen extends ConsumerStatefulWidget {
  const MoreScreen({super.key});

  @override
  ConsumerState<MoreScreen> createState() => _MoreScreenState();
}

class _MoreScreenState extends ConsumerState<MoreScreen> {
  List<Map<String, dynamic>> _contacts = [];
  List<Map<String, dynamic>> _guides = [];

  @override
  void initState() {
    super.initState();
    _loadEmergency();
  }

  Future<void> _loadEmergency() async {
    final db = ref.read(localDbProvider);
    try {
      final cachedC = await db.getCache('emergency_contacts');
      final cachedG = await db.getCache('emergency_guides');
      if (mounted) {
        setState(() {
          if (cachedC is List) _contacts = cachedC.cast<Map<String, dynamic>>();
          if (cachedG is List) _guides = cachedG.cast<Map<String, dynamic>>();
        });
      }
    } catch (_) {}

    try {
      final api = ref.read(apiClientProvider);
      final res = await Future.wait([
        api.getEmergencyContacts(),
        api.getEmergencyGuides(),
      ]);
      if (mounted) {
        setState(() {
          _contacts = res[0];
          _guides = res[1];
        });
      }
      await db.setCache('emergency_contacts', res[0]);
      await db.setCache('emergency_guides', res[1]);
    } catch (_) {}
  }

  String _pick(dynamic map, String locale) {
    if (map is Map) {
      return locale == 'en'
          ? (map['en']?.toString() ?? '')
          : (map['km']?.toString() ?? map['en']?.toString() ?? '');
    }
    return map?.toString() ?? '';
  }

  Future<void> _confirmCall(String name, String phone) async {
    final s = ref.read(stringsProvider);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(name),
        content: Text(
          '${s.t('តើអ្នកចង់ទូរសព្ទទៅលេខ', 'Call verified number')} $phone?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(s.t('ទូរសព្ទ', 'Call')),
          ),
        ],
      ),
    );
    if (ok == true) {
      await launchUrl(Uri(scheme: 'tel', path: phone));
    }
  }

  Future<void> _toggleBiometric(bool value) async {
    final s = ref.read(stringsProvider);
    if (value) {
      final auth = LocalAuthentication();
      final supported = await auth.isDeviceSupported();
      if (!supported) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                s.t(
                  'ឧបករណ៍នេះមិនគាំទ្រការស្កេនជីវមាត្រទេ។',
                  'Biometric authentication is not available on this device.',
                ),
              ),
            ),
          );
        }
        return;
      }
      final didAuth = await auth.authenticate(
        localizedReason: s.t(
          'ផ្ទៀងផ្ទាត់ដើម្បីបើកការចាក់សោកម្មវិធី',
          'Authenticate to enable biometric app lock',
        ),
      );
      if (!didAuth) return;
    }
    await ref.read(biometricLockProvider.notifier).setEnabled(value);
  }

  Future<void> _openAuthSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _AuthModal(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(localeProvider);
    final themeMode = ref.watch(themeModeProvider);
    final biometric = ref.watch(biometricLockProvider);
    final s = ref.watch(stringsProvider);
    final user = ref.watch(authProvider).valueOrNull;

    return AuroraBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: Text(s.tabMore)),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Text(
              s.settings,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            GlassCard(
              highlightCyan: user == null,
              padding: const EdgeInsets.all(14),
              child: user == null
                  ? Row(
                      children: [
                        const CircleOutlineIcon(
                          icon: Icons.person_outline,
                          size: 42,
                          tint: Colors.white,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                s.t('អ្នកប្រើប្រាស់ភ្ញៀវ', 'Guest Mode'),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                s.t(
                                  'ចូលគណនីដើម្បីរក្សាទុកប្រវត្តិ និងវិញ្ញាបនបត្រ',
                                  'Sign in to sync scan history & certificates',
                                ),
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.85),
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        CyanPillButton(
                          compact: true,
                          onPressed: _openAuthSheet,
                          label: s.signIn,
                        ),
                      ],
                    )
                  : Column(
                      children: [
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const CircleAvatar(
                            backgroundColor: AppTheme.cyanMid,
                            foregroundColor: Colors.white,
                            child: Icon(Icons.person),
                          ),
                          title: Text(
                            user.displayName.isNotEmpty
                                ? user.displayName
                                : user.email,
                          ),
                          subtitle: Text('${user.email} • ${user.xp} XP'),
                          trailing: TextButton(
                            onPressed: () =>
                                ref.read(authProvider.notifier).logout(),
                            child: Text(s.signOut),
                          ),
                        ),
                        const Divider(height: 1),
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(
                            Icons.delete_forever_outlined,
                            color: Colors.redAccent,
                          ),
                          title: Text(
                            s.t('លុបគណនីរបស់ខ្ញុំ', 'Delete My Account'),
                            style: const TextStyle(color: Colors.redAccent),
                          ),
                          onTap: () => _confirmDeleteAccount(),
                        ),
                      ],
                    ),
            ),
            const SizedBox(height: 12),
            GlassCard(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.translate, color: AppTheme.cyanGlow),
                    title: Text(s.language),
                    trailing: SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'km', label: Text('ខ្មែរ')),
                        ButtonSegment(value: 'en', label: Text('EN')),
                      ],
                      selected: {locale},
                      onSelectionChanged: (set) => ref
                          .read(localeProvider.notifier)
                          .setLocale(set.first),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(
                      Icons.brightness_6_outlined,
                      color: AppTheme.cyanGlow,
                    ),
                    title: Text(s.theme),
                    trailing: DropdownButton<ThemeMode>(
                      value: themeMode,
                      dropdownColor: AppTheme.bgDarkSurface,
                      underline: const SizedBox.shrink(),
                      items: [
                        DropdownMenuItem(
                          value: ThemeMode.dark,
                          child: Text(s.t('ងងឹត (Aurora)', 'Dark (Aurora)')),
                        ),
                        DropdownMenuItem(
                          value: ThemeMode.light,
                          child: Text(s.t('ភ្លឺ', 'Light')),
                        ),
                        DropdownMenuItem(
                          value: ThemeMode.system,
                          child: Text(s.t('ប្រព័ន្ធ', 'System')),
                        ),
                      ],
                      onChanged: (m) {
                        if (m != null) {
                          ref.read(themeModeProvider.notifier).setMode(m);
                        }
                      },
                    ),
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    secondary: const Icon(
                      Icons.fingerprint,
                      color: AppTheme.cyanGlow,
                    ),
                    title: Text(s.biometricLock),
                    value: biometric,
                    onChanged: _toggleBiometric,
                  ),
                  if (AppConfig.fcmConfigured) ...[
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.notifications_outlined),
                      title: Text(
                        s.t('ការកំណត់ការជូនដំណឹង Push', 'Push Notifications'),
                      ),
                      subtitle: Text(s.t('បានកំណត់រចនាសម្ព័ន្ធ', 'Configured')),
                    ),
                  ],
                ],
              ),
            ),

            // Emergency Verified Contacts
            const SizedBox(height: 20),
            Text(
              s.verifiedContacts,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              s.t(
                'បង្ហាញតែលេខទំនាក់ទំនងដែលបានផ្ទៀងផ្ទាត់ពីប្រភពផ្លូវការប៉ុណ្ណោះ។',
                'Only contacts verified against official institutional sources are displayed.',
              ),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            for (final c in _contacts)
              GlassCard(
                margin: const EdgeInsets.only(bottom: 8),
                borderRadius: 18,
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.verified,
                          size: 18,
                          color: AppTheme.cyanGlow,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            _pick(c['name'], locale),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        for (final phone in (c['phones'] as List? ?? []))
                          ActionChip(
                            avatar: const Icon(
                              Icons.call,
                              size: 15,
                              color: AppTheme.cyanGlow,
                            ),
                            label: Text(phone.toString()),
                            onPressed: () => _confirmCall(
                              _pick(c['name'], locale),
                              phone.toString(),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),

            // Emergency Guides
            const SizedBox(height: 16),
            Text(
              s.emergencyGuides,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            for (final g in _guides)
              GlassCard(
                margin: const EdgeInsets.only(bottom: 8),
                borderRadius: 16,
                padding: EdgeInsets.zero,
                child: ExpansionTile(
                  shape: const Border(),
                  title: Text(
                    _pick(g['title'], locale),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  children: [
                    for (final step
                        in ((g['steps'] as Map?)?[locale] as List? ??
                            (g['steps'] as Map?)?['en'] as List? ??
                            []))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              '• ',
                              style: TextStyle(color: AppTheme.cyanGlow),
                            ),
                            Expanded(child: Text(step.toString())),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDeleteAccount() async {
    final s = ref.read(stringsProvider);
    final pwCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.t('លុបគណនី', 'Delete Account')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              s.t(
                'សកម្មភាពនេះនឹងលុបប្រវត្តិស្កេន និងវឌ្ឍនភាពរបស់អ្នកជាអចិន្ត្រៃយ៍។',
                'This permanently deletes your account, scan history, and progress.',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: pwCtrl,
              obscureText: true,
              decoration: InputDecoration(
                labelText: s.t('ពាក្យសម្ងាត់', 'Password'),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(s.t('លុបជាអចិន្ត្រៃយ៍', 'Delete')),
          ),
        ],
      ),
    );
    if (ok == true) {
      try {
        await ref
            .read(authProvider.notifier)
            .deleteAccount(password: pwCtrl.text);
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(e.toString())));
        }
      }
    }
    pwCtrl.dispose();
  }
}

class _AuthModal extends ConsumerStatefulWidget {
  const _AuthModal();

  @override
  ConsumerState<_AuthModal> createState() => _AuthModalState();
}

class _AuthModalState extends ConsumerState<_AuthModal> {
  bool _isRegister = false;
  bool _needsVerify = false;
  bool _needsTotp = false;
  bool _busy = false;
  String? _error;

  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _nameCtrl.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final api = ref.read(apiClientProvider);
      final auth = ref.read(authProvider.notifier);
      final locale = ref.read(localeProvider);

      if (_needsVerify) {
        await auth.verifyEmail(_emailCtrl.text.trim(), _codeCtrl.text.trim());
        if (mounted) Navigator.of(context).pop();
        return;
      }

      if (_isRegister) {
        await api.register(
          email: _emailCtrl.text.trim(),
          password: _passCtrl.text,
          displayName: _nameCtrl.text.trim(),
          locale: locale,
        );
        setState(() => _needsVerify = true);
        return;
      }

      await auth.login(
        _emailCtrl.text.trim(),
        _passCtrl.text,
        totp: _needsTotp ? _codeCtrl.text.trim() : null,
      );
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      final msg = e.toString();
      setState(() {
        if (msg.contains('authenticator')) _needsTotp = true;
        _error = msg;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _needsVerify
                ? s.t('ផ្ទៀងផ្ទាត់អ៊ីមែល', 'Verify Email')
                : (_isRegister ? s.register : s.signIn),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                _error!,
                style: const TextStyle(color: Colors.redAccent),
              ),
            ),
          if (!_needsVerify) ...[
            TextField(
              controller: _emailCtrl,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email'),
            ),
            const SizedBox(height: 10),
            if (_isRegister) ...[
              TextField(
                controller: _nameCtrl,
                decoration: InputDecoration(
                  labelText: s.t('ឈ្មោះបង្ហាញ', 'Display Name'),
                ),
              ),
              const SizedBox(height: 10),
            ],
            TextField(
              controller: _passCtrl,
              obscureText: true,
              decoration: InputDecoration(
                labelText: s.t(
                  'ពាក្យសម្ងាត់ (យ៉ាងតិច ១០ តួអក្សរ)',
                  'Password (min 10 chars)',
                ),
              ),
            ),
            if (_needsTotp) ...[
              const SizedBox(height: 10),
              TextField(
                controller: _codeCtrl,
                keyboardType: TextInputType.number,
                maxLength: 6,
                decoration: InputDecoration(
                  labelText: s.t(
                    'លេខកូដ 2FA (៦ ខ្ទង់)',
                    'Authenticator 6-digit code',
                  ),
                ),
              ),
            ],
          ] else ...[
            TextField(
              controller: _codeCtrl,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: InputDecoration(
                labelText: s.t(
                  'លេខកូដ ៦ ខ្ទង់ពីអ៊ីមែល',
                  '6-digit email verification code',
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          CyanPillButton(
            onPressed: _busy ? null : _submit,
            label: _busy
                ? '...'
                : (_needsVerify
                    ? s.t('ផ្ទៀងផ្ទាត់', 'Verify')
                    : (_isRegister ? s.register : s.signIn)),
          ),
          if (!_needsVerify)
            TextButton(
              onPressed: () => setState(() => _isRegister = !_isRegister),
              child: Text(
                _isRegister
                    ? s.t('មានគណនីរួចហើយ? ចូលគណនី', 'Have an account? Sign in')
                    : s.t('មិនទាន់មានគណនី? បង្កើតគណនី', 'Need an account? Register'),
              ),
            ),
        ],
      ),
    );
  }
}
