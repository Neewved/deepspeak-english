import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../logic/scoring.dart';
import '../models/progress.dart';
import '../ui/widgets.dart';
import 'aj_screens.dart';
import 'dictation_screen.dart';
import 'lesson_screen.dart';
import 'listen_screen.dart';
import 'ministory_screen.dart';
import 'peak_screen.dart';
import 'settings_screen.dart';
import 'shadow_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onOpenTab});
  final ValueChanged<int> onOpenTab;

  void _push(BuildContext context, Widget page) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final p = app.progress;
    final now = DateTime.now();
    final lesson = app.currentLesson;
    final lp = p.lesson(lesson.id);
    final minutes = p.secondsOn(now) ~/ 60;
    final goal = app.settings.dailyGoalMinutes;
    final due = app.dueCards().length;

    final plan = <_PlanItem>[
      _PlanItem(
        Act.peak,
        Icons.bolt,
        'Khởi động trạng thái đỉnh',
        '1 phút: đứng thẳng, cười, nói to',
        () => _push(context, const PeakScreen()),
      ),
      _PlanItem(
        Act.listen,
        Icons.headphones,
        'Nghe bài chính',
        'Nghe trọn bài, lặp lại nhiều lần',
        () => _push(context, ListenScreen(lesson: lesson)),
      ),
      _PlanItem(
        Act.mini,
        Icons.record_voice_over,
        'Mini-story hỏi đáp',
        'Trả lời to, nhanh, câu ngắn',
        () => _push(context, MiniStoryScreen(lesson: lesson)),
      ),
      _PlanItem(
        Act.pov,
        Icons.switch_account,
        'Nghe góc nhìn khác',
        lesson.pov.tense,
        () => _push(context, ListenScreen(lesson: lesson, pov: true)),
      ),
      _PlanItem(
        Act.shadow,
        Icons.graphic_eq,
        'Nhại giọng và chấm phát âm',
        'Đọc theo, xem từ nào chưa chuẩn',
        () => _push(context, ShadowScreen(lesson: lesson)),
      ),
      _PlanItem(
        Act.dict,
        Icons.hearing,
        'Nghe chép, nghe nhắc lại',
        'Máy tự tăng tốc khi bạn nghe tốt',
        () => _push(context, DictationScreen(lesson: lesson)),
      ),
      _PlanItem(
        Act.review,
        Icons.style,
        'Ôn thẻ đến hạn',
        due == 0 ? 'Không có thẻ nào đến hạn' : '$due thẻ đang chờ',
        () => onOpenTab(2),
      ),
    ];
    final doneCount = plan.where((i) => app.doneToday(i.act)).length;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'DeepSpeak',
                    style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
                  ),
                ),
                IconButton(
                  tooltip: 'Cài đặt',
                  icon: const Icon(Icons.tune),
                  onPressed: () => _push(context, const SettingsScreen()),
                ),
              ],
            ),
            const SizedBox(height: 8),
            HeroBanner(
              child: Row(
                children: [
                  ScoreRing(
                    value: goal == 0 ? 0 : minutes / goal,
                    label: '$minutes',
                    sub: '/$goal phút',
                    color: Colors.white,
                    track: Colors.white24,
                    size: 92,
                  ),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.local_fire_department, size: 22),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                '${p.streak(now)} ngày liên tiếp',
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Hôm nay xong $doneCount/${plan.length} bước.',
                          style: const TextStyle(fontSize: 14),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Nghe nhiều, lặp sâu, nói to và thoải mái.',
                          style: TextStyle(fontSize: 13, color: Colors.white70),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SectionTitle('Bài đang học'),
            Card(
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => _push(context, LessonScreen(lesson: lesson)),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      ScoreRing(
                        value: lp.mastery,
                        label: '${(lp.mastery * 100).round()}%',
                        sub: 'thành thạo',
                        size: 72,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              lesson.title,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(lesson.titleVi),
                            const SizedBox(height: 8),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: (lp.deepDays / deepDaysTarget).clamp(
                                  0,
                                  1,
                                ),
                                minHeight: 8,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Lặp sâu: ${lp.deepDays}/$deepDaysTarget ngày · đã nghe ${lp.listens} lần',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Card(
              color: Theme.of(context).colorScheme.primaryContainer,
              child: ListTile(
                leading: const Icon(Icons.school),
                title: Text(
                  app.currentAjUnit == null
                      ? 'Effortless English · AJ Hoge'
                      : 'AJ Hoge: ${app.currentAjUnit!.title}',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: Text(
                  app.currentAjUnit == null
                      ? '126 bài gốc của AJ Hoge: nghe, mini-story, chấm đọc, kiểm tra nghe'
                      : 'Lặp sâu ${app.progress.lesson(app.currentAjUnit!.id).deepDays}/$deepDaysTarget ngày · bấm để học tiếp',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _push(
                  context,
                  app.currentAjUnit == null
                      ? const AjLibraryScreen()
                      : AjUnitScreen(unitId: app.currentAjUnit!.id),
                ),
              ),
            ),
            const SectionTitle('Lộ trình hôm nay'),
            for (final item in plan) ...[
              _PlanTile(item: item, done: app.doneToday(item.act)),
              const SizedBox(height: 8),
            ],
            const SectionTitle('Chỉ số của bạn'),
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
                  icon: Icons.graphic_eq,
                  value: _pct(p.recentAverage('read')),
                  label: 'Phát âm (máy nghe đúng)',
                  color: brandA,
                ),
                StatTile(
                  icon: Icons.speed,
                  value: _wpm(p.recentAverage('read', wpm: true)),
                  label:
                      'Tốc độ đọc: ${speakingBand(p.recentAverage('read', wpm: true))}',
                  color: brandB,
                ),
                StatTile(
                  icon: Icons.hearing,
                  value: _wpm(p.listeningWpm),
                  label: 'Tốc độ nghe hiểu (≥85% đúng)',
                  color: warn,
                ),
                StatTile(
                  icon: Icons.record_voice_over,
                  value: _pct(p.recentAverage('mini')),
                  label: 'Phản xạ mini-story',
                  color: good,
                ),
              ],
            ),
            const SectionTitle('Nguyên tắc học'),
            const _RulesCard(),
          ],
        ),
      ),
    );
  }

  static String _pct(double v) => v <= 0 ? '–' : '${v.round()}%';
  static String _wpm(double v) => v <= 0 ? '–' : '${v.round()} từ/phút';
}

class _PlanItem {
  _PlanItem(this.act, this.icon, this.title, this.sub, this.onTap);
  final String act;
  final IconData icon;
  final String title;
  final String sub;
  final VoidCallback onTap;
}

class _PlanTile extends StatelessWidget {
  const _PlanTile({required this.item, required this.done});
  final _PlanItem item;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        onTap: item.onTap,
        leading: CircleAvatar(
          backgroundColor: done ? good : cs.primaryContainer,
          child: Icon(
            done ? Icons.check : item.icon,
            color: done ? Colors.white : cs.onPrimaryContainer,
          ),
        ),
        title: Text(
          item.title,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            decoration: done ? TextDecoration.lineThrough : null,
          ),
        ),
        subtitle: Text(item.sub),
        trailing: const Icon(Icons.play_circle_outline),
      ),
    );
  }
}

class _RulesCard extends StatelessWidget {
  const _RulesCard();

  static const rules = [
    ('Học cụm từ, không học từ rời', 'Cụm từ cho bạn cả nghĩa lẫn cách dùng.'),
    ('Đừng học ngữ pháp bằng bảng', 'Nghe đủ nhiều câu đúng, ngữ pháp tự vào.'),
    ('Nghe trước, đọc sau', 'Tai là cửa chính. Chữ chỉ để hỗ trợ.'),
    ('Lặp sâu', 'Một bài nghe mỗi ngày trong 7 ngày hơn 7 bài nghe một lần.'),
    ('Mini-story', 'Trả lời thật nhanh bằng câu ngắn để luyện phản xạ.'),
    ('Góc nhìn', 'Nghe cùng câu chuyện ở thì khác để ngữ pháp thành tự nhiên.'),
    (
      'Nghe tiếng Anh thật',
      'Câu chuyện, hội thoại đời thường, không phải sách giáo khoa.',
    ),
    ('Trạng thái đỉnh', 'Khi thấy vui và tràn năng lượng, não học nhanh hơn.'),
  ];

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ExpansionTile(
        shape: const RoundedRectangleBorder(),
        title: const Text(
          '8 nguyên tắc của phương pháp',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        children: [
          for (var i = 0; i < rules.length; i++)
            ListTile(
              dense: true,
              leading: CircleAvatar(radius: 14, child: Text('${i + 1}')),
              title: Text(
                rules[i].$1,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(rules[i].$2),
            ),
        ],
      ),
    );
  }
}
