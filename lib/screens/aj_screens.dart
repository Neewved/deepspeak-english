import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../logic/study_plan.dart';
import '../models/aj.dart';
import '../models/progress.dart';
import '../services/aj_voice.dart';
import '../ui/bulk_download_card.dart';
import '../ui/widgets.dart';
import 'aj_gap_screen.dart';
import 'aj_track_screen.dart';
import 'dictation_screen.dart';
import 'ministory_screen.dart';
import 'shadow_screen.dart';
import 'vocab_screen.dart';

String _hm(int seconds) {
  final h = seconds ~/ 3600, m = (seconds % 3600) ~/ 60;
  return h > 0 ? '$h giờ $m phút' : '$m phút';
}

/// Loads the AJ Hoge catalog once, showing a spinner meanwhile.
class AjLoader extends StatelessWidget {
  const AjLoader({super.key, required this.builder});
  final Widget Function(BuildContext, AjLibrary) builder;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final ready = app.aj;
    if (ready != null) return builder(context, ready);
    return FutureBuilder<AjLibrary>(
      future: app.loadAj(DefaultAssetBundle.of(context)),
      builder: (context, snap) {
        if (snap.hasData) return builder(context, snap.data!);
        if (snap.hasError) {
          return const Center(child: Text('Không đọc được bộ bài AJ Hoge.'));
        }
        return const Center(child: CircularProgressIndicator());
      },
    );
  }
}

const _rules = [
  'Học cụm từ, không học từ đơn lẻ.',
  'Không học ngữ pháp bằng quy tắc: nghe mini-story và góc nhìn để thấm.',
  'Học bằng tai, không bằng mắt: nghe trước, đọc sau.',
  'Học sâu: nghe một bài nhiều lần, khoảng 7 ngày rồi mới sang bài mới.',
  'Mini-story: trả lời to, nhanh mọi câu hỏi.',
  'Nghe tiếng Anh thật, nói tự nhiên của người bản xứ.',
  'Học trong trạng thái vui, thoải mái, có năng lượng.',
];

class AjLibraryScreen extends StatelessWidget {
  const AjLibraryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Effortless English · AJ Hoge')),
      body: AjLoader(
        builder: (context, lib) {
          final app = AppScope.of(context);
          final cur = app.currentAjUnit;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              HeroBanner(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${lib.courses.length} khóa · ${lib.unitCount} bài',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_hm(lib.courses.fold<int>(0, (a, c) => a + c.totalSeconds))} bài nghe. '
                      'File nghe tải từ kho tài liệu khi bạn mở bài.',
                    ),
                  ],
                ),
              ),
              if (cur != null) ...[
                const SizedBox(height: 12),
                Card(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  child: ListTile(
                    leading: const Icon(Icons.play_circle_fill, size: 36),
                    title: Text(
                      'Học tiếp: ${cur.title}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: Text(
                      '${lib.courseOf(cur).title} · lặp sâu ${app.progress.lesson(cur.id).deepDays}/$deepDaysTarget ngày',
                    ),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => AjUnitScreen(unitId: cur.id),
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              const SectionTitle('Các khóa'),
              for (final c in lib.courses) ...[
                _CourseCard(course: c),
                const SizedBox(height: 10),
              ],
              const SizedBox(height: 8),
              Card(
                child: ExpansionTile(
                  shape: const Border(),
                  leading: const Icon(Icons.lightbulb_outline),
                  title: const Text(
                    '7 nguyên tắc Effortless English',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  children: [
                    for (var i = 0; i < _rules.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${i + 1}. ',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Expanded(child: Text(_rules[i])),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              const _StorageCard(),
            ],
          );
        },
      ),
    );
  }
}

class _CourseCard extends StatelessWidget {
  const _CourseCard({required this.course});
  final AjCourse course;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final done = course.units
        .where((u) => app.progress.lesson(u.id).mastery >= 0.8)
        .length;
    final started = course.units
        .where((u) => app.progress.lesson(u.id).listens > 0)
        .length;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => AjCourseScreen(courseId: course.id),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              ScoreRing(
                value: course.units.isEmpty ? 0 : done / course.units.length,
                label: '${course.units.length}',
                size: 56,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      course.title,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(course.summaryVi),
                    const SizedBox(height: 4),
                    Text(
                      '${course.units.length} bài · ${_hm(course.totalSeconds)} · đã học $started, thành thạo $done',
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StorageCard extends StatefulWidget {
  const _StorageCard();

  @override
  State<_StorageCard> createState() => _StorageCardState();
}

class _StorageCardState extends State<_StorageCard> {
  int? _bytes;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  Future<void> _load() async {
    try {
      final b = await AppScope.read(context).ajAudio.usedBytes();
      if (mounted) setState(() => _bytes = b);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final b = _bytes;
    return Card(
      child: ListTile(
        leading: const Icon(Icons.sd_storage_outlined),
        title: const Text('Bài nghe đã tải'),
        subtitle: Text(
          b == null ? '...' : '${(b / 1e6).toStringAsFixed(0)} MB trên máy',
        ),
        trailing: b == null || b == 0
            ? null
            : TextButton(
                onPressed: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Xóa các bài nghe đã tải?'),
                      content: const Text(
                        'Tiến độ học vẫn giữ nguyên. Khi mở lại bài, app sẽ tải lại file nghe.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('Thôi'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('Xóa'),
                        ),
                      ],
                    ),
                  );
                  if (ok != true || !context.mounted) return;
                  await AppScope.read(context).ajAudio.clear();
                  await _load();
                },
                child: const Text('Xóa'),
              ),
      ),
    );
  }
}

class AjCourseScreen extends StatelessWidget {
  const AjCourseScreen({super.key, required this.courseId});
  final String courseId;

  @override
  Widget build(BuildContext context) {
    return AjLoader(
      builder: (context, lib) {
        final app = AppScope.of(context);
        final c = lib.courses.firstWhere((c) => c.id == courseId);
        return Scaffold(
          appBar: AppBar(title: Text(c.title)),
          body: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: c.units.length + 1,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, j) {
              if (j == 0) {
                return BulkDownloadCard(
                  id: c.id,
                  label: c.title,
                  tracks: [for (final u in c.units) ...u.audioTracks],
                );
              }
              final i = j - 1;
              final u = c.units[i];
              final lp = app.progress.lesson(u.id);
              final current = app.progress.ajUnitId == u.id;
              return Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: current
                      ? BorderSide(
                          color: Theme.of(context).colorScheme.primary,
                          width: 2,
                        )
                      : BorderSide.none,
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => AjUnitScreen(unitId: u.id),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        ScoreRing(
                          value: lp.mastery,
                          label: '${i + 1}',
                          size: 50,
                          color: lp.mastery >= 0.8 ? good : null,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                u.title,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                [
                                  '${u.audioTracks.length} bài nghe',
                                  if (u.totalSeconds > 0) _hm(u.totalSeconds),
                                  if (u.hasQuestions)
                                    '${u.lesson.questionCount} câu hỏi',
                                ].join(' · '),
                                style: const TextStyle(fontSize: 13),
                              ),
                              Text(
                                'Lặp sâu ${lp.deepDays}/$deepDaysTarget ngày · đã nghe ${lp.listens + lp.povListens} lượt',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (current) const Icon(Icons.bookmark, color: brandA),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class AjUnitScreen extends StatelessWidget {
  const AjUnitScreen({super.key, required this.unitId});
  final String unitId;

  @override
  Widget build(BuildContext context) {
    return AjLoader(
      builder: (context, lib) {
        final u = lib.unit(unitId)!;
        return _UnitBody(unit: u, lib: lib);
      },
    );
  }
}

class _UnitBody extends StatefulWidget {
  const _UnitBody({required this.unit, required this.lib});
  final AjUnit unit;
  final AjLibrary lib;

  @override
  State<_UnitBody> createState() => _UnitBodyState();
}

class _UnitBodyState extends State<_UnitBody> {
  final Map<String, bool> _have = {};
  double? _allProgress;

  AjUnit get _u => widget.unit;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  Future<void> _refresh() async {
    final store = AppScope.read(context).ajAudio;
    for (final t in _u.audioTracks) {
      try {
        _have[t.id] = await store.has(t);
      } catch (_) {
        _have[t.id] = false;
      }
    }
    if (mounted) setState(() {});
  }

  Future<void> _downloadAll() async {
    final store = AppScope.read(context).ajAudio;
    final todo = [
      for (final t in _u.audioTracks)
        if (_have[t.id] != true) t,
    ];
    final total = todo.fold<int>(0, (a, t) => a + t.bytes);
    var done = 0;
    setState(() => _allProgress = 0);
    try {
      for (final t in todo) {
        await store.fetch(
          t,
          onProgress: (p) {
            if (mounted && total > 0) {
              setState(() => _allProgress = (done + p * t.bytes) / total);
            }
          },
        );
        done += t.bytes;
        _have[t.id] = true;
      }
      if (mounted) {
        showSnack(context, 'Đã tải cả bài, nghe được không cần mạng.');
      }
    } catch (_) {
      if (mounted) {
        showSnack(context, 'Chưa tải xong. Kiểm tra mạng rồi thử lại.');
      }
    } finally {
      if (mounted) setState(() => _allProgress = null);
    }
  }

  /// Opens a practice screen with AJ's recorded voice, looking for each
  /// sentence first in tracks of kind [first].
  Future<void> _goVoice(AjKind first, Widget Function(AjVoice v) build) async {
    final app = AppScope.read(context);
    app.setCurrentAj(_u);
    final order = [
      ..._u.tracks.where((t) => t.kind == first),
      ..._u.tracks.where((t) => t.kind != first),
    ];
    final v = await AjVoice.forTracks(app, order);
    if (!mounted) return;
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => build(v)));
    await v.stop();
    await v.dispose();
    await _refresh();
  }

  void _openStep(PlanStep st) {
    final l = _u.lesson;
    final k = st.kind;
    if (k != null) {
      final t = _u.audioTracks.firstWhere((t) => t.kind == k);
      _go(AjTrackScreen(unit: _u, track: t));
      return;
    }
    switch (st.act) {
      case 'mini':
        _goVoice(AjKind.ms, (v) => MiniStoryScreen(lesson: l, voice: v));
      case 'shadow':
        _goVoice(AjKind.main, (v) => ShadowScreen(lesson: l, voice: v));
      case 'dict':
        _goVoice(AjKind.main, (v) => DictationScreen(lesson: l, voice: v));
    }
  }

  Widget _planCard(AppState app, LessonProgress lp) {
    final cs = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final day = planDay(lp, now);
    final steps = planForDay(day, _u);
    if (steps.isEmpty) return const SizedBox.shrink();
    final doneToday = app.progress.activitiesOn(now);
    final finished = lp.deepDays >= deepDaysTarget;
    return Card(
      key: const Key('plan-card'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    finished
                        ? 'Đã đủ 7 ngày với bài này'
                        : 'Kế hoạch 7 ngày · hôm nay ngày $day',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                for (var d = 1; d <= 7; d++)
                  Container(
                    width: 10,
                    height: 10,
                    margin: const EdgeInsets.only(left: 4),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: d <= lp.deepDays
                          ? good
                          : d == day
                          ? cs.primary
                          : cs.outlineVariant,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              finished
                  ? 'Nếu nghe hiểu trên 90%, sang bài mới. Còn khó thì nghe thêm vài ngày.'
                  : 'Học sâu một bài trong 7 ngày rồi mới sang bài mới.',
              style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 4),
            for (final st in steps)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: Icon(
                  doneToday.contains(st.act)
                      ? Icons.check_circle
                      : Icons.radio_button_unchecked,
                  color: doneToday.contains(st.act) ? good : cs.primary,
                ),
                title: Text(
                  st.title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(st.hint),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _openStep(st),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _go(Widget screen) async {
    AppScope.read(context).setCurrentAj(_u);
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    await _refresh();
  }

  IconData _icon(AjKind k) => switch (k) {
    AjKind.main => Icons.headphones,
    AjKind.vocab => Icons.translate,
    AjKind.ms => Icons.record_voice_over,
    AjKind.commentary => Icons.forum_outlined,
    AjKind.pov => Icons.swap_horiz,
    AjKind.guide => Icons.menu_book,
  };

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final lp = app.progress.lesson(_u.id);
    final l = _u.lesson;
    final next = widget.lib.next(_u);
    final missing = _u.audioTracks.where((t) => _have[t.id] != true).toList();
    final missingMb = missing.fold<int>(0, (a, t) => a + t.bytes) / 1e6;
    final ap = _allProgress;
    return Scaffold(
      appBar: AppBar(title: Text(_u.title)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          HeroBanner(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.lib.courseOf(_u).title,
                        style: const TextStyle(fontSize: 12),
                      ),
                      Text(
                        _u.title,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Lặp sâu ${lp.deepDays}/$deepDaysTarget ngày · '
                        '${lp.listens + lp.povListens} lượt nghe',
                      ),
                    ],
                  ),
                ),
                ScoreRing(
                  value: lp.mastery,
                  label: '${(lp.mastery * 100).round()}%',
                  size: 64,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _planCard(app, lp),
          const SizedBox(height: 12),
          SectionTitle(
            'Bài nghe',
            trailing: missing.isEmpty || ap != null
                ? null
                : TextButton.icon(
                    onPressed: _downloadAll,
                    icon: const Icon(Icons.download, size: 18),
                    label: Text(
                      'Tải cả bài ${missingMb.toStringAsFixed(0)} MB',
                    ),
                  ),
          ),
          if (ap != null) ...[
            LinearProgressIndicator(value: ap),
            const SizedBox(height: 8),
          ],
          for (final t in _u.tracks)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                child: ListTile(
                  leading: Icon(_icon(t.kind)),
                  title: Text(
                    t.title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    [
                      if (!t.hasAudio) 'chỉ có bài đọc',
                      if (t.seconds != null) _hm(t.seconds!),
                      if (t.wpm != null) '${t.wpm!.round()} từ/phút',
                      if (t.hasAudio) 'nghe ${app.ajListens(t)} lần',
                      if (t.hasAudio && !t.hasText) 'không có lời',
                    ].join(' · '),
                  ),
                  trailing: !t.hasAudio
                      ? const Icon(Icons.chevron_right)
                      : Icon(
                          _have[t.id] == true
                              ? Icons.download_done
                              : Icons.cloud_outlined,
                          color: _have[t.id] == true ? good : null,
                        ),
                  onTap: () => _go(AjTrackScreen(unit: _u, track: t)),
                ),
              ),
            ),
          const SizedBox(height: 8),
          const SectionTitle('Luyện sâu'),
          _Practice(
            icon: Icons.record_voice_over,
            title: 'Mini-story: trả lời to',
            subtitle: l.questionCount > 0
                ? '${l.questionCount} câu hỏi · máy hỏi, bạn trả lời bằng giọng nói, chấm ý và đo phản xạ'
                : 'Bộ tài liệu không có lời mini-story cho bài này',
            best: lp.miniBest,
            onTap: l.questionCount > 0
                ? () => _goVoice(
                    AjKind.ms,
                    (v) => MiniStoryScreen(lesson: l, voice: v),
                  )
                : null,
          ),
          _Practice(
            icon: Icons.graphic_eq,
            title: 'Đọc theo, chấm phát âm',
            subtitle: _u.hasReading
                ? 'Đọc từng câu bài chính, chấm từng từ và tốc độ nói'
                : 'Bài này chưa có lời bài chính',
            best: lp.readBest,
            onTap: _u.hasReading
                ? () => _goVoice(
                    AjKind.main,
                    (v) => ShadowScreen(lesson: l, voice: v),
                  )
                : null,
          ),
          _Practice(
            icon: Icons.hearing,
            title: 'Nghe chép',
            subtitle: l.dictationSentences.isNotEmpty
                ? 'Nghe câu, gõ hoặc nói lại, tự tăng tốc độ khi bạn nghe tốt'
                : 'Bài này chưa có lời để nghe chép',
            best: lp.dictBest,
            onTap: l.dictationSentences.isNotEmpty
                ? () => _goVoice(
                    AjKind.main,
                    (v) => DictationScreen(lesson: l, voice: v),
                  )
                : null,
          ),
          _Practice(
            icon: Icons.quiz_outlined,
            title: 'Kiểm tra nghe',
            subtitle: 'Nghe câu không nhìn chữ, chọn từ bạn nghe được',
            onTap: _u.hasReading || _u.hasPov
                ? () => _goVoice(
                    AjKind.main,
                    (v) => AjGapScreen(unit: _u, voice: v),
                  )
                : null,
          ),
          _Practice(
            icon: Icons.style_outlined,
            title: 'Cụm từ của bài',
            subtitle: l.vocab.isNotEmpty
                ? '${l.vocab.length} cụm có giải nghĩa · nói lại, đưa vào ôn tập'
                : 'Bài này không có bảng giải nghĩa cụm từ',
            onTap: l.vocab.isNotEmpty
                ? () => _go(VocabScreen(lesson: l))
                : null,
          ),
          if (next != null) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).pushReplacement(
                MaterialPageRoute(
                  builder: (_) => AjUnitScreen(unitId: next.id),
                ),
              ),
              icon: const Icon(Icons.skip_next),
              label: Text('Bài sau: ${next.title}'),
            ),
          ],
        ],
      ),
    );
  }
}

class _Practice extends StatelessWidget {
  const _Practice({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.best,
    this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final double? best;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final b = best;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card(
        child: ListTile(
          enabled: onTap != null,
          leading: Icon(icon),
          title: Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Text(subtitle),
          trailing: b != null && b > 0
              ? Text(
                  '${b.round()}%',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: scoreColor(b),
                  ),
                )
              : const Icon(Icons.chevron_right),
          onTap: onTap,
        ),
      ),
    );
  }
}
