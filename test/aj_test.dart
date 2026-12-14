import 'dart:io';

import 'package:deepspeak/app_state.dart';
import 'package:deepspeak/logic/study_plan.dart';
import 'package:deepspeak/models/aj.dart';
import 'package:deepspeak/models/lesson.dart';
import 'package:deepspeak/screens/aj_gap_screen.dart';
import 'package:deepspeak/screens/aj_screens.dart';
import 'package:deepspeak/screens/aj_track_screen.dart';
import 'package:deepspeak/screens/imported_lesson_screen.dart';
import 'package:deepspeak/screens/lessons_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

final AjLibrary _lib = AjLibrary.parse(
  File('assets/ajhoge.json').readAsStringSync(),
);

AppState _state({FakeAjStore? store}) => AppState(
  voice: FakeVoice(),
  ear: FakeEar(),
  lessons: const <Lesson>[],
  aj: _lib,
  ajAudio: store ?? FakeAjStore(),
);

Widget _wrap(AppState s, Widget child) => AppScope(
  state: s,
  child: MaterialApp(home: child),
);

void _smallPhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 1920);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

AjUnit _kiss() => _lib.courses.first.units.firstWhere(
  (u) => u.title.toLowerCase().contains('kiss'),
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('catalog', () {
    test('has the five courses with unique units', () {
      expect(_lib.courses.length, 5);
      expect(_lib.unitCount, greaterThan(100));
      final ids = <String>{};
      for (final c in _lib.courses) {
        expect(c.units, isNotEmpty, reason: c.title);
        for (final u in c.units) {
          expect(ids.add(u.id), isTrue, reason: u.id);
          expect(u.tracks, isNotEmpty, reason: u.id);
          for (final t in u.tracks) {
            if (t.url != null) {
              expect(
                t.url,
                startsWith(
                  'https://raw.githubusercontent.com/khaitq28/English-AJ-Hoge/',
                ),
              );
              expect(t.url, isNot(contains(' ')));
            }
            final w = t.wpm;
            if (w != null) expect(w, inInclusiveRange(70, 230));
          }
        }
      }
    });

    test('a lesson carries text, phrases and mini-story questions', () {
      final u = _kiss();
      expect(u.mainTrack, isNotNull);
      expect(u.mainTrack!.hasAudio, isTrue);
      expect(u.lesson.paragraphs, isNotEmpty);
      expect(u.lesson.vocab, isNotEmpty);
      expect(u.lesson.questionCount, greaterThan(10));
      expect(_lib.next(u), isNotNull);
      expect(_lib.courseOf(u).id, _lib.courses.first.id);
    });

    test('every recording has its words, timed and in order', () {
      var timed = 0, all = 0;
      for (final c in _lib.courses) {
        for (final u in c.units) {
          for (final t in u.audioTracks) {
            expect(t.hasText, isTrue, reason: t.id);
            expect(t.hasCues, isTrue, reason: t.id);
            for (var i = 0; i < t.cues.length; i++) {
              final q = t.cues[i];
              all++;
              if (q.end - q.start >= const Duration(milliseconds: 300)) timed++;
              expect(q.end >= q.start, isTrue, reason: t.id);
              if (i > 0) {
                expect(q.start >= t.cues[i - 1].start, isTrue, reason: t.id);
              }
              if (t.seconds != null) {
                expect(
                  q.start.inSeconds <= t.seconds! + 5,
                  isTrue,
                  reason: t.id,
                );
              }
            }
          }
        }
      }
      expect(timed / all, greaterThan(0.97));
    });

    test('gap quiz hides one offered word per sentence', () {
      final quiz = buildGapQuiz(_kiss().lesson, count: 8, seed: 3);
      expect(quiz.length, 8);
      for (final g in quiz) {
        expect(g.options, contains(g.answer));
        expect(g.options.toSet().length, g.options.length);
        expect(g.masked, contains('_____'));
        expect(g.masked, isNot(equals(g.sentence)));
      }
      // Same seed, same quiz.
      final again = buildGapQuiz(_kiss().lesson, count: 8, seed: 3);
      expect(again.map((g) => g.answer), quiz.map((g) => g.answer));
    });
  });

  group('screens', () {
    testWidgets('lessons tab opens the AJ library, a course and a unit', (
      tester,
    ) async {
      _smallPhone(tester);
      final s = _state();
      await tester.pumpWidget(_wrap(s, const LessonsScreen()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Effortless English · AJ Hoge'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Các khóa'), findsOneWidget);
      final first = _lib.courses.first;
      await tester.tap(find.text(first.title));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final u = first.units.first;
      await tester.tap(find.text(u.title));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Bài nghe'), findsOneWidget);
      expect(
        find.byKey(const Key('plan-card')),
        planForDay(1, u).isEmpty ? findsNothing : findsOneWidget,
      );
      await tester.scrollUntilVisible(find.text('Mini-story: trả lời to'), 300);
      expect(find.text('Mini-story: trả lời to'), findsOneWidget);
    });

    testWidgets('every unit screen fits a small phone', (tester) async {
      _smallPhone(tester);
      final s = _state();
      for (final c in _lib.courses) {
        await tester.pumpWidget(_wrap(s, AjCourseScreen(courseId: c.id)));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: c.title);
        for (final u in c.units.take(4)) {
          await tester.pumpWidget(
            _wrap(s, AjUnitScreen(key: ValueKey(u.id), unitId: u.id)),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: u.id);
        }
      }
    });

    testWidgets('track screen streams, counts a listen and asks how much', (
      tester,
    ) async {
      _smallPhone(tester);
      final player = FakePlayer();
      lessonPlayerFactory = () => player;
      final s = _state();
      s.settings.hideTextFirst = true;
      final u = _kiss();
      final t = u.mainTrack!;
      await tester.pumpWidget(_wrap(s, AjTrackScreen(unit: u, track: t)));
      await tester.pumpAndSettle();
      expect(find.text('Nghe trực tuyến'), findsOneWidget);
      await tester.tap(find.text('Nghe trực tuyến'));
      await tester.pumpAndSettle();
      expect(player.url, t.url);
      expect(player.isPlaying, isTrue);
      expect(s.progress.ajUnitId, u.id);

      player.done.add(null);
      await tester.pumpAndSettle();
      expect(s.ajListens(t), 1);
      expect(s.progress.lesson(u.id).listens, 1);
      expect(
        find.text('Lượt này bạn nghe hiểu được bao nhiêu?'),
        findsOneWidget,
      );
      await tester.tap(find.text('Gần như hết'));
      await tester.pumpAndSettle();
      final e = s.progress.history.last;
      expect(e.kind, 'listen');
      expect(e.value, 95);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('downloaded track plays from the phone', (tester) async {
      final player = FakePlayer();
      lessonPlayerFactory = () => player;
      final u = _kiss();
      final t = u.mainTrack!;
      final s = _state(store: FakeAjStore(have: {t.id}));
      await tester.pumpWidget(_wrap(s, AjTrackScreen(unit: u, track: t)));
      await tester.pumpAndSettle();
      expect(find.text('Nghe trực tuyến'), findsNothing);
      expect(find.byIcon(Icons.play_arrow), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('listening check scores the picked words', (tester) async {
      _smallPhone(tester);
      final s = _state();
      final u = _kiss();
      final quiz = buildGapQuiz(u.lesson, count: 10, seed: 7);
      await tester.pumpWidget(_wrap(s, AjGapScreen(unit: u, seed: 7)));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      for (final g in quiz) {
        final btn = find.widgetWithText(OutlinedButton, g.answer);
        await tester.ensureVisible(btn);
        await tester.tap(btn);
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(find.text(g.sentence), 200);
        final next = find.text(g == quiz.last ? 'Xem kết quả' : 'Câu tiếp');
        await tester.scrollUntilVisible(next, 200);
        await tester.tap(next);
        await tester.pumpAndSettle();
      }
      expect(find.text('100%'), findsOneWidget);
      final e = s.progress.history.last;
      expect(e.kind, 'gap');
      expect(e.value, 100);
      expect((s.voice as FakeVoice).spoken.first, quiz.first.sentence);
    });
  });

  test('every lesson has a 7-day plan that opens real parts', () {
    for (final c in _lib.courses) {
      for (final u in c.units) {
        if (!u.audioTracks.any((t) => t.kind == AjKind.main)) {
          expect(planForDay(1, u), isEmpty, reason: 'no plan for guides');
          continue;
        }
        for (var d = 1; d <= 7; d++) {
          final steps = planForDay(d, u);
          expect(steps, isNotEmpty, reason: '${u.title} day $d');
          for (final st in steps) {
            if (st.kind != null) {
              expect(
                u.audioTracks.any((t) => t.kind == st.kind),
                isTrue,
                reason: '${u.title} day $d ${st.title}',
              );
            }
          }
        }
      }
    }
  });
}
