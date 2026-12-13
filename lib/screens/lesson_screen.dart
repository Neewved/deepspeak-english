import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../models/lesson.dart';
import '../models/progress.dart';
import '../ui/widgets.dart';
import 'dictation_screen.dart';
import 'free_talk_screen.dart';
import 'listen_screen.dart';
import 'ministory_screen.dart';
import 'shadow_screen.dart';
import 'vocab_screen.dart';

class LessonScreen extends StatelessWidget {
  const LessonScreen({super.key, required this.lesson});
  final Lesson lesson;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final lp = app.progress.lesson(lesson.id);
    final current = app.currentLesson.id == lesson.id;
    void go(Widget w) =>
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));

    final tiles = [
      _Tile(
        Icons.headphones,
        'Nghe bài chính',
        'Đã nghe ${lp.listens} lần',
        brandA,
        () => go(ListenScreen(lesson: lesson)),
      ),
      _Tile(
        Icons.style,
        'Cụm từ',
        '${lesson.vocab.length} cụm, nói thử từng cụm',
        brandB,
        () => go(VocabScreen(lesson: lesson)),
      ),
      _Tile(
        Icons.record_voice_over,
        'Mini-story',
        '${lesson.questionCount} câu hỏi, trả lời to',
        good,
        () => go(MiniStoryScreen(lesson: lesson)),
      ),
      _Tile(
        Icons.switch_account,
        'Góc nhìn',
        lesson.pov.tense,
        const Color(0xFF8E44AD),
        () => go(ListenScreen(lesson: lesson, pov: true)),
      ),
      _Tile(
        Icons.graphic_eq,
        'Nhại giọng',
        'Chấm phát âm và tốc độ đọc',
        warn,
        () => go(ShadowScreen(lesson: lesson)),
      ),
      _Tile(
        Icons.hearing,
        'Nghe chép',
        'Chấm nghe đúng và tốc độ nghe',
        bad,
        () => go(DictationScreen(lesson: lesson)),
      ),
      _Tile(
        Icons.mic_external_on,
        'Nói 1 phút',
        'Đo độ trôi chảy',
        const Color(0xFF2E86DE),
        () => go(FreeTalkScreen(lesson: lesson)),
      ),
    ];

    return Scaffold(
      appBar: AppBar(title: Text(lesson.title)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          HeroBanner(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  lesson.titleVi,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                Text(lesson.summaryVi),
                const SizedBox(height: 14),
                Row(
                  children: [
                    ScoreRing(
                      value: lp.mastery,
                      label: '${(lp.mastery * 100).round()}%',
                      sub: 'thành thạo',
                      color: Colors.white,
                      track: Colors.white24,
                      size: 74,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _bar(
                            'Lặp sâu ${lp.deepDays}/$deepDaysTarget ngày',
                            lp.deepDays / deepDaysTarget,
                          ),
                          _bar(
                            'Mini-story ${lp.miniBest.round()}%',
                            lp.miniBest / 100,
                          ),
                          _bar(
                            'Phát âm ${lp.readBest.round()}%',
                            lp.readBest / 100,
                          ),
                          _bar(
                            'Nghe chép ${lp.dictBest.round()}%',
                            lp.dictBest / 100,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (!current)
            FilledButton.icon(
              onPressed: () {
                app.setCurrent(lesson);
                showSnack(
                  context,
                  'Đã đặt "${lesson.title}" làm bài đang học.',
                );
              },
              icon: const Icon(Icons.flag),
              label: const Text('Học bài này mỗi ngày'),
            ),
          const SizedBox(height: 8),
          GridView(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              mainAxisExtent: 168,
            ),
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: [for (final t in tiles) _TileCard(t)],
          ),
        ],
      ),
    );
  }

  Widget _bar(String label, double v) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 12)),
        const SizedBox(height: 2),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: v.clamp(0, 1),
            minHeight: 5,
            backgroundColor: Colors.white24,
            color: Colors.white,
          ),
        ),
      ],
    ),
  );
}

class _Tile {
  _Tile(this.icon, this.title, this.sub, this.color, this.onTap);
  final IconData icon;
  final String title;
  final String sub;
  final Color color;
  final VoidCallback onTap;
}

class _TileCard extends StatelessWidget {
  const _TileCard(this.t);
  final _Tile t;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: t.onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                backgroundColor: t.color.withValues(alpha: 0.15),
                child: Icon(t.icon, color: t.color),
              ),
              const Spacer(),
              Text(
                t.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Flexible(
                child: Text(
                  t.sub,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
