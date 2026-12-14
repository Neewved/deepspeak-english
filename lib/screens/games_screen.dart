import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../logic/games.dart';
import '../logic/quests.dart';
import '../logic/scoring.dart';
import '../ui/effects.dart';
import '../ui/widgets.dart';

void _open(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

const _gameColors = {
  GameId.order: [Color(0xFF5B5BF7), Color(0xFF8E7CFF)],
  GameId.pick: [Color(0xFF00B3A4), Color(0xFF3FD8C2)],
  GameId.pairs: [Color(0xFFFF8A00), Color(0xFFFFC23F)],
  GameId.match: [Color(0xFFFF3D71), Color(0xFFFF8A8A)],
};

/// The card on the home screen that opens the game center.
class GamesHomeCard extends StatelessWidget {
  const GamesHomeCard({super.key});

  @override
  Widget build(BuildContext context) {
    final p = AppScope.of(context).progress;
    final plays = p.count(DateTime.now(), QuestMetric.games);
    final top = p.gameBest.values.fold<int>(0, (a, b) => a > b ? a : b);
    return Card(
      key: const Key('home-games'),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _open(context, const GamesScreen()),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF5B5BF7), Color(0xFFFF3D71)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Row(
            children: [
              const Text('🎮', style: TextStyle(fontSize: 36)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Khu trò chơi',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      plays == 0
                          ? 'Xếp câu, nghe chọn, cặp âm, ghép từ nhanh'
                          : 'Hôm nay đã chơi $plays lượt'
                                '${top > 0 ? ' · kỷ lục $top' : ''}',
                      style: const TextStyle(color: Colors.white),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: Colors.white),
            ],
          ),
        ),
      ),
    );
  }
}

/// The game center: four quick games with records.
class GamesScreen extends StatefulWidget {
  const GamesScreen({super.key});

  @override
  State<GamesScreen> createState() => _GamesScreenState();
}

class _GamesScreenState extends State<GamesScreen> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    AppScope.read(context).loadMeanings(DefaultAssetBundle.of(context));
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final p = app.progress;
    final today = p.count(DateTime.now(), QuestMetric.games);
    return Scaffold(
      appBar: AppBar(title: const Text('Khu trò chơi')),
      body: ListView(
        key: const Key('games-hub'),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          Text(
            today == 0
                ? 'Mỗi lượt chơi chừng 2 phút, toàn bằng câu và từ trong bài của bạn.'
                : 'Hôm nay bạn đã chơi $today lượt. Chơi tiếp để phá kỷ lục nhé.',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          const WeakSoundsCard(),
          for (final (i, g) in gameInfos.indexed) ...[
            Entrance(
              index: i,
              child: _GameTile(
                info: g,
                best: p.gameBest[g.id] ?? 0,
                plays: p.gamePlays[g.id] ?? 0,
                onTap: () => _open(context, GamePlayScreen(game: g.id)),
              ),
            ),
            const SizedBox(height: 12),
          ],
          const SizedBox(height: 4),
          Text(
            'Mỗi câu đúng liền nhau được thêm điểm. Sai 3 lần là hết lượt. '
            'Điểm cao cho thêm XP, phá kỷ lục được thưởng $recordBonusXp XP.',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// The sounds most often mixed up in the minimal pairs game, with a button
/// to practise just those. Shows nothing until a few have been tried.
class WeakSoundsCard extends StatelessWidget {
  const WeakSoundsCard({super.key, this.bottom = 12});
  final double bottom;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final scores = soundScores(app.progress.soundStats);
    if (scores.isEmpty) return const SizedBox.shrink();
    final weak = weakSounds(app.progress.soundStats);
    final cs = Theme.of(context).colorScheme;
    final shown = (weak.isEmpty ? scores.reversed.toList() : weak).take(3);
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: Card(
        key: const Key('weak-sounds'),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                weak.isEmpty ? '👂 Tai bạn đã nghe chắc' : '👂 Âm bạn hay nhầm',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                weak.isEmpty
                    ? 'Mọi âm đã luyện đều đúng từ 80% trở lên.'
                    : 'Tính từ các lượt chơi Cặp âm dễ nhầm.',
                style: TextStyle(color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: 10),
              for (final w in shown)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              w.focus,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Text(
                            '${w.accuracy}% · ${w.total} lần',
                            style: TextStyle(
                              color: w.accuracy < 60
                                  ? bad
                                  : w.accuracy < 80
                                  ? warn
                                  : good,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: w.accuracy / 100,
                          minHeight: 6,
                          color: w.accuracy < 60
                              ? bad
                              : w.accuracy < 80
                              ? warn
                              : good,
                        ),
                      ),
                    ],
                  ),
                ),
              if (weak.isNotEmpty)
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    key: const Key('practice-weak'),
                    onPressed: () => _open(
                      context,
                      GamePlayScreen(
                        game: GameId.pairs,
                        focuses: {for (final w in weak.take(3)) w.focus},
                      ),
                    ),
                    icon: const Icon(Icons.hearing),
                    label: const Text('Luyện riêng các âm này'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GameTile extends StatelessWidget {
  const _GameTile({
    required this.info,
    required this.best,
    required this.plays,
    required this.onTap,
  });
  final GameInfo info;
  final int best;
  final int plays;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = _gameColors[info.id]!;
    return Card(
      key: Key('game-${info.id}'),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 56,
                height: 56,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: colors),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(info.icon, style: const TextStyle(fontSize: 28)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      info.title,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(info.detail),
                    const SizedBox(height: 4),
                    Text(
                      plays == 0
                          ? 'Chưa chơi lần nào'
                          : '🏆 Kỷ lục $best · đã chơi $plays lượt',
                      style: TextStyle(
                        color: colors.first,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.play_circle_fill, color: colors.first, size: 36),
            ],
          ),
        ),
      ),
    );
  }
}

/// What a game needs from the screen that hosts it.
class GameHost {
  GameHost({
    required this.session,
    required this.random,
    required this.answered,
    required this.next,
    required this.end,
    required this.bonus,
    this.focuses,
  });
  final GameSession session;

  /// Sounds to practise in the minimal pairs game, or null for all.
  final Set<String>? focuses;
  final math.Random random;

  /// Counts an answer; returns the points it earned.
  final int Function(bool ok, {int base}) answered;

  /// Moves on; returns false when the play is over.
  final bool Function() next;

  /// Ends the play now (the timed game).
  final VoidCallback end;

  /// Adds bonus points (not an answer).
  final void Function(int points) bonus;
}

/// One play of a game: the header, the game itself, then the result.
class GamePlayScreen extends StatefulWidget {
  const GamePlayScreen({
    super.key,
    required this.game,
    this.seed,
    this.focuses,
  });
  final String game;

  /// Only these sounds, in the minimal pairs game.
  final Set<String>? focuses;

  /// Fixed seed for tests.
  final int? seed;

  @override
  State<GamePlayScreen> createState() => _GamePlayScreenState();
}

class _GamePlayScreenState extends State<GamePlayScreen>
    with PracticeClock<GamePlayScreen> {
  late GameSession _session;
  late math.Random _random;
  GameResult? _result;
  int _play = 0;

  @override
  String get practiceSkill => gameInfo(widget.game).skill;

  @override
  void initState() {
    super.initState();
    _start();
  }

  void _start() {
    _session = widget.game == GameId.match
        ? GameSession(rounds: 1 << 30, hearts: null)
        : GameSession();
    _random = math.Random(
      (widget.seed ?? DateTime.now().microsecondsSinceEpoch) + _play,
    );
    _result = null;
  }

  int _answered(bool ok, {int base = 10}) {
    final pts = _session.answer(ok, base: base);
    if (ok) {
      Haptics.right();
    } else {
      Haptics.wrong();
    }
    setState(() {});
    return pts;
  }

  bool _next() {
    if (_session.over) {
      _end();
      return false;
    }
    return true;
  }

  void _end() {
    if (_result != null || !mounted) return;
    final app = AppScope.read(context);
    final r = app.finishGame(widget.game, _session);
    setState(() => _result = r);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (r.newRecord || _session.accuracy >= 80) {
        Haptics.big();
        showConfetti(context);
      }
      showXpFloat(context, r.xp);
    });
  }

  @override
  Widget build(BuildContext context) {
    final info = gameInfo(widget.game);
    final host = GameHost(
      session: _session,
      random: _random,
      answered: _answered,
      next: _next,
      end: _end,
      bonus: (pts) => setState(() => _session.addBonus(pts)),
      focuses: widget.focuses,
    );
    final result = _result;
    return Scaffold(
      appBar: AppBar(
        title: Text('${info.icon} ${info.title}'),
        actions: [
          if (result == null)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: ComboBadge(combo: _session.combo),
            ),
        ],
      ),
      body: SafeArea(
        child: result != null
            ? _ResultView(
                info: info,
                session: _session,
                result: result,
                onAgain: () => setState(() {
                  _play++;
                  _start();
                }),
              )
            : Column(
                children: [
                  _GameHeader(session: _session, game: widget.game),
                  Expanded(
                    child: KeyedSubtree(
                      key: ValueKey(_play),
                      child: switch (widget.game) {
                        GameId.order => _OrderGame(host: host),
                        GameId.pick => _PickGame(host: host),
                        GameId.pairs => _PairsGame(host: host),
                        _ => _MatchGame(host: host),
                      },
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _GameHeader extends StatelessWidget {
  const _GameHeader({required this.session, required this.game});
  final GameSession session;
  final String game;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final hearts = session.hearts;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Column(
        children: [
          Row(
            children: [
              if (hearts != null)
                Row(
                  key: const Key('game-hearts'),
                  children: [
                    for (var i = 0; i < 3; i++)
                      AnimatedScale(
                        scale: i < hearts ? 1 : 0.7,
                        duration: const Duration(milliseconds: 250),
                        child: Icon(
                          i < hearts ? Icons.favorite : Icons.favorite_border,
                          color: i < hearts ? bad : cs.outline,
                          size: 26,
                        ),
                      ),
                  ],
                ),
              const Spacer(),
              const Text('⭐ ', style: TextStyle(fontSize: 18)),
              AnimatedCount(
                key: const Key('game-score'),
                value: session.score,
                duration: const Duration(milliseconds: 400),
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          if (game != GameId.match) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: session.round / session.rounds),
                duration: const Duration(milliseconds: 300),
                builder: (_, v, _) =>
                    LinearProgressIndicator(value: v, minHeight: 8),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ResultView extends StatelessWidget {
  const _ResultView({
    required this.info,
    required this.session,
    required this.result,
    required this.onAgain,
  });
  final GameInfo info;
  final GameSession session;
  final GameResult result;
  final VoidCallback onAgain;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final first = result.previousBest == 0;
    final title = result.newRecord
        ? 'Kỷ lục mới!'
        : first
        ? 'Lượt đầu tiên!'
        : session.accuracy >= 80
        ? 'Tuyệt vời!'
        : 'Cố thêm chút nữa!';
    return ListView(
      key: const Key('game-result'),
      padding: const EdgeInsets.all(24),
      children: [
        Center(
          child: Pulse(
            times: result.newRecord ? 4 : 1,
            scale: 1.15,
            child: Text(
              result.newRecord ? '🏆' : info.icon,
              style: const TextStyle(fontSize: 72),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),
        Center(
          child: AnimatedCount(
            value: result.score,
            suffix: ' điểm',
            style: TextStyle(
              fontSize: 40,
              fontWeight: FontWeight.w900,
              color: cs.primary,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          result.newRecord
              ? 'Hơn kỷ lục cũ ${result.score - result.previousBest} điểm'
              : 'Kỷ lục của bạn: ${result.best}',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 20),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                _Stat(
                  'Đúng',
                  '${session.right}/${session.right + session.wrong}',
                ),
                _Stat('Combo cao nhất', '${session.bestCombo}'),
                _Stat('XP', '+${result.xp}'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        FilledButton.icon(
          key: const Key('game-again'),
          onPressed: onAgain,
          icon: const Icon(Icons.replay),
          label: const Text('Chơi lại'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          key: const Key('game-exit'),
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.grid_view),
          label: const Text('Về khu trò chơi'),
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      children: [
        FittedBox(
          child: Text(
            value,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
        ),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12),
        ),
      ],
    ),
  );
}

/// The line under a round: how it went and the button to go on.
class _Feedback extends StatelessWidget {
  const _Feedback({
    required this.ok,
    required this.points,
    required this.detail,
    required this.onNext,
  });
  final bool ok;
  final int points;
  final String detail;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final color = ok ? good : bad;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.85, end: 1),
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutBack,
      builder: (_, s, child) => Transform.scale(scale: s, child: child),
      child: Container(
        key: const Key('game-feedback'),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color, width: 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(ok ? Icons.check_circle : Icons.cancel, color: color),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    ok ? 'Chính xác!' : 'Chưa đúng',
                    style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.w800,
                      fontSize: 17,
                    ),
                  ),
                ),
                if (points > 0)
                  Text(
                    '+$points',
                    style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.w900,
                      fontSize: 18,
                    ),
                  ),
              ],
            ),
            if (detail.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(detail, style: const TextStyle(fontSize: 15)),
            ],
            const SizedBox(height: 10),
            FilledButton(
              key: const Key('game-next'),
              onPressed: onNext,
              child: const Text('Tiếp'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ListenButtons extends StatelessWidget {
  const _ListenButtons({required this.onPlay, required this.playKey});
  final void Function(double speed) onPlay;
  final Key playKey;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    spacing: 8,
    runSpacing: 8,
    children: [
      FilledButton.tonalIcon(
        key: playKey,
        onPressed: () => onPlay(0.95),
        icon: const Icon(Icons.volume_up),
        label: const Text('Nghe'),
      ),
      OutlinedButton.icon(
        onPressed: () => onPlay(0.7),
        icon: const Icon(Icons.slow_motion_video),
        label: const Text('Chậm'),
      ),
    ],
  );
}

// ---------------------------------------------------------------------------
// Xếp câu

class _OrderGame extends StatefulWidget {
  const _OrderGame({required this.host});
  final GameHost host;

  @override
  State<_OrderGame> createState() => _OrderGameState();
}

class _OrderGameState extends State<_OrderGame> {
  late final List<String> _pool;
  int _i = 0;
  late OrderRound _round;
  final _picked = <int>[];
  int _slips = 0;
  int? _shake;
  bool? _ok;
  int _points = 0;

  @override
  void initState() {
    super.initState();
    final app = AppScope.read(context);
    _pool = gameSentences(app.lessons)..shuffle(widget.host.random);
    _load();
  }

  void _load() {
    _round = orderRound(_pool[_i % _pool.length], widget.host.random);
    _picked.clear();
    _slips = 0;
    _shake = null;
    _ok = null;
    _points = 0;
    WidgetsBinding.instance.addPostFrameCallback((_) => _play(0.95));
  }

  void _play(double speed) {
    if (!mounted) return;
    AppScope.read(context).voice.speak(_round.sentence, speed: speed);
  }

  void _tap(int idx) {
    if (_ok != null || _picked.contains(idx)) return;
    if (_round.fits(_picked, idx)) {
      Haptics.tap();
      setState(() {
        _picked.add(idx);
        _shake = null;
      });
      if (_picked.length == _round.tokens.length) _finish(true);
      return;
    }
    _slips++;
    Haptics.wrong();
    setState(() => _shake = idx);
    if (_slips >= 2) _finish(false);
  }

  void _finish(bool done) {
    final ok = done;
    final pts = widget.host.answered(ok, base: _slips == 0 ? 10 : 5);
    setState(() {
      _ok = ok;
      _points = pts;
    });
    if (ok) _play(0.95);
  }

  void _nextRound() {
    if (!widget.host.next()) return;
    setState(() {
      _i++;
      _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final vi = app.meanings?.of(_round.sentence);
    final ok = _ok;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        Text(
          vi == null || vi.isEmpty ? 'Nghe và xếp lại câu' : vi,
          key: const Key('order-meaning'),
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 17, color: cs.onSurfaceVariant),
        ),
        const SizedBox(height: 10),
        _ListenButtons(onPlay: _play, playKey: const Key('order-play')),
        const SizedBox(height: 14),
        AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          constraints: const BoxConstraints(minHeight: 96),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: cs.surfaceContainerHighest.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: ok == null ? cs.outlineVariant : (ok ? good : bad),
              width: ok == null ? 1 : 2,
            ),
          ),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final idx in _picked)
                _Tile(
                  text: _round.tokens[idx],
                  color: ok == true ? good : brandA,
                  filled: true,
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (ok == null)
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final idx in _round.shuffled)
                AnimatedOpacity(
                  opacity: _picked.contains(idx) ? 0.15 : 1,
                  duration: const Duration(milliseconds: 200),
                  child: Wiggle(
                    key: ValueKey('w$idx${_shake == idx ? _slips : 0}'),
                    active: _shake == idx,
                    child: _Tile(
                      key: Key('order-tok-$idx'),
                      text: _round.tokens[idx],
                      color: _shake == idx ? bad : cs.primary,
                      onTap: () => _tap(idx),
                    ),
                  ),
                ),
            ],
          )
        else
          _Feedback(
            ok: ok,
            points: _points,
            detail: ok ? '' : _round.tokens.join(' '),
            onNext: _nextRound,
          ),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    super.key,
    required this.text,
    required this.color,
    this.filled = false,
    this.onTap,
  });
  final String text;
  final Color color;
  final bool filled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: filled ? color : color.withValues(alpha: 0.08),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: color.withValues(alpha: 0.6)),
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: filled ? Colors.white : color,
          ),
        ),
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// Nghe chọn đúng

class _PickGame extends StatefulWidget {
  const _PickGame({required this.host});
  final GameHost host;

  @override
  State<_PickGame> createState() => _PickGameState();
}

class _PickGameState extends State<_PickGame> {
  late final List<String> _pool;
  int _i = 0;
  late PickRound _round;
  int? _chosen;
  int _points = 0;

  @override
  void initState() {
    super.initState();
    _pool = gameSentences(AppScope.read(context).lessons)
      ..shuffle(widget.host.random);
    _load();
  }

  void _load() {
    PickRound? r;
    for (var tries = 0; r == null && tries < _pool.length; tries++) {
      r = pickRound(_pool[_i % _pool.length], widget.host.random);
      if (r == null) _i++;
    }
    _round = r!;
    _chosen = null;
    _points = 0;
    WidgetsBinding.instance.addPostFrameCallback((_) => _play(0.95));
  }

  void _play(double speed) {
    if (!mounted) return;
    AppScope.read(context).voice.speak(_round.answer, speed: speed);
  }

  void _choose(int i) {
    if (_chosen != null) return;
    final ok = i == _round.rightIndex;
    final pts = widget.host.answered(ok);
    setState(() {
      _chosen = i;
      _points = pts;
    });
  }

  void _nextRound() {
    if (!widget.host.next()) return;
    setState(() {
      _i++;
      _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final chosen = _chosen;
    final vi = app.meanings?.of(_round.answer);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        const Text(
          'Bạn nghe thấy câu nào?',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        _ListenButtons(onPlay: _play, playKey: const Key('pick-play')),
        const SizedBox(height: 16),
        for (final (i, o) in _round.options.indexed) ...[
          _OptionButton(
            key: Key('pick-opt-$i'),
            text: o,
            state: chosen == null
                ? _Opt.idle
                : i == _round.rightIndex
                ? _Opt.right
                : i == chosen
                ? _Opt.wrong
                : _Opt.faded,
            onTap: () => _choose(i),
          ),
          const SizedBox(height: 10),
        ],
        if (chosen != null)
          _Feedback(
            ok: chosen == _round.rightIndex,
            points: _points,
            detail: vi ?? '',
            onNext: _nextRound,
          )
        else
          Text(
            'Mẹo: các câu chỉ khác nhau một âm hoặc một từ. Nghe chậm nếu cần.',
            textAlign: TextAlign.center,
            style: TextStyle(color: cs.onSurfaceVariant),
          ),
      ],
    );
  }
}

enum _Opt { idle, right, wrong, faded }

class _OptionButton extends StatelessWidget {
  const _OptionButton({
    super.key,
    required this.text,
    required this.state,
    required this.onTap,
    this.sub,
  });
  final String text;
  final String? sub;
  final _Opt state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final color = switch (state) {
      _Opt.right => good,
      _Opt.wrong => bad,
      _ => cs.primary,
    };
    return AnimatedOpacity(
      opacity: state == _Opt.faded ? 0.45 : 1,
      duration: const Duration(milliseconds: 200),
      child: AnimatedScale(
        scale: state == _Opt.right ? 1.03 : 1,
        duration: const Duration(milliseconds: 220),
        child: Material(
          color: state == _Opt.idle || state == _Opt.faded
              ? cs.surfaceContainerHighest.withValues(alpha: 0.5)
              : color.withValues(alpha: 0.14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: state == _Opt.idle || state == _Opt.faded
                  ? cs.outlineVariant
                  : color,
              width: 2,
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: state == _Opt.idle ? onTap : null,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          text,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (sub != null)
                          Text(
                            sub!,
                            style: TextStyle(color: cs.onSurfaceVariant),
                          ),
                      ],
                    ),
                  ),
                  if (state == _Opt.right)
                    const Icon(Icons.check_circle, color: good),
                  if (state == _Opt.wrong) const Icon(Icons.cancel, color: bad),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Cặp âm dễ nhầm

class _PairsGame extends StatefulWidget {
  const _PairsGame({required this.host});
  final GameHost host;

  @override
  State<_PairsGame> createState() => _PairsGameState();
}

class _PairsGameState extends State<_PairsGame> {
  late final List<PairRound> _rounds;
  int _i = 0;
  bool? _choseB;
  int _points = 0;
  double? _said;
  bool _bonus = false;

  PairRound get _round => _rounds[_i % _rounds.length];

  @override
  void initState() {
    super.initState();
    _rounds = pairRounds(
      widget.host.random,
      n: widget.host.session.rounds,
      focuses: widget.host.focuses,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _play(0.85));
  }

  void _play(double speed, [String? word]) {
    if (!mounted) return;
    AppScope.read(context).voice.speak(word ?? _round.target, speed: speed);
  }

  void _choose(bool b) {
    if (_choseB != null) return;
    final ok = b == _round.saysB;
    AppScope.read(context).noteSound(_round.pair.focus, ok);
    final pts = widget.host.answered(ok);
    setState(() {
      _choseB = b;
      _points = pts;
    });
  }

  Future<void> _say() async {
    final app = AppScope.read(context);
    if (app.ear.listening.value) {
      await app.ear.stop();
      return;
    }
    final target = _round.target;
    final heard = await app.ear.listen(
      accent: app.settings.accent,
      listenFor: const Duration(seconds: 4),
      pauseFor: const Duration(milliseconds: 1200),
    );
    if (!mounted) return;
    if (heard.empty) {
      showSnack(context, heard.error ?? 'Chưa nghe thấy gì, thử lại nhé.');
      return;
    }
    var best = scoreReading(target, heard.text).accuracy;
    for (final a in heard.alternates) {
      best = math.max(best, scoreReading(target, a).accuracy);
    }
    final first = !_bonus && best >= 100;
    if (first) {
      widget.host.bonus(5);
      Haptics.right();
    }
    setState(() {
      _said = best;
      _bonus = _bonus || first;
    });
  }

  void _nextRound() {
    if (!widget.host.next()) return;
    setState(() {
      _i++;
      _choseB = null;
      _points = 0;
      _said = null;
      _bonus = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _play(0.85));
  }

  @override
  Widget build(BuildContext context) {
    final r = _round;
    final cs = Theme.of(context).colorScheme;
    final chose = _choseB;
    _Opt state(bool b) => chose == null
        ? _Opt.idle
        : b == r.saysB
        ? _Opt.right
        : b == chose
        ? _Opt.wrong
        : _Opt.faded;
    final said = _said;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        Center(
          child: Chip(
            avatar: const Icon(Icons.hearing, size: 18),
            label: Text('Âm cần nghe: ${r.pair.focus}'),
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          'Bạn nghe thấy từ nào?',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        _ListenButtons(
          onPlay: (s) => _play(s * 0.9),
          playKey: const Key('pairs-play'),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            for (final b in [false, true]) ...[
              if (b) const SizedBox(width: 10),
              Expanded(
                child: _OptionButton(
                  key: Key('pairs-${b ? 'b' : 'a'}'),
                  text: b ? r.pair.b : r.pair.a,
                  sub: chose == null ? null : (b ? r.pair.bVi : r.pair.aVi),
                  state: state(b),
                  onTap: () => _choose(b),
                ),
              ),
            ],
          ],
        ),
        if (chose != null) ...[
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextButton.icon(
                onPressed: () => _play(0.8, r.pair.a),
                icon: const Icon(Icons.volume_up),
                label: Text(r.pair.a),
              ),
              TextButton.icon(
                onPressed: () => _play(0.8, r.pair.b),
                icon: const Icon(Icons.volume_up),
                label: Text(r.pair.b),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ValueListenableBuilder<bool>(
            valueListenable: AppScope.read(context).ear.listening,
            builder: (_, on, _) => OutlinedButton.icon(
              key: const Key('pairs-say'),
              onPressed: _say,
              icon: Icon(on ? Icons.stop : Icons.mic),
              label: Text(
                on
                    ? 'Đang nghe bạn nói...'
                    : 'Nói "${r.target}" để lấy thêm 5 điểm',
              ),
            ),
          ),
          if (said != null) ...[
            const SizedBox(height: 6),
            Text(
              said >= 100
                  ? 'Phát âm chuẩn! ${_bonus ? '+5 điểm' : ''}'
                  : 'Máy nghe chưa ra "${r.target}". Thử lại nhé.',
              key: const Key('pairs-said'),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: said >= 100 ? good : warn,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          const SizedBox(height: 10),
          _Feedback(
            ok: chose == r.saysB,
            points: _points,
            detail: 'Từ được đọc: ${r.target} (${r.targetVi})',
            onNext: _nextRound,
          ),
        ] else
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              'Người Việt hay nhầm hai âm này. Nghe kỹ phần cuối và độ dài của nguyên âm.',
              textAlign: TextAlign.center,
              style: TextStyle(color: cs.onSurfaceVariant),
            ),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Ghép từ nhanh

class _MatchGame extends StatefulWidget {
  const _MatchGame({required this.host});
  final GameHost host;

  @override
  State<_MatchGame> createState() => _MatchGameState();
}

class _MatchGameState extends State<_MatchGame> {
  late final List<MatchItem> _items;
  List<MatchItem> _board = [];
  List<int> _viOrder = [];
  final _done = <int>{};
  final _used = <String>{};
  int? _en;
  int? _wrongVi;
  int _left = matchSeconds;
  Timer? _timer;
  int _boards = 0;

  @override
  void initState() {
    super.initState();
    final app = AppScope.read(context);
    _items = matchItems(app.progress, app.lessons);
    _newBoard();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _tick() {
    if (!mounted) return;
    setState(() => _left--);
    if (_left <= 0) {
      _timer?.cancel();
      widget.host.end();
    }
  }

  void _newBoard() {
    _board = matchBoard(_items, widget.host.random, avoid: _used);
    _used.addAll(_board.map((b) => b.en));
    if (_used.length >= _items.length) _used.clear();
    _viOrder = List<int>.generate(_board.length, (i) => i)
      ..shuffle(widget.host.random);
    _done.clear();
    _en = null;
    _wrongVi = null;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _tapEn(int i) {
    if (_done.contains(i)) return;
    Haptics.tap();
    AppScope.read(context).voice.speak(_board[i].en, speed: 1.0);
    setState(() {
      _en = i;
      _wrongVi = null;
    });
  }

  void _tapVi(int i) {
    final en = _en;
    if (en == null || _done.contains(i)) return;
    final ok = en == i;
    widget.host.answered(ok);
    setState(() {
      if (ok) {
        _done.add(i);
        _en = null;
        _wrongVi = null;
      } else {
        _wrongVi = i;
        _left = math.max(1, _left - matchPenalty);
      }
    });
    if (ok && _done.length == _board.length) {
      _boards++;
      Future<void>.delayed(const Duration(milliseconds: 350), () {
        if (!mounted || _left <= 0) return;
        setState(() {
          _left += matchClearBonus;
          _newBoard();
        });
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final frac = (_left / matchSeconds).clamp(0.0, 1.0);
    final hurry = _left <= 10;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.timer, color: hurry ? bad : cs.primary),
              const SizedBox(width: 6),
              Text(
                '$_left giây',
                key: const Key('match-time'),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: hurry ? bad : null,
                ),
              ),
              const Spacer(),
              Text('Bảng ${_boards + 1}'),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: frac,
              minHeight: 8,
              color: hurry ? bad : null,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Chạm một từ tiếng Anh, rồi chạm nghĩa của nó. Sai bị trừ $matchPenalty giây, xong bảng được cộng $matchClearBonus giây.',
            style: TextStyle(color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    children: [
                      for (var i = 0; i < _board.length; i++)
                        _MatchTile(
                          key: Key('match-en-$i'),
                          text: _board[i].en,
                          done: _done.contains(i),
                          selected: _en == i,
                          wrong: false,
                          onTap: () => _tapEn(i),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    children: [
                      for (final i in _viOrder)
                        _MatchTile(
                          key: Key('match-vi-$i'),
                          text: _board[i].vi,
                          done: _done.contains(i),
                          selected: false,
                          wrong: _wrongVi == i,
                          onTap: () => _tapVi(i),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MatchTile extends StatelessWidget {
  const _MatchTile({
    super.key,
    required this.text,
    required this.done,
    required this.selected,
    required this.wrong,
    required this.onTap,
  });
  final String text;
  final bool done;
  final bool selected;
  final bool wrong;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final color = done
        ? good
        : wrong
        ? bad
        : selected
        ? cs.primary
        : cs.outlineVariant;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AnimatedOpacity(
        opacity: done ? 0.25 : 1,
        duration: const Duration(milliseconds: 250),
        child: AnimatedScale(
          scale: selected ? 1.04 : 1,
          duration: const Duration(milliseconds: 160),
          child: Material(
            color: selected
                ? cs.primaryContainer
                : wrong
                ? bad.withValues(alpha: 0.12)
                : cs.surfaceContainerHighest.withValues(alpha: 0.5),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: color, width: 1.5),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: done ? null : onTap,
              child: Container(
                height: 58,
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  text,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
