import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:deepspeak/app_state.dart';
import 'package:deepspeak/logic/games.dart';
import 'package:deepspeak/logic/insights.dart';
import 'package:deepspeak/logic/quests.dart';
import 'package:deepspeak/logic/srs.dart';
import 'package:deepspeak/logic/text_tools.dart';
import 'package:deepspeak/models/lesson.dart';
import 'package:deepspeak/models/progress.dart';
import 'package:deepspeak/screens/games_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

List<Lesson> _lessons() {
  final raw = jsonDecode(
    File('assets/lessons.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  return [
    for (final l in (raw['lessons'] as List).cast<Map<String, dynamic>>())
      Lesson.fromJson(l),
  ];
}

AppState _state({FakeEar? ear}) =>
    AppState(voice: FakeVoice(), ear: ear ?? FakeEar(), lessons: _lessons());

Future<void> _pumpGame(WidgetTester t, AppState s, String game) async {
  t.view.physicalSize = const Size(1080, 2400);
  t.view.devicePixelRatio = 2.6;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    AppScope(
      state: s,
      child: MaterialApp(home: GamePlayScreen(game: game, seed: 7)),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

String _lastSpoken(AppState s) => (s.voice as FakeVoice).spoken.last;

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('game logic', () {
    test('points grow with the combo and hearts end the play', () {
      final g = GameSession();
      expect(g.answer(true), 10);
      expect(g.answer(true), 12);
      expect(g.answer(true), 14);
      expect(g.answer(false), 0);
      expect(g.combo, 0);
      expect(g.bestCombo, 3);
      expect(g.hearts, 2);
      expect(g.answer(true), 10);
      expect(GameSession.pointsFor(30), 30);
      g
        ..answer(false)
        ..answer(false);
      expect(g.over, isTrue);
      expect(g.score, 46);
      expect(g.accuracy, closeTo(4 * 100 / 7, 0.01));
    });

    test('a play ends after its rounds; the timed game never runs out', () {
      final g = GameSession(rounds: 3);
      for (var i = 0; i < 3; i++) {
        g.answer(true);
      }
      expect(g.over, isTrue);
      final m = GameSession(rounds: 1 << 30, hearts: null);
      for (var i = 0; i < 10; i++) {
        m.answer(false);
      }
      expect(m.over, isFalse);
      expect(gameXp(0), 2);
      expect(gameXp(155), 16);
      expect(gameXp(1000), 40);
    });

    test('sentences are short, without quotes, each once', () {
      final s = gameSentences(_lessons());
      expect(s.length, greaterThan(150));
      for (final x in s) {
        final n = x.split(' ').length;
        expect(n, inInclusiveRange(4, 10));
        expect(x.contains('"'), isFalse);
      }
      expect(s.toSet().length, s.length);
    });

    test('word tiles are shuffled and checked by word', () {
      final r = math.Random(1);
      final o = orderRound('She hears the same words again and again.', r);
      expect(o.tokens.length, 8);
      expect(o.shuffled.toSet().length, 8);
      expect(o.shuffled, isNot(List.generate(8, (i) => i)));
      expect(o.isRight(List.generate(8, (i) => i)), isTrue);
      // "again" twice: either one fits in either place.
      expect(o.isRight([0, 1, 2, 3, 4, 7, 6, 5]), isTrue);
      expect(o.isRight([1, 0, 2, 3, 4, 5, 6, 7]), isFalse);
      expect(o.fits([], 0), isTrue);
      expect(o.fits([], 1), isFalse);
      expect(o.fits([0, 1, 2, 3, 4], 7), isTrue);
    });

    test('near sentences sound close and are never the same', () {
      const s = 'She does not study grammar.';
      final near = nearSentences(s);
      expect(near, contains('He does not study grammar.'));
      expect(near, contains('She does now study grammar.'));
      final key = normalizeWords(s).join(' ');
      for (final n in near) {
        expect(normalizeWords(n).join(' '), isNot(key));
      }
      // No homophones: "their" never becomes "there".
      expect(
        nearSentences('They learn with their ears.')
            .any((x) => x.contains('there')),
        isFalse,
      );
      // No made-up -s forms of short function words.
      expect(
        nearSentences('Most people learn with their eyes.')
            .any((x) => x.contains('Mosts') || x.contains('withs')),
        isFalse,
      );
    });

    test('every sentence makes a round of three different options', () {
      final r = math.Random(5);
      for (final s in gameSentences(_lessons())) {
        final p = pickRound(s, r);
        expect(p, isNotNull, reason: s);
        expect(p!.options.length, 3);
        expect(p.options.toSet().length, 3);
        expect(p.options[p.rightIndex], p.answer);
      }
    });

    test('minimal pairs are real pairs and rounds cover them', () {
      expect(minimalPairs.length, greaterThanOrEqualTo(60));
      for (final p in minimalPairs) {
        expect(p.a, isNot(p.b));
        expect(p.aVi, isNotEmpty);
        expect(p.bVi, isNotEmpty);
        expect(p.focus, isNotEmpty);
      }
      final rounds = pairRounds(math.Random(2));
      expect(rounds.length, 10);
      expect(rounds.map((r) => r.pair).toSet().length, 10);
      final r = rounds.first;
      expect(r.target, r.saysB ? r.pair.b : r.pair.a);
    });

    test('match words come from the word book first, without sentences', () {
      final p = Progress();
      p.cards['w:apple'] = SrsCard(
        id: 'w:apple',
        kind: 'vocab',
        front: 'quả táo',
        back: 'apple',
      );
      p.cards['s:x'] = SrsCard(
        id: 's:x',
        kind: 'vocab',
        front: 'một câu dài',
        back: 'This is a whole sentence here.',
      );
      final items = matchItems(p, _lessons());
      expect(items.first.en, 'apple');
      expect(items.any((i) => i.en.startsWith('This is a whole')), isFalse);
      expect(items.length, greaterThan(30));
      final board = matchBoard(items, math.Random(3));
      expect(board.length, 5);
      expect(board.map((b) => b.vi.toLowerCase()).toSet().length, 5);
      final next = matchBoard(
        items,
        math.Random(4),
        avoid: board.map((b) => b.en).toSet(),
      );
      expect(next.any((b) => board.any((x) => x.en == b.en)), isFalse);
    });
  });

  group('records and rewards', () {
    test('a finished play keeps the record, the count and gives XP', () {
      final s = _state();
      final g = GameSession();
      for (var i = 0; i < 10; i++) {
        g.answer(true);
      }
      final r = s.finishGame(GameId.order, g);
      expect(r.score, g.score);
      expect(r.newRecord, isFalse); // the first play is not "beating" one
      expect(r.xp, gameXp(g.score));
      expect(s.progress.gameBest[GameId.order], g.score);
      expect(s.progress.gamePlays[GameId.order], 1);
      final now = DateTime.now();
      expect(s.progress.count(now, QuestMetric.games), 1);
      expect(s.progress.count(now, QuestMetric.good), 1);
      expect(s.progress.xpOn(now), r.xp);

      final low = GameSession()..answer(true);
      final r2 = s.finishGame(GameId.order, low);
      expect(r2.newRecord, isFalse);
      expect(r2.best, g.score);

      final high = GameSession(rounds: 20);
      for (var i = 0; i < 20; i++) {
        high.answer(true);
      }
      final r3 = s.finishGame(GameId.order, high);
      expect(r3.newRecord, isTrue);
      expect(r3.xp, gameXp(high.score) + recordBonusXp);
      expect(s.progress.gamePlays[GameId.order], 3);
    });

    test('game records survive saving', () {
      final p = Progress()
        ..gameBest = {GameId.pick: 120}
        ..gamePlays = {GameId.pick: 4, GameId.match: 1};
      final back = Progress.fromJson(
        jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>,
      );
      expect(back.gameBest, {GameId.pick: 120});
      expect(back.totalGamePlays, 5);
    });

    test('game awards and the game quest', () {
      final p = Progress()
        ..gameBest = {GameId.order: 310}
        ..gamePlays = {
          GameId.order: 10,
          GameId.pick: 10,
          GameId.pairs: 5,
          GameId.match: 5,
        };
      final b = badges(p, DateTime(2026, 12, 14));
      expect(b.firstWhere((x) => x.title == 'Kỷ lục gia').earned, isTrue);
      expect(b.firstWhere((x) => x.title == 'Game thủ').earned, isTrue);
      expect(b.firstWhere((x) => x.title == 'Ham chơi ham học').earned, isTrue);
      // Some day within a month offers the game quest.
      final days = [
        for (var d = 1; d <= 30; d++)
          dailyQuests(Progress(), DateTime(2026, 11, d)),
      ];
      expect(days.any((q) => q.any((x) => x.id == 'games')), isTrue);
      final reset = _state()..progress.gameBest = {GameId.order: 5};
      reset.resetAll();
      expect(reset.progress.gameBest, isEmpty);
      expect(dayKey(DateTime(2026, 1, 2)), '2026-01-02');
    });
  });

  group('game screens', () {
    testWidgets('hub lists four games with their records', (t) async {
      final s = _state()
        ..progress.gameBest = {GameId.pick: 88}
        ..progress.gamePlays = {GameId.pick: 2};
      await t.pumpWidget(
        AppScope(
          state: s,
          child: const MaterialApp(home: GamesScreen()),
        ),
      );
      await t.pumpAndSettle();
      for (final g in GameId.all) {
        expect(find.byKey(Key('game-$g')), findsOneWidget);
      }
      expect(find.textContaining('Kỷ lục 88'), findsOneWidget);
      await _tap(t, find.byKey(const Key('game-order')));
      expect(find.byKey(const Key('order-play')), findsOneWidget);
    });

    testWidgets('Xếp câu: ten right rounds, then the result', (t) async {
      final s = _state();
      await _pumpGame(t, s, GameId.order);
      for (var round = 0; round < 10; round++) {
        expect(find.byKey(const Key('game-feedback')), findsNothing);
        var i = 0;
        while (find.byKey(Key('order-tok-$i')).evaluate().isNotEmpty) {
          await _tap(t, find.byKey(Key('order-tok-$i')));
          i++;
          if (find.byKey(const Key('game-feedback')).evaluate().isNotEmpty) {
            break;
          }
        }
        expect(find.text('Chính xác!'), findsOneWidget);
        await _tap(t, find.byKey(const Key('game-next')));
      }
      expect(find.byKey(const Key('game-result')), findsOneWidget);
      expect(s.progress.gamePlays[GameId.order], 1);
      expect(s.progress.gameBest[GameId.order], greaterThan(100));
      expect(find.text('Lượt đầu tiên!'), findsOneWidget);
      await _tap(t, find.byKey(const Key('game-again')));
      expect(find.byKey(const Key('order-play')), findsOneWidget);
    });

    testWidgets('Xếp câu: two wrong tiles lose the round', (t) async {
      final s = _state();
      await _pumpGame(t, s, GameId.order);
      // Tile 1 never fits first; tapping it twice is two slips.
      await _tap(t, find.byKey(const Key('order-tok-1')));
      expect(find.byKey(const Key('game-feedback')), findsNothing);
      await _tap(t, find.byKey(const Key('order-tok-1')));
      expect(find.text('Chưa đúng'), findsOneWidget);
    });

    testWidgets('Nghe chọn đúng: three wrong answers end it', (t) async {
      final s = _state();
      await _pumpGame(t, s, GameId.pick);
      // One right answer first.
      await _tap(t, find.text(_lastSpoken(s)));
      expect(find.text('Chính xác!'), findsOneWidget);
      await _tap(t, find.byKey(const Key('game-next')));
      for (var k = 0; k < 3; k++) {
        final answer = _lastSpoken(s);
        for (var i = 0; i < 3; i++) {
          final opt = find.byKey(Key('pick-opt-$i'));
          final text = t
              .widgetList<Text>(
                find.descendant(of: opt, matching: find.byType(Text)),
              )
              .first
              .data;
          if (text != answer) {
            await _tap(t, opt);
            break;
          }
        }
        expect(find.text('Chưa đúng'), findsOneWidget);
        await _tap(t, find.byKey(const Key('game-next')));
      }
      expect(find.byKey(const Key('game-result')), findsOneWidget);
      expect(s.progress.gameBest[GameId.pick], 10);
    });

    testWidgets('Cặp âm: pick by ear, then say the word for 5 more', (t) async {
      String target = '';
      final s = _state(ear: FakeEar(answer: () => target));
      await _pumpGame(t, s, GameId.pairs);
      target = _lastSpoken(s);
      await _tap(t, find.text(target).first);
      expect(find.text('Chính xác!'), findsOneWidget);
      await _tap(t, find.byKey(const Key('pairs-say')));
      expect(find.textContaining('Phát âm chuẩn'), findsOneWidget);
      expect(find.text('15'), findsOneWidget); // 10 + 5 bonus
    });

    testWidgets('Ghép từ nhanh: match a board, then time runs out', (t) async {
      final s = _state();
      await _pumpGame(t, s, GameId.match);
      expect(find.text('$matchSeconds giây'), findsOneWidget);
      int left() => int.parse(
        t.widget<Text>(find.byKey(const Key('match-time'))).data!.split(' ')[0],
      );
      // A wrong match costs time.
      await _tap(t, find.byKey(const Key('match-en-0')));
      final before = left();
      await t.tap(find.byKey(const Key('match-vi-1')));
      await t.pump();
      expect(left(), before - matchPenalty);
      for (var i = 0; i < 5; i++) {
        await _tap(t, find.byKey(Key('match-en-$i')));
        await _tap(t, find.byKey(Key('match-vi-$i')));
      }
      await t.pump(const Duration(milliseconds: 400));
      await t.pumpAndSettle();
      expect(find.text('Bảng 2'), findsOneWidget);
      await t.pump(const Duration(seconds: 70));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('game-result')), findsOneWidget);
      expect(s.progress.gamePlays[GameId.match], 1);
      expect(s.progress.gameBest[GameId.match], greaterThan(50));
    });
  });
}
