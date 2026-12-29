import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/aurora_widgets.dart';
import '../../providers/app_providers.dart';

class AcademyScreen extends ConsumerStatefulWidget {
  const AcademyScreen({super.key});

  @override
  ConsumerState<AcademyScreen> createState() => _AcademyScreenState();
}

class _AcademyScreenState extends ConsumerState<AcademyScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  List<Map<String, dynamic>> _courses = [];
  Map<String, dynamic>? _progress;
  bool _loading = true;

  final List<Map<String, String>> _messages = [];
  final _chatCtrl = TextEditingController();
  bool _chatBusy = false;
  bool? _externalAiConsent;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    _chatCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final api = ref.read(apiClientProvider);
    try {
      final courses = await api.getCourses();
      if (mounted) setState(() => _courses = courses);
    } catch (_) {}

    if (ref.read(authProvider).valueOrNull != null) {
      try {
        final prog = await api.getAcademyProgress();
        if (mounted) setState(() => _progress = prog);
      } catch (_) {}
    }
    if (mounted) setState(() => _loading = false);
  }

  String _pick(dynamic map, String locale) {
    if (map is Map) {
      return locale == 'en'
          ? (map['en']?.toString() ?? '')
          : (map['km']?.toString() ?? map['en']?.toString() ?? '');
    }
    return map?.toString() ?? '';
  }

  TextSpan _formatChatText(String raw, {required bool isUser}) {
    final baseStyle = TextStyle(
      color: isUser ? Colors.white : null,
      height: 1.4,
    );
    final boldStyle = baseStyle.copyWith(fontWeight: FontWeight.bold);
    final cleaned = raw.replaceAll(RegExp(r'^#{1,3}\s+', multiLine: true), '');
    final spans = <TextSpan>[];
    final pattern = RegExp(r'\*\*(.+?)\*\*');
    var last = 0;
    for (final match in pattern.allMatches(cleaned)) {
      if (match.start > last) {
        spans.add(TextSpan(text: cleaned.substring(last, match.start)));
      }
      spans.add(TextSpan(text: match.group(1), style: boldStyle));
      last = match.end;
    }
    if (last < cleaned.length) {
      spans.add(TextSpan(text: cleaned.substring(last)));
    }
    return TextSpan(style: baseStyle, children: spans);
  }

  Future<void> _sendChat([String? preset]) async {
    if (_chatBusy) return;
    final text = (preset ?? _chatCtrl.text).trim();
    if (text.isEmpty) return;
    final s = ref.read(stringsProvider);
    final locale = ref.read(localeProvider);
    final api = ref.read(apiClientProvider);

    setState(() => _chatBusy = true);

    var allowExternalAi = _externalAiConsent == true;
    if (_externalAiConsent == null) {
      try {
        final opts = await api.getScanOptions();
        if (opts['ai_available'] == true && opts['ai_external'] == true) {
          if (!mounted) return;
          final ok = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: Text(s.consentTitle),
              content: Text(s.externalAiConsentBody),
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
          if (!mounted) return;
          if (ok == null) {
            // Dialog dismissed without choosing
            setState(() => _chatBusy = false);
            return;
          }
          _externalAiConsent = ok;
          allowExternalAi = ok;
        }
      } catch (_) {}
    }

    if (!mounted) return;
    setState(() {
      _messages.add({'role': 'user', 'content': text});
      _chatCtrl.clear();
    });

    try {
      // Build strictly alternating user -> assistant -> ... -> user turns (<= 4000 chars each),
      // excluding local error bubbles so a failed request never poisons future turns.
      final validTurns = <Map<String, String>>[];
      for (final m in _messages) {
        if (m['error'] == 'true') continue;
        final role = m['role'] ?? 'user';
        final content = (m['content'] ?? '').trim();
        if (content.isEmpty) continue;
        final clipped =
            content.length > 3800 ? content.substring(0, 3800) : content;
        if (validTurns.isEmpty && role != 'user') continue;
        if (validTurns.isNotEmpty && validTurns.last['role'] == role) {
          validTurns[validTurns.length - 1] = {
            'role': role,
            'content': clipped,
          };
        } else {
          validTurns.add({'role': role, 'content': clipped});
        }
      }
      var history = validTurns.length > 19
          ? validTurns.sublist(validTurns.length - 19)
          : validTurns;
      if (history.isNotEmpty && history.first['role'] != 'user') {
        history = history.sublist(1);
      }

      final reply = await api.chatAssistant(
        messages: history,
        locale: locale,
        allowExternalAi: allowExternalAi,
      );
      if (mounted) {
        final answer = (reply['answer'] as String?) ??
            (reply['reply'] as String?) ??
            (reply['message'] as String?) ??
            '';
        final notice = (reply['notice'] as String?) ?? '';
        final srcList = (reply['sources'] as List? ?? [])
            .whereType<Map>()
            .map((e) => e['title']?.toString() ?? '')
            .where((t) => t.isNotEmpty)
            .toList();
        setState(() {
          _messages.add({
            'role': 'assistant',
            'content': answer.trim(),
            if (notice.isNotEmpty) 'notice': notice,
            if (srcList.isNotEmpty) 'sources': srcList.join(' • '),
          });
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _messages.add({
            'role': 'assistant',
            'error': 'true',
            'content': s.t(
              'មិនអាចភ្ជាប់ជំនួយការបានទេឥឡូវនេះ៖ $e',
              'Assistant unavailable right now: $e',
            ),
          });
        });
      }
    } finally {
      if (mounted) setState(() => _chatBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(localeProvider);
    final s = ref.watch(stringsProvider);
    final user = ref.watch(authProvider).valueOrNull;

    return AuroraBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Text(s.tabLearn),
          bottom: TabBar(
            controller: _tabs,
            tabs: [
              Tab(text: s.courses),
              Tab(text: s.aiAssistant),
              Tab(text: s.myProgress),
            ],
          ),
        ),
        body: TabBarView(
          controller: _tabs,
          children: [
            // 1. Courses
            RefreshIndicator(
              onRefresh: _load,
              child: _loading && _courses.isEmpty
                  ? const Center(child: CircularProgressIndicator())
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: _courses.length,
                      itemBuilder: (ctx, i) {
                        final c = _courses[i];
                        final done = (c['completed_lessons'] as int?) ?? 0;
                        final total = (c['lesson_count'] as int?) ?? 0;
                        return GlassCard(
                          margin: const EdgeInsets.only(bottom: 10),
                          borderRadius: 18,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          onTap: () {
                            Navigator.of(context)
                                .push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => CourseDetailScreen(
                                      courseId: c['id'] as String,
                                    ),
                                  ),
                                )
                                .then((_) => _load());
                          },
                          child: Row(
                            children: [
                              CircleAvatar(
                                backgroundColor:
                                    AppTheme.cyanMid.withValues(alpha: 0.28),
                                foregroundColor: AppTheme.cyanGlow,
                                child: Text(
                                  '${i + 1}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _pick(c['title'], locale),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 14.5,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      _pick(c['summary'], locale),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style:
                                          Theme.of(context).textTheme.bodySmall,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '$done / $total ${s.t('មេរៀន', 'lessons')}',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: AppTheme.cyanGlow,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              const Icon(Icons.arrow_forward_rounded, size: 18),
                            ],
                          ),
                        );
                      },
                    ),
            ),

            // 2. AI Assistant (mirrors Screen 3 of the reference with glowing CyberEnergyOrb!)
            Column(
              children: [
                Expanded(
                  child: _messages.isEmpty
                      ? ListView(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 22,
                          ),
                          children: [
                            const Center(
                              child: CyberEnergyOrb(
                                size: 164,
                                icon: Icons.auto_awesome,
                              ),
                            ),
                            const SizedBox(height: 22),
                            Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: s.t(
                                      'សួស្តី! ខ្ញុំអាចជួយឆ្លើយសំណួរអំពី ',
                                      'Hello! I can help you ',
                                    ),
                                    style: const TextStyle(
                                      color: AppTheme.cyanGlow,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  TextSpan(
                                    text: s.t(
                                      'ការបោកប្រាស់តាម Telegram, KHQR, ការការពារគណនីធនាគារ និងជំហានបន្ទាន់។',
                                      'spot Telegram & KHQR scams, protect banking accounts, and respond safely.',
                                    ),
                                  ),
                                ],
                              ),
                              textAlign: TextAlign.center,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyLarge
                                  ?.copyWith(height: 1.45),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              s.t(
                                'ការជជែកនេះមិនត្រូវបានរក្សាទុកលើម៉ាស៊ីនមេទេ។ កុំចែករំលែក OTP ឬពាក្យសម្ងាត់។',
                                'Conversations are not stored on the server. Never share OTPs or passwords.',
                              ),
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(height: 18),
                            Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                ActionChip(
                                  label: Text(
                                    s.t(
                                      'របៀបការពារ Telegram?',
                                      'How to secure Telegram?',
                                    ),
                                  ),
                                  onPressed: () => _sendChat(
                                    s.t(
                                      'តើត្រូវការពារគណនី Telegram ពីជនបោកប្រាស់ដោយរបៀបណា?',
                                      'How do I protect my Telegram account from hijack scams?',
                                    ),
                                  ),
                                ),
                                ActionChip(
                                  label: Text(
                                    s.t(
                                      'តើសញ្ញាបោកប្រាស់ OTP មានអ្វីខ្លះ?',
                                      'Signs of an OTP scam?',
                                    ),
                                  ),
                                  onPressed: () => _sendChat(
                                    s.t(
                                      'តើសញ្ញាព្រមាននៃការលួចលេខកូដ OTP មានអ្វីខ្លះ?',
                                      'What are the warning signs of an OTP scam?',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(14),
                          itemCount: _messages.length + (_chatBusy ? 1 : 0),
                          itemBuilder: (ctx, i) {
                            if (_chatBusy && i == _messages.length) {
                              return Align(
                                alignment: Alignment.centerLeft,
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.08),
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(
                                      color:
                                          Colors.white.withValues(alpha: 0.14),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const SizedBox(
                                        width: 14,
                                        height: 14,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: AppTheme.cyanGlow,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        s.t('កំពុងគិត...', 'Thinking...'),
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }
                            final m = _messages[i];
                            final isUser = m['role'] == 'user';
                            final notice = m['notice'];
                            final sources = m['sources'];
                            return Align(
                              alignment: isUser
                                  ? Alignment.centerRight
                                  : Alignment.centerLeft,
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.all(13),
                                constraints:
                                    const BoxConstraints(maxWidth: 320),
                                decoration: BoxDecoration(
                                  gradient: isUser
                                      ? const LinearGradient(
                                          colors: [
                                            Color(0xFF1AA7BD),
                                            Color(0xFF0E6C85),
                                          ],
                                        )
                                      : null,
                                  color: isUser
                                      ? null
                                      : Colors.white.withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: isUser
                                        ? AppTheme.cyanGlow
                                            .withValues(alpha: 0.5)
                                        : Colors.white.withValues(alpha: 0.14),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text.rich(
                                      _formatChatText(
                                        m['content'] ?? '',
                                        isUser: isUser,
                                      ),
                                    ),
                                    if (!isUser &&
                                        sources != null &&
                                        sources.isNotEmpty) ...[
                                      const SizedBox(height: 8),
                                      Text(
                                        '${s.t('ប្រភព៖', 'Sources:')} $sources',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: AppTheme.cyanGlow,
                                        ),
                                      ),
                                    ],
                                    if (!isUser &&
                                        notice != null &&
                                        notice.isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        notice,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(fontSize: 11),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
                  child: Row(
                    children: [
                      if (_messages.isNotEmpty) ...[
                        CircleOutlineIcon(
                          icon: Icons.close_rounded,
                          size: 42,
                          onTap: () => setState(() => _messages.clear()),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Expanded(
                        child: TextField(
                          controller: _chatCtrl,
                          decoration: InputDecoration(
                            hintText: s.t(
                              'សួរអំពីសុវត្ថិភាពសាយប័រ...',
                              'Ask a cybersecurity question...',
                            ),
                          ),
                          onSubmitted: (_) => _sendChat(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(
                            colors: [AppTheme.cyanGlow, AppTheme.cyanDeep],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AppTheme.cyanGlow.withValues(alpha: 0.35),
                              blurRadius: 12,
                            ),
                          ],
                        ),
                        child: IconButton(
                          onPressed: _chatBusy ? null : () => _sendChat(),
                          icon: const Icon(
                            Icons.send_rounded,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            // 3. My Progress
            user == null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: GlassCard(
                        padding: const EdgeInsets.all(20),
                        child: Text(
                          s.t(
                            'សូមចូលគណនីនៅផ្ទាំង "បន្ថែម" ដើម្បីរក្សាទុក XP និងវិញ្ញាបនបត្រ។',
                            'Sign in on the More tab to track XP, achievements, and certificates.',
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (_progress != null) ...[
                        GlassCard(
                          highlightCyan: true,
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              const CircleOutlineIcon(
                                icon: Icons.emoji_events_rounded,
                                size: 46,
                                iconSize: 24,
                                tint: Colors.white,
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Level ${_progress!['level']} • ${_progress!['xp']} XP',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Text(
                                      '${_progress!['lessons_completed']} / ${_progress!['lessons_total']} ${s.t('មេរៀនបានបញ្ចប់', 'lessons completed')}',
                                      style: TextStyle(
                                        color:
                                            Colors.white.withValues(alpha: 0.88),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          s.t('វិញ្ញាបនបត្រ', 'Certificates'),
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: 6),
                        for (final cert
                            in (_progress!['certificates'] as List? ?? []))
                          GlassCard(
                            margin: const EdgeInsets.only(bottom: 8),
                            borderRadius: 16,
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.verified_outlined,
                                  color: AppTheme.cyanGlow,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(_pick(cert['course'], locale)),
                                      Text(
                                        'Serial: ${cert['serial']}',
                                        style: const TextStyle(
                                          fontFamily: 'monospace',
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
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

class CourseDetailScreen extends ConsumerStatefulWidget {
  const CourseDetailScreen({super.key, required this.courseId});

  final String courseId;

  @override
  ConsumerState<CourseDetailScreen> createState() => _CourseDetailScreenState();
}

class _CourseDetailScreenState extends ConsumerState<CourseDetailScreen> {
  Map<String, dynamic>? _course;
  final Map<String, int> _answers = {};
  Map<String, dynamic>? _quizResult;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final data = await ref.read(apiClientProvider).getCourse(widget.courseId);
    if (mounted) setState(() => _course = data);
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
    final user = ref.watch(authProvider).valueOrNull;

    if (_course == null) {
      return const AuroraBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    final lessons =
        (_course!['lessons'] as List? ?? []).cast<Map<String, dynamic>>();
    final quiz = _course!['quiz'] as Map<String, dynamic>?;
    final questions =
        (quiz?['questions'] as List? ?? []).cast<Map<String, dynamic>>();

    return AuroraBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: Text(_pick(_course!['title'], locale))),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final l in lessons)
              GlassCard(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _pick(l['title'], locale),
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        if (l['completed'] == true)
                          const Icon(
                            Icons.check_circle,
                            color: AppTheme.cyanGlow,
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(_pick(l['body'], locale)),
                    if (user != null && l['completed'] != true) ...[
                      const SizedBox(height: 10),
                      OutlinedButton(
                        onPressed: () async {
                          await ref
                              .read(apiClientProvider)
                              .completeLesson(l['id'] as String);
                          await _load();
                        },
                        child: Text(
                          s.t('បញ្ចប់មេរៀន (+20 XP)', 'Mark Complete'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            if (quiz != null && questions.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                s.t('សំណួរវាយតម្លៃ', 'Course Quiz'),
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              for (final q in questions)
                GlassCard(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _pick(q['prompt'], locale),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 6),
                      RadioGroup<int>(
                        groupValue: _answers[q['id'] as String],
                        onChanged: (v) {
                          if (v != null) {
                            setState(() => _answers[q['id'] as String] = v);
                          }
                        },
                        child: Column(
                          children: [
                            for (var idx = 0;
                                idx < (q['choices'] as List).length;
                                idx++)
                              RadioListTile<int>(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                value: idx,
                                title: Text(
                                  _pick((q['choices'] as List)[idx], locale),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              CyanPillButton(
                onPressed: () async {
                  final res = await ref.read(apiClientProvider).submitQuiz(
                        quizId: quiz['id'] as String,
                        answers: _answers,
                      );
                  if (mounted) setState(() => _quizResult = res);
                },
                label: s.t('ដាក់ស្នើចម្លើយ', 'Submit Quiz'),
              ),
              if (_quizResult != null) ...[
                const SizedBox(height: 12),
                GlassCard(
                  highlightCyan: _quizResult!['passed'] == true,
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${_quizResult!['passed'] == true ? s.t('ជាប់!', 'Passed!') : s.t('សូមព្យាយាមម្តងទៀត', 'Try again')} (${_quizResult!['score']}%)',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      if (_quizResult!['certificate'] != null)
                        Text(
                          'Certificate: ${_quizResult!['certificate']}',
                          style: const TextStyle(fontFamily: 'monospace'),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
