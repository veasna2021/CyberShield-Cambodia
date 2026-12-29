import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:path/path.dart' as p;

import '../../core/native/share_intent_channel.dart';
import '../../core/network/api_client.dart';
import '../../core/offline/offline_scanner.dart';
import '../../core/offline/url_analysis_engine.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/aurora_widgets.dart';
import '../../providers/app_providers.dart';
import 'scan_result_card.dart';

enum ScanMode { message, url, qr, file }

class ScanScreen extends ConsumerStatefulWidget {
  const ScanScreen({super.key, this.initialMode});

  final String? initialMode;

  @override
  ConsumerState<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends ConsumerState<ScanScreen> {
  ScanMode _mode = ScanMode.message;
  String _messageSource = 'telegram';

  final _messageCtrl = TextEditingController();
  final _urlCtrl = TextEditingController();
  final _qrCtrl = TextEditingController();
  final _resultKey = GlobalKey();

  bool _cameraActive = false;
  bool _busy = false;
  String? _statusMessage;
  String? _sharedBanner;
  Map<String, dynamic>? _result;

  // Preserved shared screenshot (for OCR & optional one-tap scam report attachment)
  String? _sharedImageName;
  Uint8List? _sharedImageBytes;

  String? _fileName;
  Uint8List? _fileBytes;
  String? _fileSha256;

  @override
  void initState() {
    super.initState();
    _applyInitialMode(widget.initialMode);
  }

  @override
  void didUpdateWidget(covariant ScanScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialMode != oldWidget.initialMode) {
      _applyInitialMode(widget.initialMode);
    }
  }

  void _applyInitialMode(String? m) {
    switch (m) {
      case 'url':
        _mode = ScanMode.url;
        break;
      case 'qr':
        _mode = ScanMode.qr;
        break;
      case 'file':
        _mode = ScanMode.file;
        break;
      case 'message':
        _mode = ScanMode.message;
        break;
    }
  }

  @override
  void dispose() {
    _messageCtrl.dispose();
    _urlCtrl.dispose();
    _qrCtrl.dispose();
    super.dispose();
  }

  Future<bool> _askConsent(String title, String body) async {
    final s = ref.read(stringsProvider);
    final res = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(s.decline),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(s.allow),
          ),
        ],
      ),
    );
    return res == true;
  }

  Future<void> _saveAndShow(Map<String, dynamic> res) async {
    setState(() => _result = res);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _resultKey.currentContext;
      if (ctx != null && mounted) {
        Scrollable.ensureVisible(
          ctx,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
          alignment: 0.02,
        );
      }
    });
    try {
      await ref.read(localDbProvider).saveScan(res);
    } catch (_) {}
  }

  String _sourceDisplayName(String? source) {
    switch (source) {
      case 'telegram':
        return 'Telegram';
      case 'facebook':
        return 'Facebook';
      case 'messenger':
        return 'Messenger';
      case 'whatsapp':
        return 'WhatsApp';
      case 'sms':
        return 'SMS';
      case 'email':
        return 'Email';
      default:
        return '';
    }
  }

  Future<void> _handleIncomingShare(SharedPayload shared) async {
    if (!mounted) return;
    final s = ref.read(stringsProvider);
    final srcLabel = _sourceDisplayName(shared.source);
    final allowedSources = const {
      'telegram',
      'facebook',
      'messenger',
      'sms',
      'whatsapp',
      'email',
      'other',
    };

    if (shared.kind == 'image' &&
        shared.filePath != null &&
        shared.filePath!.isNotEmpty) {
      try {
        final file = File(shared.filePath!);
        if (await file.exists()) {
          final bytes = await file.readAsBytes();
          final filename = p.basename(file.path);
          if (!mounted) return;
          setState(() {
            _mode = ScanMode.message;
            if (shared.source != null &&
                allowedSources.contains(shared.source)) {
              _messageSource = shared.source!;
            }
            _sharedImageBytes = bytes;
            _sharedImageName = filename;
            if (shared.text != null && shared.text!.trim().isNotEmpty) {
              _messageCtrl.text = shared.text!.trim();
            }
            _result = null;
            _sharedBanner = srcLabel.isNotEmpty
                ? s.t(
                    'បានទទួលរូបថតពី $srcLabel — យល់ព្រមដើម្បីអានអក្សរ (OCR)',
                    'Received screenshot from $srcLabel — allow OCR to read text',
                  )
                : s.t(
                    'បានទទួលរូបថតដែលចែករំលែក — យល់ព្រមដើម្បីអានអក្សរ (OCR)',
                    'Received shared screenshot — allow OCR to read text',
                  );
          });
          await _runOcrOnBytes(bytes, filename);
          return;
        }
      } catch (_) {}
    }

    if (shared.text != null && shared.text!.trim().isNotEmpty) {
      final txt = shared.text!.trim();
      final looksLikeUrl =
          RegExp(r'^https?://\S+$', caseSensitive: false).hasMatch(txt);
      setState(() {
        _result = null;
        _sharedImageBytes = null;
        _sharedImageName = null;
        if (shared.source != null && allowedSources.contains(shared.source)) {
          _messageSource = shared.source!;
        }
        if (looksLikeUrl) {
          _mode = ScanMode.url;
          _urlCtrl.text = txt;
        } else {
          _mode = ScanMode.message;
          _messageCtrl.text = txt;
        }
        _sharedBanner = srcLabel.isNotEmpty
            ? s.t(
                'បានទទួលពី $srcLabel — កំពុងវិភាគដោយស្វ័យប្រវត្តិ',
                'Shared from $srcLabel — analyzing automatically',
              )
            : s.t(
                'បានទទួលខ្លឹមសារដែលចែករំលែក — កំពុងវិភាគដោយស្វ័យប្រវត្តិ',
                'Shared content received — analyzing automatically',
              );
      });

      if (looksLikeUrl) {
        await _analyzeUrl();
      } else {
        await _analyzeMessage();
      }
    }
  }

  Future<void> _runOcrOnBytes(Uint8List bytes, String filename) async {
    final s = ref.read(stringsProvider);
    final ok = await _askConsent(s.consentTitle, s.ocrConsentBody);
    if (!ok || !mounted) return;

    setState(() {
      _busy = true;
      _statusMessage =
          s.t('កំពុងអានអក្សរពីរូបថត...', 'Reading text from screenshot...');
    });
    try {
      final text = await ref.read(apiClientProvider).ocrImage(
            bytes: bytes,
            filename: filename,
          );
      if (mounted) {
        setState(() {
          _messageCtrl.text = text;
          _sharedBanner = s.t(
            'អានអក្សររួចរាល់! សូមពិនិត្យអក្សរខាងក្រោម ហើយចុច «ពិនិត្យឥឡូវនេះ»។',
            'Text extracted! Review below, then tap "Analyze Now".',
          );
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              s.t(
                'សូមពិនិត្យអក្សរខាងក្រោមមុនពេលចុចវិភាគ។',
                'Review the extracted text below before analyzing.',
              ),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _statusMessage = null;
        });
      }
    }
  }

  Future<void> _runOcr() async {
    final s = ref.read(stringsProvider);
    final ok = await _askConsent(s.consentTitle, s.ocrConsentBody);
    if (!ok) return;

    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery);
    if (picked == null) return;

    setState(() {
      _busy = true;
      _statusMessage =
          s.t('កំពុងអានអក្សរពីរូបថត...', 'Reading text from screenshot...');
    });
    try {
      final bytes = await picked.readAsBytes();
      setState(() {
        _sharedImageBytes = bytes;
        _sharedImageName = picked.name;
      });
      final text = await ref.read(apiClientProvider).ocrImage(
            bytes: bytes,
            filename: picked.name,
          );
      if (mounted) {
        _messageCtrl.text = text;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              s.t(
                'សូមពិនិត្យអក្សរខាងក្រោមមុនពេលចុចវិភាគ។',
                'Review the extracted text below before analyzing.',
              ),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _statusMessage = null;
        });
      }
    }
  }

  Future<void> _analyzeMessage() async {
    final text = _messageCtrl.text.trim();
    if (text.length < 3) return;
    final s = ref.read(stringsProvider);
    final api = ref.read(apiClientProvider);

    var allowExternalAi = false;
    try {
      final opts = await api.getScanOptions();
      if (opts['ai_available'] == true && opts['ai_external'] == true) {
        allowExternalAi = await _askConsent(
          s.consentTitle,
          s.externalAiConsentBody,
        );
      }
    } catch (_) {}

    if (!mounted) return;
    setState(() {
      _busy = true;
      _statusMessage = s.t('កំពុងវិភាគសារ...', 'Analyzing message...');
    });

    try {
      final res = await api.scanMessage(
        text: text,
        source: _messageSource,
        allowExternalAi: allowExternalAi,
      );
      await _saveAndShow(res);
    } on ApiException catch (e) {
      if (e.code == 'network_unavailable') {
        final offline = await ref.read(offlineScannerProvider.future);
        await _saveAndShow(offline.analyzeMessage(text));
      } else if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (_) {
      final offline = await ref.read(offlineScannerProvider.future);
      await _saveAndShow(offline.analyzeMessage(text));
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _statusMessage = null;
        });
      }
    }
  }

  Future<void> _analyzeUrl() async {
    final url = _urlCtrl.text.trim();
    if (url.length < 3) return;
    final s = ref.read(stringsProvider);
    setState(() {
      _busy = true;
      _statusMessage = s.t('កំពុងពិនិត្យតំណភ្ជាប់...', 'Inspecting URL...');
    });
    try {
      final res = await ref.read(apiClientProvider).scanUrl(url);
      await _saveAndShow(res);
    } on ApiException catch (e) {
      if (e.code == 'network_unavailable') {
        await _runOfflineUrl(url);
      } else if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (_) {
      await _runOfflineUrl(url);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _statusMessage = null;
        });
      }
    }
  }

  Future<void> _runOfflineUrl(String url) async {
    try {
      final offline = await ref.read(offlineScannerProvider.future);
      await _saveAndShow(offline.analyzeUrl(url));
    } on InvalidUrlException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  Future<void> _analyzeQr([String? overridePayload]) async {
    final payload = (overridePayload ?? _qrCtrl.text).trim();
    if (payload.isEmpty) return;
    final s = ref.read(stringsProvider);
    setState(() {
      _cameraActive = false;
      _busy = true;
      _statusMessage = s.t('កំពុងពិនិត្យកូដ QR...', 'Inspecting QR payload...');
    });
    try {
      final res = await ref.read(apiClientProvider).scanQr(payload);
      await _saveAndShow(res);
    } on ApiException catch (e) {
      if (e.code == 'network_unavailable') {
        final offline = await ref.read(offlineScannerProvider.future);
        await _saveAndShow(offline.analyzeQr(payload));
      } else if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (_) {
      final offline = await ref.read(offlineScannerProvider.future);
      await _saveAndShow(offline.analyzeQr(payload));
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _statusMessage = null;
        });
      }
    }
  }

  Future<void> _pickFile() async {
    final res = await FilePicker.platform.pickFiles(withData: true);
    if (res == null || res.files.isEmpty) return;
    final file = res.files.first;
    Uint8List? bytes = file.bytes;
    if (bytes == null && file.path != null) {
      bytes = await File(file.path!).readAsBytes();
    }
    if (bytes == null) return;
    setState(() {
      _fileName = file.name;
      _fileBytes = bytes;
      _fileSha256 = OfflineScanner.computeSha256(bytes!);
    });
  }

  Future<void> _scanFileHashOnly() async {
    if (_fileName == null || _fileBytes == null || _fileSha256 == null) return;
    final s = ref.read(stringsProvider);
    setState(() {
      _busy = true;
      _statusMessage = s.t(
        'កំពុងពិនិត្យស្នាមម្រាមដៃ SHA-256...',
        'Checking SHA-256 fingerprint...',
      );
    });
    try {
      final res = await ref.read(apiClientProvider).scanHash(
            sha256: _fileSha256!,
            filename: _fileName!,
            size: _fileBytes!.length,
          );
      await _saveAndShow(res);
    } catch (_) {
      final offline = await ref.read(offlineScannerProvider.future);
      await _saveAndShow(offline.analyzeFileOffline(_fileName!, _fileBytes!));
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _statusMessage = null;
        });
      }
    }
  }

  Future<void> _runHybridLargeFileScan() async {
    final api = ref.read(apiClientProvider);
    final offline = await ref.read(offlineScannerProvider.future);
    final local = offline.analyzeFileOffline(_fileName!, _fileBytes!);

    Map<String, dynamic> remote;
    try {
      remote = await api.scanHash(
        sha256: _fileSha256!,
        filename: _fileName!,
        size: _fileBytes!.length,
      );
    } catch (_) {
      await _saveAndShow(local);
      return;
    }

    final remoteFindings =
        (remote['findings'] as List? ?? []).cast<Map<String, dynamic>>();
    final localFindings =
        (local['findings'] as List? ?? []).cast<Map<String, dynamic>>();
    final seenCodes = remoteFindings.map((f) => f['code']).toSet();
    final mergedFindings = [
      ...remoteFindings,
      for (final f in localFindings)
        if (!seenCodes.contains(f['code'])) f,
    ];

    final remoteScore = remote['risk_score'] as int?;
    final localScore = local['risk_score'] as int?;
    final bestLocal = (localScore ?? -1) > (remoteScore ?? -1);
    final mergedScore = bestLocal ? localScore : remoteScore;
    final base = bestLocal ? local : remote;

    final remoteSources =
        (remote['sources'] as List? ?? []).cast<Map<String, dynamic>>();
    final merged = <String, dynamic>{
      ...base,
      'id': remote['id'] ?? base['id'],
      'offline': false,
      'risk_score': mergedScore,
      'findings': mergedFindings,
      'sources': [
        ...remoteSources,
        {
          'name': 'On-device static file inspection',
          'status': localFindings.isEmpty ? 'clean' : 'match',
          'detail': '',
        },
      ],
    };
    await _saveAndShow(merged);
  }

  Future<void> _scanFileUpload() async {
    if (_fileName == null || _fileBytes == null || _fileSha256 == null) return;
    final s = ref.read(stringsProvider);
    final ok = await _askConsent(s.consentTitle, s.fileUploadConsentBody);
    if (!ok) return;

    setState(() {
      _busy = true;
      _statusMessage =
          s.t('កំពុងផ្ញើ និងស្កេនឯកសារ...', 'Uploading & scanning file...');
    });
    try {
      // Serverless hosts (e.g. Vercel) reject uploads > 4.5 MB with HTTP 413.
      // For larger files, combine on-device static inspection with live VirusTotal SHA-256 lookup.
      if (_fileBytes!.length > 4 * 1024 * 1024) {
        await _runHybridLargeFileScan();
        return;
      }

      final api = ref.read(apiClientProvider);
      final accepted = await api.scanFileUpload(
        bytes: _fileBytes!,
        filename: _fileName!,
      );
      final scanId = accepted['id'] as String;
      final token = accepted['result_token'] as String?;

      Map<String, dynamic> latest = accepted;
      for (var i = 0; i < 30; i++) {
        if (latest['status'] != 'pending') break;
        await Future<void>.delayed(const Duration(seconds: 2));
        latest = await api.getScanResult(scanId, resultToken: token);
      }
      await _saveAndShow(latest);
    } on ApiException catch (e) {
      if (e.statusCode == 413 ||
          e.message.toLowerCase().contains('too large')) {
        await _runHybridLargeFileScan();
      } else if (e.code == 'network_unavailable') {
        final offline = await ref.read(offlineScannerProvider.future);
        await _saveAndShow(offline.analyzeFileOffline(_fileName!, _fileBytes!));
      } else if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _statusMessage = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);

    final shared = ref.watch(pendingShareProvider);
    if (shared != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref.read(pendingShareProvider.notifier).state = null;
        _handleIncomingShare(shared);
      });
    }

    return AuroraBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: Text(s.tabScan)),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            if (_sharedBanner != null) ...[
              GlassCard(
                highlightCyan: true,
                borderRadius: 16,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(
                  children: [
                    const Icon(
                      Icons.share_rounded,
                      size: 18,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _sharedBanner!,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(
                        Icons.close,
                        size: 16,
                        color: Colors.white70,
                      ),
                      onPressed: () => setState(() => _sharedBanner = null),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            SegmentedButton<ScanMode>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                  value: ScanMode.message,
                  label: Text(
                    s.scanMessage,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                ButtonSegment(
                  value: ScanMode.url,
                  label: Text(
                    s.scanUrl,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                ButtonSegment(
                  value: ScanMode.qr,
                  label: Text(
                    s.scanQr,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                ButtonSegment(
                  value: ScanMode.file,
                  label: Text(
                    s.scanFile,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
              selected: {_mode},
              onSelectionChanged: (set) => setState(() {
                _mode = set.first;
                _cameraActive = false;
              }),
            ),
            const SizedBox(height: 16),
            GlassCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_mode == ScanMode.message) ...[
                    DropdownButtonFormField<String>(
                      key: ValueKey(_messageSource),
                      initialValue: _messageSource,
                      isExpanded: true,
                      dropdownColor: AppTheme.bgDarkSurface,
                      decoration: InputDecoration(
                        labelText: s.t('ប្រភពសារ', 'Message source'),
                      ),
                      items: const [
                        DropdownMenuItem(
                            value: 'telegram', child: Text('Telegram')),
                        DropdownMenuItem(
                            value: 'facebook', child: Text('Facebook')),
                        DropdownMenuItem(
                            value: 'messenger', child: Text('Messenger')),
                        DropdownMenuItem(value: 'sms', child: Text('SMS')),
                        DropdownMenuItem(
                            value: 'whatsapp', child: Text('WhatsApp')),
                        DropdownMenuItem(value: 'email', child: Text('Email')),
                        DropdownMenuItem(value: 'other', child: Text('Other')),
                      ],
                      onChanged: (v) =>
                          setState(() => _messageSource = v ?? 'other'),
                    ),
                    if (_sharedImageBytes != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppTheme.cyanGlow.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.memory(
                                _sharedImageBytes!,
                                width: 52,
                                height: 52,
                                fit: BoxFit.cover,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _sharedImageName ?? 'screenshot.png',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    s.t(
                                      'រូបថតអេក្រង់ដែលបានភ្ជាប់',
                                      'Attached screenshot',
                                    ),
                                    style:
                                        Theme.of(context).textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            TextButton(
                              onPressed: _busy
                                  ? null
                                  : () => _runOcrOnBytes(
                                        _sharedImageBytes!,
                                        _sharedImageName ?? 'screenshot.jpg',
                                      ),
                              child: Text(s.t('អាន OCR', 'Read OCR')),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.close, size: 16),
                              onPressed: () => setState(() {
                                _sharedImageBytes = null;
                                _sharedImageName = null;
                              }),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    TextField(
                      controller: _messageCtrl,
                      maxLines: 5,
                      decoration: InputDecoration(hintText: s.pasteMessageHint),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Flexible(
                          child: OutlinedButton.icon(
                            onPressed: _busy ? null : _runOcr,
                            icon: const Icon(
                              Icons.document_scanner_outlined,
                              size: 18,
                            ),
                            label: Text(
                              s.ocrScreenshot,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: CyanPillButton(
                            onPressed: _busy ? null : _analyzeMessage,
                            icon: Icons.shield_outlined,
                            label: s.analyzeNow,
                          ),
                        ),
                      ],
                    ),
                  ] else if (_mode == ScanMode.url) ...[
                    TextField(
                      controller: _urlCtrl,
                      keyboardType: TextInputType.url,
                      decoration: InputDecoration(hintText: s.pasteUrlHint),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      s.urlSafetyNote,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 12),
                    CyanPillButton(
                      onPressed: _busy ? null : _analyzeUrl,
                      icon: Icons.search_rounded,
                      label: s.analyzeNow,
                    ),
                  ] else if (_mode == ScanMode.qr) ...[
                    if (_cameraActive)
                      SizedBox(
                        height: 240,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: MobileScanner(
                            onDetect: (capture) {
                              final raw = capture.barcodes.firstOrNull?.rawValue;
                              if (raw != null && raw.isNotEmpty) {
                                _qrCtrl.text = raw;
                                _analyzeQr(raw);
                              }
                            },
                          ),
                        ),
                      ),
                    if (_cameraActive) const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () =>
                          setState(() => _cameraActive = !_cameraActive),
                      icon: Icon(
                        _cameraActive ? Icons.stop : Icons.qr_code_scanner,
                      ),
                      label: Text(
                        _cameraActive
                            ? s.t('បិទកាមេរ៉ា', 'Stop Camera')
                            : s.t(
                                'ស្កេនកូដ QR ដោយកាមេរ៉ា',
                                'Scan QR with Camera',
                              ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _qrCtrl,
                      maxLines: 3,
                      decoration: InputDecoration(hintText: s.pasteQrHint),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      s.qrSafetyNote,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 12),
                    CyanPillButton(
                      onPressed: _busy ? null : () => _analyzeQr(),
                      icon: Icons.verified_user_outlined,
                      label: s.analyzeNow,
                    ),
                  ] else if (_mode == ScanMode.file) ...[
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _pickFile,
                      icon: const Icon(Icons.attach_file),
                      label: Text(s.t('ជ្រើសរើសឯកសារ', 'Choose File')),
                    ),
                    if (_fileName != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.14),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _fileName!,
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            Text(
                              '${((_fileBytes?.length ?? 0) / 1024).toStringAsFixed(1)} KB',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(height: 4),
                            SelectableText(
                              'SHA-256: ${_fileSha256 ?? ''}',
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 11,
                                color: AppTheme.cyanGlow,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      CyanPillButton(
                        onPressed: _busy ? null : _scanFileHashOnly,
                        icon: Icons.fingerprint,
                        label: s.hashOnlyCheck,
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: _busy ? null : _scanFileUpload,
                        icon: const Icon(Icons.cloud_upload_outlined),
                        label: Text(s.fullFileScan),
                      ),
                    ],
                  ],
                ],
              ),
            ),
            if (_busy) ...[
              const SizedBox(height: 16),
              GlassCard(
                borderRadius: 16,
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppTheme.cyanGlow,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: Text(_statusMessage ?? '...')),
                  ],
                ),
              ),
            ],
            if (_result != null) ...[
              SizedBox(key: _resultKey, height: 16),
              ScanResultCard(
                result: _result!,
                scannedText: _mode == ScanMode.message
                    ? _messageCtrl.text
                    : (_mode == ScanMode.qr ? _qrCtrl.text : _fileName),
                scannedUrl: _mode == ScanMode.url ? _urlCtrl.text : null,
                scanMode: _mode.name,
                messageSource: _messageSource,
                sharedImageFilename: _sharedImageName,
                sharedImageBytes: _sharedImageBytes,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
