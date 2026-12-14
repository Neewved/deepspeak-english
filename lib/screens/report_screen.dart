import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../logic/insights.dart';
import '../logic/report.dart';
import '../logic/text_tools.dart';
import '../services/backup.dart';
import '../ui/effects.dart';
import '../ui/widgets.dart';
import 'games_screen.dart';

/// The weekly report, with a card that can be saved as a picture.
class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key, this.now});

  /// Fixed day for tests.
  final DateTime? now;

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  final _card = GlobalKey();
  bool _saving = false;

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final box =
          _card.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await box.toImage(pixelRatio: 3);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final bytes = data!.buffer.asUint8List();
      final now = widget.now ?? DateTime.now();
      final ok = await Backup.saver(
        'deepspeak-bao-cao-${dayKey(now)}.png',
        bytes,
        'image/png',
      );
      if (!mounted) return;
      if (ok) {
        Haptics.right();
        showSnack(context, 'Đã lưu ảnh báo cáo.');
      }
    } on Object catch (e) {
      if (mounted) showSnack(context, 'Chưa lưu được ảnh: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final now = widget.now ?? DateTime.now();
    final r = WeeklyReport(app.progress, now);
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Báo cáo tuần')),
      body: ListView(
        key: const Key('report-list'),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          RepaintBoundary(
            key: _card,
            child: _ShareCard(report: r),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton.icon(
              key: const Key('report-save'),
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.image_outlined),
              label: Text(_saving ? 'Đang lưu...' : 'Lưu thẻ thành ảnh'),
            ),
          ),
          const SizedBox(height: 20),
          const SectionTitle('So với tuần trước'),
          _Compare(
            label: 'Thời gian học',
            now: formatDuration(r.week.seconds),
            then: formatDuration(r.before.seconds),
            change: r.minutesChange,
          ),
          _Compare(
            label: 'XP',
            now: '${r.week.xp}',
            then: '${r.before.xp}',
            change: r.xpChange,
          ),
          _Compare(
            label: 'Ngày có học',
            now: '${r.week.studyDays}/7',
            then: '${r.before.studyDays}/7',
          ),
          _Compare(
            label: 'Từ mới',
            now: '${r.week.newCards}',
            then: '${r.before.newCards}',
          ),
          _Compare(
            label: 'Câu trả lời',
            now: '${r.week.answers}',
            then: '${r.before.answers}',
          ),
          _Compare(
            label: 'Lượt nghe trọn bài',
            now: '${r.week.listens}',
            then: '${r.before.listens}',
          ),
          _Compare(
            label: 'Lượt chơi',
            now: '${r.week.games}',
            then: '${r.before.games}',
          ),
          const SizedBox(height: 16),
          Card(
            color: cs.secondaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  const Text('🧭', style: TextStyle(fontSize: 26)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Gợi ý cho tuần tới',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 2),
                        Text(r.nextStep(app.settings.dailyGoalMinutes)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          const WeakSoundsCard(bottom: 0),
        ],
      ),
    );
  }
}

class _Compare extends StatelessWidget {
  const _Compare({
    required this.label,
    required this.now,
    required this.then,
    this.change,
  });
  final String label;
  final String now;
  final String then;
  final int? change;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final c = change;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text(then, style: TextStyle(color: cs.onSurfaceVariant)),
          Icon(Icons.arrow_right_alt, color: cs.onSurfaceVariant, size: 20),
          Text(now, style: const TextStyle(fontWeight: FontWeight.w800)),
          if (c != null) ...[
            const SizedBox(width: 6),
            Text(
              c >= 0 ? '+$c%' : '$c%',
              style: TextStyle(
                color: c >= 0 ? good : bad,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The picture: a gradient card with the week's numbers and a bar chart.
class _ShareCard extends StatelessWidget {
  const _ShareCard({required this.report});
  final WeeklyReport report;

  @override
  Widget build(BuildContext context) {
    final r = report;
    const white = Colors.white;
    final soft = Colors.white.withValues(alpha: 0.8);
    final best = r.week.bestDay;
    final top = r.week.topSkill;
    return Container(
      key: const Key('report-card'),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [brandA, Color(0xFF7B4DFF), brandB],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                'DeepSpeak',
                style: TextStyle(
                  color: white,
                  fontWeight: FontWeight.w900,
                  fontSize: 16,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  r.range(),
                  textAlign: TextAlign.right,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: soft),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            r.headline(),
            style: const TextStyle(
              color: white,
              fontSize: 22,
              height: 1.2,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _Big(value: '${r.week.minutes}', label: 'phút học'),
              _Big(value: '${r.week.xp}', label: 'XP'),
              _Big(value: '${r.week.studyDays}/7', label: 'ngày học'),
              _Big(value: '${r.streak}🔥', label: 'chuỗi ngày'),
            ],
          ),
          const SizedBox(height: 18),
          SizedBox(height: 96, child: _Bars(week: r.week)),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _Chip('⭐ Cấp ${r.level.level} · ${r.level.title}'),
              if (top != null)
                _Chip('💪 Mạnh nhất: ${WeeklyReport.skillName(top)}'),
              if (best != null)
                _Chip('📅 Ngày chăm nhất: ${WeeklyReport.weekday(best)}'),
              if (r.week.newCards > 0) _Chip('📚 ${r.week.newCards} từ mới'),
              if (r.week.games > 0) _Chip('🎮 ${r.week.games} lượt chơi'),
            ],
          ),
        ],
      ),
    );
  }
}

class _Big extends StatelessWidget {
  const _Big({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        Text(
          label,
          style: TextStyle(color: Colors.white.withValues(alpha: 0.8)),
        ),
      ],
    ),
  );
}

class _Chip extends StatelessWidget {
  const _Chip(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.18),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      text,
      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
    ),
  );
}

class _Bars extends StatelessWidget {
  const _Bars({required this.week});
  final WeekNumbers week;

  @override
  Widget build(BuildContext context) {
    final most = week.daySeconds.fold<int>(0, math.max);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < 7; i++)
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Flexible(
                  child: FractionallySizedBox(
                    heightFactor: most == 0
                        ? 0.04
                        : math.max(0.04, week.daySeconds[i] / most),
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 5),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(
                          alpha: week.daySeconds[i] >= 60 ? 0.95 : 0.35,
                        ),
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  WeeklyReport.shortDay(week.days[i]),
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
