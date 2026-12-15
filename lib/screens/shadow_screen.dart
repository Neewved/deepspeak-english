import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../logic/xp.dart';
import '../logic/scoring.dart';
import '../models/lesson.dart';
import '../models/progress.dart';
import '../services/speech.dart';
import '../ui/ipa_text.dart';
import '../ui/meaning.dart';
import '../ui/widgets.dart';
import '../ui/word_lookup.dart';

/// Listen to a sentence, read it aloud, see which words came through.
/// Also measures reading speed in words per minute.
class ShadowScreen extends StatefulWidget {
  const ShadowScreen({super.key, required this.lesson, this.voice});
  final Lesson lesson;

  /// Plays the model sentence; the phone's voice when null.
  final Voice? voice;

  @override
  State<ShadowScreen> createState() => _ShadowScreenState();
}

class _ShadowScreenState extends State<ShadowScreen> with PracticeClock {
  @override
  String get practiceSkill => Skill.pron;

  bool _paragraphMode = false;
  final Set<String> _revealed = {};
  int _index = 0;
  double _speed = 1.0;
  ReadingScore? _score;
  HeardSpeech? _heard;
  double _wpm = 0;
  bool _busy = false;
  final List<double> _sessionAcc = [];
  final List<double> _sessionWpm = [];
  final Set<String> _trouble = {};

  List<String> get _items =>
      _paragraphMode ? widget.lesson.paragraphs : widget.lesson.sentences;

  @override
  void dispose() {
    final app = appState;
    app.voice.stop();
    widget.voice?.stop();
    app.ear.cancel();
    if (_trouble.isNotEmpty) {
      final words = Set.of(_trouble), id = widget.lesson.id;
      scheduleMicrotask(() => app.addPronCards(words, id));
    }
    super.dispose();
  }

  Future<void> _listenModel() async {
    final app = AppScope.read(context);
    await (widget.voice ?? app.voice).speak(_items[_index], speed: _speed);
  }

  Future<void> _read() async {
    final app = AppScope.read(context);
    if (app.ear.listening.value) {
      await app.ear.stop();
      return;
    }
    await app.voice.stop();
    await widget.voice?.stop();
    setState(() {
      _busy = true;
      _score = null;
      _heard = null;
    });
    final target = _items[_index];
    final heard = await app.ear.listen(
      accent: app.settings.accent,
      listenFor: Duration(seconds: _paragraphMode ? 90 : 20),
      pauseFor: Duration(milliseconds: _paragraphMode ? 4000 : 2500),
    );
    if (!mounted) return;
    if (heard.empty) {
      setState(() {
        _busy = false;
        _heard = heard;
      });
      showSnack(
        context,
        heard.error ?? 'Chưa nghe thấy gì. Nói gần micro hơn nhé.',
      );
      return;
    }
    // Score against the best of the recogniser's guesses.
    var best = scoreReading(target, heard.text);
    for (final alt in heard.alternates) {
      final s = scoreReading(target, alt);
      if (s.accuracy > best.accuracy) best = s;
    }
    final spoken = best.heardWordCount;
    final wpm = wordsPerMinuteSafe(spoken, heard.speechTime);
    _sessionAcc.add(best.accuracy);
    if (wpm > 0) _sessionWpm.add(wpm);
    _trouble.addAll(best.troubleWords);
    app.record(
      ScoreEntry(
        time: DateTime.now(),
        kind: 'read',
        lessonId: widget.lesson.id,
        value: best.accuracy,
        wpm: wpm,
      ),
    );
    setState(() {
      _busy = false;
      _score = best;
      _heard = heard;
      _wpm = wpm;
    });
  }

  double wordsPerMinuteSafe(int words, Duration d) {
    if (words < 3 || d.inMilliseconds < 800) return 0;
    final w = words / (d.inMilliseconds / 60000.0);
    return w > 320 ? 0 : w;
  }

  void _go(int i) {
    AppScope.read(context).voice.stop();
    widget.voice?.stop();
    setState(() {
      _index = i.clamp(0, _items.length - 1);
      _score = null;
      _heard = null;
      _wpm = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final target = _items[_index];
    final avg = _sessionAcc.isEmpty
        ? null
        : _sessionAcc.reduce((a, b) => a + b) / _sessionAcc.length;
    final avgWpm = _sessionWpm.isEmpty
        ? null
        : _sessionWpm.reduce((a, b) => a + b) / _sessionWpm.length;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Nhại giọng & phát âm'),
        actions: const [IpaModeButton(), MeaningModeButton()],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: SegmentedButton<bool>(
              segments: const [
                ButtonSegment(
                  value: false,
                  label: Text('Từng câu'),
                  icon: Icon(Icons.short_text),
                ),
                ButtonSegment(
                  value: true,
                  label: Text('Cả đoạn'),
                  icon: Icon(Icons.notes),
                ),
              ],
              selected: {_paragraphMode},
              onSelectionChanged: (s) => setState(() {
                _paragraphMode = s.first;
                _index = 0;
                _score = null;
                _heard = null;
              }),
            ),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Text(
                '${_index + 1}/${_items.length}',
                style: TextStyle(color: cs.onSurfaceVariant),
              ),
              const Spacer(),
              if (avg != null)
                Text(
                  'Phiên này: ${avg.round()}% đúng'
                  '${avgWpm != null ? ' · ${avgWpm.round()} từ/phút' : ''}',
                  style: TextStyle(color: cs.onSurfaceVariant),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Card(
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onLongPress: () => setState(
                () => _revealed.contains(target)
                    ? _revealed.remove(target)
                    : _revealed.add(target),
              ),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _score == null
                        ? EnglishText(
                            target,
                            lookup: true,
                            style: TextStyle(
                              fontSize: _paragraphMode ? 18 : 24,
                              height: 1.4,
                              fontWeight: FontWeight.w600,
                            ),
                          )
                        : MarkedText(
                            marks: _score!.marks,
                            fontSize: _paragraphMode ? 17 : 22,
                            onWordTap: (m) => showWordSheet(context, m.display),
                          ),
                    MeaningText(
                      target,
                      revealed: _revealed.contains(target),
                      fontSize: 15,
                      padding: const EdgeInsets.only(top: 8),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              FilledButton.tonalIcon(
                onPressed: _listenModel,
                icon: const Icon(Icons.volume_up),
                label: const Text('Nghe mẫu'),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SpeedPicker(
                  value: _speed,
                  options: const [0.7, 1.0, 1.2],
                  onChanged: (v) => setState(() => _speed = v),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Center(
            child: ValueListenableBuilder<bool>(
              valueListenable: app.ear.listening,
              builder: (context, on, _) => ValueListenableBuilder<double>(
                valueListenable: app.ear.level,
                builder: (context, lv, _) => MicButton(
                  listening: on,
                  level: lv,
                  onTap: _read,
                  enabled: !_busy || on,
                ),
              ),
            ),
          ),
          ValueListenableBuilder<String>(
            valueListenable: app.ear.partial,
            builder: (context, p, _) => ValueListenableBuilder<bool>(
              valueListenable: app.ear.listening,
              builder: (context, on, _) => Text(
                on
                    ? (p.isEmpty ? 'Đang nghe… đọc to và rõ nhé' : '“$p”')
                    : 'Bấm micro rồi đọc to. Bấm lần nữa để dừng.',
                textAlign: TextAlign.center,
                style: TextStyle(color: cs.onSurfaceVariant),
              ),
            ),
          ),
          if (_score != null) ...[
            const SizedBox(height: 16),
            _ResultCard(score: _score!, wpm: _wpm, heard: _heard?.text ?? ''),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: _index > 0 ? () => _go(_index - 1) : null,
                icon: const Icon(Icons.chevron_left),
                label: const Text('Trước'),
              ),
              const Spacer(),
              FilledButton.icon(
                onPressed: _index < _items.length - 1
                    ? () => _go(_index + 1)
                    : null,
                icon: const Icon(Icons.chevron_right),
                label: const Text('Câu tiếp'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Cách chấm: máy nhận giọng nói nghe bạn đọc, rồi so từng từ với câu gốc. '
            'Xanh là máy nghe đúng, vàng là gần đúng, đỏ là nghe thành từ khác, gạch ngang là bị bỏ sót. '
            'Bấm vào một từ để nghe lại từ đó. Từ sai sẽ vào thẻ ôn tập.',
            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({
    required this.score,
    required this.wpm,
    required this.heard,
  });
  final ReadingScore score;
  final double wpm;
  final String heard;

  @override
  Widget build(BuildContext context) {
    final acc = score.accuracy;
    final cs = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ScoreRing(
                  value: acc / 100,
                  label: '${acc.round()}%',
                  sub: 'đúng',
                  color: scoreColor(acc),
                  size: 86,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        acc >= 90
                            ? 'Rất rõ ràng!'
                            : acc >= 75
                            ? 'Tốt, sửa vài từ là chuẩn.'
                            : acc >= 50
                            ? 'Nghe mẫu thêm vài lần rồi đọc lại.'
                            : 'Nghe chậm 0.7× rồi đọc theo từng cụm nhé.',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        wpm > 0
                            ? 'Tốc độ: ${wpm.round()} từ/phút (${speakingBand(wpm)})'
                            : 'Tốc độ: câu ngắn quá để đo',
                      ),
                      Text(
                        '${score.correct} đúng · ${score.close} gần đúng · '
                        '${score.marks.length - score.correct - score.close} chưa đúng',
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Máy nghe được: “$heard”',
              style: TextStyle(
                color: cs.onSurfaceVariant,
                fontStyle: FontStyle.italic,
              ),
            ),
            if (score.troubleWords.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final w in score.troubleWords)
                    ActionChip(
                      avatar: const Icon(Icons.volume_up, size: 16),
                      label: Text(w),
                      onPressed: () =>
                          AppScope.read(context).voice.speak(w, speed: 0.7),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
