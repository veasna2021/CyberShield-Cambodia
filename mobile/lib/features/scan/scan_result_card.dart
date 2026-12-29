import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/aurora_widgets.dart';
import '../../providers/app_providers.dart';

class ScanResultCard extends ConsumerWidget {
  const ScanResultCard({
    super.key,
    required this.result,
    this.scannedText,
    this.scannedUrl,
    this.scanMode = 'message',
    this.messageSource = 'telegram',
    this.sharedImageFilename,
    this.sharedImageBytes,
  });

  final Map<String, dynamic> result;
  final String? scannedText;
  final String? scannedUrl;
  final String scanMode;
  final String messageSource;
  final String? sharedImageFilename;
  final Uint8List? sharedImageBytes;

  String _pickText(dynamic obj, String locale) {
    if (obj is Map) {
      final km = obj['km'] as String? ?? '';
      final en = obj['en'] as String? ?? '';
      return locale == 'en' ? en : (km.isNotEmpty ? km : en);
    }
    return obj?.toString() ?? '';
  }

  String _plainCitizenGuidance(String level, bool isKm) {
    switch (level) {
      case 'critical':
        return isKm
            ? 'ឈប់ភ្លាម! នេះទំនងជាការបោកប្រាស់ ឬគ្រោះថ្នាក់ខ្លាំង។ កុំឆ្លើយតប កុំចុចតំណភ្ជាប់ កុំផ្ទេរប្រាក់ និងកុំផ្ញើលេខកូដ OTP ជាដាច់ខាត។'
            : 'Stop immediately! This shows strong signs of a scam or attack. Do not reply, click links, transfer money, or share any OTP code.';
      case 'high':
        return isKm
            ? 'ប្រុងប្រយ័ត្នខ្ពស់! មានសញ្ញាបោកប្រាស់ច្បាស់លាស់។ សូមទូរសព្ទផ្ទៀងផ្ទាត់ផ្ទាល់ជាមួយធនាគារ ឬម្ចាស់គណនីតាមលេខផ្លូវការមុនពេលធ្វើអ្វីមួយ។'
            : 'High caution! Clear scam warning signs were detected. Verify directly with your bank or contact using an official number before acting.';
      case 'suspicious':
        return isKm
            ? 'គួរឱ្យសង្ស័យ! មានចំណុចមិនប្រក្រតីខ្លះៗ។ សូមកុំប្រញាប់ធ្វើតាមការស្នើសុំ និងផ្ទៀងផ្ទាត់ប្រភពឱ្យច្បាស់សិន។'
            : 'Suspicious! Several unusual signs were spotted. Do not rush to follow instructions—verify the sender through a trusted channel first.';
      case 'low':
        return isKm
            ? 'មានសញ្ញាព្រមានតិចតួច ប៉ុន្តែនៅតែត្រូវប្រុងប្រយ័ត្ន។ កុំចែករំលែកពាក្យសម្ងាត់ ឬលេខកូដ OTP ជាមួយអ្នកណាឡើយ។'
            : 'Minor warning signs found, but stay cautious. Never share passwords, PINs, or OTP codes with anyone.';
      default:
        return isKm
            ? 'មិនទាន់មានព័ត៌មានគ្រប់គ្រាន់ដើម្បីបញ្ជាក់ថាសុវត្ថិភាពទេ។ សូមប្រុងប្រយ័ត្នជានិច្ចមុនចុចតំណភ្ជាប់ ឬផ្ញើប្រាក់។'
            : 'Not enough evidence to confirm this is safe. Always verify the sender before clicking links or sending money.';
    }
  }

  IconData _verdictIcon(String level) {
    switch (level) {
      case 'critical':
      case 'high':
        return Icons.gpp_bad_rounded;
      case 'suspicious':
        return Icons.warning_amber_rounded;
      case 'low':
        return Icons.verified_user_outlined;
      default:
        return Icons.help_outline_rounded;
    }
  }

  String _inferReportCategory(Map<String, dynamic> data) {
    if (scanMode == 'url') return 'phishing_website';
    if (scanMode == 'file') return 'malicious_apk';
    if (scanMode == 'qr' || data['payment'] != null) return 'banking_fraud';
    switch (messageSource) {
      case 'telegram':
        return 'telegram_scam';
      case 'facebook':
      case 'messenger':
        return 'facebook_scam';
      default:
        return 'other';
    }
  }

  String? _extractUrl(Map<String, dynamic> data) {
    if (data['defanged_url'] != null &&
        data['defanged_url'].toString().trim().isNotEmpty) {
      return data['defanged_url'].toString().trim();
    }
    if (scannedUrl != null && scannedUrl!.trim().isNotEmpty) {
      return scannedUrl!.trim();
    }
    if (scannedText != null) {
      final m = RegExp(r'https?://\S+', caseSensitive: false)
          .firstMatch(scannedText!);
      if (m != null) return m.group(0);
    }
    return null;
  }

  ReportDraft _buildReportDraft({
    required String locale,
    required String levelLabel,
    required int? score,
    required Map<String, dynamic> data,
  }) {
    final summary = _pickText(result['summary'], locale);
    final snippet = (scannedText ?? scannedUrl ?? '').trim();
    final parts = <String>[
      if (snippet.isNotEmpty)
        (locale == 'en'
            ? 'Suspicious content:\n$snippet'
            : 'ខ្លឹមសារគួរឱ្យសង្ស័យ៖\n$snippet'),
      locale == 'en'
          ? 'CyberShield assessment: $levelLabel (${score ?? 'N/A'}/100)${summary.isNotEmpty ? ' — $summary' : ''}'
          : 'ការវាយតម្លៃ CyberShield៖ $levelLabel (${score ?? 'N/A'}/100)${summary.isNotEmpty ? ' — $summary' : ''}',
    ];
    final desc = parts.join('\n\n');
    return ReportDraft(
      category: _inferReportCategory(data),
      description: desc.length >= 20
          ? desc
          : '$desc — Reported via CyberShield KH scan.',
      suspiciousUrl: _extractUrl(data),
      attachmentFilename: sharedImageFilename,
      attachmentBytes: sharedImageBytes,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(localeProvider);
    final s = ref.watch(stringsProvider);

    final level = result['risk_level'] as String? ?? 'unknown';
    final score = result['risk_score'] as int?;
    final offline = result['offline'] == true;
    final color = AppTheme.riskColor(level);
    final findings =
        (result['findings'] as List? ?? []).cast<Map<String, dynamic>>();
    final recs = (result['recommendations'] as List? ?? []);
    final lims = (result['limitations'] as List? ?? []);
    final sources =
        (result['sources'] as List? ?? []).cast<Map<String, dynamic>>();
    final data = (result['data'] as Map<String, dynamic>?) ?? {};
    final ai = result['ai'] as Map<String, dynamic>?;
    final payment = data['payment'] as Map<String, dynamic>?;
    final isHighRisk =
        level == 'critical' || level == 'high' || level == 'suspicious';

    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (offline)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.amber.shade400),
              ),
              child: Row(
                children: [
                  Icon(Icons.cloud_off, size: 18, color: Colors.amber.shade300),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      s.offlineBanner,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),

          // Risk Level Badge + Score
          Row(
            children: [
              Flexible(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.20),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: color),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(_verdictIcon(level), size: 16, color: color),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          s.riskLabel(level),
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: color,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                score != null ? '$score / 100' : s.t('មិនដឹង', 'Unknown'),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: color,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Plain-Language Citizen Explanation Box
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: color.withValues(alpha: 0.38)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.t('ការពន្យល់ងាយយល់', 'What This Means for You'),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _plainCitizenGuidance(level, s.isKm),
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        height: 1.4,
                      ),
                ),
                if (result['summary'] != null &&
                    _pickText(result['summary'], locale).isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    _pickText(result['summary'], locale),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ],
              ],
            ),
          ),

          if (data['defanged_url'] != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.22),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
              ),
              child: SelectableText(
                data['defanged_url'].toString(),
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            ),
          ],

          if (payment != null) ...[
            const SizedBox(height: 12),
            Text(
              s.t(
                'ព័ត៌មានកូដ QR ទូទាត់ (KHQR / EMVCo)',
                'Payment QR Details (KHQR / EMVCo)',
              ),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 6),
            _kv(s.t('ឈ្មោះអាជីវករ', 'Merchant'), payment['merchant_name']),
            _kv(s.t('ទីក្រុង', 'City'), payment['merchant_city']),
            _kv(
              s.t('ចំនួនទឹកប្រាក់', 'Amount'),
              payment['amount'] != null
                  ? '${payment['amount']} ${payment['currency'] ?? ''}'
                  : s.t('គ្មានចំនួនកំណត់', 'Dynamic / Not set'),
            ),
            _kv(
              s.t('លេខផ្ទៀងផ្ទាត់ CRC', 'CRC Checksum'),
              payment['checksum_valid'] == true
                  ? s.t('ត្រឹមត្រូវ', 'Valid')
                  : s.t('មិនត្រឹមត្រូវ!', 'INVALID'),
            ),
            if (payment['account'] is Map)
              _kv(
                'Bakong ID',
                (payment['account'] as Map)['bakong_account'],
              ),
            const SizedBox(height: 4),
            Text(
              s.t(
                'ចំណាំ៖ ការត្រួតពិនិត្យទម្រង់មិនបញ្ជាក់អត្តសញ្ញាណអាជីវករទេ។',
                'Note: Format validation does not verify merchant identity.',
              ),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],

          if (ai != null && ai['used'] == true && ai['explanation'] != null) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.cyanMid.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppTheme.cyanGlow.withValues(alpha: 0.40),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.auto_awesome,
                        size: 16,
                        color: AppTheme.cyanGlow,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        s.t('ការវិភាគដោយ AI', 'AI Explanation'),
                        style:
                            Theme.of(context).textTheme.labelMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.cyanGlow,
                                ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(_pickText(ai['explanation'], locale)),
                ],
              ),
            ),
          ],

          if (findings.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              s.t('សញ្ញាដែលរកឃើញ', 'Warning Signs Found'),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 6),
            for (final f in findings)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.warning_amber_rounded, size: 18, color: color),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _pickText(f['title'], locale),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            _pickText(f['detail'], locale),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          if (f['evidence'] != null &&
                              f['evidence'].toString().isNotEmpty)
                            Text(
                              f['evidence'].toString(),
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 11,
                                color: AppTheme.cyanGlow,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],

          if (recs.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              s.t('អ្វីដែលអ្នកគួរធ្វើឥឡូវនេះ', 'What You Should Do'),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 4),
            for (final r in recs)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text('• ${_pickText(r, locale)}'),
              ),
          ],

          if (sources.isNotEmpty || lims.isNotEmpty) ...[
            const SizedBox(height: 8),
            Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(bottom: 6),
                title: Text(
                  s.t('ព័ត៌មានបច្ចេកទេស', 'Technical Details'),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
                children: [
                  if (sources.isNotEmpty)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final src in sources)
                            Chip(
                              label: Text(
                                '${src['name']}: ${src['status']}',
                                style: const TextStyle(fontSize: 11),
                              ),
                              visualDensity: VisualDensity.compact,
                            ),
                        ],
                      ),
                    ),
                  if (lims.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    for (final l in lims)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          _pickText(l, locale),
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ],

          const SizedBox(height: 12),
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: () {
                  final summaryText =
                      'CyberShield (${s.riskLabel(level)}, ${score ?? 'unknown'}): ${_pickText(result['summary'], locale)}';
                  Clipboard.setData(ClipboardData(text: summaryText));
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(s.t('បានចម្លងលទ្ធផល', 'Summary copied')),
                    ),
                  );
                },
                icon: const Icon(Icons.copy, size: 16),
                label: Text(s.t('ចម្លង', 'Copy')),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: CyanPillButton(
                  compact: true,
                  icon: Icons.flag_rounded,
                  label: isHighRisk
                      ? s.t('រាយការណ៍ការបោកប្រាស់នេះ', 'Report This Scam')
                      : s.reportScam,
                  onPressed: () {
                    ref.read(reportPrefillProvider.notifier).state =
                        _buildReportDraft(
                      locale: locale,
                      levelLabel: s.riskLabel(level),
                      score: score,
                      data: data,
                    );
                    context.go('/threats');
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _kv(String label, dynamic value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Row(
        children: [
          SizedBox(
            width: 115,
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
            ),
          ),
          Expanded(
            child: Text(
              value?.toString() ?? '—',
              style: const TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}
