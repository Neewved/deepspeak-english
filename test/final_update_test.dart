import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:deepspeak/app_state.dart';
import 'package:deepspeak/logic/coach.dart';
import 'package:deepspeak/logic/games.dart';
import 'package:deepspeak/logic/quests.dart';
import 'package:deepspeak/logic/report.dart';
import 'package:deepspeak/logic/text_tools.dart';
import 'package:deepspeak/main.dart';
import 'package:deepspeak/models/lesson.dart';
import 'package:deepspeak/models/progress.dart';
import 'package:deepspeak/screens/games_screen.dart';
import 'package:deepspeak/screens/report_screen.dart';
import 'package:deepspeak/screens/settings_screen.dart';
import 'package:deepspeak/services/backup.dart';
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

void _tall(WidgetTester t) {
  t.view.physicalSize = const Size(1080, 2400);
  t.view.devicePixelRatio = 2.6;
  addTearDown(t.view.reset);
}

Future<void> _tap(WidgetTester t, Finder f) async {
  await _show(t, f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

/// Scrolls a lazy list until [f] is built and on screen.
Future<void> _show(WidgetTester t, Finder f) async {
  if (f.evaluate().isEmpty) {
    await t.scrollUntilVisible(
      f,
      300,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await t.ensureVisible(f);
  await t.pumpAndSettle();
}

/// A learner with some history: 3 study days, XP, cards and sounds.
Progress _used(DateTime now) {
  final p = Progress();
  for (var i = 0; i < 3; i++) {
    final d = DateTime(now.year, now.month, now.day - i);
    p.dailySeconds[dayKey(d)] = 900 + i * 300;
    p.addXp(40 + i * 10, d);
    p.bump(QuestMetric.answers, 5, d);
  }
  // The week before: less.
  final old = DateTime(now.year, now.month, now.day - 9);
  p.dailySeconds[dayKey(old)] = 600;
  p.addXp(20, old);
  for (var i = 0; i < 4; i++) {
    p.noteSound('l và r', i == 0);
  }
  for (var i = 0; i < 5; i++) {
    p.noteSound('i ngắn và i dài', true);
  }
  return p;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  tearDown(() {
    Backup.saver = (_, _, _) async => false;
    Backup.picker = () async => null;
  });

  group('backup', () {
    test('a backup brings back progress, settings and sounds', () {
      final now = DateTime(2026, 12, 13, 20);
      final p = _used(now)
        ..settings.dailyGoalMinutes = 45
        ..settings.accent = 'en-GB'
        ..gameBest['pairs'] = 120;
      final raw = Backup.encode(p, at: now);
      final r = Backup.decode(raw);
      expect(r.progress.totalXp, p.totalXp);
      expect(r.progress.studyDays, 4);
      expect(r.progress.settings.dailyGoalMinutes, 45);
      expect(r.progress.settings.accent, 'en-GB');
      expect(r.progress.gameBest['pairs'], 120);
      expect(r.progress.soundStats['l và r'], [1, 3]);
      expect(r.progress.lastBackup, now);
      expect(r.summary.days, 4);
      expect(r.summary.xp, p.totalXp);
      expect(Backup.fileName(now), 'deepspeak-sao-luu-2026-12-13.json');
    });

    test('other files are refused with a clear message', () {
      for (final raw in [
        'hello',
        '{"a":1}',
        '{"format":"deepspeak-backup","version":1}',
      ]) {
        expect(() => Backup.decode(raw), throwsA(isA<BackupProblem>()));
      }
      expect(
        () => Backup.decode(
          '{"format":"deepspeak-backup","version":99,"progress":{}}',
        ),
        throwsA(
          isA<BackupProblem>().having(
            (e) => e.message,
            'message',
            contains('mới hơn'),
          ),
        ),
      );
    });

    test('settings saved before 1.7 count as already onboarded', () {
      final s = Settings()..load({'goal': 20});
      expect(s.onboarded, isTrue);
      expect(Settings().onboarded, isFalse);
    });

    testWidgets('settings save a file and restore one after a yes', (t) async {
      _tall(t);
      final s = _state()..progress = _used(DateTime.now());
      String? savedName;
      Uint8List? savedBytes;
      Backup.saver = (name, bytes, mime) async {
        savedName = name;
        savedBytes = bytes;
        return true;
      };
      await t.pumpWidget(
        AppScope(
          state: s,
          child: const MaterialApp(home: SettingsScreen()),
        ),
      );
      await t.pumpAndSettle();
      await _show(t, find.byKey(const Key('backup-card')));
      expect(find.textContaining('Chưa sao lưu'), findsOneWidget);
      await _tap(t, find.byKey(const Key('backup-save')));
      expect(savedName, startsWith('deepspeak-sao-luu-'));
      expect(s.progress.lastBackup, isNotNull);
      expect(find.textContaining('Đã lưu'), findsWidgets);

      // Restore a different backup.
      final other = Progress()
        ..settings.dailyGoalMinutes = 60
        ..addXp(999);
      Backup.picker = () async => Backup.encode(other);
      await _tap(t, find.byKey(const Key('backup-restore')));
      expect(find.byKey(const Key('restore-dialog')), findsOneWidget);
      expect(find.textContaining('999 XP'), findsOneWidget);
      await _tap(t, find.byKey(const Key('restore-confirm')));
      expect(s.progress.totalXp, 999);
      expect(s.settings.dailyGoalMinutes, 60);
      expect(s.settings.onboarded, isTrue);
      expect(utf8.decode(savedBytes!), contains('deepspeak-backup'));
    });

    testWidgets('a wrong file leaves progress as it was', (t) async {
      _tall(t);
      final s = _state()..progress = _used(DateTime.now());
      final xp = s.progress.totalXp;
      Backup.picker = () async => 'not a backup';
      await t.pumpWidget(
        AppScope(
          state: s,
          child: const MaterialApp(home: SettingsScreen()),
        ),
      );
      await t.pumpAndSettle();
      await _tap(t, find.byKey(const Key('backup-restore')));
      expect(find.byKey(const Key('restore-dialog')), findsNothing);
      expect(find.textContaining('không phải bản sao lưu'), findsOneWidget);
      expect(s.progress.totalXp, xp);
    });
  });

  group('weak sounds', () {
    test('sounds are ranked weakest first, after 3 tries', () {
      final stats = {
        'a': [1, 3],
        'b': [9, 1],
        'c': [1, 1],
        'd': [2, 2],
      };
      final all = soundScores(stats);
      expect(all.map((s) => s.focus), ['a', 'd', 'b']);
      expect(all.first.accuracy, 25);
      expect(weakSounds(stats).map((s) => s.focus), ['a', 'd']);
    });

    test('practice rounds keep to the chosen sounds', () {
      final r = math.Random(3);
      final rounds = pairRounds(r, n: 10, focuses: {'l và r'});
      final lr = rounds.where((x) => x.pair.focus == 'l và r').length;
      expect(lr, greaterThanOrEqualTo(6));
      // A sound with one pair is topped up with others so rounds vary.
      final one = pairRounds(r, n: 10, focuses: {'v và w'});
      expect(one.map((x) => x.pair.a).toSet().length, greaterThanOrEqualTo(5));
      expect(one.any((x) => x.pair.focus == 'v và w'), isTrue);
    });

    testWidgets('pairs answers are counted per sound', (t) async {
      _tall(t);
      final s = _state();
      await t.pumpWidget(
        AppScope(
          state: s,
          child: const MaterialApp(
            home: GamePlayScreen(game: GameId.pairs, seed: 5),
          ),
        ),
      );
      await t.pumpAndSettle();
      await _tap(t, find.byKey(const Key('pairs-a')));
      final total = s.progress.soundStats.values.fold<int>(
        0,
        (a, b) => a + b[0] + b[1],
      );
      expect(total, 1);
    });

    testWidgets('the hub shows weak sounds and practises them', (t) async {
      _tall(t);
      final s = _state()..progress = _used(DateTime.now());
      await t.pumpWidget(
        AppScope(
          state: s,
          child: const MaterialApp(home: GamesScreen()),
        ),
      );
      await t.pumpAndSettle();
      expect(find.byKey(const Key('weak-sounds')), findsOneWidget);
      expect(find.text('l và r'), findsOneWidget);
      expect(find.textContaining('25%'), findsOneWidget);
      // The strong sound is not on the weak list.
      expect(find.text('i ngắn và i dài'), findsNothing);
      await _tap(t, find.byKey(const Key('practice-weak')));
      expect(find.byKey(const Key('pairs-a')), findsOneWidget);
    });

    test('the coach suggests the weak sound', () {
      final now = DateTime(2026, 12, 16, 10); // a Wednesday
      final p = _used(now);
      final tips = coachTips(p, now, due: 0);
      expect(tips.any((x) => x.action == TipAction.sounds), isTrue);
      expect(tips.any((x) => x.action == TipAction.report), isFalse);
    });
  });

  group('weekly report', () {
    test('this week is compared with the one before', () {
      final now = DateTime(2026, 12, 14, 21); // a Monday
      final p = _used(now);
      final r = WeeklyReport(p, now);
      expect(r.week.studyDays, 3);
      expect(r.week.minutes, (900 + 1200 + 1500) ~/ 60);
      expect(r.before.minutes, 10);
      expect(r.minutesChange, 500);
      expect(r.week.xp, 40 + 50 + 60);
      expect(r.week.answers, 15);
      expect(r.week.bestDay, DateTime(2026, 12, 12));
      expect(r.weakest?.focus, 'l và r');
      expect(r.headline(), contains('500%'));
      expect(r.nextStep(30), contains('4 ngày'));
      expect(WeeklyReport.shortDay(DateTime(2026, 12, 14)), 'T2');
      expect(WeeklyReport.shortDay(DateTime(2026, 12, 13)), 'CN');
      expect(r.range(), '8/12 đến 14/12');
    });

    test('an empty week has a gentle headline', () {
      final r = WeeklyReport(Progress(), DateTime(2026, 12, 14));
      expect(r.empty, isTrue);
      expect(r.minutesChange, isNull);
      expect(r.headline(), contains('trống'));
    });

    test('the coach offers the report on Sunday and Monday', () {
      final mon = DateTime(2026, 12, 14, 9);
      expect(
        coachTips(
          _used(mon),
          mon,
          due: 0,
        ).any((x) => x.action == TipAction.report),
        isTrue,
      );
    });

    test('the coach asks for a backup until one is recent', () {
      final now = DateTime(2026, 12, 16, 9);
      final p = _used(now);
      bool asks() =>
          coachTips(p, now, due: 0).any((x) => x.action == TipAction.backup);
      expect(asks(), isTrue);
      p.lastBackup = now.subtract(const Duration(days: 2));
      expect(asks(), isFalse);
      p.lastBackup = now.subtract(const Duration(days: 8));
      expect(asks(), isTrue);
    });

    testWidgets('the report screen shows the card and saves a picture', (
      t,
    ) async {
      _tall(t);
      final now = DateTime.now();
      final s = _state()..progress = _used(now);
      String? name;
      String? mime;
      var size = 0;
      Backup.saver = (n, b, m) async {
        name = n;
        mime = m;
        size = b.length;
        return true;
      };
      await t.pumpWidget(
        AppScope(
          state: s,
          child: MaterialApp(home: ReportScreen(now: now)),
        ),
      );
      await t.pumpAndSettle();
      expect(find.byKey(const Key('report-card')), findsOneWidget);
      expect(find.text('3/7'), findsWidgets);
      await _show(t, find.text('Gợi ý cho tuần tới'));
      await _show(t, find.byKey(const Key('report-save')));
      await t.runAsync(() async {
        await t.tap(find.byKey(const Key('report-save')));
        for (var i = 0; i < 20 && name == null; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
          await t.pump();
        }
      });
      await t.pumpAndSettle();
      expect(name, startsWith('deepspeak-bao-cao-'));
      expect(mime, 'image/png');
      expect(size, greaterThan(1000));
    });
  });

  group('onboarding', () {
    testWidgets('first launch asks for a goal and a voice, then opens home', (
      t,
    ) async {
      _tall(t);
      final s = _state();
      expect(s.settings.onboarded, isFalse);
      await t.pumpWidget(DeepSpeakApp(state: s));
      await t.pumpAndSettle();
      expect(find.text('Chào mừng đến DeepSpeak'), findsOneWidget);
      expect(find.byKey(const Key('onboard-restore')), findsOneWidget);
      await _tap(t, find.byKey(const Key('onboard-next')));
      await _tap(t, find.byKey(const Key('goal-45')));
      await _tap(t, find.byKey(const Key('onboard-next')));
      await _tap(t, find.byKey(const Key('accent-en-GB')));
      expect((s.voice as FakeVoice).spoken, isNotEmpty);
      await _tap(t, find.byKey(const Key('onboard-start')));
      expect(s.settings.onboarded, isTrue);
      expect(s.settings.dailyGoalMinutes, 45);
      expect(s.settings.accent, 'en-GB');
      expect(find.byKey(const Key('quests-card')), findsOneWidget);
    });

    testWidgets('restoring a backup skips the welcome', (t) async {
      _tall(t);
      final s = _state();
      final old = Progress()..addXp(321);
      old.settings.onboarded = false;
      Backup.picker = () async => Backup.encode(old);
      await t.pumpWidget(DeepSpeakApp(state: s));
      await t.pumpAndSettle();
      await _tap(t, find.byKey(const Key('onboard-restore')));
      await _tap(t, find.byKey(const Key('restore-confirm')));
      expect(s.progress.totalXp, 321);
      expect(s.settings.onboarded, isTrue);
      expect(find.byKey(const Key('quests-card')), findsOneWidget);
    });
  });
}
