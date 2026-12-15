import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../logic/xp.dart';
import '../logic/scoring.dart';
import '../models/lesson.dart';
import '../ui/ipa_text.dart';
import '../ui/widgets.dart';

class VocabScreen extends StatefulWidget {
  const VocabScreen({super.key, required this.lesson});
  final Lesson lesson;

  @override
  State<VocabScreen> createState() => _VocabScreenState();
}

class _VocabScreenState extends State<VocabScreen> with PracticeClock {
  @override
  String get practiceSkill => Skill.vocab;

  final Map<int, double> _scores = {};
  int? _active;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) AppScope.read(context).addVocabCards(widget.lesson);
    });
  }

  @override
  void dispose() {
    appState.voice.stop();
    appState.ear.cancel();
    super.dispose();
  }

  Future<void> _say(int i) async {
    final app = AppScope.read(context);
    if (app.ear.listening.value) {
      await app.ear.stop();
      return;
    }
    setState(() => _active = i);
    final heard = await app.ear.listen(
      accent: app.settings.accent,
      listenFor: const Duration(seconds: 8),
      pauseFor: const Duration(milliseconds: 1800),
    );
    if (!mounted) return;
    if (heard.empty) {
      showSnack(context, heard.error ?? 'Chưa nghe thấy gì, thử lại nhé.');
      setState(() => _active = null);
      return;
    }
    final target = widget.lesson.vocab[i].phrase;
    var best = scoreReading(target, heard.text);
    for (final a in heard.alternates) {
      final s = scoreReading(target, a);
      if (s.accuracy > best.accuracy) best = s;
    }
    if (best.troubleWords.isNotEmpty) {
      app.addPronCards(best.troubleWords, widget.lesson.id);
    }
    setState(() {
      _scores[i] = best.accuracy;
      _active = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Cụm từ')),
      body: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: widget.lesson.vocab.length + 1,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, i) {
          if (i == 0) {
            return Text(
              'Học cả cụm, nghe trong câu ví dụ, rồi nói to. Các cụm này đã vào thẻ ôn tập.',
              style: TextStyle(color: cs.onSurfaceVariant),
            );
          }
          final k = i - 1;
          final v = widget.lesson.vocab[k];
          final score = _scores[k];
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: EnglishText(
                          v.phrase,
                          linkButton: false,
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      if (score != null)
                        Chip(
                          label: Text('${score.round()}%'),
                          backgroundColor: scoreColor(score)
                              .withValues(alpha: 0.15),
                          side: BorderSide.none,
                        ),
                    ],
                  ),
                  Text(v.meaning, style: TextStyle(color: cs.primary)),
                  const SizedBox(height: 6),
                  EnglishText(
                    v.example,
                    lookup: true,
                    style: const TextStyle(fontStyle: FontStyle.italic),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      IconButton.filledTonal(
                        tooltip: 'Nghe cụm từ',
                        onPressed: () => app.voice.speak(v.phrase, speed: 0.85),
                        icon: const Icon(Icons.volume_up),
                      ),
                      IconButton.filledTonal(
                        tooltip: 'Nghe câu ví dụ',
                        onPressed: () => app.voice.speak(v.example),
                        icon: const Icon(Icons.record_voice_over),
                      ),
                      const Spacer(),
                      ValueListenableBuilder<bool>(
                        valueListenable: app.ear.listening,
                        builder: (context, on, _) => FilledButton.icon(
                          onPressed: () => _say(k),
                          icon: Icon(
                            on && _active == k ? Icons.stop : Icons.mic,
                          ),
                          label: Text(on && _active == k ? 'Dừng' : 'Nói thử'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
