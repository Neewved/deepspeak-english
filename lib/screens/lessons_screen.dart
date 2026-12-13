import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../models/progress.dart';
import '../ui/widgets.dart';
import 'lesson_screen.dart';
import 'aj_screens.dart';
import 'library_screen.dart';

class LessonsScreen extends StatelessWidget {
  const LessonsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Bài học')),
      body: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: app.lessons.length + 1,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, i) {
          if (i == 0) {
            final n = app.courses.fold<int>(0, (a, c) => a + c.lessons.length);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Card(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  child: ListTile(
                    leading: const Icon(Icons.school),
                    title: const Text(
                      'Effortless English · AJ Hoge',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: Text(
                      app.currentAjUnit == null
                          ? '5 khóa, 126 bài: nghe, mini-story, chấm đọc, kiểm tra nghe'
                          : 'Học tiếp: ${app.currentAjUnit!.title}',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const AjLibraryScreen(),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Card(
                  color: Theme.of(context).colorScheme.secondaryContainer,
                  child: ListTile(
                    leading: const Icon(Icons.library_music),
                    title: const Text(
                      'Bài nghe của bạn',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: Text(
                      n == 0
                          ? 'Nhập file nghe và lời từ máy để luyện'
                          : '${app.courses.length} khóa · $n bài',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const LibraryScreen()),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Mỗi bài có bài nghe chính, cụm từ, mini-story hỏi đáp, câu chuyện kể ở góc nhìn khác, '
                  'luyện phát âm và nghe chép. Hãy ở lại một bài khoảng 7 ngày trước khi sang bài mới.',
                ),
              ],
            );
          }
          final l = app.lessons[i - 1];
          final lp = app.progress.lesson(l.id);
          final current = app.currentLesson.id == l.id;
          return Card(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: current
                  ? BorderSide(
                      color: Theme.of(context).colorScheme.primary,
                      width: 2,
                    )
                  : BorderSide.none,
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => LessonScreen(lesson: l)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    ScoreRing(
                      value: lp.mastery,
                      label: '$i',
                      size: 58,
                      color: lp.mastery >= 0.8 ? good : null,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  l.title,
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              if (current) ...[
                                const SizedBox(width: 6),
                                const Chip(
                                  label: Text('Đang học'),
                                  visualDensity: VisualDensity.compact,
                                ),
                              ],
                            ],
                          ),
                          Text(
                            '${l.titleVi} · ${l.levelLabel} · ${l.wordCount} từ',
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Lặp sâu ${lp.deepDays}/$deepDaysTarget ngày · thành thạo ${(lp.mastery * 100).round()}%',
                            style: TextStyle(
                              fontSize: 12,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
