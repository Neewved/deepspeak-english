import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../logic/xp.dart';
import '../logic/text_tools.dart';
import '../models/lesson.dart';
import '../models/progress.dart';
import '../ui/widgets.dart';

/// Speak freely for one minute about a prompt. Measures words, speed,
/// variety and which of the lesson's phrases you used.
class FreeTalkScreen extends StatefulWidget {
  const FreeTalkScreen({super.key, required this.lesson});
  final Lesson lesson;

  @override
  State<FreeTalkScreen> createState() => _FreeTalkScreenState();
}

class _FreeTalkScreenState extends State<FreeTalkScreen> with PracticeClock {
  @override
  String get practiceSkill => Skill.speak;

  static const seconds = 60;
  int _prompt = 0;
  bool _running = false;
  int _left = seconds;
  Timer? _timer;
  final List<String> _parts = [];
  Duration _speech = Duration.zero;
  DateTime? _start;
  _TalkResult? _result;

  @override
  void dispose() {
    _running = false;
    _timer?.cancel();
    appState.ear.cancel();
    appState.voice.stop();
    super.dispose();
  }

  List<String> get _prompts => [
    ...widget.lesson.speakPrompts,
    'Retell the story "${widget.lesson.title}" in your own words.',
  ];

  Future<void> _go() async {
    final app = AppScope.read(context);
    if (!await app.ear.available()) {
      if (mounted) {
        showSnack(
          context,
          'Máy chưa nhận được giọng nói. Kiểm tra quyền micro trong Cài đặt.',
        );
      }
      return;
    }
    setState(() {
      _running = true;
      _left = seconds;
      _parts.clear();
      _speech = Duration.zero;
      _result = null;
      _start = DateTime.now();
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _left--);
      if (_left <= 0) _end();
    });
    while (_running && mounted) {
      final remain = Duration(seconds: _left.clamp(1, seconds));
      final heard = await app.ear.listen(
        accent: app.settings.accent,
        listenFor: remain,
        pauseFor: const Duration(seconds: 5),
      );
      if (heard.text.isNotEmpty) {
        _parts.add(heard.text);
        _speech += heard.speechTime;
      }
      if (!_running) break;
    }
  }

  Future<void> _end() async {
    if (!_running) return;
    _running = false;
    _timer?.cancel();
    final app = AppScope.read(context);
    await app.ear.stop();
    await Future.delayed(const Duration(milliseconds: 1300));
    if (!mounted) return;
    final text = _parts.join(' ');
    final words = normalizeWords(text);
    final elapsed = DateTime.now().difference(_start!);
    final fluency = wordsPerMinute(words.length, elapsed);
    final speechRate = wordsPerMinute(words.length, _speech);
    final unique = words.toSet().length;
    final used = [
      for (final v in widget.lesson.vocab)
        if (_containsPhrase(words, normalizeWords(v.phrase))) v.phrase,
    ];
    app.record(
      ScoreEntry(
        time: DateTime.now(),
        kind: 'talk',
        lessonId: widget.lesson.id,
        value: words.length.toDouble(),
        wpm: fluency,
        extra: speechRate,
      ),
    );
    setState(
      () => _result = _TalkResult(
        text: text,
        words: words.length,
        unique: unique,
        fluency: fluency,
        speechRate: speechRate,
        used: used,
      ),
    );
  }

  static bool _containsPhrase(List<String> words, List<String> phrase) {
    if (phrase.isEmpty || phrase.length > words.length) return false;
    for (var i = 0; i + phrase.length <= words.length; i++) {
      var ok = true;
      for (var k = 0; k < phrase.length; k++) {
        if (words[i + k] != phrase[k]) {
          ok = false;
          break;
        }
      }
      if (ok) return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final r = _result;
    return Scaffold(
      appBar: AppBar(title: const Text('Nói 1 phút')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Chủ đề', style: TextStyle(color: cs.onSurfaceVariant)),
                  const SizedBox(height: 6),
                  Text(
                    _prompts[_prompt],
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    children: [
                      TextButton.icon(
                        onPressed: () => app.voice.speak(_prompts[_prompt]),
                        icon: const Icon(Icons.volume_up),
                        label: const Text('Nghe'),
                      ),
                      TextButton.icon(
                        onPressed: _running
                            ? null
                            : () => setState(
                                () => _prompt = (_prompt + 1) % _prompts.length,
                              ),
                        icon: const Icon(Icons.shuffle),
                        label: const Text('Chủ đề khác'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Center(
            child: ScoreRing(
              value: _left / seconds,
              label: '$_left',
              sub: 'giây',
              size: 150,
              color: _running ? bad : brandA,
            ),
          ),
          const SizedBox(height: 12),
          ValueListenableBuilder<String>(
            valueListenable: app.ear.partial,
            builder: (context, p, _) => Text(
              _running
                  ? ([..._parts, p].join(' ').trim().isEmpty
                        ? 'Cứ nói thoải mái, đừng sợ sai…'
                        : '“${[..._parts, p].join(' ')}”')
                  : '',
              textAlign: TextAlign.center,
              style: TextStyle(color: cs.primary, fontStyle: FontStyle.italic),
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: _running
                ? OutlinedButton.icon(
                    onPressed: _end,
                    icon: const Icon(Icons.stop),
                    label: const Text('Dừng'),
                  )
                : FilledButton.icon(
                    onPressed: _go,
                    icon: const Icon(Icons.mic),
                    label: Text(r == null ? 'Bắt đầu nói' : 'Nói lại'),
                  ),
          ),
          if (r != null) ...[
            const SizedBox(height: 20),
            GridView(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                mainAxisExtent: 124,
              ),
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                StatTile(
                  icon: Icons.notes,
                  value: '${r.words}',
                  label: 'Số từ đã nói',
                ),
                StatTile(
                  icon: Icons.speed,
                  value: '${r.fluency.round()}',
                  label: 'Từ/phút tính cả lúc ngập ngừng',
                  color: brandB,
                ),
                StatTile(
                  icon: Icons.bolt,
                  value: r.speechRate > 0 ? '${r.speechRate.round()}' : '–',
                  label: 'Từ/phút lúc đang nói',
                  color: warn,
                ),
                StatTile(
                  icon: Icons.auto_awesome,
                  value: r.words == 0 ? '–' : '${r.unique}',
                  label: 'Từ khác nhau',
                  color: good,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      r.used.isEmpty
                          ? 'Lần sau thử dùng vài cụm từ trong bài, ví dụ: ${widget.lesson.vocab.take(2).map((v) => '“${v.phrase}”').join(', ')}.'
                          : 'Bạn đã dùng ${r.used.length} cụm từ của bài: ${r.used.join(', ')}.',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      r.fluency >= 110
                          ? 'Trôi chảy rất tốt. Thử chủ đề khó hơn nhé.'
                          : r.fluency >= 70
                          ? 'Khá trôi chảy. Nói câu ngắn và nối liền hơn để nhanh nữa.'
                          : 'Không sao cả. Nghe bài nhiều hơn, câu chữ sẽ tự đến.',
                      style: TextStyle(color: cs.onSurfaceVariant),
                    ),
                    const Divider(height: 24),
                    Text(
                      'Máy nghe được:',
                      style: TextStyle(color: cs.onSurfaceVariant),
                    ),
                    Text(r.text.isEmpty ? '(trống)' : r.text),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TalkResult {
  _TalkResult({
    required this.text,
    required this.words,
    required this.unique,
    required this.fluency,
    required this.speechRate,
    required this.used,
  });
  final String text;
  final int words, unique;
  final double fluency, speechRate;
  final List<String> used;
}
