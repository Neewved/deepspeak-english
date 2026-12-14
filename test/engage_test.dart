import 'dart:convert';
import 'dart:io';

import 'package:deepspeak/app_state.dart';
import 'package:deepspeak/logic/coach.dart';
import 'package:deepspeak/logic/quests.dart';
import 'package:deepspeak/logic/srs.dart';
import 'package:deepspeak/logic/text_tools.dart';
import 'package:deepspeak/main.dart';
import 'package:deepspeak/models/lesson.dart';
import 'package:deepspeak/models/progress.dart';
import 'package:deepspeak/screens/home_screen.dart';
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

AppState _state([Progress? p]) => AppState(
  voice: FakeVoice(),
  ear: FakeEar(),
  lessons: _lessons(),
  progress: p,
);

SrsCard _card(String id, {String back = 'go', String front = 'đi'}) =>
    SrsCard(id: id, kind: 'vocab', front: front, back: back);

DateTime _day(int d) => DateTime(2026, 12, d, 20);

/// Makes every quest of today done by filling its counter.
void _finishQuests(AppState s) {
  final now = DateTime.now();
  for (final q in s.todayQuests) {
    if (q.metric == QuestMetric.minutes) {
      s.progress.dailySeconds[dayKey(now)] = q.target * 60 + 30;
    } else if (q.metric != QuestMetric.xp) {
      s.progress.dayCounts.putIfAbsent(dayKey(now), () => {})[q.metric] =
          q.target;
    }
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('quests', () {
    test('three quests a day, the same all day, time first', () {
      final p = Progress();
      final a = dailyQuests(p, DateTime(2026, 12, 14, 8));
      final b = dailyQuests(p, DateTime(2026, 12, 14, 22));
      expect(a, hasLength(3));
      expect(a.map((q) => q.id), b.map((q) => q.id));
      expect(a.first.metric, QuestMetric.minutes);
      expect(a.map((q) => q.id).toSet(), hasLength(3));
      // Different days mix the practice and memory quests.
      final ids = {
        for (var d = 1; d <= 28; d++)
          ...dailyQuests(p, DateTime(2026, 11, d)).map((q) => q.id),
      };
      expect(ids.length, greaterThanOrEqualTo(6));
    });

    test('review quests only come once there are cards to review', () {
      final p = Progress();
      for (var d = 1; d <= 28; d++) {
        final ids = dailyQuests(p, DateTime(2026, 11, d)).map((q) => q.id);
        expect(ids, isNot(contains('answers')));
        expect(ids, isNot(contains('combo')));
      }
    });

    test('practice is counted for quests', () {
      final s = _state();
      for (var i = 0; i < 6; i++) {
        s.progress.cards['c$i'] = _card('c$i', back: 'w$i');
      }
      s.record(
        ScoreEntry(
          time: DateTime.now(),
          kind: 'read',
          lessonId: 'x',
          value: 90,
        ),
      );
      s.record(
        ScoreEntry(
          time: DateTime.now(),
          kind: 'dict',
          lessonId: 'x',
          value: 50,
        ),
      );
      s.recordListen(s.lessons.first);
      s.noteLookup('city');
      for (final c in s.progress.cards.values.take(3)) {
        s.grade(c, Grade.good);
      }
      final now = DateTime.now();
      final p = s.progress;
      expect(p.count(now, QuestMetric.speak), 1);
      expect(p.count(now, QuestMetric.dict), 1);
      expect(p.count(now, QuestMetric.good), 1);
      expect(p.count(now, QuestMetric.listens), 1);
      expect(p.count(now, QuestMetric.lookups), 1);
      expect(p.count(now, QuestMetric.answers), 3);
      expect(p.count(now, QuestMetric.remembered), 3);
      expect(p.count(now, QuestMetric.combo), 3);
    });

    test('a quest pays once, only when done; the chest needs all three', () {
      final s = _state();
      final quests = s.todayQuests;
      expect(s.claimQuest(quests.first), isFalse);
      _finishQuests(s);
      final xp = s.progress.totalXp;
      expect(s.claimQuest(quests.first), isTrue);
      expect(s.progress.totalXp, xp + quests.first.reward);
      expect(s.claimQuest(quests.first), isFalse);
      expect(s.chestReady, isFalse);
      expect(s.openChest(), isNull);
      for (final q in quests.skip(1)) {
        expect(s.claimQuest(q), isTrue);
      }
      expect(s.chestReady, isTrue);
      final before = s.progress.totalXp;
      final r = s.openChest()!;
      expect(r.xp, inInclusiveRange(20, 50));
      expect(s.progress.totalXp, before + r.xp);
      expect(s.chestOpened, isTrue);
      expect(s.openChest(), isNull);
    });

    test('quests, chest and shields survive a save', () {
      final p = Progress()
        ..freezes = 2
        ..frozenDays = {'2026-12-10'}
        ..freezeAwardedAt = 7
        ..chests = {'2026-12-13'}
        ..claimedQuests = {
          '2026-12-13': {'time'},
        }
        ..seenAwards = {'Khởi động'};
      p.bump('answers', 4, _day(13));
      final q = Progress.fromJson(jsonDecode(jsonEncode(p.toJson())));
      expect(q.freezes, 2);
      expect(q.frozenDays, {'2026-12-10'});
      expect(q.freezeAwardedAt, 7);
      expect(q.chests, {'2026-12-13'});
      expect(q.claimedQuests['2026-12-13'], {'time'});
      expect(q.count(_day(13), 'answers'), 4);
      expect(q.seenAwards, {'Khởi động'});
      expect(Progress.fromJson({}).seenAwards, isNull);
    });
  });

  group('combo', () {
    test('five right in a row earn a bonus; a miss starts over', () {
      final s = _state();
      final c = _card('a');
      var bonus = 0;
      for (var i = 0; i < 5; i++) {
        bonus += s.noteAnswer(true);
      }
      expect(s.combo, 5);
      expect(bonus, AppState.comboBonus);
      expect(s.noteAnswer(false), 0);
      expect(s.combo, 0);
      s.selfAssess(c, remembered: true);
      expect(s.combo, 1);
      expect(s.progress.count(DateTime.now(), QuestMetric.combo), 5);
    });
  });

  group('streak shields', () {
    Progress studied(List<int> days) {
      final p = Progress();
      for (final d in days) {
        p.dailySeconds[dayKey(_day(d))] = 600;
      }
      return p;
    }

    test('a shield covers one missed day and keeps the streak', () {
      final p = studied([10, 11, 12])..freezes = 1;
      final now = _day(14); // 13th missed, nothing yet today
      expect(p.streak(now), 0);
      expect(applyFreezes(p, now), 1);
      expect(p.freezes, 0);
      expect(p.frozenDays, {dayKey(_day(13))});
      expect(p.streak(now), 4);
    });

    test('too few shields for the gap: nothing is spent', () {
      final p = studied([10, 11])..freezes = 1;
      expect(applyFreezes(p, _day(14)), 0);
      expect(p.freezes, 1);
      expect(applyFreezes(studied([10, 11, 13]), _day(14)), 0);
    });

    test('every 7 days of streak gives a shield, at most two', () {
      final p = studied([for (var d = 1; d <= 21; d++) d]);
      expect(awardStreakFreeze(p, _day(6)), isFalse);
      expect(awardStreakFreeze(p, _day(7)), isTrue);
      expect(awardStreakFreeze(p, _day(8)), isFalse);
      expect(awardStreakFreeze(p, _day(14)), isTrue);
      expect(p.freezes, 2);
      expect(awardStreakFreeze(p, _day(21)), isFalse);
      expect(p.freezes, Progress.maxFreezes);
    });

    test('the app announces a kept streak', () {
      final now = DateTime.now();
      final p = Progress()..freezes = 1;
      for (var i = 2; i <= 4; i++) {
        p.dailySeconds[dayKey(DateTime(now.year, now.month, now.day - i))] =
            300;
      }
      final s = _state(p);
      final seen = <String>[];
      s.celebration.addListener(() {
        final c = s.celebration.value;
        if (c != null) seen.add(c.title);
      });
      s.checkStreak();
      expect(seen, contains('Chuỗi ngày được giữ'));
      expect(p.streak(now), 4);
    });
  });

  group('coach', () {
    test('fading words come first, then due cards and the goal', () {
      final now = DateTime(2026, 12, 14, 20);
      final p = Progress();
      for (var i = 0; i < 6; i++) {
        p.cards['w$i'] = _card('w$i', back: 'word$i')
          ..lastReviewed = now.subtract(const Duration(days: 30))
          ..intervalDays = 1;
      }
      final tips = coachTips(p, now, due: 6, planStep: 'Nghe bài chính');
      expect(tips.first.action, TipAction.rescue);
      expect(tips.first.title, 'Cứu 6 từ sắp quên');
      expect(tips.map((t) => t.action), contains(TipAction.plan));
      expect(tips.map((t) => t.action), contains(TipAction.review));
      expect(tips.map((t) => t.action), contains(TipAction.listen));
    });

    test('a fresh learner is told to start listening', () {
      final tips = coachTips(Progress(), DateTime(2026, 12, 14), due: 0);
      expect(tips.first.action, TipAction.listen);
    });

    test('the weakest skill gets a tip', () {
      final p = Progress();
      for (final (k, v) in [('read', 40.0), ('dict', 90.0), ('mini', 85.0)]) {
        p.history.add(
          ScoreEntry(time: _day(13), kind: k, lessonId: 'x', value: v),
        );
      }
      final tips = coachTips(p, _day(14), due: 0);
      expect(tips.map((t) => t.action), contains(TipAction.shadow));
    });

    test('facts tell the best hour, the week and the next level', () {
      final now = DateTime(2026, 12, 14, 20);
      final p = Progress();
      p.hourSeconds[21] = 3600;
      for (var i = 0; i < 14; i++) {
        final d = DateTime(now.year, now.month, now.day - i);
        p.dailySeconds[dayKey(d)] = i < 7 ? 1200 : 600;
        p.addXp(30, d);
      }
      final facts = coachFacts(p, now);
      expect(facts.any((f) => f.contains('21 giờ')), isTrue);
      expect(facts.any((f) => f.contains('nhiều hơn')), isTrue);
      expect(facts.any((f) => f.contains('lên cấp')), isTrue);
    });

    test('the word of the day stays the same all day', () {
      final p = Progress();
      expect(wordOfDay(p, _day(14)), isNull);
      for (var i = 0; i < 8; i++) {
        p.cards['w$i'] = _card('w$i', back: 'word$i');
      }
      p.cards['p:x'] = SrsCard(id: 'p:x', kind: 'pron', front: 'x', back: 'x');
      final a = wordOfDay(p, DateTime(2026, 12, 14, 7));
      final b = wordOfDay(p, DateTime(2026, 12, 14, 23));
      expect(a, isNotNull);
      expect(a!.id, b!.id);
      expect(a.kind, isNot('pron'));
    });
  });

  group('awards', () {
    test('only awards earned after the first check are celebrated', () {
      final now = DateTime.now();
      final p = Progress();
      for (var i = 0; i < 3; i++) {
        p.dailySeconds[dayKey(DateTime(now.year, now.month, now.day - i))] =
            300;
      }
      final s = _state(p);
      final seen = <String>[];
      s.celebration.addListener(() {
        final c = s.celebration.value;
        if (c != null) seen.add(c.title);
      });
      s.changed();
      expect(seen, isEmpty);
      expect(p.seenAwards, contains('Khởi động'));
      p.dailySeconds[dayKey(now)] = 3700;
      s.changed();
      expect(seen, contains('Huy hiệu mới: Giờ đầu tiên'));
      s.changed();
      expect(seen.where((t) => t.contains('Giờ đầu tiên')), hasLength(1));
    });
  });

  group('screens', () {
    testWidgets('home: claim the quests, then open the chest', (t) async {
      t.view.physicalSize = const Size(1080, 2400);
      t.view.devicePixelRatio = 2.6;
      addTearDown(t.view.reset);
      final s = _state();
      _finishQuests(s);
      await t.pumpWidget(
        AppScope(
          state: s,
          child: const MaterialApp(home: Shell()),
        ),
      );
      await t.pumpAndSettle();
      expect(find.byKey(const Key('quests-card')), findsOneWidget);
      expect(find.byKey(const Key('coach-card')), findsOneWidget);
      for (final q in s.todayQuests) {
        final b = find.byKey(Key('claim-${q.id}'));
        await t.ensureVisible(b);
        await t.tap(b);
        await t.pumpAndSettle();
        expect(q.claimed(s.progress, DateTime.now()), isTrue);
      }
      final open = find.byKey(const Key('open-chest'));
      await t.ensureVisible(open);
      await t.tap(open);
      await t.pump(const Duration(milliseconds: 500));
      expect(find.byKey(const Key('chest-dialog')), findsOneWidget);
      await t.pumpAndSettle();
      await t.tap(find.text('Tuyệt'));
      await t.pumpAndSettle();
      expect(s.chestOpened, isTrue);
      expect(find.textContaining('Đã mở hộp quà'), findsOneWidget);
    });

    testWidgets('home: the coach button opens the next step', (t) async {
      final s = _state();
      final now = DateTime.now();
      for (var i = 0; i < 6; i++) {
        s.progress.cards['w$i'] = _card('w$i', back: 'word$i')
          ..lastReviewed = now.subtract(const Duration(days: 30))
          ..intervalDays = 1;
      }
      await t.pumpWidget(
        AppScope(
          state: s,
          child: MaterialApp(home: HomeScreen(onOpenTab: (_) {})),
        ),
      );
      await t.pumpAndSettle();
      final go = find.byKey(const Key('coach-go'));
      await t.scrollUntilVisible(go, 200);
      await t.ensureVisible(go);
      await t.pumpAndSettle();
      expect(find.text('Cứu 6 từ sắp quên'), findsOneWidget);
      await t.tap(go);
      await t.pumpAndSettle();
      expect(find.text('Tự kiểm tra trí nhớ'), findsOneWidget);
    });

    testWidgets('home: the word of the day flips to its meaning', (t) async {
      final s = _state();
      s.progress.cards['w:city'] = _card(
        'w:city',
        back: 'city',
        front: 'thành phố',
      );
      await t.pumpWidget(
        AppScope(
          state: s,
          child: MaterialApp(home: HomeScreen(onOpenTab: (_) {})),
        ),
      );
      await t.pumpAndSettle();
      final card = find.byKey(const Key('word-of-day'));
      await t.scrollUntilVisible(card, 200);
      await t.pumpAndSettle();
      expect(find.text('city'), findsOneWidget);
      expect(find.text('thành phố'), findsNothing);
      await t.tap(find.text('city'));
      await t.pumpAndSettle();
      expect(find.text('thành phố'), findsOneWidget);
    });

    testWidgets('review: right answers build a combo', (t) async {
      final s = _state();
      for (var i = 0; i < 4; i++) {
        s.progress.cards['c$i'] = _card('c$i', back: 'w$i', front: 'n$i');
      }
      await t.pumpWidget(
        AppScope(
          state: s,
          child: const MaterialApp(home: Shell()),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Ôn tập').last);
      await t.pumpAndSettle();
      for (var i = 0; i < 3; i++) {
        await t.tap(find.text('Xem đáp án'));
        await t.pumpAndSettle();
        await t.tap(find.text('Được'));
        await t.pumpAndSettle();
      }
      expect(s.combo, 3);
      expect(find.text('Combo 3'), findsOneWidget);
    });
  });
}
