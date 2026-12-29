import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/aurora_widgets.dart';
import '../../providers/app_providers.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  Map<String, dynamic>? _tip;
  List<Map<String, dynamic>> _alerts = [];
  List<Map<String, dynamic>> _recentScans = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final api = ref.read(apiClientProvider);
    final db = ref.read(localDbProvider);

    try {
      final scans = await db.listScans(limit: 5);
      if (mounted) setState(() => _recentScans = scans);
    } catch (_) {}

    try {
      final results = await Future.wait([
        api.getTodayTip(),
        api.getAlerts(),
      ]);
      if (mounted) {
        setState(() {
          _tip = results[0] as Map<String, dynamic>;
          _alerts = (results[1] as List<Map<String, dynamic>>).take(3).toList();
        });
      }
    } catch (_) {
      // Offline mode: keep cached/local data
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _pick(dynamic map, String locale) {
    if (map is Map) {
      return locale == 'en'
          ? (map['en']?.toString() ?? '')
          : (map['km']?.toString() ?? map['en']?.toString() ?? '');
    }
    return map?.toString() ?? '';
  }

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(localeProvider);
    final s = ref.watch(stringsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final subColor = isDark
        ? Colors.white.withValues(alpha: 0.72)
        : const Color(0xFF334155);

    return AuroraBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          toolbarHeight: 68,
          titleSpacing: 16,
          title: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppTheme.cyanGlow.withValues(alpha: 0.65),
                    width: 1.4,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.cyanGlow.withValues(alpha: 0.35),
                      blurRadius: 12,
                    ),
                  ],
                ),
                child: ClipOval(
                  child: Image.asset(
                    'assets/images/logo.png',
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const ColoredBox(
                      color: AppTheme.cyanDeep,
                      child: Icon(
                        Icons.shield_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      s.appName,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      s.t('ការពារប្រជាពលរដ្ឋពីការបោកប្រាស់', 'Citizen Cyber Protection'),
                      style: TextStyle(fontSize: 11.5, color: subColor),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(44, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                onPressed: () {
                  ref
                      .read(localeProvider.notifier)
                      .setLocale(locale == 'km' ? 'en' : 'km');
                },
                child: Text(
                  locale == 'km' ? 'EN' : 'ខ្មែរ',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: CircleOutlineIcon(
                icon: Icons.notifications_none_rounded,
                size: 38,
                onTap: () => context.go('/threats'),
              ),
            ),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
            children: [
              // Featured Cyan-Glass Hero Card (mirrors reference top banner card)
              GlassCard(
                highlightCyan: true,
                padding: const EdgeInsets.all(18),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _tip != null
                                ? s.dailyTip
                                : s.t('ការពារសុវត្ថិភាពរបស់អ្នក', 'Stay Protected'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _tip != null
                                ? _pick(_tip, locale)
                                : s.t(
                                    'ពិនិត្យសារ តំណភ្ជាប់ កូដ KHQR និងឯកសារមុនពេលទុកចិត្ត។',
                                    'Check messages, URLs, KHQR codes, and files before trusting them.',
                                  ),
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.90),
                              fontSize: 12.5,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 14),
                          CyanPillButton(
                            compact: true,
                            label: s.t('សួរជំនួយការ AI', 'Ask AI Assistant'),
                            icon: Icons.auto_awesome,
                            onPressed: () => context.go('/learn'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    const CyberEnergyOrb(size: 82, icon: Icons.shield_rounded),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // Section header: Quick Safety Check (mirrors "Suggest for you")
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      s.quickScan,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ),
                  TextButton(
                    onPressed: () => context.go('/scan'),
                    child: Text(
                      s.t('មើលទាំងអស់', 'See all'),
                      style: TextStyle(color: subColor),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Asymmetric Bento Grid (Left tall Cyan Message Card + Right stacked URL & QR)
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Tall left featured Cyan-Glass Message Scan card
                    Expanded(
                      flex: 11,
                      child: GlassCard(
                        highlightCyan: true,
                        onTap: () => context.go('/scan?mode=message'),
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const CircleOutlineIcon(
                              icon: Icons.sms_outlined,
                              size: 40,
                              tint: Colors.white,
                            ),
                            const Spacer(),
                            const SizedBox(height: 14),
                            Text(
                              s.scanMessage,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              s.t(
                                'ពិនិត្យសារ Telegram, SMS ឬរូបថត OCR',
                                'Check Telegram, SMS, or OCR screenshots',
                              ),
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.85),
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 12),
                            CyanPillButton(
                              compact: true,
                              label: s.analyzeNow,
                              onPressed: () => context.go('/scan?mode=message'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    // Right stacked pair: URL + QR/KHQR
                    Expanded(
                      flex: 10,
                      child: Column(
                        children: [
                          Expanded(
                            child: GlassCard(
                              onTap: () => context.go('/scan?mode=url'),
                              padding: const EdgeInsets.all(13),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  const CircleOutlineIcon(
                                    icon: Icons.link_rounded,
                                    size: 36,
                                    iconSize: 18,
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          s.scanUrl,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 13.5,
                                          ),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      const CircleOutlineIcon(
                                        icon: Icons.north_east_rounded,
                                        size: 28,
                                        iconSize: 14,
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Expanded(
                            child: GlassCard(
                              onTap: () => context.go('/scan?mode=qr'),
                              padding: const EdgeInsets.all(13),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  const CircleOutlineIcon(
                                    icon: Icons.qr_code_scanner_rounded,
                                    size: 36,
                                    iconSize: 18,
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          s.scanQr,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 13.5,
                                          ),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      const CircleOutlineIcon(
                                        icon: Icons.north_east_rounded,
                                        size: 28,
                                        iconSize: 14,
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 10),

              // Full-width File & Hash Scan card
              GlassCard(
                onTap: () => context.go('/scan?mode=file'),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                borderRadius: 18,
                child: Row(
                  children: [
                    const CircleOutlineIcon(
                      icon: Icons.insert_drive_file_outlined,
                      size: 38,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.scanFile,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            s.t(
                              'ពិនិត្យ SHA-256 ឬស្កេនមេរោគ ClamAV + APK',
                              'SHA-256 hash lookup or isolated ClamAV + APK scan',
                            ),
                            style: TextStyle(fontSize: 12, color: subColor),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.arrow_forward_rounded, size: 18),
                  ],
                ),
              ),

              const SizedBox(height: 12),

              // Emergency SOS Frosted Danger Card
              GlassCard(
                dangerTint: true,
                onTap: () => context.go('/more'),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                borderRadius: 18,
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFFEF4444).withValues(alpha: 0.22),
                        border: Border.all(
                          color: const Color(0xFFEF4444).withValues(alpha: 0.55),
                        ),
                      ),
                      child: const Icon(
                        Icons.sos_rounded,
                        color: Color(0xFFFCA5A5),
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.emergencyBannerTitle,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                          Text(
                            s.emergencyBannerSub,
                            style: TextStyle(fontSize: 12, color: subColor),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.arrow_forward_rounded, size: 18),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // Latest Public Alerts (mirrors "Recent History" list style)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      s.latestAlerts,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ),
                  TextButton(
                    onPressed: () => context.go('/threats'),
                    child: Text(
                      s.t('មើលទាំងអស់', 'See all'),
                      style: TextStyle(color: subColor),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              if (_loading && _alerts.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_alerts.isEmpty)
                GlassCard(
                  borderRadius: 16,
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    s.t(
                      'មិនមានការព្រមានថ្មី ឬកំពុងប្រើក្រៅបណ្តាញ។',
                      'No alerts loaded or currently offline.',
                    ),
                    style: TextStyle(color: subColor),
                  ),
                )
              else
                for (final a in _alerts)
                  GlassCard(
                    margin: const EdgeInsets.only(bottom: 8),
                    borderRadius: 16,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    onTap: () => context.go('/threats'),
                    child: Row(
                      children: [
                        Icon(
                          Icons.campaign_outlined,
                          color: AppTheme.riskColor(a['severity'] as String?),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _pick(a['title'], locale),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                _pick(a['summary'], locale),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 12, color: subColor),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(Icons.arrow_forward_rounded, size: 18),
                      ],
                    ),
                  ),

              if (_recentScans.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  s.recentScans,
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                for (final scan in _recentScans)
                  GlassCard(
                    margin: const EdgeInsets.only(bottom: 8),
                    borderRadius: 16,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.history_rounded,
                          color: AppTheme.riskColor(
                            scan['risk_level'] as String?,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${(scan['kind'] ?? '').toString().toUpperCase()} • ${s.riskLabel(scan['risk_level'] as String?)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                              Text(
                                scan['offline'] == true
                                    ? s.t('ស្កេនក្រៅបណ្តាញ', 'Offline scan')
                                    : (scan['analyzed_at']?.toString() ?? ''),
                                style: TextStyle(fontSize: 11.5, color: subColor),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          scan['risk_score'] != null
                              ? '${scan['risk_score']}/100'
                              : '?',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppTheme.riskColor(
                              scan['risk_level'] as String?,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
