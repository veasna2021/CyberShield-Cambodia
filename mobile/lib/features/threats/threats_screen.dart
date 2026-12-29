import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/aurora_widgets.dart';
import '../../providers/app_providers.dart';

class ThreatsScreen extends ConsumerStatefulWidget {
  const ThreatsScreen({super.key});

  @override
  ConsumerState<ThreatsScreen> createState() => _ThreatsScreenState();
}

class _ThreatsScreenState extends ConsumerState<ThreatsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  List<Map<String, dynamic>> _alerts = [];
  List<Map<String, dynamic>> _threats = [];
  List<Map<String, dynamic>> _savedTracked = [];
  final _threatSearchCtrl = TextEditingController();

  String _reportCategory = 'telegram_scam';
  final _descCtrl = TextEditingController();
  final _urlCtrl = TextEditingController();
  final _suspectCtrl = TextEditingController();
  final _provinceCtrl = TextEditingController();
  final _lossCtrl = TextEditingController();
  String _lossCurrency = 'USD';
  bool _anonymous = false;
  bool _shareConsent = false;
  final List<({String filename, Uint8List bytes})> _attachments = [];
  bool _submittingReport = false;
  bool _prefilledFromScan = false;
  Map<String, dynamic>? _submittedReport;

  final _trackIdCtrl = TextEditingController();
  final _trackSecretCtrl = TextEditingController();
  Map<String, dynamic>? _trackedDetail;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 4, vsync: this);
    _loadData();
  }

  @override
  void dispose() {
    _tabs.dispose();
    _threatSearchCtrl.dispose();
    _descCtrl.dispose();
    _urlCtrl.dispose();
    _suspectCtrl.dispose();
    _provinceCtrl.dispose();
    _lossCtrl.dispose();
    _trackIdCtrl.dispose();
    _trackSecretCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    final api = ref.read(apiClientProvider);
    try {
      final saved = await ref.read(localDbProvider).listTrackedReports();
      if (mounted) setState(() => _savedTracked = saved);
    } catch (_) {}

    try {
      final res = await Future.wait([
        api.getAlerts(),
        api.getThreats(q: _threatSearchCtrl.text.trim()),
      ]);
      if (mounted) {
        setState(() {
          _alerts = res[0];
          _threats = res[1];
        });
      }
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

  Future<void> _pickAttachment() async {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['png', 'jpg', 'jpeg', 'webp', 'pdf'],
      withData: true,
    );
    if (res == null || res.files.isEmpty) return;
    final f = res.files.first;
    Uint8List? bytes = f.bytes;
    if (bytes == null && f.path != null) {
      bytes = await File(f.path!).readAsBytes();
    }
    if (bytes == null) return;
    if (_attachments.length >= 5) return;
    setState(() => _attachments.add((filename: f.name, bytes: bytes!)));
  }

  Future<void> _submitReport() async {
    final s = ref.read(stringsProvider);
    if (_descCtrl.text.trim().length < 20) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            s.t(
              'សូមពិពណ៌នាយ៉ាងតិច ២០ តួអក្សរ។',
              'Please provide a description of at least 20 characters.',
            ),
          ),
        ),
      );
      return;
    }

    setState(() => _submittingReport = true);
    try {
      final payload = <String, dynamic>{
        'category': _reportCategory,
        'description': _descCtrl.text.trim(),
        'anonymous': _anonymous,
        'share_consent': _shareConsent,
        if (_urlCtrl.text.trim().isNotEmpty)
          'suspicious_url': _urlCtrl.text.trim(),
        if (_suspectCtrl.text.trim().isNotEmpty)
          'suspect_account': _suspectCtrl.text.trim(),
        if (_provinceCtrl.text.trim().isNotEmpty)
          'province': _provinceCtrl.text.trim(),
        if (_lossCtrl.text.trim().isNotEmpty) ...{
          'loss_amount': _lossCtrl.text.trim(),
          'loss_currency': _lossCurrency,
        },
      };

      final created = await ref.read(apiClientProvider).submitReport(
            report: payload,
            files: _attachments,
          );

      try {
        await ref.read(localDbProvider).saveTrackedReport(
              trackingId: created['tracking_id'] as String,
              trackingSecret: created['tracking_secret'] as String,
              category: created['category'] as String,
              status: created['status'] as String,
            );
      } catch (_) {}

      if (mounted) {
        setState(() {
          _submittedReport = created;
          _prefilledFromScan = false;
          _descCtrl.clear();
          _urlCtrl.clear();
          _suspectCtrl.clear();
          _attachments.clear();
        });
        await _loadData();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _submittingReport = false);
    }
  }

  Future<void> _lookupReport([String? id, String? secret]) async {
    final tid = (id ?? _trackIdCtrl.text).trim();
    final sec = (secret ?? _trackSecretCtrl.text).trim();
    if (tid.isEmpty) return;
    try {
      final detail = await ref.read(apiClientProvider).trackReport(
            trackingId: tid,
            trackingSecret: sec.isEmpty ? null : sec,
          );
      if (mounted) setState(() => _trackedDetail = detail);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(localeProvider);
    final s = ref.watch(stringsProvider);

    final draft = ref.watch(reportPrefillProvider);
    if (draft != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref.read(reportPrefillProvider.notifier).state = null;
        if (!mounted) return;
        setState(() {
          _reportCategory = draft.category;
          _descCtrl.text = draft.description;
          if (draft.suspiciousUrl != null && draft.suspiciousUrl!.isNotEmpty) {
            _urlCtrl.text = draft.suspiciousUrl!;
          }
          if (draft.attachmentBytes != null && _attachments.length < 5) {
            _attachments.add((
              filename: draft.attachmentFilename ?? 'evidence.jpg',
              bytes: draft.attachmentBytes!,
            ));
          }
          _prefilledFromScan = true;
          _submittedReport = null;
        });
        _tabs.animateTo(2);
      });
    }

    return AuroraBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Text(s.tabThreats),
          bottom: TabBar(
            controller: _tabs,
            isScrollable: true,
            tabs: [
              Tab(text: s.publicAlerts),
              Tab(text: s.threatFeed),
              Tab(text: s.reportScam),
              Tab(text: s.trackReport),
            ],
          ),
        ),
        body: TabBarView(
          controller: _tabs,
          children: [
            // 1. Public Alerts
            RefreshIndicator(
              onRefresh: _loadData,
              child: ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: _alerts.isEmpty ? 1 : _alerts.length,
                itemBuilder: (ctx, i) {
                  if (_alerts.isEmpty) {
                    return GlassCard(
                      padding: const EdgeInsets.all(24),
                      child: Center(
                        child: Text(
                          s.t('មិនមានការព្រមាន', 'No public alerts yet'),
                        ),
                      ),
                    );
                  }
                  final a = _alerts[i];
                  final sev = a['severity'] as String? ?? 'info';
                  return GlassCard(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Chip(
                              label: Text(
                                sev.toUpperCase(),
                                style: const TextStyle(fontSize: 11),
                              ),
                              backgroundColor: AppTheme.riskColor(sev)
                                  .withValues(alpha: 0.22),
                              visualDensity: VisualDensity.compact,
                            ),
                            const SizedBox(width: 8),
                            if (a['verification'] == 'verified')
                              const Icon(
                                Icons.verified,
                                size: 16,
                                color: AppTheme.cyanGlow,
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _pick(a['title'], locale),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(_pick(a['summary'], locale)),
                      ],
                    ),
                  );
                },
              ),
            ),

            // 2. Public Defanged Threat Feed
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: TextField(
                    controller: _threatSearchCtrl,
                    decoration: InputDecoration(
                      hintText: s.t(
                        'ស្វែងរកសូចនាករ...',
                        'Search defanged indicators...',
                      ),
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.search),
                        onPressed: _loadData,
                      ),
                    ),
                    onSubmitted: (_) => _loadData(),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: _threats.length,
                    itemBuilder: (ctx, i) {
                      final t = _threats[i];
                      return GlassCard(
                        margin: const EdgeInsets.only(bottom: 8),
                        borderRadius: 16,
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SelectableText(
                              t['value']?.toString() ?? '',
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 12,
                                color: AppTheme.cyanGlow,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${t['type']} • ${t['severity']} • ${(t['sources'] as List? ?? []).join(', ')}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),

            // 3. Report Scam
            ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (_submittedReport != null)
                  GlassCard(
                    highlightCyan: true,
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.t(
                            'បានដាក់ស្នើរបាយការណ៍! សូមរក្សាទុកលេខតាមដាន និងលេខសម្ងាត់៖',
                            'Report submitted! Save your tracking ID and secret:',
                          ),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 8),
                        SelectableText(
                          'ID: ${_submittedReport!['tracking_id']}\nSecret: ${_submittedReport!['tracking_secret']}',
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: () {
                            Clipboard.setData(
                              ClipboardData(
                                text:
                                    'ID: ${_submittedReport!['tracking_id']} | Secret: ${_submittedReport!['tracking_secret']}',
                              ),
                            );
                          },
                          icon: const Icon(Icons.copy, size: 16),
                          label: Text(
                            s.t('ចម្លងព័ត៌មានតាមដាន', 'Copy Credentials'),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (_prefilledFromScan)
                  GlassCard(
                    highlightCyan: true,
                    margin: const EdgeInsets.only(bottom: 12),
                    borderRadius: 16,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.auto_fix_high_rounded,
                          size: 18,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            s.t(
                              'ព័ត៌មានពីការស្កេនត្រូវបានបំពេញដោយស្វ័យប្រវត្តិ។ អ្នកអាចពិនិត្យ ឬបញ្ជូនរបាយការណ៍ភ្លាមៗ។',
                              'Pre-filled from your scan result. Review or submit your report right away.',
                            ),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                GlassCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DropdownButtonFormField<String>(
                        key: ValueKey(_reportCategory),
                        initialValue: _reportCategory,
                        isExpanded: true,
                        dropdownColor: AppTheme.bgDarkSurface,
                        decoration: InputDecoration(
                          labelText: s.t('ប្រភេទការបោកប្រាស់', 'Category'),
                        ),
                        items: const [
                          DropdownMenuItem(
                              value: 'telegram_scam',
                              child: Text('Telegram Scam')),
                          DropdownMenuItem(
                              value: 'banking_fraud',
                              child: Text('Banking Fraud')),
                          DropdownMenuItem(
                              value: 'facebook_scam',
                              child: Text('Facebook Scam')),
                          DropdownMenuItem(
                              value: 'phishing_website',
                              child: Text('Phishing Website')),
                          DropdownMenuItem(
                              value: 'malicious_apk',
                              child: Text('Malicious APK')),
                          DropdownMenuItem(
                              value: 'investment_scam',
                              child: Text('Investment Scam')),
                          DropdownMenuItem(
                              value: 'shopping_fraud',
                              child: Text('Shopping Fraud')),
                          DropdownMenuItem(
                              value: 'identity_theft',
                              child: Text('Identity Theft')),
                          DropdownMenuItem(
                              value: 'account_compromise',
                              child: Text('Account Compromise')),
                          DropdownMenuItem(value: 'other', child: Text('Other')),
                        ],
                        onChanged: (v) =>
                            setState(() => _reportCategory = v ?? 'other'),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _descCtrl,
                        maxLines: 4,
                        decoration: InputDecoration(
                          labelText: s.t(
                            'ការពិពណ៌នា (យ៉ាងតិច ២០ តួអក្សរ)',
                            'Description (min 20 chars)',
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _urlCtrl,
                        decoration: InputDecoration(
                          labelText: s.t(
                            'តំណភ្ជាប់គួរឱ្យសង្ស័យ (ជាជម្រើស)',
                            'Suspicious URL (optional)',
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _suspectCtrl,
                        decoration: InputDecoration(
                          labelText: s.t(
                            'គណនីជនសង្ស័យ (ជាជម្រើស)',
                            'Suspect Account (optional)',
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _lossCtrl,
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                labelText: s.t('ការខាតបង់', 'Loss Amount'),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          DropdownButton<String>(
                            value: _lossCurrency,
                            dropdownColor: AppTheme.bgDarkSurface,
                            items: const [
                              DropdownMenuItem(value: 'USD', child: Text('USD')),
                              DropdownMenuItem(value: 'KHR', child: Text('KHR')),
                            ],
                            onChanged: (v) =>
                                setState(() => _lossCurrency = v ?? 'USD'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _provinceCtrl,
                        decoration: InputDecoration(
                          labelText: s.t(
                            'ខេត្ត/រាជធានី (ជាជម្រើស)',
                            'Province (optional)',
                          ),
                        ),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          s.t('រាយការណ៍ដោយអនាមិក', 'Submit anonymously'),
                        ),
                        value: _anonymous,
                        onChanged: (v) => setState(() => _anonymous = v),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          s.t(
                            'យល់ព្រមចែករំលែកសេចក្តីសង្ខេបទៅដៃគូសុវត្ថិភាព',
                            'Consent to share redacted summary with partner institutions',
                          ),
                        ),
                        value: _shareConsent,
                        onChanged: (v) => setState(() => _shareConsent = v),
                      ),
                      OutlinedButton.icon(
                        onPressed:
                            _attachments.length >= 5 ? null : _pickAttachment,
                        icon: const Icon(Icons.attach_file),
                        label: Text(
                          '${s.t('ភ្ជាប់ភស្តុតាង (PNG/JPG/PDF)', 'Attach Evidence')} (${_attachments.length}/5)',
                        ),
                      ),
                      const SizedBox(height: 12),
                      CyanPillButton(
                        onPressed: _submittingReport ? null : _submitReport,
                        label: _submittingReport
                            ? s.t('កំពុងដាក់ស្នើ...', 'Submitting...')
                            : s.t('ដាក់ស្នើរបាយការណ៍', 'Submit Fraud Report'),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            // 4. Track Report
            ListView(
              padding: const EdgeInsets.all(16),
              children: [
                GlassCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: _trackIdCtrl,
                        decoration: InputDecoration(
                          labelText: s.t(
                            'លេខតាមដាន (CS-...)',
                            'Tracking ID (CS-...)',
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _trackSecretCtrl,
                        decoration: InputDecoration(
                          labelText:
                              s.t('លេខសម្ងាត់តាមដាន', 'Tracking Secret'),
                        ),
                      ),
                      const SizedBox(height: 12),
                      CyanPillButton(
                        onPressed: () => _lookupReport(),
                        label: s.trackReport,
                      ),
                    ],
                  ),
                ),
                if (_trackedDetail != null) ...[
                  const SizedBox(height: 16),
                  GlassCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${_trackedDetail!['tracking_id']} • ${_trackedDetail!['status']}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        for (final h
                            in (_trackedDetail!['history'] as List? ?? []))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text(
                              '• ${h['status']}${h['note'] != null ? ': ${h['note']}' : ''}',
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                if (_savedTracked.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  Text(
                    s.t(
                      'របាយការណ៍ដែលបានរក្សាទុកលើឧបករណ៍',
                      'Saved Reports on Device',
                    ),
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  for (final r in _savedTracked)
                    GlassCard(
                      margin: const EdgeInsets.only(bottom: 8),
                      borderRadius: 16,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      onTap: () {
                        _trackIdCtrl.text = r['tracking_id'] as String;
                        _trackSecretCtrl.text = r['tracking_secret'] as String;
                        _lookupReport(
                          r['tracking_id'] as String,
                          r['tracking_secret'] as String,
                        );
                      },
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  r['tracking_id'] as String,
                                  style: const TextStyle(
                                    fontFamily: 'monospace',
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  '${r['category']} • ${r['status']}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.arrow_forward_rounded, size: 18),
                        ],
                      ),
                    ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
