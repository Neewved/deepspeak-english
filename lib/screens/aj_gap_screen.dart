import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../logic/xp.dart';
import '../models/aj.dart';
import '../models/progress.dart';
import '../services/speech.dart';
import '../ui/widgets.dart';

/// Listening check: the sentence is read aloud without showing it, and the
/// learner picks the word they heard. The sentence appears after answering.
class AjGapScreen extends StatefulWidget {
  const AjGapScreen({super.key, required this.unit, this.seed, this.voice});
  final AjUnit unit;
  final int? seed;

  /// Reads the sentence; the phone's voice when null.
  final Voice? voice;

  @override
  State<AjGapScreen> createState() => _AjGapScreenState();
}

class _AjGapScreenState extends State<AjGapScreen> with PracticeClock {
  @override
  String get practiceSkill => Skill.dict;

  late List<GapItem> _items;
  int _i = 0;
  int _right = 0;
  String? _picked;
  double _speed = 1.0;
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    _items = buildGapQuiz(
      widget.unit.lesson,
      count: 10,
      seed: widget.seed ?? DateTime.now().millisecondsSinceEpoch % 9973,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() => _speed = AppScope.read(context).settings.listenSpeed);
      _play();
    });
  }

  @override
  void dispose() {
    appState.voice.stop();
    widget.voice?.stop();
    super.dispose();
  }

  Future<void> _play() async {
    if (_i >= _items.length) return;
    final voice = widget.voice ?? AppScope.read(context).voice;
    await voice.speak(_items[_i].sentence, speed: _speed);
  }

  void _pick(String w) {
    if (_picked != null) return;
    setState(() {
      _picked = w;
      if (w == _items[_i].answer) _right++;
    });
  }

  void _next() {
    setState(() {
      _i++;
      _picked = null;
    });
    if (_i < _items.length) {
      _play();
    } else {
      _save();
    }
  }

  void _save() {
    if (_saved || _items.isEmpty) return;
    _saved = true;
    AppScope.read(context).record(
      ScoreEntry(
        time: DateTime.now(),
        kind: 'gap',
        lessonId: widget.unit.id,
        value: _right / _items.length * 100,
        speed: _speed,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Kiểm tra nghe')),
      body: _items.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('Bài này chưa đủ lời để làm bài kiểm tra nghe.'),
              ),
            )
          : _i >= _items.length
          ? _result()
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                LinearProgressIndicator(value: _i / _items.length),
                const SizedBox(height: 12),
                Text(
                  'Câu ${_i + 1}/${_items.length} · đúng $_right',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Nghe câu, rồi chọn từ bạn nghe thấy. Câu chỉ hiện sau khi chọn.',
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    FilledButton.icon(
                      onPressed: _play,
                      icon: const Icon(Icons.volume_up),
                      label: const Text('Nghe lại'),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: SpeedPicker(
                        value: _speed,
                        options: const [0.8, 1.0, 1.2, 1.5],
                        onChanged: (v) => setState(() => _speed = v),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                for (final o in _items[_i].options)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.all(14),
                        backgroundColor: _picked == null
                            ? null
                            : o == _items[_i].answer
                            ? good.withValues(alpha: 0.18)
                            : o == _picked
                            ? bad.withValues(alpha: 0.18)
                            : null,
                      ),
                      onPressed: () => _pick(o),
                      child: Text(o, style: const TextStyle(fontSize: 18)),
                    ),
                  ),
                if (_picked != null) ...[
                  const SizedBox(height: 8),
                  Card(
                    color: scheme.surfaceContainerHigh,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Text(
                        _items[_i].sentence,
                        style: const TextStyle(fontSize: 16, height: 1.4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _next,
                    child: Text(
                      _i + 1 < _items.length ? 'Câu tiếp' : 'Xem kết quả',
                    ),
                  ),
                ],
              ],
            ),
    );
  }

  Widget _result() {
    final pct = _right / _items.length * 100;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Center(
          child: ScoreRing(
            value: pct / 100,
            label: '${pct.round()}%',
            size: 120,
            color: scoreColor(pct),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Bạn nghe đúng $_right/${_items.length} từ ở tốc độ ${_speed.toStringAsFixed(1)}×.',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 16),
        ),
        const SizedBox(height: 8),
        Text(
          pct >= 85
              ? 'Rất tốt. Lần sau thử tốc độ nhanh hơn.'
              : 'Nghe bài chính thêm vài lượt rồi làm lại.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: () => setState(() {
            _items = buildGapQuiz(
              widget.unit.lesson,
              count: 10,
              seed: DateTime.now().millisecondsSinceEpoch % 9973,
            );
            _i = 0;
            _right = 0;
            _picked = null;
            _saved = false;
            _play();
          }),
          child: const Text('Làm lượt mới'),
        ),
      ],
    );
  }
}
