import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../logic/xp.dart';
import '../logic/scoring.dart';
import '../logic/text_tools.dart';
import '../models/lesson.dart';
import '../services/speech.dart';
import '../models/progress.dart';
import '../ui/widgets.dart';

/// Hear a sentence at the learner's listening speed, then type it (dictation)
/// or say it back (listen and repeat). The speed adapts: hear well and it
/// gets faster, struggle and it slows down.
class DictationScreen extends StatefulWidget {
  const DictationScreen({super.key, required this.lesson, this.voice});
  final Lesson lesson;

  /// Plays the model sentence; the phone's voice when null.
  final Voice? voice;

  @override
  State<DictationScreen> createState() => _DictationScreenState();
}

class _DictationScreenState extends State<DictationScreen> with PracticeClock {
  @override
  String get practiceSkill => Skill.dict;

  late final List<String> _items = widget.lesson.dictationSentences;
  final _input = TextEditingController();
  bool _speakMode = false;
  int _index = 0;
  int _plays = 0;
  double _audioWpm = 0;
  ReadingScore? _score;
  String? _speedNote;
  final List<double> _session = [];

  @override
  void dispose() {
    final app = appState;
    app.voice.stop();
    widget.voice?.stop();
    app.ear.cancel();
    _input.dispose();
    super.dispose();
  }

  double get _speed => AppScope.read(context).progress.dictationSpeed;

  Future<void> _play({bool slow = false}) async {
    final app = AppScope.read(context);
    final text = _items[_index];
    final voice = widget.voice ?? app.voice;
    await voice.speak(text, speed: slow ? 0.6 : _speed);
    if (!mounted) return;
    final words = normalizeWords(text).length;
    final d = voice.lastDuration;
    setState(() {
      _plays++;
      if (!slow && d.inMilliseconds > 500) {
        _audioWpm = words / (d.inMilliseconds / 60000.0);
      }
    });
  }

  Future<void> _check(String answer) async {
    final app = AppScope.read(context);
    final target = _items[_index];
    final s = scoreReading(target, answer);
    final acc = s.accuracy;
    // Adapt the speed for next time.
    final p = app.progress;
    String? note;
    if (acc >= 90 && _plays <= 2) {
      final next = (p.dictationSpeed + 0.1).clamp(0.5, 1.6);
      if (next > p.dictationSpeed) {
        note = 'Nghe tốt! Tăng tốc lên ${next.toStringAsFixed(1)}×';
      }
      p.dictationSpeed = next;
    } else if (acc < 60 || _plays >= 5) {
      final next = (p.dictationSpeed - 0.1).clamp(0.5, 1.6);
      if (next < p.dictationSpeed) {
        note = 'Giảm tốc còn ${next.toStringAsFixed(1)}× để nghe chắc hơn';
      }
      p.dictationSpeed = next;
    }
    _session.add(acc);
    app.record(
      ScoreEntry(
        time: DateTime.now(),
        kind: _speakMode ? 'repeat' : 'dict',
        lessonId: widget.lesson.id,
        value: acc,
        wpm: _audioWpm,
        speed: _speed,
        extra: _plays.toDouble(),
      ),
    );
    setState(() {
      _score = s;
      _speedNote = note;
    });
  }

  Future<void> _sayBack() async {
    final app = AppScope.read(context);
    if (app.ear.listening.value) {
      await app.ear.stop();
      return;
    }
    final heard = await app.ear.listen(
      accent: app.settings.accent,
      listenFor: const Duration(seconds: 15),
      pauseFor: const Duration(milliseconds: 2500),
    );
    if (!mounted) return;
    if (heard.empty) {
      showSnack(context, heard.error ?? 'Chưa nghe thấy gì, thử lại nhé.');
      return;
    }
    var best = heard.text;
    var bestAcc = scoreReading(_items[_index], best).accuracy;
    for (final a in heard.alternates) {
      final acc = scoreReading(_items[_index], a).accuracy;
      if (acc > bestAcc) {
        best = a;
        bestAcc = acc;
      }
    }
    _input.text = best;
    await _check(best);
  }

  void _next() {
    AppScope.read(context).voice.stop();
    widget.voice?.stop();
    setState(() {
      _index = (_index + 1) % _items.length;
      _plays = 0;
      _score = null;
      _speedNote = null;
      _input.clear();
    });
    _play();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final avg = _session.isEmpty
        ? null
        : _session.reduce((a, b) => a + b) / _session.length;
    final listenWpm = app.progress.listeningWpm;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Nghe chép'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: SegmentedButton<bool>(
              segments: const [
                ButtonSegment(
                  value: false,
                  label: Text('Gõ lại'),
                  icon: Icon(Icons.keyboard),
                ),
                ButtonSegment(
                  value: true,
                  label: Text('Nói lại'),
                  icon: Icon(Icons.mic),
                ),
              ],
              selected: {_speakMode},
              onSelectionChanged: (s) => setState(() {
                _speakMode = s.first;
                _score = null;
                _input.clear();
              }),
            ),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          HeroBanner(
            colors: const [Color(0xFFFF8A3D), Color(0xFFE0483E)],
            child: Row(
              children: [
                ScoreRing(
                  value: (_speed - 0.5) / 1.1,
                  label: '${_speed.toStringAsFixed(1)}×',
                  sub: 'tốc độ nghe',
                  color: Colors.white,
                  track: Colors.white24,
                  size: 84,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Câu ${_index + 1}/${_items.length}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                      if (_audioWpm > 0)
                        Text('Câu này nói ở ${_audioWpm.round()} từ/phút'),
                      Text(
                        listenWpm > 0
                            ? 'Bạn nghe hiểu tốt tới ${listenWpm.round()} từ/phút'
                            : 'Đúng từ 85% trở lên sẽ tính vào tốc độ nghe của bạn',
                      ),
                      if (avg != null) Text('Phiên này: ${avg.round()}% đúng'),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => _play(),
                  icon: const Icon(Icons.play_arrow),
                  label: Text(_plays == 0 ? 'Nghe câu' : 'Nghe lại ($_plays)'),
                ),
              ),
              const SizedBox(width: 10),
              FilledButton.tonalIcon(
                onPressed: () => _play(slow: true),
                icon: const Icon(Icons.slow_motion_video),
                label: const Text('Chậm'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (!_speakMode) ...[
            TextField(
              controller: _input,
              minLines: 2,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                hintText: 'Gõ lại câu bạn nghe được…',
              ),
              onSubmitted: (v) => _check(v),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: _plays == 0 ? null : () => _check(_input.text),
              icon: const Icon(Icons.fact_check),
              label: const Text('Kiểm tra'),
            ),
          ] else ...[
            Text(
              'Nghe xong, bấm micro và nhắc lại nguyên câu.',
              textAlign: TextAlign.center,
              style: TextStyle(color: cs.onSurfaceVariant),
            ),
            Center(
              child: ValueListenableBuilder<bool>(
                valueListenable: app.ear.listening,
                builder: (context, on, _) => ValueListenableBuilder<double>(
                  valueListenable: app.ear.level,
                  builder: (context, lv, _) => MicButton(
                    listening: on,
                    level: lv,
                    onTap: _sayBack,
                    enabled: _plays > 0 || on,
                  ),
                ),
              ),
            ),
          ],
          if (_score != null) ...[
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        ScoreRing(
                          value: _score!.accuracy / 100,
                          label: '${_score!.accuracy.round()}%',
                          color: scoreColor(_score!.accuracy),
                          size: 70,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            _speedNote ??
                                (_score!.accuracy >= 90
                                    ? 'Chính xác!'
                                    : 'Nghe lại và để ý các từ màu đỏ.'),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Text('Câu gốc:'),
                    const SizedBox(height: 4),
                    MarkedText(
                      marks: _score!.marks,
                      fontSize: 18,
                      onWordTap: (m) => app.voice.speak(m.display, speed: 0.7),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: _next,
              icon: const Icon(Icons.arrow_forward),
              label: const Text('Câu tiếp'),
            ),
          ],
        ],
      ),
    );
  }
}
