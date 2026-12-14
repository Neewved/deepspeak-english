import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../models/aj.dart';
import '../models/imported.dart' show Cue;
import '../services/aj_voice.dart';
import '../services/lesson_player.dart';
import '../ui/meaning.dart';
import '../ui/widgets.dart';
import '../ui/word_lookup.dart';
import 'dictation_screen.dart';
import 'imported_lesson_screen.dart' show lessonPlayerFactory;
import 'shadow_screen.dart';

/// Plays one AJ Hoge recording: download or stream, speed, repeat, the text,
/// and a quick check of how much was understood after each full listen.
class AjTrackScreen extends StatefulWidget {
  const AjTrackScreen({super.key, required this.unit, required this.track});
  final AjUnit unit;
  final AjTrack track;

  @override
  State<AjTrackScreen> createState() => _AjTrackScreenState();
}

class _AjTrackScreenState extends State<AjTrackScreen> with PracticeClock {
  late final LessonPlayer _player = lessonPlayerFactory();
  final List<StreamSubscription<Object?>> _subs = [];

  bool _ready = false;
  bool _checking = true;
  bool _streaming = false;
  double? _progress;
  String? _error;

  Duration _pos = Duration.zero;
  Duration _dur = Duration.zero;
  bool _playing = false;
  bool _loop = false;
  bool _showText = false;
  double _speed = 1.0;
  int _sessionListens = 0;

  /// Sentence playing now, and the one being repeated (if any).
  int _cue = -1;
  int? _loopCue;
  bool _follow = true;

  /// Tapping a word opens the dictionary instead of playing its sentence.
  bool _lookup = false;

  /// Sentences (or paragraphs) whose meaning the learner long-pressed open.
  final Set<int> _revealed = {};

  void _toggleMeaning(int i) => setState(
    () => _revealed.contains(i) ? _revealed.remove(i) : _revealed.add(i),
  );

  /// Meanings stay hidden until the learner has heard the track once.
  bool _meaningAllowed(AppState app) =>
      !_t.hasAudio || !app.settings.hideTextFirst || app.ajListens(_t) > 0;
  late final List<GlobalKey> _cueKeys = [
    for (var i = 0; i < widget.track.cues.length; i++) GlobalKey(),
  ];

  AjTrack get _t => widget.track;

  @override
  void initState() {
    super.initState();
    _subs.add(_player.position.listen(_onPosition));
    _subs.add(
      _player.playingStream.listen((p) {
        if (mounted) setState(() => _playing = p);
      }),
    );
    _subs.add(_player.completed.listen((_) => _finished()));
    WidgetsBinding.instance.addPostFrameCallback((_) => _init());
  }

  static int cueAt(List<Cue> cues, Duration p) {
    var lo = 0, hi = cues.length - 1, found = -1;
    while (lo <= hi) {
      final mid = (lo + hi) >> 1;
      if (cues[mid].start <= p) {
        found = mid;
        lo = mid + 1;
      } else {
        hi = mid - 1;
      }
    }
    return found;
  }

  void _onPosition(Duration p) {
    if (!mounted) return;
    final loop = _loopCue;
    if (loop != null && _playing) {
      final c = _t.cues[loop];
      if (p >= c.end || p < c.start - const Duration(seconds: 1)) {
        _player.seek(c.start);
        return;
      }
    }
    final idx = _t.hasCues ? cueAt(_t.cues, p) : -1;
    final moved = idx != _cue;
    setState(() {
      _pos = p;
      _cue = idx;
    });
    if (moved && _follow && _showText && idx >= 0) {
      final ctx = _cueKeys[idx].currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(
          ctx,
          alignment: 0.35,
          duration: const Duration(milliseconds: 250),
        );
      }
    }
  }

  Future<void> _playCue(int i) async {
    if (!_ready) return;
    await _player.seek(_t.cues[i].start);
    if (!_playing) await _player.play();
  }

  Future<void> _practice(Widget Function(AjVoice voice) build) async {
    final app = AppScope.read(context);
    await _player.pause();
    final voice = await AjVoice.forTracks(app, [_t]);
    if (!mounted) return;
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => build(voice)));
    await voice.stop();
    await voice.dispose();
  }

  Future<void> _init() async {
    final app = AppScope.read(context);
    app.setCurrentAj(widget.unit);
    _speed = app.settings.listenSpeed;
    final heard = app.ajListens(_t) > 0;
    _showText = !_t.hasAudio || !app.settings.hideTextFirst || heard;
    if (!_t.hasAudio) {
      setState(() => _checking = false);
      return;
    }
    var cached = false;
    try {
      cached = await app.ajAudio.has(_t);
    } catch (_) {}
    if (!mounted) return;
    setState(() => _checking = false);
    if (cached) await _openFile();
  }

  /// Keeps playing with the screen off, with controls on the lock screen.
  void _showOnLockScreen() {
    final p = _player;
    if (p case final LockScreenPlayer l) {
      l.showOnLockScreen(title: _t.title, album: widget.unit.title);
    }
  }

  Future<void> _openFile() async {
    final app = AppScope.read(context);
    try {
      final f = await app.ajAudio.fileFor(_t);
      final d = await _player.load(f.path);
      _showOnLockScreen();
      await _player.setSpeed(_speed);
      if (mounted) {
        setState(() {
          _dur = d ?? Duration(seconds: _t.seconds ?? 0);
          _ready = true;
          _error = null;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Không mở được file đã tải.');
    }
  }

  Future<void> _download() async {
    final app = AppScope.read(context);
    setState(() {
      _progress = 0;
      _error = null;
    });
    try {
      await app.ajAudio.fetch(
        _t,
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
      );
      if (!mounted) return;
      setState(() => _progress = null);
      await _openFile();
    } catch (e) {
      if (mounted) {
        setState(() {
          _progress = null;
          _error = 'Chưa tải được bài nghe. Kiểm tra mạng rồi thử lại.';
        });
      }
    }
  }

  Future<void> _stream() async {
    setState(() => _error = null);
    try {
      final d = await _player.loadUrl(_t.url!);
      _showOnLockScreen();
      await _player.setSpeed(_speed);
      if (mounted) {
        setState(() {
          _dur = d ?? Duration(seconds: _t.seconds ?? 0);
          _ready = true;
          _streaming = true;
        });
      }
      await _player.play();
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Không phát trực tuyến được. Kiểm tra mạng.');
      }
    }
  }

  void _finished() {
    final app = AppScope.read(context);
    app.recordAjListen(widget.unit, _t);
    setState(() => _sessionListens++);
    if (_loop) {
      _player.seek(Duration.zero);
      _player.play();
      return;
    }
    _player.pause();
    _player.seek(Duration.zero);
    if (!_showText && _t.hasText) setState(() => _showText = true);
    _askUnderstanding();
  }

  Future<void> _askUnderstanding() async {
    final app = AppScope.read(context);
    final pick = await showModalBottomSheet<double>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Lượt này bạn nghe hiểu được bao nhiêu?',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  'Ở tốc độ ${_speed.toStringAsFixed(1)}×. Trả lời thật lòng để app đo đúng tốc độ nghe của bạn.',
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, 95.0),
                  child: const Text('Gần như hết'),
                ),
                const SizedBox(height: 8),
                FilledButton.tonal(
                  onPressed: () => Navigator.pop(ctx, 60.0),
                  child: const Text('Khoảng một nửa'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: () => Navigator.pop(ctx, 25.0),
                  child: const Text('Còn ít'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (pick == null || !mounted) return;
    app.recordAjUnderstanding(widget.unit, _t, percent: pick, speed: _speed);
    final tip = pick >= 90
        ? (_speed < 1.5
              ? 'Tốt lắm. Lượt sau thử tăng tốc độ lên một nấc.'
              : 'Bạn nghe tốt ở tốc độ cao nhất rồi.')
        : pick >= 50
        ? 'Nghe thêm vài lượt nữa, bạn sẽ hiểu nhiều hơn.'
        : 'Thử đọc lời trước rồi nghe lại ở tốc độ chậm hơn.';
    showSnack(context, tip);
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _player.dispose();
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

  String _fmt(Duration d) {
    final h = d.inHours, m = d.inMinutes % 60, s = d.inSeconds % 60;
    final mm = h > 0 ? m.toString().padLeft(2, '0') : '$m';
    return '${h > 0 ? '$h:' : ''}$mm:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final listens = app.ajListens(_t);
    final wpm = _t.wpm;
    final maxMs = _dur.inMilliseconds.toDouble();
    return Scaffold(
      appBar: AppBar(
        title: Text(
          '${widget.unit.title} · ${_t.title}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [if (_t.hasText) const MeaningModeButton()],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          HeroBanner(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.unit.title, style: const TextStyle(fontSize: 12)),
                Text(
                  _t.title,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  [
                    'Đã nghe $listens lần',
                    if (_sessionListens > 0) 'hôm nay +$_sessionListens',
                    if (_t.seconds != null)
                      _fmt(Duration(seconds: _t.seconds!)),
                    if (wpm != null) '${wpm.round()} từ/phút',
                  ].join(' · '),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (_t.hasAudio) _playerCard(maxMs, wpm),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_error!, style: const TextStyle(color: bad)),
            ),
          const SizedBox(height: 8),
          SectionTitle(
            'Lời bài',
            trailing: !_t.hasText || !_t.hasAudio
                ? null
                : TextButton(
                    onPressed: () => setState(() => _showText = !_showText),
                    child: Text(_showText ? 'Ẩn lời' : 'Hiện lời'),
                  ),
          ),
          if (!_t.hasText)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Bộ tài liệu không có lời cho phần này. Cứ nghe nhiều lần, '
                  'không cần hiểu từng từ.',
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
          else if (_t.hasCues)
            _cueList()
          else
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: SelectionArea(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      MeaningHint(allowed: _meaningAllowed(app)),
                      for (var i = 0; i < _t.text.length; i++)
                        GestureDetector(
                          onLongPress: () => _toggleMeaning(i),
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                WordText(
                                  _t.text[i],
                                  style: const TextStyle(
                                    fontSize: 16,
                                    height: 1.5,
                                  ),
                                ),
                                MeaningText(
                                  _t.text[i],
                                  revealed: _revealed.contains(i),
                                  allowed: _meaningAllowed(app),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          if (_t.hasText && (_t.hasCues || !_t.hasAudio)) ...[
            const SizedBox(height: 8),
            const SectionTitle('Luyện với phần này'),
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: () => _practice(
                      (v) => ShadowScreen(
                        lesson: _t.practiceLesson(widget.unit.id),
                        voice: v,
                      ),
                    ),
                    icon: const Icon(Icons.graphic_eq),
                    label: const Text('Đọc theo, chấm'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: () => _practice(
                      (v) => DictationScreen(
                        lesson: _t.practiceLesson(widget.unit.id),
                        voice: v,
                      ),
                    ),
                    icon: const Icon(Icons.hearing),
                    label: const Text('Nghe chép'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _cueList() {
    final scheme = Theme.of(context).colorScheme;
    final allowed = _meaningAllowed(AppScope.of(context));
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_t.machineText)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Text(
                  'Lời phần này do máy nghe chép từ audio, có thể sai vài từ.',
                  style: TextStyle(
                    fontSize: 12,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Wrap(
                spacing: 8,
                children: [
                  FilterChip(
                    label: const Text('Chạy theo audio'),
                    selected: _follow,
                    onSelected: (v) => setState(() => _follow = v),
                  ),
                  FilterChip(
                    key: const Key('word-lookup'),
                    avatar: const Icon(Icons.menu_book, size: 18),
                    label: const Text('Chạm từ để tra'),
                    selected: _lookup,
                    onSelected: (v) => setState(() => _lookup = v),
                  ),
                  FilterChip(
                    label: const Text('Lặp câu đang nghe'),
                    selected: _loopCue != null,
                    onSelected: !_ready
                        ? null
                        : (v) => setState(
                            () => _loopCue = v && _cue >= 0 ? _cue : null,
                          ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            MeaningHint(allowed: allowed),
            for (var i = 0; i < _t.cues.length; i++)
              InkWell(
                key: _cueKeys[i],
                onTap: _ready
                    ? () {
                        if (_loopCue != null) setState(() => _loopCue = i);
                        _playCue(i);
                      }
                    : null,
                onLongPress: () => _toggleMeaning(i),
                child: Container(
                  color: i == _cue ? scheme.primaryContainer : null,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_lookup)
                        WordText(
                          _t.cues[i].text,
                          style: TextStyle(
                            fontSize: 16,
                            height: 1.45,
                            fontWeight: i == _cue ? FontWeight.w700 : null,
                          ),
                        )
                      else
                        Text(
                          _t.cues[i].text,
                          style: TextStyle(
                            fontSize: 16,
                            height: 1.45,
                            fontWeight: i == _cue ? FontWeight.w700 : null,
                          ),
                        ),
                      MeaningText(
                        _t.cues[i].text,
                        revealed: _revealed.contains(i),
                        allowed: allowed,
                        color: i == _cue ? scheme.onPrimaryContainer : null,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _playerCard(double maxMs, double? wpm) {
    if (_checking) return const LinearProgressIndicator();
    if (!_ready) {
      final p = _progress;
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Bài nghe ${_t.megabytes.toStringAsFixed(1)} MB. Tải một lần, sau đó nghe không cần mạng.',
              ),
              const SizedBox(height: 12),
              if (p != null) ...[
                LinearProgressIndicator(value: p),
                const SizedBox(height: 6),
                Text('Đang tải ${(p * 100).round()}%'),
              ] else ...[
                FilledButton.icon(
                  onPressed: _download,
                  icon: const Icon(Icons.download),
                  label: const Text('Tải về để nghe'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _stream,
                  icon: const Icon(Icons.wifi),
                  label: const Text('Nghe trực tuyến'),
                ),
              ],
            ],
          ),
        ),
      );
    }
    return Card(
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
                  : (v) => _player.seek(Duration(milliseconds: v.round())),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [Text(_fmt(_pos)), Text(_fmt(_dur))],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  tooltip: 'Lùi 10 giây',
                  iconSize: 32,
                  onPressed: () => _skip(-10),
                  icon: const Icon(Icons.replay_10),
                ),
                const SizedBox(width: 12),
                FilledButton(
                  onPressed: _toggle,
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
                  tooltip: 'Tới 10 giây',
                  iconSize: 32,
                  onPressed: () => _skip(10),
                  icon: const Icon(Icons.forward_10),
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
            if (wpm != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Bạn đang nghe ${(wpm * _speed).round()} từ/phút',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Nghe lặp lại liên tục'),
              subtitle: Text(
                _streaming
                    ? 'Đang phát trực tuyến. Tải về để nghe không cần mạng.'
                    : 'Mỗi lượt nghe hết được tính một lần',
              ),
              value: _loop,
              onChanged: (v) => setState(() => _loop = v),
            ),
          ],
        ),
      ),
    );
  }
}
