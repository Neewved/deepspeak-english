import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:deepspeak/app_state.dart';
import 'package:deepspeak/logic/insights.dart';
import 'package:deepspeak/logic/srs.dart';
import 'package:deepspeak/logic/text_tools.dart';
import 'package:deepspeak/logic/xp.dart';
import 'package:deepspeak/main.dart';
import 'package:deepspeak/models/lesson.dart';
import 'package:deepspeak/models/progress.dart';
import 'package:deepspeak/screens/progress_screen.dart';
import 'package:deepspeak/screens/self_check_screen.dart';
import 'package:deepspeak/screens/word_book_screen.dart';
import 'package:deepspeak/services/meanings.dart';
import 'package:deepspeak/ui/word_lookup.dart';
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

AppState _state() =>
    AppState(voice: FakeVoice(), ear: FakeEar(), lessons: _lessons());

SrsCard _card(String id, {String back = 'go', String front = 'đi'}) =>
    SrsCard(id: id, kind: 'vocab', front: front, back: back);

Widget _wrap(AppState s, Widget child) => AppScope(
  state: s,
  child: MaterialApp(home: child),
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('levels', () {
    test('XP thresholds rise level by level', () {
      expect(xpForLevel(1), 0);
      expect(xpForLevel(2), 100);
      expect(xpForLevel(3), 300);
      expect(levelFor(0).level, 1);
      expect(levelFor(99).level, 1);
      expect(levelFor(100).level, 2);
      expect(levelFor(299).level, 2);
      expect(levelFor(300).level, 3);
      for (var xp = 0; xp < 20000; xp += 37) {
        final l = levelFor(xp);
        expect(xp, greaterThanOrEqualTo(l.floor));
        expect(xp, lessThan(l.ceiling));
        expect(l.progress, inInclusiveRange(0, 1));
      }
      expect(levelFor(150).toNext, 150);
      expect(levelFor(0).title, 'Người mới bắt đầu');
    });

    test('better results earn more XP', () {
      expect(Xp.forEntry('read', 0, 0), 5);
      expect(Xp.forEntry('read', 100, 0), 15);
      expect(Xp.forEntry('talk', 0, 150), 15);
      expect(Xp.review(Grade.easy.index), 4);
    });
  });

  group('memory', () {
    test('strength fades from 90% on the due day', () {
      final now = DateTime(2026, 12, 14, 12);
      final c = _card('a');
      expect(c.stage, MemoryStage.fresh);
      expect(c.strength(now), 0);
      review(c, Grade.good, now);
      review(c, Grade.good, now);
      expect(c.intervalDays, 3);
      expect(c.strength(now), 1);
      expect(c.strength(now.add(const Duration(days: 3))), closeTo(0.9, 0.01));
      expect(c.strength(now.add(const Duration(days: 6))), closeTo(0.81, 0.01));
      expect(c.stage, MemoryStage.known);
      expect(c.log.length, 2);
    });

    test('stages follow the review interval', () {
      final c = _card('a')..lastReviewed = DateTime(2026);
      c.intervalDays = 1;
      expect(c.stage, MemoryStage.learning);
      c.intervalDays = 10;
      expect(c.stage, MemoryStage.known);
      c.intervalDays = 40;
      expect(c.stage, MemoryStage.mastered);
      c.lapses = 2;
      expect(c.leech, isTrue);
    });

    test('card history survives a save, and old cards get a review time', () {
      final now = DateTime(2026, 12, 14, 9);
      final c = _card('w:go');
      review(c, Grade.good, now);
      c.note(logSelfRemembered, now);
      final back = SrsCard.fromJson(c.toJson());
      expect(back.log.length, 2);
      expect(back.log.last.$2, logSelfRemembered);
      expect(back.lastReviewed, now);
      expect(back.group, 'word');

      final old = c.toJson()
        ..remove('last')
        ..remove('log')
        ..remove('created');
      final legacy = SrsCard.fromJson(old);
      expect(legacy.lastReviewed, isNotNull);
      expect(legacy.stage, isNot(MemoryStage.fresh));
    });
  });

  group('app state', () {
    test('practice time counts per skill and hour, and earns XP', () {
      final s = _state();
      s.addSeconds(150, skill: Skill.pron);
      s.addSeconds(30, skill: Skill.listen);
      final p = s.progress;
      final now = DateTime.now();
      expect(p.skillOn(now, Skill.pron), 150);
      expect(p.skillOn(now, Skill.listen), 30);
      expect(p.hourSeconds[now.hour], 180);
      // 180 seconds is three full minutes.
      expect(p.xpOn(now), 3 * Xp.perMinute);
      final totals = skillTotals(p, now, now);
      expect(totals[Skill.pron], 150);
    });

    test('self-assessment moves cards and counts answers', () {
      final s = _state();
      final c = _card('v:x');
      s.progress.cards[c.id] = c;
      s.selfAssess(c, remembered: true);
      expect(c.reps, 1);
      expect(c.log.last.$2, logSelfRemembered);
      // Not due any more: a second "remembered" doesn't stretch the interval.
      final interval = c.intervalDays;
      s.selfAssess(c, remembered: true);
      expect(c.intervalDays, interval);
      s.selfAssess(c, remembered: false);
      expect(c.reps, 0);
      expect(c.lapses, 1);
      expect(c.log.last.$2, logSelfForgot);
      expect(s.progress.answers, 3);
      expect(s.progress.totalXp, greaterThan(0));
    });

    test('a level-up is announced', () {
      final s = _state();
      int? seen;
      s.levelUp.addListener(() => seen ??= s.levelUp.value);
      for (var i = 0; i < 10; i++) {
        s.record(
          ScoreEntry(
            time: DateTime.now(),
            kind: 'read',
            lessonId: 'l1',
            value: 100,
          ),
        );
      }
      expect(s.progress.totalXp, 150);
      expect(seen, 2);
    });

    test('progress from before XP gets credit when loaded', () {
      final old = Progress()
        ..dailySeconds[dayKey(DateTime(2026, 12, 1))] = 600
        ..history.add(
          ScoreEntry(
            time: DateTime(2026, 12, 1),
            kind: 'dict',
            lessonId: 'l1',
            value: 80,
          ),
        );
      final j = old.toJson()
        ..remove('xp')
        ..remove('skills');
      final p = Progress.fromJson(jsonDecode(jsonEncode(j)));
      expect(p.totalXp, 10 * Xp.perMinute + 13);
      // Time from before skills were counted shows as listening.
      final t = skillTotals(p, DateTime(2026, 12, 1), DateTime(2026, 12, 1));
      expect(t[Skill.listen], 600);
    });

    test('longest streak and badges', () {
      final p = Progress();
      for (final d in [1, 2, 3, 4, 7, 8]) {
        p.dailySeconds[dayKey(DateTime(2026, 11, d))] = 120;
      }
      expect(p.longestStreak, 4);
      expect(p.studyDays, 6);
      final b = badges(p, DateTime(2026, 12, 14));
      expect(b.firstWhere((x) => x.title == 'Khởi động').earned, isTrue);
      expect(
        b.firstWhere((x) => x.title == 'Một tuần đều đặn').earned,
        isFalse,
      );
      expect(skillLevels(p, DateTime(2026, 12, 14)).length, 6);
    });

    test('sentences are saved with their Vietnamese meaning', () {
      final s = _state()
        ..meanings = Meanings({
          Meanings.key('I like coffee.'): 'Tôi thích cà phê.',
        });
      expect(s.addSentenceCard('I like coffee.'), isTrue);
      expect(s.addSentenceCard('I like coffee.'), isFalse);
      expect(s.addSentenceCard('No meaning here.'), isFalse);
      final c = s.progress.cards.values.single;
      expect(c.front, 'Tôi thích cà phê.');
      expect(c.group, 'sentence');
      expect(s.hasSentenceCard('I like coffee.'), isTrue);
    });

    test('the tapped word finds its sentence', () {
      const t = 'He went home. Then he slept! Done';
      expect(sentenceAround(t, 3), 'He went home.');
      expect(sentenceAround(t, 20), 'Then he slept!');
      expect(sentenceAround(t, 31), 'Done');
    });

    test('a check picks the weakest cards first', () {
      final now = DateTime(2026, 12, 14);
      final strong = _card('a')
        ..lastReviewed = now
        ..intervalDays = 30;
      final weak = _card('b')
        ..lastReviewed = now.subtract(const Duration(days: 9))
        ..intervalDays = 1;
      final fresh = _card('c');
      final pick = pickForCheck(
        [strong, weak, fresh],
        CheckPool.fading,
        2,
        now,
        random: math.Random(1),
      );
      expect(pick.map((c) => c.id).toSet(), {'b', 'c'});
      final leech = pickForCheck(
        [strong, weak..lapses = 2],
        CheckPool.leech,
        5,
        now,
      );
      expect(leech.single.id, 'b');
    });
  });

  group('screens', () {
    AppState withCards() {
      final s = _state();
      final now = DateTime.now();
      final a = _card('w:go', back: 'go', front: 'đi');
      final b = _card(
        'v:l1:look forward to',
        back: 'look forward to',
        front: 'mong chờ',
      );
      final c = _card('p:through', back: 'through', front: 'through')
        ..lastReviewed = now.subtract(const Duration(days: 20))
        ..intervalDays = 25;
      review(a, Grade.again, now);
      a.lapses = 2;
      for (final x in [a, b, c]) {
        s.progress.cards[x.id] = x;
      }
      s.addSeconds(600, skill: Skill.speak);
      return s;
    }

    testWidgets('progress tabs show level, time and vocabulary', (t) async {
      t.view.physicalSize = const Size(1080, 2340);
      t.view.devicePixelRatio = 2.6;
      addTearDown(t.view.reset);
      final s = withCards();
      await t.pumpWidget(_wrap(s, const ProgressScreen()));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('level-title')), findsOneWidget);
      expect(find.text('Bản đồ kỹ năng'), findsOneWidget);

      await t.tap(find.widgetWithText(Tab, 'Thời gian'));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('time-total')), findsOneWidget);
      expect(
        (t.widget(find.byKey(const Key('time-total'))) as Text).data,
        '10 phút',
      );
      await t.tap(find.text('30 ngày'));
      await t.pumpAndSettle();
      await t.tap(find.text('12 tháng'));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(
        find.text('Lịch học'),
        300,
        scrollable: find
            .descendant(
              of: find.byKey(const PageStorageKey('time')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text('Lịch học'), findsOneWidget);

      await t.tap(find.widgetWithText(Tab, 'Từ vựng'));
      await t.pumpAndSettle();
      expect(find.text('3 mục đã học'), findsOneWidget);
      await t.tap(find.widgetWithText(Tab, 'Kỹ năng'));
      await t.pumpAndSettle();
      expect(find.text('Tốc độ đọc thành tiếng'), findsOneWidget);
    });

    testWidgets('word book filters, searches and self-assesses', (t) async {
      final s = withCards();
      await t.pumpWidget(_wrap(s, const WordBookScreen()));
      await t.pumpAndSettle();
      expect(find.text('3 mục trong sổ'), findsOneWidget);
      expect(find.text('look forward to'), findsOneWidget);

      await t.tap(find.text('Hay quên 1'));
      await t.pumpAndSettle();
      expect(find.text('look forward to'), findsNothing);
      expect(find.text('go'), findsOneWidget);

      await t.tap(find.text('Tất cả 3'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'mong');
      await t.pumpAndSettle();
      expect(find.text('look forward to'), findsOneWidget);
      expect(find.text('go'), findsNothing);

      await t.tap(find.text('look forward to'));
      await t.pumpAndSettle();
      expect(find.text('Bạn còn nhớ mục này không?'), findsOneWidget);
      await t.tap(find.text('Đã nhớ').last);
      await t.pumpAndSettle();
      final card = s.progress.cards['v:l1:look forward to']!;
      expect(card.log.last.$2, logSelfRemembered);
      expect(card.stage, MemoryStage.learning);
    });

    testWidgets('self check runs to a result', (t) async {
      final s = withCards();
      await t.pumpWidget(_wrap(s, SelfCheckScreen(random: math.Random(3))));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('self-check-start')));
      await t.pumpAndSettle();
      for (var i = 0; i < 3; i++) {
        await t.tap(find.byKey(const Key('self-check-reveal')));
        await t.pumpAndSettle();
        await t.tap(
          find.byKey(
            Key(i == 0 ? 'self-check-forgot' : 'self-check-remembered'),
          ),
        );
        await t.pumpAndSettle();
      }
      expect(find.text('Bạn nhớ 2 trên 3 mục'), findsOneWidget);
      expect(s.progress.entries('self').single.value, closeTo(66.7, 0.1));
      expect(s.progress.answers, 3);
    });

    testWidgets('level-up shows a banner that takes no taps', (t) async {
      final s = _state();
      await t.pumpWidget(
        AppScope(
          state: s,
          child: const MaterialApp(home: Shell()),
        ),
      );
      await t.pumpAndSettle();
      s.progress.addXp(95);
      s.addSeconds(180, skill: Skill.listen);
      await t.pump(const Duration(milliseconds: 600));
      expect(find.text('Lên cấp 2!'), findsOneWidget);
      await t.pumpAndSettle();
      expect(find.text('Lên cấp 2!'), findsNothing);
    });
  });
}
