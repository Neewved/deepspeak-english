import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../logic/scoring.dart';
import '../logic/srs.dart';
import '../logic/xp.dart';
import '../ui/ipa_text.dart';
import '../ui/effects.dart';
import '../ui/widgets.dart';
import 'self_check_screen.dart';
import 'word_book_screen.dart';

/// Spaced review of phrases and of words that were hard to pronounce.
class ReviewScreen extends StatefulWidget {
  const ReviewScreen({super.key});

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  SrsCard? _card;
  bool _revealed = false;
  double? _spoken;
  int _doneNow = 0;
  DateTime? _started;

  void _pick(AppState app) {
    final due = app.dueCards();
    _card = due.isEmpty ? null : due.first;
    _revealed = false;
    _spoken = null;
  }

  Future<void> _speak(AppState app) async {
    final c = _card!;
    if (app.ear.listening.value) {
      await app.ear.stop();
      return;
    }
    final heard = await app.ear.listen(
      accent: app.settings.accent,
      listenFor: const Duration(seconds: 8),
      pauseFor: const Duration(milliseconds: 1800),
    );
    if (!mounted) return;
    if (heard.empty) {
      showSnack(context, heard.error ?? 'Chưa nghe thấy gì, thử lại nhé.');
      return;
    }
    var best = scoreReading(c.back, heard.text).accuracy;
    for (final a in heard.alternates) {
      final s = scoreReading(c.back, a).accuracy;
      if (s > best) best = s;
    }
    setState(() {
      _spoken = best;
      _revealed = true;
    });
    app.voice.speak(c.back, speed: 0.9);
  }

  void _grade(AppState app, Grade g) {
    _started ??= DateTime.now();
    final before = app.combo;
    app.grade(_card!, g);
    _doneNow++;
    if (g.index >= Grade.good.index) {
      Haptics.right();
      if (app.combo % 5 == 0 && app.combo > before) {
        showXpFloat(context, AppState.comboBonus, label: 'Combo ${app.combo}');
      }
    } else {
      Haptics.wrong();
    }
    if (app.dueCards().isEmpty && _doneNow >= 5) showConfetti(context);
    if (_doneNow % 10 == 0) {
      app.addSeconds(
        DateTime.now().difference(_started!).inSeconds,
        skill: Skill.vocab,
      );
      _started = DateTime.now();
    }
    setState(() => _pick(app));
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final due = app.dueCards();
    if (_card == null ||
        !app.progress.cards.containsKey(_card!.id) ||
        !_card!.isDue(DateTime.now())) {
      _pick(app);
    }
    final cs = Theme.of(context).colorScheme;
    final total = app.progress.cards.length;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ôn tập'),
        actions: [
          IconButton(
            key: const Key('review-self-check'),
            tooltip: 'Tự kiểm tra trí nhớ',
            onPressed: total == 0
                ? null
                : () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const SelfCheckScreen(),
                    ),
                  ),
            icon: const Icon(Icons.psychology_alt),
          ),
          TextButton.icon(
            key: const Key('review-word-book'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const WordBookScreen()),
            ),
            icon: const Icon(Icons.menu_book),
            label: Text('Sổ từ $total'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: _card == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.celebration, size: 64, color: good),
                    const SizedBox(height: 12),
                    Text(
                      total == 0
                          ? 'Chưa có thẻ nào. Mở phần Cụm từ của một bài, hoặc luyện phát âm, thẻ sẽ tự xuất hiện ở đây.'
                          : 'Hết thẻ đến hạn rồi. Bạn đang giữ $total thẻ trong trí nhớ dài hạn.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 16),
                    ),
                    if (_doneNow > 0) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Vừa ôn $_doneNow thẻ.',
                        style: TextStyle(color: cs.primary),
                      ),
                    ],
                  ],
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${due.length} thẻ đến hạn · đã ôn $_doneNow',
                        style: TextStyle(color: cs.onSurfaceVariant),
                      ),
                    ),
                    ComboBadge(combo: app.combo),
                  ],
                ),
                const SizedBox(height: 10),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 320),
                  transitionBuilder: (child, a) => FadeTransition(
                    opacity: a,
                    child: SlideTransition(
                      position: Tween(
                        begin: const Offset(0.15, 0),
                        end: Offset.zero,
                      ).animate(a),
                      child: child,
                    ),
                  ),
                  child: Card(
                    key: ValueKey(_card!.id),
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        children: [
                          Text(
                            _card!.kind == 'pron'
                                ? 'Đọc thật rõ từ này'
                                : 'Nói cụm tiếng Anh có nghĩa là',
                            style: TextStyle(color: cs.onSurfaceVariant),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _card!.front,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              TextButton.icon(
                                onPressed: () =>
                                    app.voice.speak(_card!.back, speed: 0.8),
                                icon: const Icon(Icons.volume_up),
                                label: Text(
                                  _card!.kind == 'pron'
                                      ? 'Nghe mẫu'
                                      : 'Gợi ý bằng tai',
                                ),
                              ),
                            ],
                          ),
                          ValueListenableBuilder<bool>(
                            valueListenable: app.ear.listening,
                            builder: (context, on, _) =>
                                ValueListenableBuilder<double>(
                                  valueListenable: app.ear.level,
                                  builder: (context, lv, _) => MicButton(
                                    listening: on,
                                    level: lv,
                                    size: 64,
                                    onTap: () => _speak(app),
                                  ),
                                ),
                          ),
                          if (_revealed) ...[
                            const Divider(height: 28),
                            EnglishText(
                              _card!.back,
                              center: true,
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: cs.primary,
                              ),
                            ),
                            if (_card!.example.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              EnglishText(
                                _card!.example,
                                center: true,
                                style: const TextStyle(
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                            ],
                            if (_spoken != null) ...[
                              const SizedBox(height: 8),
                              Text(
                                'Máy nghe đúng ${_spoken!.round()}%',
                                style: TextStyle(
                                  color: scoreColor(_spoken!),
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ] else ...[
                            const SizedBox(height: 8),
                            OutlinedButton(
                              onPressed: () {
                                setState(() => _revealed = true);
                                app.voice.speak(_card!.back, speed: 0.9);
                              },
                              child: const Text('Xem đáp án'),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (_revealed)
                  Row(
                    children: [
                      for (final g in Grade.values)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 3),
                            child: _GradeButton(
                              grade: g,
                              next: describeInterval(
                                previewInterval(_card!, g),
                              ),
                              suggested: _suggest() == g,
                              onTap: () => _grade(app, g),
                            ),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
    );
  }

  Grade? _suggest() {
    final s = _spoken;
    if (s == null) return null;
    if (s >= 95) return Grade.easy;
    if (s >= 75) return Grade.good;
    if (s >= 50) return Grade.hard;
    return Grade.again;
  }
}

class _GradeButton extends StatelessWidget {
  const _GradeButton({
    required this.grade,
    required this.next,
    required this.suggested,
    required this.onTap,
  });
  final Grade grade;
  final String next;
  final bool suggested;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (grade) {
      Grade.again => ('Quên', bad),
      Grade.hard => ('Khó', warn),
      Grade.good => ('Được', good),
      Grade.easy => ('Dễ', brandA),
    };
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 12),
        backgroundColor: suggested ? color.withValues(alpha: 0.15) : null,
        side: BorderSide(color: color, width: suggested ? 2 : 1),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      onPressed: onTap,
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(color: color, fontWeight: FontWeight.w800),
          ),
          Text(next, style: const TextStyle(fontSize: 11)),
        ],
      ),
    );
  }
}
