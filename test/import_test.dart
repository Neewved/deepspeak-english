import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:deepspeak/app_state.dart';
import 'package:deepspeak/logic/importer.dart';
import 'package:deepspeak/models/imported.dart';
import 'package:deepspeak/models/lesson.dart';
import 'package:deepspeak/screens/imported_lesson_screen.dart';
import 'package:deepspeak/screens/library_screen.dart';
import 'package:deepspeak/screens/lessons_screen.dart';
import 'package:archive/archive_io.dart';
import 'package:deepspeak/services/clip_voice.dart';
import 'package:deepspeak/services/lesson_player.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

class FakePlayer implements LessonPlayer {
  final pos = StreamController<Duration>.broadcast();
  final playing = StreamController<bool>.broadcast();
  final done = StreamController<void>.broadcast();
  bool isPlaying = false;
  double speed = 1;
  Duration at = Duration.zero;

  @override
  Future<Duration?> load(String path) async => const Duration(minutes: 3);
  @override
  Stream<Duration> get position => pos.stream;
  @override
  Stream<bool> get playingStream => playing.stream;
  @override
  Stream<void> get completed => done.stream;
  @override
  Future<void> play() async {
    isPlaying = true;
    playing.add(true);
  }

  @override
  Future<void> pause() async {
    isPlaying = false;
    playing.add(false);
  }

  @override
  Future<void> seek(Duration to) async {
    at = to;
    pos.add(to);
  }

  @override
  Future<void> setSpeed(double s) async => speed = s;
  @override
  Future<void> dispose() async {}
}

void _touch(Directory root, String rel, [String body = 'x']) {
  final f = File('${root.path}/$rel');
  f.parent.createSync(recursive: true);
  f.writeAsStringSync(body);
}

AppState _state({List<ImportedCourse>? courses}) => AppState(
  voice: FakeVoice(),
  ear: FakeEar(),
  lessons: [
    for (final l
        in (jsonDecode(File('assets/lessons.json').readAsStringSync())
                as Map<String, dynamic>)['lessons']
            as List)
      Lesson.fromJson(l as Map<String, dynamic>),
  ],
  courses: courses,
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('natural sort puts 2 before 10', () {
    final names = ['Lesson 10.mp3', 'Lesson 2.mp3', 'lesson 1.mp3'];
    names.sort(naturalCompare);
    expect(names, ['lesson 1.mp3', 'Lesson 2.mp3', 'Lesson 10.mp3']);
  });

  test('scan folder: sections, order and transcript matching', () {
    final root = Directory.systemTemp.createTempSync('ds_import');
    addTearDown(() => root.deleteSync(recursive: true));
    _touch(root, '10 Last/a.mp3');
    _touch(root, '2 Second/02 Mini Story.mp3');
    _touch(root, '2 Second/02_mini_story.txt', 'Hello there. How are you?');
    _touch(root, '2 Second/01 Main.m4a');
    _touch(root, '2 Second/Text/01 Main.srt');
    _touch(root, '2 Second/01 Main.txt');
    _touch(root, '1 First/only.mp3');
    _touch(root, '1 First/transcript.txt');
    _touch(root, '1 First/notes.pdf');
    _touch(root, '.hidden/x.mp3');
    _touch(root, '__MACOSX/1 First/._only.mp3');

    final c = scanFolder(root, courseId: 'c1', name: 'Course');
    expect(c.lessons.map((l) => l.title), [
      'only',
      '01 Main',
      '02 Mini Story',
      'a',
    ]);
    expect(c.sections, ['1 First', '2 Second', '10 Last']);
    // one audio + one text in a folder pair up despite different names
    expect(c.lessons[0].transcriptPath, endsWith('1 First/transcript.txt'));
    // same folder wins over another folder
    expect(c.lessons[1].transcriptPath, endsWith('2 Second/01 Main.txt'));
    // names match ignoring case, spaces and underscores
    expect(c.lessons[2].transcriptPath, endsWith('02_mini_story.txt'));
    expect(c.lessons[3].hasTranscript, isFalse);
    expect(c.transcriptCount, 3);
    expect(c.lessons.first.id, 'c1:0');

    final back = ImportedCourse.fromJson(
      jsonDecode(jsonEncode(c.toJson())) as Map<String, dynamic>,
    );
    expect(back.lessons.length, 4);
    expect(back.lessons[2].transcriptPath, c.lessons[2].transcriptPath);
  });

  test('transcript in another folder is found by name', () {
    final root = Directory.systemTemp.createTempSync('ds_import2');
    addTearDown(() => root.deleteSync(recursive: true));
    _touch(root, 'Audio/Day 1.mp3');
    _touch(root, 'Audio/Day 2.mp3');
    _touch(root, 'Text/day-1.srt');
    final c = scanFolder(root, courseId: 'c2');
    expect(c.lessons[0].transcriptPath, endsWith('Text/day-1.srt'));
    expect(c.lessons[1].hasTranscript, isFalse);
  });

  test('parse srt into timed cues and text', () {
    const srt =
        '﻿1\r\n00:00:01,000 --> 00:00:03,500\r\n<i>Hello</i> there.\r\n\r\n'
        '2\n00:00:04,000 --> 00:00:06,250\nHow are\nyou today?\n\n';
    final t = parseTranscript(srt, '.srt');
    expect(t.timed, isTrue);
    expect(t.cues.length, 2);
    expect(t.cues[0].text, 'Hello there.');
    expect(t.cues[0].start, const Duration(seconds: 1));
    expect(t.cues[1].end, const Duration(seconds: 6, milliseconds: 250));
    expect(t.cues[1].text, 'How are you today?');
    expect(t.paragraphs.join(' '), 'Hello there. How are you today?');
  });

  test('parse vtt and txt', () {
    const vtt =
        'WEBVTT\n\n00:01.000 --> 00:02.500 align:start\nGood morning.\n';
    final v = parseTranscript(vtt, '.vtt');
    expect(v.cues.single.text, 'Good morning.');
    expect(v.cues.single.end, const Duration(seconds: 2, milliseconds: 500));

    const txt = 'One. Two. Three. Four. Five. Six. Seven.\n\nNew part\nhere.';
    final t = parseTranscript(txt, '.txt');
    expect(t.timed, isFalse);
    expect(t.paragraphs, [
      'One. Two. Three. Four. Five.',
      'Six. Seven.',
      'New part here.',
    ]);
  });

  test('zip with one top folder unpacks to that folder', () async {
    final tmp = Directory.systemTemp.createTempSync('ds_zip');
    addTearDown(() => tmp.deleteSync(recursive: true));
    final src = Directory('${tmp.path}/src')..createSync();
    _touch(src, 'Course-main/01 Day/01 Story.mp3');
    _touch(src, 'Course-main/01 Day/01 Story.txt', 'A man walks.');
    _touch(src, 'Course-main/02 Day/02 Story.mp3');
    final zip = '${tmp.path}/c.zip';
    final enc = ZipFileEncoder()..create(zip);
    await enc.addDirectory(
      Directory('${src.path}/Course-main'),
      includeDirName: true,
    );
    await enc.close();
    final out = Directory('${tmp.path}/out')..createSync();
    await extractFileToDisk(zip, out.path);
    final root = courseRoot(out);
    expect(baseName(root.path), 'Course-main');
    final c = scanFolder(root, courseId: 'z');
    expect(c.sections, ['01 Day', '02 Day']);
    expect(c.lessons.first.hasTranscript, isTrue);
  });

  test('clip voice finds the line that holds a sentence', () {
    final t = parseTranscript(
      '1\n00:00:01,000 --> 00:00:04,000\nHe walks. Then he runs!\n\n'
          '2\n00:00:04,000 --> 00:00:06,000\nIt is 5 o\'clock.\n',
      '.srt',
    );
    final v = ClipVoice(
      audioPath: '/x.mp3',
      cues: t.cues,
      fallback: FakeVoice(),
    );
    expect(v.cueFor('Then he runs!')!.start, const Duration(seconds: 1));
    expect(v.cueFor('It is 5 o\'clock.')!.start, const Duration(seconds: 4));
    expect(v.cueFor('Something else.'), isNull);
  });

  test('practice lesson from a transcript', () {
    final l = ImportedLesson(
      id: 'c:0',
      title: 'Day 1',
      section: '',
      audioPath: '/x.mp3',
    );
    final p = lessonFromTranscript(
      l,
      parseTranscript('He walks to the park every day. It is sunny.', '.txt'),
    );
    expect(p.id, 'c:0');
    expect(p.sentences.length, 2);
    expect(p.dictationSentences.length, 2);
  });

  group('screens', () {
    final course = ImportedCourse(
      id: 'c9',
      name: 'My course',
      root: '/tmp/x',
      lessons: [
        ImportedLesson(
          id: 'c9:0',
          title: '01 Main story with a fairly long title for a small phone',
          section: '1 First section',
          audioPath: '/tmp/x/a.mp3',
          transcriptPath: '/tmp/x/a.srt',
        ),
        ImportedLesson(
          id: 'c9:1',
          title: '02 Mini story',
          section: '1 First section',
          audioPath: '/tmp/x/b.mp3',
          transcriptPath: '/tmp/x/b.txt',
        ),
        ImportedLesson(
          id: 'c9:2',
          title: '03 POV',
          section: '2 Second',
          audioPath: '/tmp/x/c.mp3',
        ),
      ],
    );
    late FakePlayer player;

    setUp(() {
      player = FakePlayer();
      lessonPlayerFactory = () => player;
      transcriptLoader = (l) async {
        if (l.transcriptPath == null) return null;
        if (l.transcriptPath!.endsWith('.srt')) {
          return parseTranscript(
            '1\n00:00:01,000 --> 00:00:03,000\nHe walks to the park.\n\n'
                '2\n00:00:03,000 --> 00:00:05,000\nIt is sunny today.\n',
            '.srt',
          );
        }
        return parseTranscript('She reads a book. She likes it.', '.txt');
      };
    });

    testWidgets('library lists courses and opens a course', (tester) async {
      final s = _state(courses: [course]);
      await tester.pumpWidget(
        AppScope(
          state: s,
          child: const MaterialApp(home: LessonsScreen()),
        ),
      );
      expect(find.text('Bài nghe của bạn'), findsOneWidget);
      expect(find.text('1 khóa · 3 bài'), findsOneWidget);
      await tester.tap(find.text('Bài nghe của bạn'));
      await tester.pumpAndSettle();
      expect(find.text('Nhập file .zip (khuyên dùng)'), findsOneWidget);
      expect(find.text('My course'), findsOneWidget);
      expect(
        find.textContaining('3 bài · 2 phần · 2 bài có lời'),
        findsOneWidget,
      );
      await tester.tap(find.text('My course'));
      await tester.pumpAndSettle();
      expect(find.text('2 Second'), findsOneWidget);
      expect(find.textContaining('chưa có lời'), findsOneWidget);
    });

    testWidgets('lesson player counts a full listen and loops', (tester) async {
      final s = _state(courses: [course]);
      s.settings.hideTextFirst = true;
      await tester.pumpWidget(
        AppScope(
          state: s,
          child: MaterialApp(
            home: ImportedLessonScreen(course: course, index: 0),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Lời đang ẩn'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.play_arrow));
      await tester.pump();
      expect(player.isPlaying, isTrue);
      await tester.tap(find.text('1.5×'));
      await tester.pump();
      expect(player.speed, 1.5);

      player.done.add(null);
      await tester.pumpAndSettle();
      expect(s.progress.lesson('c9:0').listens, 1);
      expect(find.text('He walks to the park.'), findsOneWidget);
      expect(player.isPlaying, isFalse);

      await tester.tap(find.text('Nghe lặp lại liên tục'));
      await tester.pump();
      player.done.add(null);
      await tester.pump();
      expect(s.progress.lesson('c9:0').listens, 2);
      expect(player.isPlaying, isTrue);

      // timed line highlights and seeks
      player.pos.add(const Duration(seconds: 4));
      await tester.pump();
      await tester.ensureVisible(find.text('He walks to the park.'));
      await tester.pump();
      await tester.tap(find.text('He walks to the park.'));
      await tester.pump();
      expect(player.at, const Duration(seconds: 1));
      expect(find.text('Đọc theo, chấm'), findsOneWidget);
      expect(find.text('Nghe chép'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('lesson without transcript explains how to add one', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2160);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final s = _state(courses: [course]);
      for (final i in [0, 1, 2]) {
        await tester.pumpWidget(
          AppScope(
            state: s,
            child: MaterialApp(
              home: ImportedLessonScreen(
                key: ValueKey(i),
                course: course,
                index: i,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      await tester.drag(find.byType(ListView), const Offset(0, -700));
      await tester.pumpAndSettle();
      expect(find.textContaining('chưa có lời'), findsOneWidget);
      expect(find.text('Nghe chép'), findsNothing);
      await tester.pumpWidget(
        AppScope(
          state: s,
          child: const MaterialApp(home: LibraryScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  });
}
