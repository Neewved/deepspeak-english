import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../models/progress.dart';
import '../ui/widgets.dart';

class ProgressScreen extends StatelessWidget {
  const ProgressScreen({super.key});

  List<double> _series(
    Progress p,
    String kind, {
    bool wpm = false,
    int n = 30,
  }) {
    final list = p.entries(kind);
    final tail = list.sublist(list.length > n ? list.length - n : 0);
    return [
      for (final e in tail)
        if ((wpm ? e.wpm : e.value) > 0) wpm ? e.wpm : e.value,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final p = app.progress;
    final now = DateTime.now();
    final days = [
      for (var i = 13; i >= 0; i--)
        DateTime(now.year, now.month, now.day).subtract(Duration(days: i)),
    ];
    final mins = [for (final d in days) p.secondsOn(d) / 60];
    final labels = [for (final d in days) '${d.day}'];
    final listens = p.lessons.values.fold<int>(
      0,
      (a, b) => a + b.listens + b.povListens,
    );
    final dictWpm = [
      for (final e in p.history)
        if ((e.kind == 'dict' || e.kind == 'repeat') &&
            e.wpm > 0 &&
            e.value >= 85)
          e.wpm,
    ];
    final reaction = [
      for (final e in p.entries('mini'))
        if (e.extra > 0) e.extra / 1000,
    ];

    Widget chart(String title, String sub, Widget c) => Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            Text(
              sub,
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            c,
          ],
        ),
      ),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Tiến bộ')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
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
                icon: Icons.local_fire_department,
                value: '${p.streak(now)} ngày',
                label: 'Chuỗi ngày học',
                color: bad,
              ),
              StatTile(
                icon: Icons.timer,
                value: '${p.totalMinutes} phút',
                label: 'Tổng thời gian luyện',
                color: brandA,
              ),
              StatTile(
                icon: Icons.headphones,
                value: '$listens lượt',
                label: 'Đã nghe trọn bài',
                color: brandB,
              ),
              StatTile(
                icon: Icons.style,
                value: '${p.cards.length} thẻ',
                label: 'Cụm từ và từ đang ôn',
                color: good,
              ),
            ],
          ),
          const SizedBox(height: 12),
          chart(
            'Thời gian mỗi ngày',
            '14 ngày gần nhất, cột xanh lá là đạt mục tiêu',
            BarChart(
              values: mins,
              labels: labels,
              goal: app.settings.dailyGoalMinutes.toDouble(),
            ),
          ),
          const SizedBox(height: 12),
          chart(
            'Phát âm',
            'Phần trăm từ máy nghe đúng, 30 lần đọc gần nhất',
            LineChart(
              values: _series(p, 'read'),
              minY: 0,
              maxY: 100,
              color: brandA,
            ),
          ),
          const SizedBox(height: 12),
          chart(
            'Tốc độ đọc thành tiếng',
            'Từ mỗi phút. Người bản xứ nói chuyện khoảng 140 đến 170',
            LineChart(values: _series(p, 'read', wpm: true), color: brandB),
          ),
          const SizedBox(height: 12),
          chart(
            'Tốc độ nghe hiểu',
            'Tốc độ câu mà bạn chép hoặc nhắc lại đúng từ 85%',
            LineChart(
              values: dictWpm.length > 30
                  ? dictWpm.sublist(dictWpm.length - 30)
                  : dictWpm,
              color: warn,
            ),
          ),
          const SizedBox(height: 12),
          chart(
            'Mini-story',
            'Phần trăm câu trả lời đúng',
            LineChart(
              values: _series(p, 'mini'),
              minY: 0,
              maxY: 100,
              color: good,
            ),
          ),
          const SizedBox(height: 12),
          chart(
            'Phản xạ',
            'Số giây từ lúc hỏi tới lúc bạn bắt đầu trả lời (càng thấp càng tốt)',
            LineChart(
              values: reaction,
              minY: 0,
              color: const Color(0xFF8E44AD),
            ),
          ),
          const SizedBox(height: 12),
          chart(
            'Nói 1 phút',
            'Số từ mỗi phút khi nói tự do',
            LineChart(
              values: _series(p, 'talk', wpm: true),
              color: const Color(0xFF2E86DE),
            ),
          ),
          const SectionTitle('Độ sâu từng bài'),
          for (final l in app.lessons)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                child: ListTile(
                  title: Text(
                    l.title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    'Lặp sâu ${p.lesson(l.id).deepDays}/$deepDaysTarget ngày · nghe ${p.lesson(l.id).listens} lần · '
                    'mini ${p.lesson(l.id).miniBest.round()}% · phát âm ${p.lesson(l.id).readBest.round()}% · '
                    'nghe chép ${p.lesson(l.id).dictBest.round()}%',
                  ),
                  trailing: Text(
                    '${(p.lesson(l.id).mastery * 100).round()}%',
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 18,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
