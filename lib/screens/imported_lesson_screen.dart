import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../logic/importer.dart';
import '../models/imported.dart';
import '../services/clip_voice.dart';
import '../services/lesson_player.dart';
import '../ui/widgets.dart';
import 'dictation_screen.dart';
import 'shadow_screen.dart';

/// Builds the audio player; tests swap it for a fake.
LessonPlayer Function() lessonPlayerFactory = DeviceLessonPlayer.new;

/// Loads a transcript; tests swap it to avoid file access.
Future<Transcript?> Function(ImportedLesson) transcriptLoader = loadTranscript;

class ImportedLessonScreen extends StatefulWidget {
  const ImportedLessonScreen({
    super.key,
    required this.course,
    required this.index,
  });
  final ImportedCourse course;
  final int index;

  @override
  State<ImportedLessonScreen> createState() => _ImportedLessonScreenState();
}

class _ImportedLessonScreenState extends State<ImportedLessonScreen>
    with PracticeClock {
  late final LessonPlayer _player = lessonPlayerFactory();
  final List<StreamSubscription<Object?>> _subs = [];
  ClipVoice? _clip;
  Transcript? _transcript;
  bool _loadingText = true;
  String? _error;

  Duration _pos = Duration.zero;
  Duration _dur = Duration.zero;
  bool _playing = false;
  bool _loop = false;
  bool _showText = false;
  double _speed = 1.0;
  int _sessionListens = 0;

  ImportedLesson get _lesson => widget.course.lessons[widget.index];

  @override
  void initState() {
    super.initState();
    _subs.add(
      _player.position.listen((p) {
        if (mounted) setState(() => _pos = p);
      }),
    );
    _subs.add(
      _player.playingStream.listen((p) {
        if (mounted) setState(() => _playing = p);
      }),
    );
    _subs.add(_player.completed.listen((_) => _finished()));
    _init();
  }

  Future<void> _init() async {
    try {
      final d = await _player.load(_lesson.audioPath);
      final p = _player;
      if (p case final LockScreenPlayer l) {
        l.showOnLockScreen(title: _lesson.title);
      }
      if (mounted) setState(() => _dur = d ?? Duration.zero);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Không mở được file nghe. File có thể đã bị xóa hoặc đổi chỗ.',
        );
      }
    }
    final t = await transcriptLoader(_lesson);
    if (!mounted) return;
    final app = AppScope.read(context);
    setState(() {
      _transcript = t;
      _loadingText = false;
      _speed = app.settings.listenSpeed;
      final heard = app.progress.lesson(_lesson.id).listens > 0;
      _showText = !app.settings.hideTextFirst || heard;
      if (t != null && t.timed) {
        _clip = ClipVoice(
          audioPath: _lesson.audioPath,
          cues: t.cues,
          fallback: app.voice,
        );
      }
    });
    await _player.setSpeed(_speed);
  }

  void _finished() {
    final app = AppScope.read(context);
    app.recordImportedListen(_lesson.id);
    setState(() => _sessionListens++);
    if (_loop) {
      _player.seek(Duration.zero);
      _player.play();
    } else {
      _player.pause();
      _player.seek(Duration.zero);
      if (!_showText) {
        setState(() => _showText = true);
        showSnack(context, 'Đã nghe hết một lượt. Giờ có thể xem lời.');
      }
    }
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _player.dispose();
    _clip?.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    if (_playing) {
      await _player.pause();
    } else {
      await _player.play();
    }
  }

  Future<void> _skip(int seconds) async {
    var to = _pos + Duration(seconds: seconds);
    if (to < Duration.zero) to = Duration.zero;
    if (_dur > Duration.zero && to > _dur) to = _dur;
    await _player.seek(to);
  }

  Future<void> _practice(Widget screen) async {
    await _player.pause();
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
  }

  void _open(int i) {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => ImportedLessonScreen(course: widget.course, index: i),
      ),
    );
  }

  String _fmt(Duration d) {
    final m = d.inMinutes, s = d.inSeconds % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  int? get _currentCue {
    final t = _transcript;
    if (t == null || !t.timed) return null;
    for (var i = 0; i < t.cues.length; i++) {
      if (_pos >= t.cues[i].start && _pos < t.cues[i].end) return i;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final lp = app.progress.lesson(_lesson.id);
    final t = _transcript;
    final practice = t == null ? null : lessonFromTranscript(_lesson, t);
    final maxMs = _dur.inMilliseconds.toDouble();
    final n = widget.course.lessons.length;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _lesson.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          HeroBanner(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_lesson.section.isNotEmpty)
                  Text(
                    _lesson.section,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12),
                  ),
                Text(
                  _lesson.title,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Đã nghe ${lp.listens} lần · ${lp.deepDays} ngày · '
                  'hôm nay +$_sessionListens',
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (_error != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(_error!, style: const TextStyle(color: bad)),
              ),
            ),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
              child: Column(
                children: [
                  Slider(
                    value: maxMs <= 0
                        ? 0
                        : _pos.inMilliseconds.toDouble().clamp(0, maxMs),
                    max: maxMs <= 0 ? 1 : maxMs,
                    onChanged: maxMs <= 0
                        ? null
                        : (v) =>
                              _player.seek(Duration(milliseconds: v.round())),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [Text(_fmt(_pos)), Text(_fmt(_dur))],
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        tooltip: 'Lùi 5 giây',
                        iconSize: 32,
                        onPressed: () => _skip(-5),
                        icon: const Icon(Icons.replay_5),
                      ),
                      const SizedBox(width: 12),
                      FilledButton(
                        onPressed: _error == null ? _toggle : null,
                        style: FilledButton.styleFrom(
                          shape: const CircleBorder(),
                          padding: const EdgeInsets.all(18),
                        ),
                        child: Icon(
                          _playing ? Icons.pause : Icons.play_arrow,
                          size: 34,
                        ),
                      ),
                      const SizedBox(width: 12),
                      IconButton(
                        tooltip: 'Tới 5 giây',
                        iconSize: 32,
                        onPressed: () => _skip(5),
                        icon: const Icon(Icons.forward_5),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SpeedPicker(
                    value: _speed,
                    options: const [0.6, 0.8, 1.0, 1.2, 1.5],
                    onChanged: (v) {
                      setState(() => _speed = v);
                      _player.setSpeed(v);
                    },
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Nghe lặp lại liên tục'),
                    subtitle: const Text('Mỗi lượt nghe hết được tính một lần'),
                    value: _loop,
                    onChanged: (v) => setState(() => _loop = v),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          SectionTitle(
            'Lời bài',
            trailing: t == null
                ? null
                : TextButton(
                    onPressed: () => setState(() => _showText = !_showText),
                    child: Text(_showText ? 'Ẩn lời' : 'Hiện lời'),
                  ),
          ),
          if (_loadingText)
            const LinearProgressIndicator()
          else if (t == null)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Bài này chưa có lời. Thêm file .txt hoặc .srt trùng tên với file nghe '
                  'rồi nhập lại để mở luyện đọc và nghe chép.',
                ),
              ),
            )
          else if (!_showText)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Lời đang ẩn để bạn nghe hiểu trước. Nghe hết một lượt hoặc bấm Hiện lời.',
                ),
              ),
            )
          else
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: t.timed ? _cueText(t) : _plainText(t),
              ),
            ),
          if (practice != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () =>
                        _practice(ShadowScreen(lesson: practice, voice: _clip)),
                    icon: const Icon(Icons.graphic_eq),
                    label: const Text('Đọc theo, chấm'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: practice.dictationSentences.isEmpty
                        ? null
                        : () => _practice(
                            DictationScreen(lesson: practice, voice: _clip),
                          ),
                    icon: const Icon(Icons.hearing),
                    label: const Text('Nghe chép'),
                  ),
                ),
              ],
            ),
            if (!t!.timed)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Lời dạng .txt không có mốc thời gian, nên câu mẫu khi luyện do giọng máy đọc. '
                  'Dùng file .srt để nghe giọng gốc từng câu.',
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              if (widget.index > 0)
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _open(widget.index - 1),
                    icon: const Icon(Icons.chevron_left),
                    label: const Text('Bài trước'),
                  ),
                ),
              if (widget.index > 0 && widget.index < n - 1)
                const SizedBox(width: 8),
              if (widget.index < n - 1)
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _open(widget.index + 1),
                    icon: const Icon(Icons.chevron_right),
                    label: const Text('Bài sau'),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _plainText(Transcript t) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final p in t.paragraphs)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(p, style: const TextStyle(fontSize: 16, height: 1.5)),
        ),
    ],
  );

  Widget _cueText(Transcript t) {
    final cur = _currentCue;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < t.cues.length; i++)
          InkWell(
            onTap: () {
              _player.seek(t.cues[i].start);
              if (!_playing) _player.play();
            },
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
              decoration: BoxDecoration(
                color: i == cur ? scheme.primaryContainer : null,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                t.cues[i].text,
                style: TextStyle(
                  fontSize: 16,
                  height: 1.4,
                  fontWeight: i == cur ? FontWeight.w700 : FontWeight.normal,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
