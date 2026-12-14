import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../logic/coach.dart';
import '../logic/games.dart';
import '../logic/xp.dart';
import '../logic/scoring.dart';
import '../logic/study_plan.dart';
import '../models/progress.dart';
import '../ui/backup_actions.dart';
import '../ui/effects.dart';
import '../ui/widgets.dart';
import 'aj_screens.dart';
import 'dictation_screen.dart';
import 'free_talk_screen.dart';
import 'games_screen.dart';
import 'home_extras.dart';
import 'lesson_screen.dart';
import 'listen_screen.dart';
import 'ministory_screen.dart';
import 'peak_screen.dart';
import 'report_screen.dart';
import 'settings_screen.dart';
import 'self_check_screen.dart';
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

    final ajUnit = app.currentAjUnit;
    final hour = now.hour;
    final greet = hour < 11
        ? 'Chào buổi sáng'
        : hour < 14
        ? 'Chào buổi trưa'
        : hour < 18
        ? 'Chào buổi chiều'
        : 'Chào buổi tối';
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        greet,
                        style: TextStyle(
                          fontSize: 14,
                          color: cs.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'DeepSpeak',
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                TopChips(onOpenProgress: () => onOpenTab(3)),
                const SizedBox(width: 4),
                IconButton.filledTonal(
                  tooltip: 'Cài đặt',
                  icon: const Icon(Icons.tune),
                  onPressed: () => _push(context, const SettingsScreen()),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Entrance(
              child: HeroBanner(
                child: Column(
                  children: [
                    Row(
                      children: [
                        TweenAnimationBuilder<double>(
                          tween: Tween(
                            begin: 0,
                            end: goal == 0 ? 0 : minutes / goal,
                          ),
                          duration: const Duration(milliseconds: 1100),
                          curve: Curves.easeOutCubic,
                          builder: (context, v, _) => ScoreRing(
                            value: v,
                            label: '${(v * goal).round().clamp(0, minutes)}',
                            sub: '/$goal phút',
                            color: Colors.white,
                            track: Colors.white24,
                            size: 92,
                          ),
                        ),
                        const SizedBox(width: 18),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.local_fire_department,
                                    size: 22,
                                  ),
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
                                minutes >= goal
                                    ? 'Đã đủ mục tiêu hôm nay. Tuyệt vời!'
                                    : 'Còn ${goal - minutes} phút để đủ mục tiêu.',
                                style: const TextStyle(fontSize: 14),
                              ),
                              const SizedBox(height: 8),
                              _LevelPill(
                                level: app.level,
                                today: p.xpOn(now),
                                onTap: () => onOpenTab(3),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    WeekStrip(progress: p, now: now),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Entrance(index: 1, child: QuestsCard()),
            const SizedBox(height: 12),
            Entrance(
              index: 2,
              child: CoachCard(
                tips: coachTips(
                  p,
                  now,
                  due: due,
                  planStep: _nextStep(app, plan, now),
                ),
                onTip: (t) => _onTip(context, app, t),
              ),
            ),
            if (wordOfDay(p, now) case final w?) ...[
              const SizedBox(height: 12),
              Entrance(
                index: 3,
                child: WordOfDayCard(key: ValueKey(w.id), card: w),
              ),
            ],
            const SizedBox(height: 12),
            const Entrance(index: 4, child: GamesHomeCard()),
            const SizedBox(height: 12),
            Entrance(
              index: 5,
              child: _AjContinueCard(
                onOpen: () => _push(
                  context,
                  ajUnit == null
                      ? const AjLibraryScreen()
                      : AjUnitScreen(unitId: ajUnit.id),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _QuickAction(
                    icon: Icons.style,
                    label: due == 0 ? 'Ôn tập' : 'Ôn $due thẻ',
                    color: brandB,
                    onTap: () => onOpenTab(2),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _QuickAction(
                    icon: Icons.bolt,
                    label: 'Khởi động',
                    color: warn,
                    onTap: () => _push(context, const PeakScreen()),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _QuickAction(
                    icon: Icons.library_music,
                    label: 'Thư viện',
                    color: brandA,
                    onTap: () => _push(context, const AjLibraryScreen()),
                  ),
                ),
              ],
            ),
            const SectionTitle('Bài luyện có sẵn'),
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
            if (ajUnit == null) ...[
              const SectionTitle('Lộ trình hôm nay'),
              for (final item in plan) ...[
                _PlanTile(item: item, done: app.doneToday(item.act)),
                const SizedBox(height: 8),
              ],
            ] else
              Card(
                child: ExpansionTile(
                  shape: const RoundedRectangleBorder(),
                  leading: const Icon(Icons.checklist),
                  title: Text(
                    'Lộ trình với bài có sẵn · $doneCount/${plan.length}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  children: [
                    for (final item in plan)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                        child: _PlanTile(
                          item: item,
                          done: app.doneToday(item.act),
                        ),
                      ),
                  ],
                ),
              ),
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

  /// The first step of today's plan that is not done yet.
  String? _nextStep(AppState app, List<_PlanItem> plan, DateTime now) {
    final u = app.currentAjUnit;
    if (u != null) {
      final lp = app.progress.lesson(u.id);
      final done = app.progress.activitiesOn(now);
      for (final st in planForDay(planDay(lp, now), u)) {
        if (!done.contains(st.act)) return st.title;
      }
      return null;
    }
    for (final i in plan) {
      if (i.act != Act.review && !app.doneToday(i.act)) return i.title;
    }
    return null;
  }

  void _onTip(BuildContext context, AppState app, Tip t) {
    if (t.action == TipAction.backup) {
      backupNow(context);
      return;
    }
    final u = app.currentAjUnit;
    final lesson = app.currentLesson;
    Widget? lessonPage(Widget builtIn) =>
        u != null ? AjUnitScreen(unitId: u.id) : builtIn;
    final page = switch (t.action) {
      TipAction.review => null,
      TipAction.lessons => null,
      TipAction.rescue || TipAction.selfCheck => const SelfCheckScreen(),
      TipAction.plan => lessonPage(LessonScreen(lesson: lesson)),
      TipAction.listen => lessonPage(ListenScreen(lesson: lesson)),
      TipAction.shadow => lessonPage(ShadowScreen(lesson: lesson)),
      TipAction.dictation => lessonPage(DictationScreen(lesson: lesson)),
      TipAction.mini => lessonPage(MiniStoryScreen(lesson: lesson)),
      TipAction.talk => FreeTalkScreen(lesson: lesson),
      TipAction.sounds => GamePlayScreen(
        game: GameId.pairs,
        focuses: {
          for (final w in weakSounds(app.progress.soundStats).take(3)) w.focus,
        },
      ),
      TipAction.report => const ReportScreen(),
      TipAction.backup => null,
    };
    if (page != null) {
      _push(context, page);
    } else {
      onOpenTab(t.action == TipAction.review ? 2 : 1);
    }
  }

  static String _pct(double v) => v <= 0 ? '–' : '${v.round()}%';
  static String _wpm(double v) => v <= 0 ? '–' : '${v.round()} từ/phút';
}

/// The AJ Hoge lesson in progress, with today's steps of its 7-day plan.
class _AjContinueCard extends StatelessWidget {
  const _AjContinueCard({required this.onOpen});
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final u = app.currentAjUnit;
    final loading = u == null && app.progress.ajUnitId != null;
    final lp = u == null ? null : app.progress.lesson(u.id);
    final now = DateTime.now();
    final steps = u == null
        ? const <PlanStep>[]
        : planForDay(planDay(lp!, now), u);
    final done = app.progress.activitiesOn(now);
    return Card(
      key: const Key('aj-continue'),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: cs.primaryContainer,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(Icons.school, color: cs.onPrimaryContainer),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          u == null
                              ? 'Effortless English · AJ Hoge'
                              : 'Tiếp tục học',
                          style: TextStyle(
                            fontSize: 12,
                            color: cs.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          loading
                              ? 'Đang mở bài đang học...'
                              : u?.title ?? 'Bắt đầu với 126 bài gốc của AJ',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (lp != null)
                    ScoreRing(
                      value: lp.deepDays / deepDaysTarget,
                      label: '${lp.deepDays.clamp(0, 7)}/7',
                      size: 52,
                    ),
                ],
              ),
              if (u == null && !loading) ...[
                const SizedBox(height: 8),
                Text(
                  'Nghe, trả lời mini-story, đọc theo và kiểm tra nghe. Học sâu mỗi bài 7 ngày.',
                  style: TextStyle(color: cs.onSurfaceVariant),
                ),
              ],
              if (steps.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  'Hôm nay, ngày ${planDay(lp!, now)} của kế hoạch',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                for (final st in steps)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        Icon(
                          done.contains(st.act)
                              ? Icons.check_circle
                              : Icons.radio_button_unchecked,
                          size: 20,
                          color: done.contains(st.act) ? good : cs.outline,
                        ),
                        const SizedBox(width: 8),
                        Expanded(child: Text(st.title)),
                      ],
                    ),
                  ),
              ],
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: onOpen,
                  icon: const Icon(Icons.play_arrow),
                  label: Text(u == null ? 'Mở thư viện AJ Hoge' : 'Học tiếp'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          child: Column(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: color.withValues(alpha: 0.15),
                child: Icon(icon, color: color),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
      ),
    );
  }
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

/// "Cấp 3 · +45 XP" (XP today), with a thin bar to the next level.
class _LevelPill extends StatelessWidget {
  const _LevelPill({
    required this.level,
    required this.today,
    required this.onTap,
  });
  final LevelInfo level;
  final int today;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    key: const Key('home-level'),
    onTap: onTap,
    borderRadius: BorderRadius.circular(14),
    child: Container(
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 7),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.bolt, size: 16),
              const SizedBox(width: 3),
              Flexible(
                child: Text(
                  'Cấp ${level.level} · +$today XP',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          SizedBox(
            width: 140,
            child: LinearProgressIndicator(
              value: level.progress,
              minHeight: 4,
              color: Colors.white,
              backgroundColor: Colors.white24,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ],
      ),
    ),
  );
}
