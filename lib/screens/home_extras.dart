/// Home screen pieces: daily quests and chest, the coach, the word of the day.
library;

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../logic/coach.dart';
import '../logic/quests.dart';
import '../logic/srs.dart';
import '../models/progress.dart';
import '../ui/effects.dart';
import '../ui/widgets.dart';
import 'word_book_screen.dart';

/// Streak (with shields) and total XP, side by side at the top of the home.
class TopChips extends StatelessWidget {
  const TopChips({super.key, required this.onOpenProgress});
  final VoidCallback onOpenProgress;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final p = app.progress;
    final now = DateTime.now();
    final streak = p.streak(now);
    final cs = Theme.of(context).colorScheme;
    Widget chip({required Widget child, String? tip, Key? key}) => Tooltip(
      message: tip ?? '',
      child: Container(
        key: key,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: cs.surfaceContainerHighest.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(20),
        ),
        child: child,
      ),
    );
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onOpenProgress,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          chip(
            key: const Key('streak-chip'),
            tip: 'Chuỗi ngày học',
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                StreakFlame(lit: p.secondsOn(now) >= 60, size: 20),
                const SizedBox(width: 2),
                AnimatedCount(
                  value: streak,
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
                if (p.freezes > 0) ...[
                  const SizedBox(width: 6),
                  const Text('🛡️', style: TextStyle(fontSize: 14)),
                  Text(
                    '${p.freezes}',
                    key: const Key('shield-count'),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 6),
          chip(
            tip: 'Tổng điểm kinh nghiệm',
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.bolt, size: 20, color: Color(0xFFFFA000)),
                AnimatedCount(
                  value: p.totalXp,
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Today's three quests, then the chest they unlock.
class QuestsCard extends StatelessWidget {
  const QuestsCard({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final p = app.progress;
    final now = DateTime.now();
    final quests = app.todayQuests;
    final claimed = quests.where((q) => q.claimed(p, now)).length;
    final cs = Theme.of(context).colorScheme;
    final left = DateTime(now.year, now.month, now.day + 1).difference(now);
    return Card(
      key: const Key('quests-card'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text('⚔️', style: TextStyle(fontSize: 20)),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Nhiệm vụ hôm nay',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                ),
                Text(
                  left.inHours >= 1
                      ? 'Còn ${left.inHours} giờ'
                      : 'Còn ${left.inMinutes + 1} phút',
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                ),
              ],
            ),
            const SizedBox(height: 10),
            for (final q in quests) _QuestRow(quest: q),
            const SizedBox(height: 4),
            _ChestRow(claimed: claimed, total: quests.length),
          ],
        ),
      ),
    );
  }
}

class _QuestRow extends StatelessWidget {
  const _QuestRow({required this.quest});
  final Quest quest;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final p = app.progress;
    final now = DateTime.now();
    final have = quest.have(p, now).clamp(0, quest.target);
    final done = quest.done(p, now);
    final claimed = quest.claimed(p, now);
    final cs = Theme.of(context).colorScheme;
    final color = claimed ? good : (done ? const Color(0xFFFF8A00) : brandA);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(quest.icon, style: const TextStyle(fontSize: 20)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  quest.title,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: claimed ? cs.onSurfaceVariant : null,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(end: have / quest.target),
                        duration: const Duration(milliseconds: 700),
                        curve: Curves.easeOutCubic,
                        builder: (context, v, _) => LinearProgressIndicator(
                          value: v,
                          minHeight: 8,
                          color: color,
                          backgroundColor: color.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '$have/${quest.target}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 88,
            child: claimed
                ? const Icon(Icons.check_circle, color: good, size: 28)
                : done
                ? Pulse(
                    times: 4,
                    child: FilledButton(
                      key: Key('claim-${quest.id}'),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFFF8A00),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 10,
                        ),
                      ),
                      onPressed: () {
                        if (app.claimQuest(quest)) {
                          Haptics.right();
                          showXpFloat(context, quest.reward);
                        }
                      },
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('Nhận +${quest.reward}', maxLines: 1),
                      ),
                    ),
                  )
                : Text(
                    '+${quest.reward} XP',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _ChestRow extends StatelessWidget {
  const _ChestRow({required this.claimed, required this.total});
  final int claimed;
  final int total;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final ready = app.chestReady;
    final opened = app.chestOpened;
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: ready
            ? const LinearGradient(
                colors: [Color(0x33FFB627), Color(0x33FF7A2F)],
              )
            : null,
        color: ready ? null : cs.surfaceContainerHighest.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Wiggle(
            active: ready,
            child: Text(
              opened ? '🎉' : '🎁',
              style: TextStyle(fontSize: 32, color: ready ? null : Colors.grey),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              opened
                  ? 'Đã mở hộp quà hôm nay. Mai có nhiệm vụ mới.'
                  : ready
                  ? 'Hộp quà đã mở khóa!'
                  : 'Xong $claimed/$total nhiệm vụ để mở hộp quà: XP thưởng, có khi kèm khiên giữ chuỗi.',
              style: TextStyle(
                fontWeight: ready ? FontWeight.w800 : FontWeight.w500,
                fontSize: ready ? 15 : 13,
              ),
            ),
          ),
          if (ready)
            FilledButton(
              key: const Key('open-chest'),
              onPressed: () => openChestDialog(context),
              child: const Text('Mở'),
            ),
        ],
      ),
    );
  }
}

/// Opens today's chest with a little show.
Future<void> openChestDialog(BuildContext context) async {
  final app = AppScope.read(context);
  final reward = app.openChest();
  if (reward == null) return;
  Haptics.big();
  showConfetti(context);
  await showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      key: const Key('chest-dialog'),
      contentPadding: const EdgeInsets.fromLTRB(24, 28, 24, 8),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.2, end: 1),
            duration: const Duration(milliseconds: 900),
            curve: Curves.elasticOut,
            builder: (context, s, child) =>
                Transform.scale(scale: s, child: child),
            child: const Text('🎁', style: TextStyle(fontSize: 72)),
          ),
          const SizedBox(height: 8),
          const Text(
            'Hộp quà hôm nay',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 14),
          XpChip(xp: reward.xp),
          if (reward.freeze) ...[
            const SizedBox(height: 10),
            const Text(
              '🛡️ Thêm 1 khiên giữ chuỗi',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            const Text(
              'Khiên tự che một ngày bạn lỡ nghỉ.',
              textAlign: TextAlign.center,
            ),
          ],
        ],
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Tuyệt'),
        ),
      ],
    ),
  );
}

/// The coach: the best next step, two more, and a fact about your habits.
class CoachCard extends StatelessWidget {
  const CoachCard({super.key, required this.tips, required this.onTip});
  final List<Tip> tips;
  final void Function(Tip) onTip;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final facts = coachFacts(app.progress, DateTime.now());
    final top = tips.first;
    final more = tips.skip(1).take(2).toList();
    return Card(
      key: const Key('coach-card'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.auto_awesome, color: Color(0xFF7B4DFF)),
                const SizedBox(width: 8),
                const Text(
                  'Gợi ý cho bạn',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
              ],
            ),
            const SizedBox(height: 12),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    const Color(0xFF7B4DFF).withValues(alpha: 0.12),
                    brandB.withValues(alpha: 0.10),
                  ],
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(top.icon, style: const TextStyle(fontSize: 26)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            top.title,
                            key: const Key('coach-top'),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      top.reason,
                      style: TextStyle(color: cs.onSurfaceVariant),
                    ),
                    const SizedBox(height: 10),
                    Pulse(
                      times: 2,
                      scale: 1.03,
                      child: FilledButton.icon(
                        key: const Key('coach-go'),
                        onPressed: () {
                          Haptics.tap();
                          onTip(top);
                        },
                        icon: const Icon(Icons.arrow_forward),
                        label: Text(top.cta),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            for (final t in more)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                leading: Text(t.icon, style: const TextStyle(fontSize: 22)),
                title: Text(
                  t.title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Haptics.tap();
                  onTip(t);
                },
              ),
            if (facts.isNotEmpty) ...[
              const Divider(height: 20),
              for (final f in facts.take(2))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('💡 '),
                      Expanded(
                        child: Text(
                          f,
                          style: TextStyle(
                            fontSize: 13,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// One word a day from your own book: tap to flip, listen, open its details.
class WordOfDayCard extends StatefulWidget {
  const WordOfDayCard({super.key, required this.card});
  final SrsCard card;

  @override
  State<WordOfDayCard> createState() => _WordOfDayCardState();
}

class _WordOfDayCardState extends State<WordOfDayCard> {
  bool _flipped = false;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final c = widget.card;
    final s = c.strength(DateTime.now());
    final cs = Theme.of(context).colorScheme;
    Widget face(bool back) => Column(
      key: ValueKey(back),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          back ? c.front : c.back,
          style: TextStyle(
            fontSize: back ? 17 : (c.back.length > 18 ? 18 : 22),
            fontWeight: FontWeight.w900,
            color: back ? cs.primary : null,
          ),
        ),
        if (back && c.example.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            c.example,
            style: const TextStyle(fontStyle: FontStyle.italic, fontSize: 13),
          ),
        ],
        if (!back)
          Text(
            'Chạm để xem nghĩa',
            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
          ),
      ],
    );
    return Card(
      key: const Key('word-of-day'),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () {
          Haptics.tap();
          setState(() => _flipped = !_flipped);
          if (!_flipped) return;
          app.voice.speak(c.back, speed: 0.9);
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '✨ Từ của ngày',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 6),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 350),
                      transitionBuilder: (child, a) => FadeTransition(
                        opacity: a,
                        child: SizeTransition(
                          sizeFactor: a,
                          alignment: Alignment.topLeft,
                          child: child,
                        ),
                      ),
                      child: face(_flipped),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                children: [
                  ScoreRing(
                    value: c.lastReviewed == null ? 0 : s,
                    label: c.lastReviewed == null
                        ? 'mới'
                        : '${(s * 100).round()}%',
                    sub: 'còn nhớ',
                    size: 64,
                  ),
                  TextButton(
                    onPressed: () => showCardSheet(context, c),
                    child: const Text('Chi tiết'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The last 7 days: a check on practice days, a shield on days a shield kept.
class WeekStrip extends StatelessWidget {
  const WeekStrip({super.key, required this.progress, required this.now});
  final Progress progress;
  final DateTime now;

  static const names = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (var i = 6; i >= 0; i--)
          Builder(
            builder: (context) {
              final d = DateTime(now.year, now.month, now.day - i);
              final done = progress.secondsOn(d) >= 60;
              final shield = !done && progress.keptOn(d);
              final today = i == 0;
              return Column(
                children: [
                  Text(
                    names[d.weekday - 1],
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: today ? FontWeight.w800 : FontWeight.w500,
                      color: Colors.white.withValues(alpha: today ? 1 : 0.75),
                    ),
                  ),
                  const SizedBox(height: 4),
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0.4, end: 1),
                    duration: Duration(milliseconds: 400 + (6 - i) * 80),
                    curve: Curves.elasticOut,
                    builder: (context, s, child) =>
                        Transform.scale(scale: s, child: child),
                    child: Container(
                      width: 30,
                      height: 30,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: done
                            ? Colors.white
                            : shield
                            ? const Color(0x5591D7FF)
                            : Colors.white12,
                        border: today
                            ? Border.all(color: Colors.white, width: 2)
                            : null,
                      ),
                      child: done
                          ? const Icon(Icons.check, size: 18, color: brandA)
                          : shield
                          ? const Text('🛡️', style: TextStyle(fontSize: 13))
                          : null,
                    ),
                  ),
                ],
              );
            },
          ),
      ],
    );
  }
}
