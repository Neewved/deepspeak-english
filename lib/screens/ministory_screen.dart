import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../logic/xp.dart';
import '../logic/answer_check.dart';
import '../models/lesson.dart';
import '../models/progress.dart';
import '../services/speech.dart';
import '../ui/ipa_text.dart';
import '../ui/meaning.dart';
import '../ui/widgets.dart';

class _Turn {
  _Turn.teacher(this.text, {this.question = false}) : who = 0, ok = null;
  _Turn.learner(this.text, this.ok, {this.reaction})
    : who = 1,
      question = false;
  _Turn.answer(this.text) : who = 2, question = false, ok = null;

  /// 0 teacher, 1 learner, 2 model answer
  final int who;
  final String text;
  final bool question;
  final bool? ok;
  Duration? reaction;
}

/// Ask-and-answer story: the app tells a silly story, asks many easy
/// questions, listens to the spoken answer, checks it and gives the model
/// answer. Fast answers build speaking reflexes.
class MiniStoryScreen extends StatefulWidget {
  const MiniStoryScreen({
    super.key,
    required this.lesson,
    this.onlyItems,
    this.voice,
  });
  final Lesson lesson;

  /// Tells the story and asks the questions; the phone's voice when null.
  final Voice? voice;

  /// When set, only these items are practised (used for "try the misses again").
  final List<MiniItem>? onlyItems;

  @override
  State<MiniStoryScreen> createState() => _MiniStoryScreenState();
}

class _MiniStoryScreenState extends State<MiniStoryScreen> with PracticeClock {
  @override
  String get practiceSkill => Skill.speak;

  late final List<MiniItem> _items =
      widget.onlyItems ?? widget.lesson.miniStory;
  final List<_Turn> _turns = [];
  final Set<int> _revealed = {};
  final List<MiniItem> _missed = [];
  final List<int> _reactions = [];
  final _scroll = ScrollController();
  int _pos = 0;
  int _asked = 0;
  int _right = 0;
  bool _running = false;
  bool _auto = true;
  bool? _micOk;
  bool _finished = false;
  double _speed = 0.9;
  Completer<bool?>? _gate;
  String _hint =
      'Bấm Bắt đầu. Nghe câu chuyện và trả lời thật to, thật nhanh, câu ngắn thôi.';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final ok = await AppScope.read(context).ear.available();
      if (mounted) setState(() => _micOk = ok);
    });
  }

  @override
  void dispose() {
    _running = false;
    final app = appState;
    app.voice.stop();
    widget.voice?.stop();
    app.ear.cancel();
    _scroll.dispose();
    super.dispose();
  }

  void _add(_Turn t) {
    setState(() => _turns.add(t));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent + 200,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<bool?> _wait(String hint) {
    setState(() => _hint = hint);
    _gate = Completer<bool?>();
    return _gate!.future;
  }

  void _open([bool? v]) {
    final g = _gate;
    if (g != null && !g.isCompleted) g.complete(v);
  }

  Future<void> _run() async {
    final app = AppScope.read(context);
    setState(() {
      _running = true;
      _finished = false;
    });
    while (_running && _pos < _items.length && mounted) {
      final item = _items[_pos];
      _add(_Turn.teacher(item.text, question: item.isQuestion));
      setState(() => _hint = item.isQuestion ? 'Nghe câu hỏi…' : 'Nghe…');
      await (widget.voice ?? app.voice).speak(item.text, speed: _speed);
      if (!_running || !mounted) break;
      if (!item.isQuestion) {
        await Future.delayed(const Duration(milliseconds: 450));
        _pos++;
        continue;
      }
      _asked++;
      bool ok;
      if (_micOk == true) {
        setState(() => _hint = 'Nói câu trả lời của bạn!');
        final heard = await app.ear.listen(
          accent: app.settings.accent,
          listenFor: const Duration(seconds: 10),
          pauseFor: const Duration(milliseconds: 2200),
        );
        if (!_running || !mounted) break;
        final candidates = [heard.text, ...heard.alternates];
        ok = candidates.any((c) => checkAnswer(c, item.keywords).ok);
        final turn = _Turn.learner(
          heard.empty ? '(không nghe thấy gì)' : heard.text,
          ok,
          reaction: heard.reaction,
        );
        _add(turn);
        if (ok && heard.reaction != null) {
          _reactions.add(heard.reaction!.inMilliseconds);
        }
      } else {
        final self = await _wait('Trả lời to, rồi bấm Hiện đáp án để tự chấm.');
        if (!_running || !mounted) break;
        _add(_Turn.answer(item.answer));
        await (widget.voice ?? app.voice).speak(item.answer, speed: _speed);
        final mark = self ?? await _wait('Bạn trả lời đúng không?');
        if (!_running || !mounted) break;
        ok = mark == true;
        _add(_Turn.learner(ok ? 'Tự chấm: đúng' : 'Tự chấm: chưa đúng', ok));
      }
      if (ok) {
        _right++;
      } else {
        _missed.add(item);
      }
      if (_micOk == true) {
        _add(_Turn.answer(item.answer));
        await (widget.voice ?? app.voice).speak(item.answer, speed: _speed);
      }
      if (!_running || !mounted) break;
      _pos++;
      if (!_auto && _pos < _items.length) {
        await _wait('Bấm Tiếp để sang câu sau.');
        if (!_running || !mounted) break;
      }
    }
    if (mounted && _pos >= _items.length) _finish(app);
  }

  void _finish(AppState app) {
    final pct = _asked == 0 ? 0.0 : _right / _asked * 100;
    final avgReact = _reactions.isEmpty
        ? 0.0
        : _reactions.reduce((a, b) => a + b) / _reactions.length;
    app.record(
      ScoreEntry(
        time: DateTime.now(),
        kind: 'mini',
        lessonId: widget.lesson.id,
        value: pct,
        extra: avgReact,
        speed: _speed,
      ),
    );
    setState(() {
      _running = false;
      _finished = true;
      _hint = 'Xong! Bạn có thể nghe lại cả mini-story nhiều lần trong tuần.';
    });
  }

  Future<void> _stop() async {
    _running = false;
    _open(null);
    final app = AppScope.read(context);
    await app.voice.stop();
    await widget.voice?.stop();
    await app.ear.cancel();
    if (mounted) {
      setState(() => _hint = 'Đã tạm dừng. Bấm Tiếp tục để chạy tiếp.');
    }
  }

  void _restart({List<MiniItem>? only}) {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => MiniStoryScreen(lesson: widget.lesson, onlyItems: only),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final total = _items.where((i) => i.isQuestion).length;
    final avgReact = _reactions.isEmpty
        ? null
        : _reactions.reduce((a, b) => a + b) / _reactions.length / 1000;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mini-story'),
        actions: [
          const IpaModeButton(),
          const MeaningModeButton(),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: Text(
                '$_right/$_asked đúng',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_micOk == false)
            MaterialBanner(
              content: const Text(
                'Máy chưa nhận được giọng nói (chưa cho phép micro hoặc thiếu dịch vụ nhận giọng của Google). '
                'Bạn vẫn học được: trả lời to rồi tự chấm.',
              ),
              actions: [
                TextButton(
                  onPressed: () async {
                    final ok = await app.ear.available();
                    setState(() => _micOk = ok);
                  },
                  child: const Text('Thử lại'),
                ),
              ],
            ),
          LinearProgressIndicator(
            value: _items.isEmpty ? 0 : _pos / _items.length,
          ),
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.all(16),
              itemCount: _turns.length + (_finished ? 1 : 0),
              itemBuilder: (context, i) {
                if (i == _turns.length) {
                  return _Summary(
                    right: _right,
                    asked: _asked,
                    avgReact: avgReact,
                    missed: _missed.length,
                    onAgain: () => _restart(),
                    onMissed: _missed.isEmpty
                        ? null
                        : () => _restart(only: List.of(_missed)),
                  );
                }
                return _Bubble(
                  turn: _turns[i],
                  revealed: _revealed.contains(i),
                  onLongPress: () => setState(
                    () => _revealed.contains(i)
                        ? _revealed.remove(i)
                        : _revealed.add(i),
                  ),
                );
              },
            ),
          ),
          Material(
            color: cs.surfaceContainer,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_hint, textAlign: TextAlign.center),
                    ValueListenableBuilder<String>(
                      valueListenable: app.ear.partial,
                      builder: (context, p, _) => ValueListenableBuilder<bool>(
                        valueListenable: app.ear.listening,
                        builder: (context, on, _) => on && p.isNotEmpty
                            ? Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  '“$p”',
                                  style: TextStyle(
                                    color: cs.primary,
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ),
                    const SizedBox(height: 8),
                    _buttons(app, total),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: SpeedPicker(
                            value: _speed,
                            options: const [0.7, 0.9, 1.0, 1.2],
                            onChanged: (v) => setState(() => _speed = v),
                          ),
                        ),
                        const Text('Tự động'),
                        Switch(
                          value: _auto,
                          onChanged: (v) => setState(() => _auto = v),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buttons(AppState app, int total) {
    final waiting = _gate != null && !_gate!.isCompleted;
    if (waiting && _micOk != true && _hint.startsWith('Trả lời')) {
      return FilledButton.icon(
        onPressed: () => _open(null),
        icon: const Icon(Icons.visibility),
        label: const Text('Hiện đáp án'),
      );
    }
    if (waiting && _hint.startsWith('Bạn trả lời')) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          FilledButton.tonalIcon(
            onPressed: () => _open(false),
            icon: const Icon(Icons.close),
            label: const Text('Chưa đúng'),
          ),
          const SizedBox(width: 12),
          FilledButton.icon(
            onPressed: () => _open(true),
            icon: const Icon(Icons.check),
            label: const Text('Đúng rồi'),
          ),
        ],
      );
    }
    if (waiting) {
      return FilledButton.icon(
        onPressed: () => _open(null),
        icon: const Icon(Icons.arrow_forward),
        label: const Text('Tiếp'),
      );
    }
    if (_running) {
      return ValueListenableBuilder<bool>(
        valueListenable: app.ear.listening,
        builder: (context, on, _) => Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (on)
              ValueListenableBuilder<double>(
                valueListenable: app.ear.level,
                builder: (context, lv, _) => MicButton(
                  listening: true,
                  level: lv,
                  size: 56,
                  onTap: app.ear.stop,
                ),
              ),
            const SizedBox(width: 12),
            OutlinedButton.icon(
              onPressed: _stop,
              icon: const Icon(Icons.pause),
              label: const Text('Tạm dừng'),
            ),
          ],
        ),
      );
    }
    if (_finished) return const SizedBox.shrink();
    return FilledButton.icon(
      onPressed: _run,
      icon: const Icon(Icons.play_arrow),
      label: Text(_pos == 0 ? 'Bắt đầu ($total câu hỏi)' : 'Tiếp tục'),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.turn, this.revealed = false, this.onLongPress});
  final _Turn turn;
  final bool revealed;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final mine = turn.who == 1;
    Color bg;
    Color fg = cs.onSurface;
    switch (turn.who) {
      case 0:
        bg = turn.question ? cs.primaryContainer : cs.surfaceContainerHigh;
      case 1:
        bg = (turn.ok == true ? good : bad).withValues(alpha: 0.15);
      default:
        bg = cs.secondaryContainer.withValues(alpha: 0.6);
        fg = cs.onSecondaryContainer;
    }
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: mine ? null : onLongPress,
        child: Container(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width * 0.8,
          ),
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(18),
              topRight: const Radius.circular(18),
              bottomLeft: Radius.circular(mine ? 18 : 4),
              bottomRight: Radius.circular(mine ? 4 : 18),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (turn.who == 2)
                Text(
                  'Câu trả lời mẫu',
                  style: TextStyle(
                    fontSize: 11,
                    color: fg.withValues(alpha: 0.7),
                  ),
                ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (turn.who == 1)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Icon(
                        turn.ok == true ? Icons.check_circle : Icons.cancel,
                        size: 18,
                        color: turn.ok == true ? good : bad,
                      ),
                    ),
                  Flexible(
                    child: EnglishText(
                      turn.text,
                      style: TextStyle(
                        fontSize: 17,
                        color: fg,
                        fontWeight: turn.question
                            ? FontWeight.w700
                            : FontWeight.w400,
                      ),
                    ),
                  ),
                ],
              ),
              if (!mine)
                MeaningText(
                  turn.text,
                  revealed: revealed,
                  color: fg.withValues(alpha: 0.75),
                ),
              if (turn.who == 1 && turn.reaction != null)
                Text(
                  'Phản xạ ${(turn.reaction!.inMilliseconds / 1000).toStringAsFixed(1)} giây',
                  style: TextStyle(
                    fontSize: 11,
                    color: fg.withValues(alpha: 0.7),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({
    required this.right,
    required this.asked,
    required this.avgReact,
    required this.missed,
    required this.onAgain,
    required this.onMissed,
  });
  final int right, asked, missed;
  final double? avgReact;
  final VoidCallback onAgain;
  final VoidCallback? onMissed;

  @override
  Widget build(BuildContext context) {
    final pct = asked == 0 ? 0.0 : right / asked * 100;
    return Card(
      margin: const EdgeInsets.only(top: 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            ScoreRing(
              value: pct / 100,
              label: '${pct.round()}%',
              sub: '$right/$asked đúng',
              color: scoreColor(pct),
              size: 110,
            ),
            const SizedBox(height: 10),
            if (avgReact != null)
              Text(
                'Phản xạ trung bình: ${avgReact!.toStringAsFixed(1)} giây '
                '${avgReact! <= 1.5
                    ? "(rất nhanh)"
                    : avgReact! <= 3
                    ? "(tốt)"
                    : "(cứ trả lời ngắn hơn nữa)"}',
              ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                if (onMissed != null)
                  FilledButton.icon(
                    onPressed: onMissed,
                    icon: const Icon(Icons.replay),
                    label: Text('Luyện lại $missed câu sai'),
                  ),
                OutlinedButton.icon(
                  onPressed: onAgain,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Làm lại từ đầu'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
