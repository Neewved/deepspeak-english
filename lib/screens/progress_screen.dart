import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../logic/insights.dart';
import '../logic/srs.dart';
import '../logic/xp.dart';
import '../models/progress.dart';
import '../ui/charts.dart';
import '../ui/widgets.dart';
import 'report_screen.dart';
import 'self_check_screen.dart';
import 'word_book_screen.dart';

DateTime _day(DateTime t) => DateTime(t.year, t.month, t.day);

void _push(BuildContext context, Widget screen) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));

/// Card with a bold title, a grey line under it and the content.
class _Panel extends StatelessWidget {
  const _Panel({required this.title, this.sub, required this.child});
  final String title;
  final String? sub;
  final Widget child;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
          if (sub != null)
            Text(
              sub!,
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    ),
  );
}

class ProgressScreen extends StatelessWidget {
  const ProgressScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Tiến bộ'),
          actions: [
            IconButton(
              key: const Key('open-report'),
              tooltip: 'Báo cáo tuần',
              icon: const Icon(Icons.insights),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const ReportScreen()),
              ),
            ),
          ],
          bottom: const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: 'Tổng quan'),
              Tab(text: 'Thời gian'),
              Tab(text: 'Từ vựng'),
              Tab(text: 'Kỹ năng'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [_Overview(), _TimeTab(), _VocabTab(), _SkillsTab()],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- overview

class _Overview extends StatelessWidget {
  const _Overview();

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final p = app.progress;
    final cs = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final lv = app.level;
    final today = _day(now);
    final days = [
      for (var i = 6; i >= 0; i--) today.subtract(Duration(days: i)),
    ];
    const names = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];
    final weekXp = days.fold<int>(0, (a, d) => a + p.xpOn(d));
    final xpGoal = app.settings.dailyGoalMinutes * Xp.perMinute + 20;
    final skills = skillLevels(p, now);
    final bs = badges(p, now);
    final earned = bs.where((b) => b.earned).length;
    final listens = p.lessons.values.fold<int>(
      0,
      (a, b) => a + b.listens + b.povListens,
    );

    return ListView(
      key: const PageStorageKey('overview'),
      padding: const EdgeInsets.all(16),
      children: [
        HeroBanner(
          child: Row(
            children: [
              ScoreRing(
                value: lv.progress,
                label: '${lv.level}',
                sub: 'cấp',
                color: Colors.white,
                track: Colors.white24,
                size: 96,
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      lv.title,
                      key: const Key('level-title'),
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text('${lv.xp} XP', style: const TextStyle(fontSize: 14)),
                    const SizedBox(height: 10),
                    LinearProgressIndicator(
                      value: lv.progress,
                      minHeight: 8,
                      color: Colors.white,
                      backgroundColor: Colors.white24,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Còn ${lv.toNext} XP để lên cấp ${lv.level + 1}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _MiniFigure(
                icon: Icons.bolt,
                color: warn,
                value: '${p.xpOn(now)}',
                label: 'XP hôm nay',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _MiniFigure(
                icon: Icons.date_range,
                color: brandA,
                value: '$weekXp',
                label: 'XP 7 ngày',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _MiniFigure(
                icon: Icons.local_fire_department,
                color: bad,
                value: '${p.streak(now)}',
                label: 'Ngày liên tiếp',
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _Panel(
          title: 'XP mỗi ngày',
          sub: 'Cột xanh lá là ngày đạt $xpGoal XP, ứng với mục tiêu phút học',
          child: BarChart(
            values: [for (final d in days) p.xpOn(d).toDouble()],
            labels: [for (final d in days) names[d.weekday - 1]],
            goal: xpGoal.toDouble(),
          ),
        ),
        const SizedBox(height: 12),
        _Panel(
          title: 'Bản đồ kỹ năng',
          sub: 'Điểm 0 đến 100 từ các bài kiểm tra gần nhất',
          child: Column(
            children: [
              RadarChart(
                values: [for (final s in skills) s.value],
                labels: [for (final s in skills) s.name],
              ),
              const SizedBox(height: 8),
              for (final s in skills) _SkillRow(s),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _Panel(
          title: 'Huy hiệu',
          sub:
              'Đã đạt $earned trên ${bs.length}. Giữ ngón tay lên huy hiệu để xem điều kiện.',
          child: GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 0.82,
            children: [for (final b in bs) _BadgeTile(b)],
          ),
        ),
        const SizedBox(height: 12),
        GridView(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            mainAxisExtent: 116,
          ),
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            StatTile(
              icon: Icons.timer,
              value: formatDuration(p.totalMinutes * 60),
              label: 'Tổng thời gian luyện',
              color: brandA,
            ),
            StatTile(
              icon: Icons.event_available,
              value: '${p.studyDays} ngày',
              label: 'Số ngày đã học',
              color: brandB,
            ),
            StatTile(
              icon: Icons.emoji_events,
              value: '${p.longestStreak} ngày',
              label: 'Chuỗi dài nhất',
              color: bad,
            ),
            StatTile(
              icon: Icons.headphones,
              value: '$listens lượt',
              label: 'Đã nghe trọn bài',
              color: const Color(0xFF8E44AD),
            ),
            StatTile(
              icon: Icons.psychology,
              value: '${rememberedCount(p)} mục',
              label: 'Từ, cụm từ đã nhớ chắc',
              color: good,
            ),
            StatTile(
              icon: Icons.style,
              value: '${p.answers} lượt',
              label: 'Lượt ôn và tự kiểm tra',
              color: warn,
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          'Cách tính XP: mỗi phút luyện ${Xp.perMinute} XP, nghe trọn một bài ${Xp.fullListen} XP, '
          'mỗi bài kiểm tra 5 đến 15 XP tùy điểm, mỗi lượt ôn 1 đến 4 XP, thêm một từ ${Xp.newCard} XP.',
          style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _MiniFigure extends StatelessWidget {
  const _MiniFigure({
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
  });
  final IconData icon;
  final Color color;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
      child: Column(
        children: [
          Icon(icon, color: color),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    ),
  );
}

class _SkillRow extends StatelessWidget {
  const _SkillRow(this.s);
  final SkillLevel s;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final up = s.trend > 1, down = s.trend < -1;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          SizedBox(
            width: 104,
            child: Text(
              s.name,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(
            child: SplitBar(
              height: 10,
              parts: [
                (s.value, scoreColor(s.value)),
                (100 - s.value, cs.outlineVariant.withValues(alpha: 0.35)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 30,
            child: Text(
              s.value <= 0 ? '–' : '${s.value.round()}',
              textAlign: TextAlign.right,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          SizedBox(
            width: 24,
            child: Icon(
              up
                  ? Icons.trending_up
                  : down
                  ? Icons.trending_down
                  : Icons.trending_flat,
              size: 18,
              color: up
                  ? good
                  : down
                  ? bad
                  : cs.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _BadgeTile extends StatelessWidget {
  const _BadgeTile(this.b);
  final Award b;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Tooltip(
      message: b.detail,
      triggerMode: TooltipTriggerMode.tap,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: b.earned
              ? brandA.withValues(alpha: 0.1)
              : cs.outlineVariant.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: b.earned
                ? brandA.withValues(alpha: 0.4)
                : Colors.transparent,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Opacity(
              opacity: b.earned ? 1 : 0.35,
              child: Text(b.icon, style: const TextStyle(fontSize: 28)),
            ),
            const SizedBox(height: 4),
            Text(
              b.title,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: b.earned ? null : cs.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            if (!b.earned)
              LinearProgressIndicator(
                value: b.progress,
                minHeight: 4,
                borderRadius: BorderRadius.circular(2),
              )
            else
              const Icon(Icons.check_circle, size: 14, color: good),
          ],
        ),
      ),
    );
  }
}

// -------------------------------------------------------------------- time

enum _Period { week, month, year }

class _TimeTab extends StatefulWidget {
  const _TimeTab();

  @override
  State<_TimeTab> createState() => _TimeTabState();
}

class _TimeTabState extends State<_TimeTab> {
  _Period _period = _Period.week;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final p = app.progress;
    final cs = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final today = _day(now);

    // Chart columns: one per day, or one per month for the year view.
    final columns = <Map<String, double>>[];
    final labels = <String>[];
    DateTime from, prevFrom, prevTo;
    int daysInPeriod;
    switch (_period) {
      case _Period.week:
      case _Period.month:
        final n = _period == _Period.week ? 7 : 30;
        daysInPeriod = n;
        from = today.subtract(Duration(days: n - 1));
        prevTo = from.subtract(const Duration(days: 1));
        prevFrom = prevTo.subtract(Duration(days: n - 1));
        const names = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];
        for (var i = 0; i < n; i++) {
          final d = DateTime(from.year, from.month, from.day + i);
          final t = skillTotals(p, d, d);
          columns.add({for (final e in t.entries) e.key: e.value / 60});
          labels.add(n == 7 ? names[d.weekday - 1] : '${d.day}');
        }
      case _Period.year:
        from = DateTime(today.year, today.month - 11, 1);
        daysInPeriod = today.difference(from).inDays + 1;
        prevTo = from.subtract(const Duration(days: 1));
        prevFrom = DateTime(from.year - 1, from.month, 1);
        for (var i = 0; i < 12; i++) {
          final m0 = DateTime(from.year, from.month + i, 1);
          final m1 = DateTime(m0.year, m0.month + 1, 0);
          final t = skillTotals(p, m0, m1.isAfter(today) ? today : m1);
          columns.add({for (final e in t.entries) e.key: e.value / 60});
          labels.add('T${m0.month}');
        }
    }
    final totals = skillTotals(p, from, today);
    final total = totals.values.fold<int>(0, (a, b) => a + b);
    final prev = skillTotals(
      p,
      prevFrom,
      prevTo,
    ).values.fold<int>(0, (a, b) => a + b);
    var studied = 0;
    for (
      var d = from;
      !d.isAfter(today);
      d = DateTime(d.year, d.month, d.day + 1)
    ) {
      if (p.secondsOn(d) >= 60) studied++;
    }
    final change = prev == 0 ? null : (total - prev) / prev * 100;
    final avg = studied == 0 ? 0 : total ~/ studied;
    final peak = p.hourSeconds.fold<int>(0, math.max);
    final bestHour = peak == 0 ? null : p.hourSeconds.indexOf(peak);

    return ListView(
      key: const PageStorageKey('time'),
      padding: const EdgeInsets.all(16),
      children: [
        SegmentedButton<_Period>(
          segments: const [
            ButtonSegment(value: _Period.week, label: Text('7 ngày')),
            ButtonSegment(value: _Period.month, label: Text('30 ngày')),
            ButtonSegment(value: _Period.year, label: Text('12 tháng')),
          ],
          selected: {_period},
          showSelectedIcon: false,
          onSelectionChanged: (v) => setState(() => _period = v.first),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Tổng thời gian học',
                  style: TextStyle(color: cs.onSurfaceVariant),
                ),
                Text(
                  formatDuration(total),
                  key: const Key('time-total'),
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (change != null)
                  Text(
                    change >= 0
                        ? 'Tăng ${change.round()}% so với kỳ trước'
                        : 'Giảm ${(-change).round()}% so với kỳ trước',
                    style: TextStyle(
                      color: change >= 0 ? good : bad,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _Fact('$studied/$daysInPeriod', 'Ngày có học'),
                    ),
                    Expanded(
                      child: _Fact(formatDuration(avg), 'Trung bình ngày học'),
                    ),
                    Expanded(
                      child: _Fact(formatDuration(p.secondsOn(now)), 'Hôm nay'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        _Panel(
          title: _period == _Period.year ? 'Phút mỗi tháng' : 'Phút mỗi ngày',
          sub: _period == _Period.year
              ? 'Chia theo kỹ năng'
              : 'Chia theo kỹ năng, vạch xanh là mục tiêu ${app.settings.dailyGoalMinutes} phút',
          child: Column(
            children: [
              StackedBars(
                columns: columns,
                labels: labels,
                goal: _period == _Period.year
                    ? null
                    : app.settings.dailyGoalMinutes.toDouble(),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 12,
                runSpacing: 6,
                children: [
                  for (final s in Skill.all)
                    LegendDot(color: skillColor(s), label: Skill.label(s)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _Panel(
          title: 'Thời gian theo kỹ năng',
          child: Row(
            children: [
              DonutChart(
                parts: [
                  for (final s in Skill.all)
                    ((totals[s] ?? 0).toDouble(), skillColor(s)),
                ],
                center: shortDuration(total),
                sub: 'tổng',
                size: 128,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  children: [
                    for (final s in Skill.all)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          children: [
                            Expanded(
                              child: LegendDot(
                                color: skillColor(s),
                                label: Skill.label(s),
                              ),
                            ),
                            Text(
                              total == 0
                                  ? '0%'
                                  : '${((totals[s] ?? 0) / total * 100).round()}%',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _Panel(
          title: 'Lịch học',
          sub: '18 tuần gần nhất, ô càng đậm càng học lâu',
          child: StudyHeatmap(
            minutesOn: (d) => p.secondsOn(d) / 60,
            today: now,
            goal: app.settings.dailyGoalMinutes,
          ),
        ),
        const SizedBox(height: 12),
        _Panel(
          title: 'Giờ học trong ngày',
          sub: bestHour == null
              ? 'Chưa có dữ liệu'
              : 'Bạn hay học nhất lúc $bestHour giờ đến ${bestHour + 1} giờ',
          child: HourBars(seconds: p.hourSeconds),
        ),
      ],
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.value, this.label);
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        value,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
      ),
      Text(
        label,
        style: TextStyle(
          fontSize: 11,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    ],
  );
}

// ------------------------------------------------------------------- vocab

class _VocabTab extends StatelessWidget {
  const _VocabTab();

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final p = app.progress;
    final cs = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final cards = p.cards.values.toList();
    final counts = stageCounts(cards);
    final reviewed = cards.where((c) => c.lastReviewed != null).toList();
    final avg = reviewed.isEmpty
        ? 0.0
        : reviewed.map((c) => c.strength(now)).reduce((a, b) => a + b) /
              reviewed.length;
    final fading = reviewed.where((c) => c.strength(now) < 0.8).toList()
      ..sort((a, b) => a.strength(now).compareTo(b.strength(now)));
    final leeches = cards.where((c) => c.leech).toList()
      ..sort((a, b) => b.lapses.compareTo(a.lapses));

    // Items in the word book on each of the last 30 days.
    final today = _day(now);
    final growth = <double>[
      for (var i = 29; i >= 0; i--)
        cards
            .where(
              (c) => c.created.isBefore(today.subtract(Duration(days: i - 1))),
            )
            .length
            .toDouble(),
    ];
    final selfScores = [for (final e in p.entries('self')) e.value];
    final words = cards.where((c) => c.group == 'word').length;
    final phrases = cards
        .where((c) => c.group == 'phrase' || c.group == 'sentence')
        .length;

    return ListView(
      key: const PageStorageKey('vocab'),
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    ScoreRing(
                      value: avg,
                      label: '${(avg * 100).round()}%',
                      sub: 'còn nhớ',
                      size: 92,
                      color: scoreColor(avg * 100),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${cards.length} mục đã học',
                            key: const Key('vocab-count'),
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            '$words từ · $phrases cụm từ, câu · ${p.lookups.length} từ đã tra',
                            style: TextStyle(color: cs.onSurfaceVariant),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Ước tính phần còn nhớ lúc này, theo lịch ôn của từng mục.',
                            style: TextStyle(
                              fontSize: 12,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                SplitBar(
                  parts: [
                    for (final s in MemoryStage.values)
                      (counts[s]!.toDouble(), stageColor(s)),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    for (final s in MemoryStage.values)
                      LegendDot(
                        color: stageColor(s),
                        label: '${stageLabel(s)} ${counts[s]}',
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.tonalIcon(
                        key: const Key('open-word-book'),
                        onPressed: () => _push(context, const WordBookScreen()),
                        icon: const Icon(Icons.menu_book),
                        label: const Text('Sổ từ'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        key: const Key('open-self-check'),
                        onPressed: () =>
                            _push(context, const SelfCheckScreen()),
                        icon: const Icon(Icons.psychology_alt),
                        label: const Text('Tự kiểm tra'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        _Panel(
          title: 'Số mục trong sổ từ',
          sub: '30 ngày gần nhất',
          child: LineChart(values: growth, minY: 0, color: good),
        ),
        const SizedBox(height: 12),
        _Panel(
          title: 'Điểm tự kiểm tra',
          sub: 'Phần trăm mục bạn nhớ mỗi lượt',
          child: selfScores.isEmpty
              ? Text(
                  'Chưa có lượt nào. Bấm Tự kiểm tra để bắt đầu.',
                  style: TextStyle(color: cs.onSurfaceVariant),
                )
              : LineChart(
                  values: selfScores.length > 30
                      ? selfScores.sublist(selfScores.length - 30)
                      : selfScores,
                  minY: 0,
                  maxY: 100,
                  color: brandA,
                ),
        ),
        if (fading.isNotEmpty) ...[
          const SectionTitle('Sắp quên'),
          for (final c in fading.take(5))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: CardTile(card: c, now: now),
            ),
        ],
        if (leeches.isNotEmpty) ...[
          const SectionTitle('Hay quên'),
          for (final c in leeches.take(5))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: CardTile(card: c, now: now),
            ),
        ],
      ],
    );
  }
}

// ------------------------------------------------------------------ skills

class _SkillsTab extends StatelessWidget {
  const _SkillsTab();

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

    Widget chart(String title, String sub, Widget c) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: _Panel(title: title, sub: sub, child: c),
    );

    return ListView(
      key: const PageStorageKey('skills'),
      padding: const EdgeInsets.all(16),
      children: [
        chart(
          'Nghe hiểu',
          'Phần trăm hiểu được khi nghe bài AJ Hoge',
          LineChart(
            values: _series(p, 'listen'),
            minY: 0,
            maxY: 100,
            color: brandA,
          ),
        ),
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
        chart(
          'Tốc độ đọc thành tiếng',
          'Từ mỗi phút. Người bản xứ nói chuyện khoảng 140 đến 170',
          LineChart(values: _series(p, 'read', wpm: true), color: brandB),
        ),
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
        chart(
          'Phản xạ',
          'Số giây từ lúc hỏi tới lúc bạn bắt đầu trả lời (càng thấp càng tốt)',
          LineChart(values: reaction, minY: 0, color: const Color(0xFF8E44AD)),
        ),
        chart(
          'Nói 1 phút',
          'Số từ mỗi phút khi nói tự do',
          LineChart(
            values: _series(p, 'talk', wpm: true),
            color: const Color(0xFF2E86DE),
          ),
        ),
        const SectionTitle('Độ sâu từng bài có sẵn'),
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
    );
  }
}
