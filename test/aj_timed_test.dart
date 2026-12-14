import 'package:deepspeak/app_state.dart';
import 'package:deepspeak/models/aj.dart';
import 'package:deepspeak/models/imported.dart' show Cue;
import 'package:deepspeak/models/lesson.dart';
import 'package:deepspeak/screens/aj_gap_screen.dart';
import 'package:deepspeak/screens/aj_screens.dart';
import 'package:deepspeak/screens/aj_track_screen.dart';
import 'package:deepspeak/screens/dictation_screen.dart';
import 'package:deepspeak/screens/imported_lesson_screen.dart';
import 'package:deepspeak/screens/ministory_screen.dart';
import 'package:deepspeak/screens/shadow_screen.dart';
import 'package:deepspeak/services/aj_voice.dart';
import 'package:deepspeak/services/clip_voice.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

/// A unit whose track has sentence timings, as after speech recognition.
const _timedJson = '''
{"courses":[{"id":"t","title":"Test","summaryVi":"","units":[{"id":"aj-t-u",
 "title":"Timed","tracks":[{"id":"aj-t-u:main","kind":"main","title":"Bài chính",
 "url":"https://example.com/a.mp3","bytes":1000,"seconds":30,"words":20,
 "text":["Bob was a fish. Was Bob a fish? Yes, Bob was a fish."],"asr":true,
 "cues":[[0,2000,"Bob was a fish."],[2500,4000,"Was Bob a fish?"],
         [4500,7000,"Yes, Bob was a fish."]]},
  {"id":"aj-t-u:ms","kind":"ms","title":"Mini-story","url":"https://example.com/m.mp3",
   "bytes":1000,"seconds":30,"words":10,"text":["Was Bob a fish? Yes, Bob was a fish."],
   "cues":[[0,1500,"Was Bob a fish?"],[1800,3000,"Yes, Bob was a fish."]]}],
 "lesson":{"id":"aj-t-u","title":"Timed","titleVi":"Test","level":2,"summaryVi":"",
 "paragraphs":["Bob was a fish. Was Bob a fish? Yes, Bob was a fish. Bob lived in a big blue sea with his family. Every morning Bob swam to the old ship. The ship was full of yellow treasure. One day a hungry shark came to the ship."],
 "vocab":[],"miniStory":[{"type":"statement","text":"Bob was a fish."},
   {"type":"question","text":"Was Bob a fish?","answer":"Yes, Bob was a fish.",
    "keywords":[["yes","fish"]]}],
 "pov":{"title":"POV","tense":"","paragraphs":[]},"speakPrompts":[]}}]}]}
''';

AjLibrary _lib() => AjLibrary.parse(_timedJson);

/// Stands in for a recording: remembers which sentences it played.
class RecordingClip extends FakeVoice {
  RecordingClip(this.track, this.source);
  final AjTrack track;
  final String source;
}

AppState _state(AjLibrary lib) => AppState(
  voice: FakeVoice(),
  ear: FakeEar(),
  lessons: const <Lesson>[],
  aj: lib,
  ajAudio: FakeAjStore(),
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

void main() {
  late List<RecordingClip> made;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    made = [];
    ajClipFactory = (t, source, fallback) {
      final c = RecordingClip(t, source);
      made.add(c);
      return c;
    };
  });

  test('cues parse and become a practice lesson', () {
    final t = _lib().courses.single.units.single.mainTrack!;
    expect(t.hasCues, isTrue);
    expect(t.machineText, isTrue);
    expect(t.cues[1].start, const Duration(milliseconds: 2500));
    expect(t.practiceLesson('x').sentences, [
      'Bob was a fish.',
      'Was Bob a fish?',
      'Yes, Bob was a fish.',
    ]);
  });

  test('clip voice finds spans of lines and near matches', () {
    final v = ClipVoice(
      audioPath: '/x.mp3',
      cues: _lib().courses.single.units.single.mainTrack!.cues,
      fallback: FakeVoice(),
    );
    final span = v.cueFor('Was Bob a fish? Yes, Bob was a fish.')!;
    expect(span.start, const Duration(milliseconds: 2500));
    expect(span.end, const Duration(milliseconds: 7000));
    expect(v.cueFor('Yes Bob was a fish!')!.start.inMilliseconds, 4500);
    expect(v.cueFor('Yes, Bob was a big fish.')!.start.inMilliseconds, 4500);
    expect(v.cueFor('No.'), isNull);
    expect(v.cueFor('Something else entirely here.'), isNull);
  });

  test('a line the speaker skipped (no time of its own) uses the phone', () {
    final v = ClipVoice(
      audioPath: '/x.mp3',
      cues: [
        Cue(
          const Duration(seconds: 1),
          const Duration(seconds: 3),
          'Bob was a fish.',
        ),
        Cue(
          const Duration(seconds: 3),
          const Duration(seconds: 3),
          'That is it: idiom meaning all.',
        ),
      ],
      fallback: FakeVoice(),
    );
    expect(v.cueFor('Bob was a fish.'), isNotNull);
    expect(v.cueFor('That is it: idiom meaning all.'), isNull);
  });

  test('unit voice uses the recordings in order, else the phone', () async {
    final u = _lib().courses.single.units.single;
    final s = _state(_lib());
    final v = await AjVoice.forTracks(s, u.tracks);
    expect(made.map((c) => c.source), [
      'https://example.com/a.mp3',
      'https://example.com/m.mp3',
    ]);
    await v.speak('Was Bob a fish?');
    expect(made.first.spoken, ['Was Bob a fish?']);
    expect((s.voice as FakeVoice).spoken, isEmpty);
    final none = await AjVoice.forTracks(s, const []);
    await none.speak('Hello there.');
    expect((s.voice as FakeVoice).spoken, ['Hello there.']);
  });

  testWidgets('transcript follows the audio, jumps and repeats a sentence', (
    tester,
  ) async {
    _smallPhone(tester);
    final player = FakePlayer();
    lessonPlayerFactory = () => player;
    final lib = _lib();
    final s = _state(lib);
    final u = lib.courses.single.units.single;
    final t = u.mainTrack!;
    s.settings.hideTextFirst = false;
    await tester.pumpWidget(_wrap(s, AjTrackScreen(unit: u, track: t)));
    await tester.pumpAndSettle();
    expect(find.textContaining('do máy nghe chép'), findsOneWidget);
    await tester.tap(find.text('Nghe trực tuyến'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    player.pos.add(const Duration(milliseconds: 3000));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.text('Was Bob a fish?')).style?.fontWeight,
      FontWeight.w700,
    );
    expect(
      tester.widget<Text>(find.text('Bob was a fish.')).style?.fontWeight,
      isNot(FontWeight.w700),
    );

    await tester.tap(find.text('Yes, Bob was a fish.'));
    await tester.pumpAndSettle();
    expect(player.at, const Duration(milliseconds: 4500));
    expect(player.isPlaying, isTrue);

    await tester.tap(find.text('Lặp câu đang nghe'));
    await tester.pumpAndSettle();
    player.pos.add(const Duration(milliseconds: 7100));
    await tester.pumpAndSettle();
    expect(player.at, const Duration(milliseconds: 4500));

    // Practice this track with the recorded voice.
    await tester.scrollUntilVisible(find.text('Đọc theo, chấm'), 200);
    await tester.tap(find.text('Đọc theo, chấm'));
    await tester.pumpAndSettle();
    expect(find.byType(ShadowScreen), findsOneWidget);
    expect(player.isPlaying, isFalse);
    await tester.tap(find.byIcon(Icons.volume_up).first);
    await tester.pumpAndSettle();
    expect(made.single.spoken, ['Bob was a fish.']);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('unit practice screens get the recorded voice', (tester) async {
    _smallPhone(tester);
    final lib = _lib();
    final s = _state(lib);
    final u = lib.courses.single.units.single;
    await tester.pumpWidget(_wrap(s, AjUnitScreen(unitId: u.id)));
    await tester.pumpAndSettle();

    Future<void> open(String label, Type screen) async {
      await tester.scrollUntilVisible(find.text(label), 200);
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(find.byType(screen), findsOneWidget, reason: label);
      expect(tester.takeException(), isNull, reason: label);
      Navigator.of(tester.element(find.byType(screen))).pop();
      await tester.pumpAndSettle();
    }

    await open('Mini-story: trả lời to', MiniStoryScreen);
    expect(made.first.track.kind, AjKind.ms, reason: 'mini-story looks first');
    made.clear();
    await open('Đọc theo, chấm phát âm', ShadowScreen);
    expect(made.first.track.kind, AjKind.main);
    await open('Nghe chép', DictationScreen);
    made.clear();
    await open('Kiểm tra nghe', AjGapScreen);
    expect(made.first.spoken, isNotEmpty, reason: 'gap check reads a sentence');
    expect((s.voice as FakeVoice).spoken, isEmpty);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });
}
