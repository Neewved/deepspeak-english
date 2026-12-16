// End-to-end check of the AJ Hoge part on a real Android device or emulator:
// real catalog, real downloads from the source repository, real audio player,
// real phone voice and storage. Only the microphone is scripted, because an
// emulator has no one speaking into it.
import 'dart:async';

import 'package:deepspeak/services/background_audio.dart';
import 'package:deepspeak/app_state.dart';
import 'package:deepspeak/logic/text_tools.dart';
import 'package:deepspeak/main.dart';
import 'package:deepspeak/screens/imported_lesson_screen.dart'
    show lessonPlayerFactory;
import 'package:deepspeak/services/aj_voice.dart';
import 'package:deepspeak/services/clip_voice.dart';
import 'package:deepspeak/services/lesson_player.dart';
import 'package:deepspeak/services/speech.dart';
import 'package:deepspeak/services/studio_voice.dart';
import 'package:deepspeak/ui/ipa_text.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import '../test/fakes.dart';

/// The phone's voice, with a time limit so a missing voice engine can't
/// hang the test, counting what it was asked to say.
class TimedVoice implements Voice, FlowVoice {
  TimedVoice(this.inner);
  final Voice inner;
  final said = <String>[];
  int timedOut = 0;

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
    final sw = Stopwatch()..start();
    var late = false;
    await inner
        .speak(text, speed: speed)
        .timeout(const Duration(seconds: 12), onTimeout: () => late = true);
    if (late) timedOut++;
    debugPrint(
      '[phone voice] ${sw.elapsedMilliseconds} ms${late ? ' TIMED OUT' : ''}: $text',
    );
  }

  @override
  Future<bool> speakFlow(
    List<String> sentences,
    int from, {
    double speed = 1.0,
    void Function(int sentence)? onSentence,
  }) async {
    final v = inner;
    if (v is! FlowVoice) return false;
    said.add(sentences.skip(from).join(' '));
    return (v as FlowVoice).speakFlow(
      sentences,
      from,
      speed: speed,
      onSentence: onSentence,
    );
  }

  @override
  Future<void> stop() => inner.stop();
}

/// AJ's recorded voice, counting the sentences it plays from the recording.
class CountingClip extends ClipVoice {
  CountingClip({
    required super.audioPath,
    required super.cues,
    required super.fallback,
  });
  static int fromRecording = 0;

  @override
  Future<void> speak(String text, {double speed = 1.0}) async {
    final cue = cueFor(text);
    final sw = Stopwatch()..start();
    await super.speak(text, speed: speed);
    if (cue != null) {
      fromRecording++;
      debugPrint(
        '[AJ recording] ${sw.elapsedMilliseconds} ms '
        '(clip ${(cue.end - cue.start).inMilliseconds} ms): $text',
      );
    }
  }
}

final _clock = Stopwatch()..start();
void step(String what) =>
    debugPrint('[STEP ${_clock.elapsed.inSeconds}s] $what');

/// The real player, remembering where it is.
class SpyPlayer implements LessonPlayer, LockScreenPlayer {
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
  @override
  void showOnLockScreen({required String title, String? album}) =>
      (inner as LockScreenPlayer).showOnLockScreen(title: title, album: album);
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
  // Down first, then back up: the item may be above what is on screen.
  for (var i = 0; i < 80 && f.evaluate().isEmpty; i++) {
    await t.drag(find.byType(Scrollable).last, Offset(0, i < 30 ? -300 : 300));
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
    final studio = StudioVoice(
      fallback: DeviceVoice(),
      library: await StudioLibrary.load(rootBundle),
      loader: (n) => StudioLibrary.load(rootBundle, narrator: n),
    );
    final voice = TimedVoice(studio);
    late SpyPlayer player;
    lessonPlayerFactory = () => player = SpyPlayer(DeviceLessonPlayer());
    ajClipFactory = (track, source, fallback) =>
        CountingClip(audioPath: source, cues: track.cues, fallback: fallback);

    final state = AppState(
      courses: await AppState.loadCourses(),
      voice: voice,
      ear: ear,
      lessons: await AppState.loadLessons(rootBundle),
      progress: await AppState.loadProgress(),
    );
    await state.applyVoiceSettings();
    await state.loadMeanings(rootBundle);
    await state.loadIpa(rootBundle);
    await BackgroundAudio.init();
    await voice.speak('Hello, this is a test.');
    step(
      'phone voice probe: ${voice.timedOut == 0 ? 'works' : 'no voice engine'}',
    );
    state.settings.hideTextFirst = false;
    await state.ajAudio.clear();
    await t.pumpWidget(DeepSpeakApp(state: state));
    await pumpFor(t, const Duration(seconds: 2));

    // First launch: the welcome pages.
    if (find.byKey(const Key('onboarding')).evaluate().isNotEmpty) {
      await shot(t, '00a-welcome');
      await t.tap(find.byKey(const Key('onboard-next')));
      await pumpFor(t, const Duration(seconds: 1));
      await t.tap(find.byKey(const Key('goal-20')));
      await pumpFor(t, const Duration(milliseconds: 500));
      await shot(t, '00b-goal');
      await t.tap(find.byKey(const Key('onboard-next')));
      await pumpFor(t, const Duration(seconds: 1));
      await shot(t, '00c-voice');
      await t.tap(find.byKey(const Key('onboard-start')));
      await pumpFor(t, const Duration(seconds: 2));
      expect(state.settings.onboarded, isTrue);
      expect(state.settings.dailyGoalMinutes, 20);
      step('onboarding: done');
    }
    await shot(t, '01-home');
    step('home screen shown');

    // The natural recorded voice is bundled and plays on the phone.
    {
      expect(studio.library, isNotNull, reason: 'assets/voice/index.json');
      final line = state.lessons.first.sentences.first;
      expect(studio.hasRecording(line), isTrue, reason: line);
      final ranges = <(int, int)>[];
      void track() {
        final r = studio.wordRange.value;
        if (r != null) ranges.add(r);
      }

      studio.wordRange.addListener(track);
      await studio.speak(line).timeout(const Duration(seconds: 20));
      studio.wordRange.removeListener(track);
      expect(studio.playedClips, greaterThan(0));
      expect(ranges, isNotEmpty);
      step(
        'studio voice: "$line" played, ${ranges.length} word steps, '
        '${studio.lastDuration.inMilliseconds} ms',
      );

      // A story paragraph plays in one take, the highlight moving from
      // sentence to sentence.
      final para = splitSentences(state.lessons.first.paragraphs.first);
      expect(studio.flowPlan(para), isNotNull, reason: para.join(' '));
      final seen = <int>[];
      final from = para.length > 2 ? para.length - 2 : 0;
      final played = await studio
          .speakFlow(para, from, onSentence: seen.add)
          .timeout(const Duration(seconds: 60));
      expect(played, isTrue);
      expect(seen.first, from);
      expect(seen.last, para.length - 1);
      step(
        'paragraph in one take: sentences $seen of ${para.length}, '
        '${studio.lastDuration.inMilliseconds} ms',
      );

      // Every narrator the learner can pick plays its own recordings.
      for (final (id, _, _) in narrators.reversed) {
        await studio.useNarrator(id);
        final clip = studio.library![line]!;
        expect(studio.library!.files[clip.file], contains('/$id/'));
        final before = studio.playedClips;
        await studio.speak(line).timeout(const Duration(seconds: 20));
        expect(studio.playedClips, greaterThan(before), reason: id);
        expect(studio.flowPlan(para), isNotNull, reason: id);
        step('narrator $id: ${studio.lastDuration.inMilliseconds} ms');
      }
      expect(studio.narrator, defaultNarrator);
    }

    // Lessons tab -> AJ library.
    await t.tap(find.text('Bài học').last);
    await pumpFor(t, const Duration(seconds: 1));
    await t.tap(find.text('Effortless English · AJ Hoge').hitTestable().first);
    await waitForText(t, 'Các khóa', timeout: const Duration(seconds: 30));
    final lib = state.aj!;
    expect(lib.courses.length, 5);
    await shot(t, '02-library');
    step('library: 5 courses');

    // First course -> "A Kiss".
    final course = lib.courses.first;
    await tapText(t, course.title);
    step('course tapped');
    await pumpFor(t, const Duration(seconds: 1));
    step('course shown');
    await shot(t, '03-course');
    step('course screenshot taken');
    await pumpFor(t, const Duration(seconds: 6));
    step('course still alive after 6s');
    final unit = course.units.firstWhere(
      (u) => u.title.toLowerCase().contains('kiss'),
    );
    await scrollTo(t, find.text(unit.title));
    step('scrolled to ${unit.title}');
    await tapText(t, unit.title);
    step('unit tapped');
    await waitForText(t, 'Bài nghe');
    await shot(t, '04-unit');
    step('unit opened');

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
    step('main track downloaded and playing');
    final bg = BackgroundAudio.instance;
    expect(bg, isNotNull, reason: 'background audio service started');
    expect(bg!.mediaItem.value?.title, track.title);
    await waitFor(
      t,
      () => bg.playbackState.value.playing,
      timeout: const Duration(seconds: 10),
      what: 'lock screen shows playing',
    );
    step('lock screen controls show "${track.title}" playing');

    if (track.hasCues) {
      // Tapping a sentence jumps there.
      final cue = track.cues[track.cues.length ~/ 2];
      // The sentence is drawn word by word with IPA under it.
      final sentence = find.byWidgetPredicate(
        (w) => w is EnglishText && w.text == cue.text,
      );
      await scrollTo(t, sentence);
      expect(
        find.descendant(
          of: sentence.first,
          matching: find.textContaining(
            RegExp(r'^/[^/]+/'),
            findRichText: true,
          ),
        ),
        findsWidgets,
        reason: 'IPA under the words of the sentence',
      );
      // Tap a word, not the gap between two words.
      await t.tap(
        find
            .descendant(of: sentence.first, matching: find.byType(RichText))
            .first,
      );
      await waitFor(
        t,
        () =>
            (player.at - cue.start).inMilliseconds.abs() < 3000 ||
            (player.at > cue.start && player.at < cue.end),
        timeout: const Duration(seconds: 15),
        what: 'jump to the tapped sentence',
      );
      await shot(t, '07-track-sentence');
      step('tapped sentence: audio jumped to it');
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
    step('end of track: understanding asked');
    await tapText(t, 'Gần như hết');
    await pumpFor(t, const Duration(seconds: 1));
    expect(state.ajListens(track), 1);
    final listen = state.progress.history.last;
    expect(listen.kind, 'listen');
    expect(listen.value, 95);

    // Bilingual: after the first listen, Vietnamese shows under each line.
    if (track.hasCues) {
      state.settings.meaning = 'both';
      state.changed();
      await pumpFor(t, const Duration(seconds: 1));
      final cue = track.cues.firstWhere(
        (c) => state.meanings?.of(c.text) != null,
        orElse: () => track.cues.first,
      );
      final vi = state.meanings?.of(cue.text);
      if (vi != null) {
        await scrollTo(t, find.text(vi));
        expect(find.text(vi), findsOneWidget);
        await shot(t, '08b-bilingual');
        step('bilingual: "${cue.text}" -> "$vi"');
      } else {
        step('bilingual: no Vietnamese in this build');
      }
      state.settings.meaning = 'tap';
      state.changed();
    }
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
    step('read-along scored');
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
    final start = find.textContaining(RegExp(r'^Bắt đầu \('));
    expect(start, findsOneWidget);
    await t.ensureVisible(start);
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(start);
    step('mini-story started');
    await waitFor(
      t,
      () => k >= 4 && find.textContaining('Nói câu trả lời').evaluate().isEmpty,
      timeout: const Duration(minutes: 6),
      what: 'four mini-story answers',
    );
    await shot(t, '10-ministory');
    final viaPhoneVoice = voice.said.length - saidBefore;
    step(
      'mini-story: $k answers, ${CountingClip.fromRecording} lines from AJ '
      'recordings, $viaPhoneVoice by the phone voice '
      '(${voice.timedOut} phone lines timed out)',
    );
    await back(t);
    await pumpFor(t, const Duration(seconds: 2));

    // Dictation: type the first sentence.
    await scrollTo(t, find.text('Nghe chép'));
    await tapText(t, 'Nghe chép');
    await pumpFor(t, const Duration(seconds: 1));
    await tapText(t, 'Nghe câu');
    await pumpFor(t, const Duration(seconds: 6));
    await t.enterText(find.byType(TextField), lesson.dictationSentences.first);
    await tapText(t, 'Kiểm tra');
    await waitFor(
      t,
      () => state.progress.entries('dict').isNotEmpty,
      what: 'dictation score',
    );
    expect(state.progress.entries('dict').last.value, 100);
    await shot(t, '11-dictation');
    step('dictation scored 100');
    await back(t);

    // Listening check: answer all ten.
    await scrollTo(t, find.text('Kiểm tra nghe'));
    await tapText(t, 'Kiểm tra nghe');
    await pumpFor(t, const Duration(seconds: 2));
    await shot(t, '12-gap');
    for (var i = 0; i < 15 && state.progress.entries('gap').isEmpty; i++) {
      final opts = find.byType(OutlinedButton);
      if (opts.evaluate().isEmpty) break;
      await t.tap(opts.first);
      await pumpFor(t, const Duration(milliseconds: 600));
      final next = find.byWidgetPredicate(
        (w) => w is Text && (w.data == 'Câu tiếp' || w.data == 'Xem kết quả'),
      );
      await scrollTo(t, next);
      await t.tap(next.first);
      await pumpFor(t, const Duration(seconds: 3));
    }
    expect(state.progress.entries('gap'), isNotEmpty);
    await shot(t, '13-gap-result');
    step('listening check finished');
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
      step('streams: ${other.title}');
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
    step('storage listed');
    await tapText(t, 'Xóa');
    await t.tap(find.text('Xóa').last);
    await pumpFor(t, const Duration(seconds: 2));
    expect(await state.ajAudio.usedBytes(), 0);
    expect(await state.ajAudio.has(track), isFalse);
    step('download removed');

    // Points, study time, the word book and a self-check.
    final dict = await state.loadDictionary(rootBundle);
    for (final w in ['city', 'beautiful', 'kiss', 'go', 'happy']) {
      final e = dict?.lookUp(w);
      if (e != null) state.addWordCard(e);
    }
    final sentence = track.cues
        .map((c) => c.text)
        .firstWhere((x) => state.meanings?.of(x) != null, orElse: () => '');
    if (sentence.isNotEmpty) state.addSentenceCard(sentence);
    t
        .state<NavigatorState>(find.byType(Navigator).first)
        .popUntil((r) => r.isFirst);
    await pumpFor(t, const Duration(seconds: 1));
    await t.tap(find.text('Tiến bộ').last);
    await pumpFor(t, const Duration(seconds: 2));
    expect(find.byKey(const Key('level-title')), findsOneWidget);
    expect(state.progress.totalXp, greaterThan(0));
    await shot(t, '17-progress');
    step(
      'progress: level ${state.level.level}, ${state.progress.totalXp} XP, '
      '${state.progress.totalMinutes} min',
    );
    await t.tap(find.widgetWithText(Tab, 'Thời gian'));
    await pumpFor(t, const Duration(seconds: 2));
    expect(find.byKey(const Key('time-total')), findsOneWidget);
    await shot(t, '18-time');
    step('time tab shown');
    await t.tap(find.widgetWithText(Tab, 'Từ vựng'));
    await pumpFor(t, const Duration(seconds: 2));
    await shot(t, '19-vocab');
    await t.tap(find.byKey(const Key('open-word-book')));
    await pumpFor(t, const Duration(seconds: 2));
    expect(find.textContaining('mục trong sổ'), findsOneWidget);
    await shot(t, '20-word-book');
    step('word book: ${state.progress.cards.length} items');
    await t.tap(find.byKey(const Key('self-check-fab')));
    await pumpFor(t, const Duration(seconds: 1));
    await t.tap(find.byKey(const Key('self-check-start')));
    await pumpFor(t, const Duration(seconds: 1));
    for (
      var i = 0;
      i < 15 && find.byKey(const Key('self-check-result')).evaluate().isEmpty;
      i++
    ) {
      await t.tap(find.byKey(const Key('self-check-reveal')));
      await pumpFor(t, const Duration(milliseconds: 600));
      await t.tap(
        find.byKey(
          Key(i.isEven ? 'self-check-remembered' : 'self-check-forgot'),
        ),
      );
      await pumpFor(t, const Duration(milliseconds: 600));
    }
    expect(find.byKey(const Key('self-check-result')), findsOneWidget);
    await shot(t, '21-self-check');
    step('self-check: ${state.progress.entries('self').last.value.round()}%');
    await back(t);
    await back(t);

    // Home: daily quests, the coach and the quest chest.
    t
        .state<NavigatorState>(find.byType(Navigator).first)
        .popUntil((r) => r.isFirst);
    await pumpFor(t, const Duration(seconds: 1));
    await t.tap(find.text('Hôm nay').last);
    await pumpFor(t, const Duration(seconds: 3));
    expect(find.byKey(const Key('quests-card')), findsOneWidget);
    await shot(t, '22-home-quests');
    await t.scrollUntilVisible(
      find.byKey(const Key('coach-card')),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await pumpFor(t, const Duration(seconds: 2));
    await shot(t, '23-coach');
    step(
      'coach: ${find.byKey(const Key('coach-top')).evaluate().length} top tip',
    );
    final today = dayKey(DateTime.now());
    for (final q in state.todayQuests) {
      state.progress.claimedQuests.putIfAbsent(today, () => {}).add(q.id);
    }
    state.changed();
    await pumpFor(t, const Duration(seconds: 1));
    await t.scrollUntilVisible(
      find.byKey(const Key('open-chest')),
      -250,
      scrollable: find.byType(Scrollable).first,
    );
    await t.tap(find.byKey(const Key('open-chest')));
    await pumpFor(t, const Duration(milliseconds: 1500));
    expect(find.byKey(const Key('chest-dialog')), findsOneWidget);
    await shot(t, '24-chest');
    step('chest opened: ${state.chestOpened}');
    await t.tap(find.text('Tuyệt'));
    await pumpFor(t, const Duration(seconds: 3));

    // The game center.
    await t.scrollUntilVisible(
      find.byKey(const Key('home-games')),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await pumpFor(t, const Duration(seconds: 1));
    await t.tap(find.byKey(const Key('home-games')));
    await pumpFor(t, const Duration(seconds: 2));
    expect(find.byKey(const Key('games-hub')), findsOneWidget);
    await shot(t, '25-games-hub');

    await t.tap(find.byKey(const Key('game-order')));
    await pumpFor(t, const Duration(seconds: 3));
    await shot(t, '26-order');
    var tile = 0;
    while (find.byKey(Key('order-tok-$tile')).evaluate().isNotEmpty &&
        find.byKey(const Key('game-feedback')).evaluate().isEmpty) {
      await t.tap(find.byKey(Key('order-tok-$tile')));
      await pumpFor(t, const Duration(milliseconds: 400));
      tile++;
    }
    await pumpFor(t, const Duration(seconds: 1));
    await shot(t, '27-order-right');
    step('order: ${find.text('Chính xác!').evaluate().length} right');
    await back(t);

    await t.tap(find.byKey(const Key('game-pick')));
    await pumpFor(t, const Duration(seconds: 3));
    await shot(t, '28-pick');
    await t.tap(find.byKey(const Key('pick-opt-0')));
    await pumpFor(t, const Duration(seconds: 1));
    await shot(t, '29-pick-answer');
    await back(t);

    await t.tap(find.byKey(const Key('game-pairs')));
    await pumpFor(t, const Duration(seconds: 3));
    await t.tap(find.byKey(const Key('pairs-a')));
    await pumpFor(t, const Duration(seconds: 1));
    await shot(t, '30-pairs');
    await back(t);

    // Sounds often mixed up, and practice on just those.
    for (var i = 0; i < 4; i++) {
      state.noteSound('l và r', i == 0);
      state.noteSound('th và s', i < 2);
    }
    await pumpFor(t, const Duration(seconds: 1));
    expect(find.byKey(const Key('weak-sounds')), findsOneWidget);
    await shot(t, '32-weak-sounds');
    await t.tap(find.byKey(const Key('practice-weak')));
    await pumpFor(t, const Duration(seconds: 3));
    expect(find.byKey(const Key('pairs-a')), findsOneWidget);
    await shot(t, '33-weak-practice');
    step('weak sounds: practice opened');
    await back(t);

    // The weak sounds card now sits above the tiles: scroll down to it.
    await t.scrollUntilVisible(
      find.byKey(const Key('game-match')),
      200,
      scrollable: find
          .descendant(
            of: find.byKey(const Key('games-hub')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await pumpFor(t, const Duration(milliseconds: 500));
    await t.tap(find.byKey(const Key('game-match')));
    await pumpFor(t, const Duration(seconds: 2));
    await t.tap(find.byKey(const Key('match-en-0')));
    await pumpFor(t, const Duration(milliseconds: 500));
    await t.tap(find.byKey(const Key('match-vi-0')));
    await pumpFor(t, const Duration(milliseconds: 500));
    await t.tap(find.byKey(const Key('match-en-1')));
    await pumpFor(t, const Duration(seconds: 1));
    await shot(t, '31-match');
    step(
      'match: score ${find.byKey(const Key('game-score')).evaluate().length}',
    );
    await back(t);
    await back(t);

    // The weekly report.
    t
        .state<NavigatorState>(find.byType(Navigator).first)
        .popUntil((r) => r.isFirst);
    await pumpFor(t, const Duration(seconds: 1));
    await t.tap(find.text('Tiến bộ').last);
    await pumpFor(t, const Duration(seconds: 2));
    await t.tap(find.byKey(const Key('open-report')));
    await pumpFor(t, const Duration(seconds: 2));
    expect(find.byKey(const Key('report-card')), findsOneWidget);
    await shot(t, '34-report');
    await t.drag(find.byKey(const Key('report-list')), const Offset(0, -500));
    await pumpFor(t, const Duration(seconds: 1));
    await shot(t, '35-report-compare');
    step('weekly report shown');
    await back(t);

    // Dark theme on the home screen.
    state.settings.theme = 'dark';
    state.changed();
    t
        .state<NavigatorState>(find.byType(Navigator).first)
        .popUntil((r) => r.isFirst);
    await pumpFor(t, const Duration(seconds: 1));
    await t.tap(find.text('Hôm nay').last);
    await pumpFor(t, const Duration(seconds: 2));
    await shot(t, '16-home-dark');
    step('dark theme: done');
  });
}
