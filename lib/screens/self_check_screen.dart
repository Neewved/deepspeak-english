import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../logic/srs.dart';
import '../logic/xp.dart';
import '../models/progress.dart';
import '../ui/effects.dart';
import '../ui/widgets.dart';

enum CheckPool { fading, leech, random, newest }

enum CheckDirection { enToVi, viToEn, mixed }

/// Picks the cards for a quick memory check.
List<SrsCard> pickForCheck(
  Iterable<SrsCard> cards,
  CheckPool pool,
  int count,
  DateTime now, {
  math.Random? random,
}) {
  final rnd = random ?? math.Random();
  final list = cards.toList();
  switch (pool) {
    case CheckPool.fading:
      // Never practised first, then the ones fading fastest.
      list.sort((a, b) {
        final sa = a.lastReviewed == null ? -1.0 : a.strength(now);
        final sb = b.lastReviewed == null ? -1.0 : b.strength(now);
        return sa.compareTo(sb);
      });
    case CheckPool.leech:
      list
        ..retainWhere((c) => c.leech || c.lapses > 0)
        ..sort((a, b) => b.lapses.compareTo(a.lapses));
    case CheckPool.random:
      list.shuffle(rnd);
    case CheckPool.newest:
      list.sort((a, b) => b.created.compareTo(a.created));
  }
  final out = list.take(count).toList()..shuffle(rnd);
  return out;
}

/// Quick check: see a word, say to yourself what it is, flip, and tell
/// honestly whether you remembered it.
class SelfCheckScreen extends StatefulWidget {
  const SelfCheckScreen({super.key, this.random});

  /// For tests: a fixed shuffle.
  final math.Random? random;

  @override
  State<SelfCheckScreen> createState() => _SelfCheckScreenState();
}

class _SelfCheckScreenState extends State<SelfCheckScreen> with PracticeClock {
  @override
  String get practiceSkill => Skill.vocab;

  CheckPool _pool = CheckPool.fading;
  CheckDirection _dir = CheckDirection.enToVi;
  int _count = 10;

  List<SrsCard>? _deck;
  List<bool> _enFirst = [];
  int _i = 0;
  bool _revealed = false;
  final List<SrsCard> _forgot = [];
  int _remembered = 0;
  int _xpAtStart = 0;

  void _start(AppState app, List<SrsCard> deck) {
    final rnd = widget.random ?? math.Random();
    setState(() {
      _deck = deck;
      _enFirst = [
        for (final c in deck)
          c.kind == 'pron'
              ? true
              : switch (_dir) {
                  CheckDirection.enToVi => true,
                  CheckDirection.viToEn => false,
                  CheckDirection.mixed => rnd.nextBool(),
                },
      ];
      _i = 0;
      _revealed = false;
      _forgot.clear();
      _remembered = 0;
      _xpAtStart = app.progress.totalXp;
    });
    app.resetCombo();
  }

  void _reveal(AppState app) {
    if (_revealed) return;
    setState(() => _revealed = true);
    app.voice.speak(_deck![_i].back, speed: 0.9);
  }

  void _answer(AppState app, bool remembered) {
    final c = _deck![_i];
    app.selfAssess(c, remembered: remembered);
    if (remembered) {
      _remembered++;
      Haptics.right();
      if (app.combo > 0 && app.combo % 5 == 0) {
        showXpFloat(context, AppState.comboBonus, label: 'Combo ${app.combo}');
      }
    } else {
      _forgot.add(c);
      Haptics.wrong();
    }
    setState(() {
      _i++;
      _revealed = false;
    });
    if (_i >= _deck!.length) {
      if (_remembered / _deck!.length >= 0.8) showConfetti(context);
      app.record(
        ScoreEntry(
          time: DateTime.now(),
          kind: 'self',
          lessonId: 'self',
          value: _remembered / _deck!.length * 100,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final deck = _deck;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tự kiểm tra trí nhớ'),
        actions: [
          if (deck != null && _i < deck.length) ComboBadge(combo: app.combo),
          const SizedBox(width: 12),
        ],
      ),
      body: deck == null
          ? _setup(app)
          : _i >= deck.length
          ? _result(app, deck)
          : _quiz(app, deck),
    );
  }

  Widget _setup(AppState app) {
    final cs = Theme.of(context).colorScheme;
    final cards = app.progress.cards.values;
    final now = DateTime.now();
    final pick = pickForCheck(cards, _pool, _count, now, random: widget.random);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        HeroBanner(
          child: Row(
            children: [
              const Icon(Icons.psychology_alt, size: 44),
              const SizedBox(width: 14),
              const Expanded(
                child: Text(
                  'Nhìn từ, tự nhớ lại nghĩa hoặc cách nói, lật thẻ rồi tự chấm thật lòng. '
                  'Mục nào chưa nhớ sẽ quay lại sớm trong ôn tập.',
                  style: TextStyle(fontSize: 14),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const Text(
          'Kiểm tra những mục nào',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (p, label) in const [
              (CheckPool.fading, 'Sắp quên'),
              (CheckPool.leech, 'Hay quên'),
              (CheckPool.random, 'Ngẫu nhiên'),
              (CheckPool.newest, 'Mới thêm'),
            ])
              ChoiceChip(
                label: Text(label),
                selected: _pool == p,
                onSelected: (_) => setState(() => _pool = p),
              ),
          ],
        ),
        const SizedBox(height: 18),
        const Text('Chiều hỏi', style: TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        SegmentedButton<CheckDirection>(
          segments: const [
            ButtonSegment(
              value: CheckDirection.enToVi,
              label: Text('Anh → Việt'),
            ),
            ButtonSegment(
              value: CheckDirection.viToEn,
              label: Text('Việt → Anh'),
            ),
            ButtonSegment(value: CheckDirection.mixed, label: Text('Trộn')),
          ],
          selected: {_dir},
          showSelectedIcon: false,
          onSelectionChanged: (v) => setState(() => _dir = v.first),
        ),
        const SizedBox(height: 18),
        const Text('Số mục', style: TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 10, label: Text('10')),
            ButtonSegment(value: 20, label: Text('20')),
            ButtonSegment(value: 30, label: Text('30')),
          ],
          selected: {_count},
          showSelectedIcon: false,
          onSelectionChanged: (v) => setState(() => _count = v.first),
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          key: const Key('self-check-start'),
          onPressed: pick.isEmpty ? null : () => _start(app, pick),
          icon: const Icon(Icons.play_arrow),
          label: Text(
            pick.isEmpty ? 'Chưa có mục nào' : 'Bắt đầu với ${pick.length} mục',
          ),
        ),
        if (cards.isEmpty) ...[
          const SizedBox(height: 12),
          Text(
            'Sổ từ còn trống. Chạm vào từ trong bài để tra và thêm vào ôn tập trước nhé.',
            textAlign: TextAlign.center,
            style: TextStyle(color: cs.onSurfaceVariant),
          ),
        ],
      ],
    );
  }

  Widget _quiz(AppState app, List<SrsCard> deck) {
    final cs = Theme.of(context).colorScheme;
    final c = deck[_i];
    final enFirst = _enFirst[_i];
    final prompt = c.kind == 'pron' ? c.back : (enFirst ? c.back : c.front);
    final answer = c.kind == 'pron'
        ? 'Đọc to rồi nghe mẫu'
        : (enFirst ? c.front : c.back);
    final ask = c.kind == 'pron'
        ? 'Bạn đọc từ này rõ chưa?'
        : enFirst
        ? 'Nghĩa tiếng Việt là gì?'
        : 'Nói bằng tiếng Anh thế nào?';

    final card = GestureDetector(
      onTap: () => _reveal(app),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
          child: Column(
            children: [
              Text(ask, style: TextStyle(color: cs.onSurfaceVariant)),
              const SizedBox(height: 14),
              Text(
                prompt,
                key: const Key('self-check-prompt'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (enFirst)
                IconButton(
                  tooltip: 'Nghe',
                  onPressed: () => app.voice.speak(c.back, speed: 0.85),
                  icon: const Icon(Icons.volume_up),
                ),
              const SizedBox(height: 10),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: _revealed
                    ? Column(
                        key: const ValueKey('answer'),
                        children: [
                          const Divider(height: 24),
                          Text(
                            answer,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w700,
                              color: cs.primary,
                            ),
                          ),
                          if (c.example.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                              c.example,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ],
                        ],
                      )
                    : Padding(
                        key: const ValueKey('hint'),
                        padding: const EdgeInsets.only(top: 12),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.touch_app, color: cs.primary),
                            const SizedBox(width: 6),
                            Text(
                              'Chạm để xem đáp án',
                              style: TextStyle(color: cs.primary),
                            ),
                          ],
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: LinearProgressIndicator(
                value: _i / deck.length,
                minHeight: 8,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              '${_i + 1}/${deck.length}',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Nhớ $_remembered · chưa nhớ ${_forgot.length}',
          style: TextStyle(color: cs.onSurfaceVariant),
        ),
        const SizedBox(height: 14),
        Dismissible(
          key: ValueKey('check-$_i-${c.id}'),
          confirmDismiss: (_) async {
            if (!_revealed) _reveal(app);
            return _revealed;
          },
          onDismissed: (d) => _answer(app, d == DismissDirection.startToEnd),
          background: _swipeHint(
            good,
            Icons.check,
            'Đã nhớ',
            Alignment.centerLeft,
          ),
          secondaryBackground: _swipeHint(
            bad,
            Icons.close,
            'Chưa nhớ',
            Alignment.centerRight,
          ),
          child: card,
        ),
        const SizedBox(height: 18),
        if (_revealed)
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('self-check-forgot'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: bad,
                    side: const BorderSide(color: bad),
                  ),
                  onPressed: () => _answer(app, false),
                  icon: const Icon(Icons.close),
                  label: const Text('Chưa nhớ'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  key: const Key('self-check-remembered'),
                  style: FilledButton.styleFrom(backgroundColor: good),
                  onPressed: () => _answer(app, true),
                  icon: const Icon(Icons.check),
                  label: const Text('Đã nhớ'),
                ),
              ),
            ],
          )
        else
          OutlinedButton(
            key: const Key('self-check-reveal'),
            onPressed: () => _reveal(app),
            child: const Text('Xem đáp án'),
          ),
        const SizedBox(height: 10),
        Text(
          'Vuốt phải nếu đã nhớ, vuốt trái nếu chưa.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
        ),
      ],
    );
  }

  Widget _swipeHint(Color c, IconData icon, String label, Alignment a) =>
      Container(
        alignment: a,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        decoration: BoxDecoration(
          color: c.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: c),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(color: c, fontWeight: FontWeight.w800),
            ),
          ],
        ),
      );

  Widget _result(AppState app, List<SrsCard> deck) {
    final cs = Theme.of(context).colorScheme;
    final pct = _remembered / deck.length * 100;
    final xp = app.progress.totalXp - _xpAtStart;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const SizedBox(height: 8),
        Center(
          child: ScoreRing(
            value: pct / 100,
            label: '${pct.round()}%',
            sub: 'đã nhớ',
            size: 150,
            color: scoreColor(pct),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Bạn nhớ $_remembered trên ${deck.length} mục',
          key: const Key('self-check-result'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Text(
          pct >= 90
              ? 'Rất chắc. Những mục này sẽ được giãn lịch ôn.'
              : pct >= 60
              ? 'Khá tốt. Mục chưa nhớ sẽ quay lại trong vài phút tới.'
              : 'Không sao, nhớ là việc của lặp lại. Mục chưa nhớ sẽ quay lại sớm.',
          textAlign: TextAlign.center,
          style: TextStyle(color: cs.onSurfaceVariant),
        ),
        const SizedBox(height: 8),
        Center(
          child: Chip(
            avatar: const Icon(Icons.bolt, color: warn),
            label: Text('+$xp XP'),
          ),
        ),
        if (_forgot.isNotEmpty) ...[
          const SectionTitle('Chưa nhớ'),
          for (final c in _forgot)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Card(
                child: ListTile(
                  title: Text(
                    c.back,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: c.kind == 'pron' ? null : Text(c.front),
                  trailing: IconButton(
                    icon: const Icon(Icons.volume_up),
                    onPressed: () => app.voice.speak(c.back, speed: 0.85),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: () => _start(app, List.of(_forgot)..shuffle()),
            icon: const Icon(Icons.replay),
            label: Text('Kiểm tra lại ${_forgot.length} mục chưa nhớ'),
          ),
        ],
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () => setState(() => _deck = null),
          child: const Text('Kiểm tra lượt khác'),
        ),
      ],
    );
  }
}
