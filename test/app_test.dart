import 'dart:convert';
import 'dart:io';

import 'package:deepspeak/app_state.dart';
import 'package:deepspeak/main.dart';
import 'package:deepspeak/models/lesson.dart';
import 'package:deepspeak/models/progress.dart';
import 'package:deepspeak/screens/dictation_screen.dart';
import 'package:deepspeak/screens/free_talk_screen.dart';
import 'package:deepspeak/screens/lesson_screen.dart';
import 'package:deepspeak/screens/listen_screen.dart';
import 'package:deepspeak/screens/ministory_screen.dart';
import 'package:deepspeak/screens/peak_screen.dart';
import 'package:deepspeak/screens/settings_screen.dart';
import 'package:deepspeak/screens/shadow_screen.dart';
import 'package:deepspeak/screens/vocab_screen.dart';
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
    AppState(voice: FakeVoice(), ear: ear ?? FakeEar(), lessons: _lessons())
      ..settings.onboarded = true;

Widget _wrap(AppState s, Widget child) => AppScope(
  state: s,
  child: MaterialApp(home: child),
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('home shows plan and tabs switch', (tester) async {
    final s = _state();
    await tester.pumpWidget(DeepSpeakApp(state: s));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('quests-card')), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const Key('aj-continue')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byKey(const Key('aj-continue')), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Lộ trình hôm nay'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Lộ trình hôm nay'), findsOneWidget);
    expect(find.text('Learning With Your Ears'), findsWidgets);
    await tester.tap(find.text('Bài học'));
    await tester.pumpAndSettle();
    expect(find.text('The Wrong Coffee'), findsOneWidget);
    await tester.tap(find.text('Tiến bộ').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('level-title')), findsOneWidget);
    expect(find.text('Người mới bắt đầu'), findsOneWidget);
    await tester.tap(find.text('Ôn tập').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('Chưa có thẻ'), findsOneWidget);
  });

  testWidgets('mini-story with perfect answers scores 100%', (tester) async {
    final lesson = _lessons()[1];
    final questions = lesson.miniStory.where((m) => m.isQuestion).toList();
    var k = 0;
    final ear = FakeEar(answer: () => questions[k++].answer);
    final s = AppState(voice: FakeVoice(), ear: ear, lessons: _lessons());
    await tester.pumpWidget(_wrap(s, MiniStoryScreen(lesson: lesson)));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Bắt đầu ('));
    for (var i = 0; i < 400 && k < questions.length; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
    expect(k, questions.length);
    expect(find.text('100%'), findsOneWidget);
    expect(s.progress.lesson(lesson.id).miniBest, 100);
    expect(s.doneToday(Act.mini), isTrue);
  });

  testWidgets('mini-story wrong answers offer a retry', (tester) async {
    final lesson = _lessons()[1];
    final ear = FakeEar(answer: () => 'I have no idea');
    final s = AppState(voice: FakeVoice(), ear: ear, lessons: _lessons());
    await tester.pumpWidget(_wrap(s, MiniStoryScreen(lesson: lesson)));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Bắt đầu ('));
    for (var i = 0; i < 400; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
    expect(find.textContaining('Luyện lại'), findsOneWidget);
  });

  testWidgets('shadow reading scores and records speed', (tester) async {
    final lesson = _lessons()[0];
    final ear = FakeEar(answer: () => lesson.sentences.first);
    final s = AppState(voice: FakeVoice(), ear: ear, lessons: _lessons());
    await tester.pumpWidget(_wrap(s, ShadowScreen(lesson: lesson)));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.mic_rounded));
    await tester.pumpAndSettle();
    expect(find.text('100%'), findsOneWidget);
    final e = s.progress.entries('read').single;
    expect(e.value, 100);
    expect(e.wpm, greaterThan(100));
  });

  testWidgets('dictation adapts speed upward on a perfect answer', (
    tester,
  ) async {
    final lesson = _lessons()[0];
    final s = _state();
    await tester.pumpWidget(_wrap(s, DictationScreen(lesson: lesson)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nghe câu'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField),
      lesson.dictationSentences.first,
    );
    await tester.tap(find.text('Kiểm tra'));
    await tester.pumpAndSettle();
    expect(s.progress.dictationSpeed, closeTo(0.9, 0.001));
    expect(s.progress.entries('dict').single.value, 100);
    expect(s.progress.listeningWpm, greaterThan(0));
  });

  testWidgets('listening a full pass counts a listen', (tester) async {
    final lesson = _lessons()[0];
    final s = _state();
    s.settings.hideTextFirst = false;
    await tester.pumpWidget(_wrap(s, ListenScreen(lesson: lesson)));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.play_arrow));
    for (var i = 0; i < 300; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
    expect(s.progress.lesson(lesson.id).listens, 1);
    expect(s.progress.lesson(lesson.id).deepDays, 1);
  });

  testWidgets('other screens build', (tester) async {
    final lesson = _lessons()[2];
    for (final w in <Widget>[
      LessonScreen(lesson: lesson),
      VocabScreen(lesson: lesson),
      FreeTalkScreen(lesson: lesson),
      const PeakScreen(),
      const SettingsScreen(),
      ListenScreen(lesson: lesson, pov: true),
    ]) {
      final s = _state();
      await tester.pumpWidget(_wrap(s, w));
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull);
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('screens fit a small phone without overflow', (tester) async {
    tester.view.physicalSize = const Size(1080, 2160);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final lesson = _lessons()[4];
    final s = _state(
      ear: FakeEar(answer: () => 'his voice shakes and he forgets his place'),
    );
    await tester.pumpWidget(DeepSpeakApp(state: s));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
    for (final w in <Widget>[
      LessonScreen(lesson: lesson),
      MiniStoryScreen(lesson: lesson),
      ShadowScreen(lesson: lesson),
      DictationScreen(lesson: lesson),
      ListenScreen(lesson: lesson),
      VocabScreen(lesson: lesson),
      FreeTalkScreen(lesson: lesson),
      const PeakScreen(),
      const SettingsScreen(),
    ]) {
      await tester.pumpWidget(_wrap(_state(), w));
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull, reason: w.runtimeType.toString());
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  test('progress json roundtrip', () {
    final p = Progress();
    p.lesson('x').listens = 3;
    p.dailySeconds['2026-12-13'] = 120;
    p.settings.accent = 'en-GB';
    final q = Progress.fromJson(
      jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>,
    );
    expect(q.lesson('x').listens, 3);
    expect(q.settings.accent, 'en-GB');
    expect(q.streak(DateTime(2026, 12, 13, 20)), 1);
  });
}
