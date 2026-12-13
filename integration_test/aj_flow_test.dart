// End-to-end check of the AJ Hoge part on a real Android device or emulator:
// real catalog, real downloads from the source repository, real audio player,
// real phone voice and storage. Only the microphone is scripted, because an
// emulator has no one speaking into it.
import 'dart:async';

import 'package:deepspeak/app_state.dart';
import 'package:deepspeak/main.dart';
import 'package:deepspeak/screens/imported_lesson_screen.dart'
    show lessonPlayerFactory;
import 'package:deepspeak/services/lesson_player.dart';
import 'package:deepspeak/services/speech.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import '../test/fakes.dart';

/// The phone's voice, with a time limit so a missing voice engine can't
/// hang the test, counting what it was asked to say.
class TimedVoice implements Voice {
  TimedVoice(this.inner);
  final Voice inner;
  final said = <String>[];

  @override
  ValueListenable<(int, int)?> get wordRange => inner.wordRange;
  @override
  ValueListenable<bool> get speaking => inner.speaking;
  @override
  Duration get lastDuration => inner.lastDuration;
  @override
  Future<void> configure({required String accent, double pitch = 1.0}) =>
      inner.configure(accent: accent, pitch: pitch);
  @override
  Future<void> speak(String text, {double speed = 1.0}) async {
    said.add(text);
    await inner
        .speak(text, speed: speed)
        .timeout(const Duration(seconds: 25), onTimeout: () {});
  }

  @override
  Future<void> stop() => inner.stop();
}

/// The real player, remembering where it is.
class SpyPlayer implements LessonPlayer {
  SpyPlayer(this.inner) {
    inner.position.listen((p) => at = p);
    inner.completed.listen((_) => completions++);
  }
  final LessonPlayer inner;
  Duration at = Duration.zero;
  Duration? duration;
  int completions = 0;

  @override
  Future<Duration?> load(String path) async =>
      duration = await inner.load(path);
  @override
  Future<Duration?> loadUrl(String url) async =>
      duration = await inner.loadUrl(url);
  @override
  Stream<Duration> get position => inner.position;
  @override
  Stream<bool> get playingStream => inner.playingStream;
  @override
  Stream<void> get completed => inner.completed;
  @override
  Future<void> play() => inner.play();
  @override
  Future<void> pause() => inner.pause();
  @override
  Future<void> seek(Duration to) => inner.seek(to);
  @override
  Future<void> setSpeed(double speed) => inner.setSpeed(speed);
  @override
  Future<void> dispose() => inner.dispose();
}

Future<void> pumpFor(WidgetTester t, Duration d) async {
  final end = DateTime.now().add(d);
  while (DateTime.now().isBefore(end)) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> waitFor(
  WidgetTester t,
  bool Function() ok, {
  Duration timeout = const Duration(seconds: 60),
  String what = '',
}) async {
  final end = DateTime.now().add(timeout);
  while (!ok()) {
    if (DateTime.now().isAfter(end)) {
      fail('Timed out waiting for $what');
    }
    await t.pump(const Duration(milliseconds: 200));
  }
}

Future<void> waitForText(
  WidgetTester t,
  String text, {
  Duration timeout = const Duration(seconds: 60),
}) => waitFor(
  t,
  () => find.text(text).evaluate().isNotEmpty,
  timeout: timeout,
  what: text,
);

Future<void> tapText(WidgetTester t, String text) async {
  final f = find.text(text).first;
  await t.ensureVisible(f);
  await t.pump(const Duration(milliseconds: 300));
  await t.tap(f);
  await t.pump(const Duration(milliseconds: 300));
}

Future<void> scrollTo(WidgetTester t, Finder f) async {
  for (var i = 0; i < 40 && f.evaluate().isEmpty; i++) {
    await t.drag(find.byType(Scrollable).last, const Offset(0, -300));
    await t.pump(const Duration(milliseconds: 200));
  }
  await t.ensureVisible(f.first);
  await t.pump(const Duration(milliseconds: 300));
}

Future<void> back(WidgetTester t) async {
  final nav = t.state<NavigatorState>(find.byType(Navigator).last);
  nav.pop();
  await pumpFor(t, const Duration(seconds: 1));
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  var surfaceReady = false;

  Future<void> shot(WidgetTester t, String name) async {
    if (defaultTargetPlatform == TargetPlatform.android && !surfaceReady) {
      await binding.convertFlutterSurfaceToImage();
      surfaceReady = true;
    }
    await t.pump(const Duration(milliseconds: 500));
    await binding.takeScreenshot(name);
  }

  testWidgets('AJ Hoge: browse, download, listen, practise, clean up', (
    t,
  ) async {
    final ear = FakeEar();
    final voice = TimedVoice(DeviceVoice());
    late SpyPlayer player;
    lessonPlayerFactory = () => player = SpyPlayer(DeviceLessonPlayer());

    final state = AppState(
      courses: await AppState.loadCourses(),
      voice: voice,
      ear: ear,
      lessons: await AppState.loadLessons(rootBundle),
      progress: await AppState.loadProgress(),
    );
    await state.applyVoiceSettings();
    state.settings.hideTextFirst = false;
    await state.ajAudio.clear();
    await t.pumpWidget(DeepSpeakApp(state: state));
    await pumpFor(t, const Duration(seconds: 2));
    await shot(t, '01-home');

    // Lessons tab -> AJ library.
    await t.tap(find.text('Bài học').last);
    await pumpFor(t, const Duration(seconds: 1));
    await t.tap(find.text('Effortless English · AJ Hoge').hitTestable().first);
    await waitForText(t, 'Các khóa', timeout: const Duration(seconds: 30));
    final lib = state.aj!;
    expect(lib.courses.length, 5);
    await shot(t, '02-library');

    // First course -> "A Kiss".
    final course = lib.courses.first;
    await tapText(t, course.title);
    await pumpFor(t, const Duration(seconds: 1));
    await shot(t, '03-course');
    final unit = course.units.firstWhere(
      (u) => u.title.toLowerCase().contains('kiss'),
    );
    await scrollTo(t, find.text(unit.title));
    await tapText(t, unit.title);
    await waitForText(t, 'Bài nghe');
    await shot(t, '04-unit');

    // Main track: download, play, check the audio really advances.
    final track = unit.mainTrack!;
    await tapText(t, track.title);
    await waitForText(t, 'Tải về để nghe');
    await shot(t, '05-track-before-download');
    await tapText(t, 'Tải về để nghe');
    await waitFor(
      t,
      () => find.byIcon(Icons.play_arrow).evaluate().isNotEmpty,
      timeout: const Duration(minutes: 3),
      what: 'download',
    );
    expect(await state.ajAudio.has(track), isTrue);
    expect(player.duration, isNotNull);
    expect(
      (player.duration!.inSeconds - (track.seconds ?? 0)).abs(),
      lessThan(5),
      reason: 'decoded length matches the catalog',
    );
    await t.tap(find.byIcon(Icons.play_arrow).first);
    await waitFor(
      t,
      () => player.at > const Duration(seconds: 3),
      timeout: const Duration(seconds: 30),
      what: 'playback to move',
    );
    await shot(t, '06-track-playing');

    if (track.hasCues) {
      // Tapping a sentence jumps there.
      final cue = track.cues[track.cues.length ~/ 2];
      await scrollTo(t, find.text(cue.text));
      await t.tap(find.text(cue.text).first);
      await waitFor(
        t,
        () =>
            (player.at - cue.start).inMilliseconds.abs() < 3000 ||
            (player.at > cue.start && player.at < cue.end),
        timeout: const Duration(seconds: 15),
        what: 'jump to the tapped sentence',
      );
      await shot(t, '07-track-sentence');
    }

    // Play to the end: the listen is counted and the app asks how much was
    // understood.
    final dur = player.duration!;
    await player.seek(dur - const Duration(seconds: 3));
    await waitForText(
      t,
      'Lượt này bạn nghe hiểu được bao nhiêu?',
      timeout: const Duration(seconds: 30),
    );
    await shot(t, '08-understanding');
    await tapText(t, 'Gần như hết');
    await pumpFor(t, const Duration(seconds: 1));
    expect(state.ajListens(track), 1);
    final listen = state.progress.history.last;
    expect(listen.kind, 'listen');
    expect(listen.value, 95);
    await back(t);

    // Read-along with a scripted reader saying the first sentence right.
    final lesson = unit.lesson;
    ear.answer = () => lesson.sentences.first;
    await scrollTo(t, find.text('Đọc theo, chấm phát âm'));
    await tapText(t, 'Đọc theo, chấm phát âm');
    await pumpFor(t, const Duration(seconds: 2));
    await t.tap(find.byIcon(Icons.mic_rounded).first);
    await waitFor(
      t,
      () => state.progress.entries('read').isNotEmpty,
      timeout: const Duration(seconds: 30),
      what: 'reading score',
    );
    expect(state.progress.entries('read').last.value, greaterThan(90));
    await shot(t, '09-shadow');
    await back(t);

    // Mini-story in AJ's voice, answering the first questions correctly.
    final saidBefore = voice.said.length;
    final items = lesson.miniStory;
    var k = 0;
    ear.answer = () {
      while (k < items.length && !items[k].isQuestion) {
        k++;
      }
      final a = k < items.length ? items[k].answer : '';
      k++;
      return a;
    };
    await scrollTo(t, find.text('Mini-story: trả lời to'));
    await tapText(t, 'Mini-story: trả lời to');
    await pumpFor(t, const Duration(seconds: 2));
    await t.tap(find.textContaining('Bắt đầu').first);
    await waitFor(
      t,
      () => k >= 6,
      timeout: const Duration(minutes: 4),
      what: 'six mini-story answers',
    );
    await shot(t, '10-ministory');
    final viaPhoneVoice = voice.said.length - saidBefore;
    debugPrint(
      'mini-story: $k answers, $viaPhoneVoice lines read by the phone voice',
    );
    await back(t);
    await pumpFor(t, const Duration(seconds: 2));

    // Dictation: type the first sentence.
    await scrollTo(t, find.text('Nghe chép'));
    await tapText(t, 'Nghe chép');
    await pumpFor(t, const Duration(seconds: 1));
    await tapText(t, 'Nghe câu');
    await pumpFor(t, const Duration(seconds: 6));
    await t.enterText(
      find.byType(TextField),
      lesson.dictationSentences.first,
    );
    await tapText(t, 'Kiểm tra');
    await waitFor(
      t,
      () => state.progress.entries('dict').isNotEmpty,
      what: 'dictation score',
    );
    expect(state.progress.entries('dict').last.value, 100);
    await shot(t, '11-dictation');
    await back(t);

    // Listening check: answer all ten.
    await scrollTo(t, find.text('Kiểm tra nghe'));
    await tapText(t, 'Kiểm tra nghe');
    await pumpFor(t, const Duration(seconds: 2));
    await shot(t, '12-gap');
    for (var i = 0; i < 10; i++) {
      final opts = find.byType(OutlinedButton);
      if (opts.evaluate().isEmpty) break;
      await t.tap(opts.first);
      await pumpFor(t, const Duration(milliseconds: 600));
      final next = find.text(i == 9 ? 'Xem kết quả' : 'Câu tiếp');
      await scrollTo(t, next);
      await t.tap(next.first);
      await pumpFor(t, const Duration(seconds: 3));
    }
    expect(state.progress.entries('gap'), isNotEmpty);
    await shot(t, '13-gap-result');
    await back(t);

    // Every other track of the unit opens and streams.
    for (final other in unit.audioTracks.where((x) => x.id != track.id)) {
      await scrollTo(t, find.text(other.title));
      await tapText(t, other.title);
      await waitForText(t, 'Nghe trực tuyến');
      await tapText(t, 'Nghe trực tuyến');
      await waitFor(
        t,
        () => player.at > const Duration(seconds: 2),
        timeout: const Duration(seconds: 45),
        what: 'streaming ${other.title}',
      );
      await shot(t, '14-stream-${other.title.replaceAll(' ', '_')}');
      await back(t);
    }

    // Library storage: the download is listed and can be removed.
    await back(t);
    await back(t);
    await scrollTo(t, find.text('Bài nghe đã tải'));
    await waitFor(
      t,
      () => find.textContaining(' MB trên máy').evaluate().isNotEmpty,
      what: 'storage line',
    );
    await shot(t, '15-storage');
    await tapText(t, 'Xóa');
    await t.tap(find.text('Xóa').last);
    await pumpFor(t, const Duration(seconds: 2));
    expect(await state.ajAudio.usedBytes(), 0);
    expect(await state.ajAudio.has(track), isFalse);
  });
}
