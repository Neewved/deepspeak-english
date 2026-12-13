import 'dart:convert';
import 'dart:io';

import '../models/imported.dart';
import '../models/lesson.dart';
import 'text_tools.dart';

const audioExtensions = {'.mp3', '.m4a', '.wav', '.aac', '.ogg', '.flac'};
const textExtensions = {'.txt', '.srt', '.vtt'};

String extOf(String path) {
  final name = baseName(path);
  final i = name.lastIndexOf('.');
  return i <= 0 ? '' : name.substring(i).toLowerCase();
}

String baseName(String path) {
  final parts = path.split(RegExp(r'[/\\]'));
  return parts.isEmpty ? path : parts.last;
}

String stem(String path) {
  final name = baseName(path);
  final i = name.lastIndexOf('.');
  return i <= 0 ? name : name.substring(0, i);
}

/// Key used to pair an audio file with its transcript.
String matchKey(String path) =>
    stem(path).toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

/// Readable title from a file name: "03_mini_story.mp3" -> "03 mini story".
String prettyTitle(String path) {
  var s = stem(path).replaceAll(RegExp(r'[_]+'), ' ');
  s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
  return s.isEmpty ? baseName(path) : s;
}

/// Compares names so that "2" comes before "10".
int naturalCompare(String a, String b) {
  final re = RegExp(r'(\d+)|(\D+)');
  final ma = re.allMatches(a.toLowerCase()).toList();
  final mb = re.allMatches(b.toLowerCase()).toList();
  for (var i = 0; i < ma.length && i < mb.length; i++) {
    final x = ma[i].group(0)!, y = mb[i].group(0)!;
    final nx = int.tryParse(x), ny = int.tryParse(y);
    final c = (nx != null && ny != null) ? nx.compareTo(ny) : x.compareTo(y);
    if (c != 0) return c;
  }
  return ma.length.compareTo(mb.length);
}

bool _hidden(String rel) => rel
    .split('/')
    .any((p) => p.startsWith('.') || p == '__MACOSX' || p.startsWith('~'));

/// Finds every audio file under [root] and turns each into a lesson.
///
/// Rules:
/// - each sub folder becomes a section, sorted by name ("2" before "10");
/// - a transcript is a .txt, .srt or .vtt with the same name as the audio,
///   in the same folder or anywhere else in the course;
/// - a folder with one audio file and one text file pairs them anyway.
ImportedCourse scanFolder(
  Directory root, {
  required String courseId,
  String? name,
  bool ownsFiles = false,
}) {
  final rootPath = root.absolute.path.replaceAll('\\', '/');
  final audio = <String>[];
  final texts = <String>[];
  for (final e in root.listSync(recursive: true, followLinks: false)) {
    if (e is! File) continue;
    final p = e.absolute.path.replaceAll('\\', '/');
    final rel = p.startsWith(rootPath) ? p.substring(rootPath.length) : p;
    if (_hidden(rel.replaceFirst(RegExp(r'^/'), ''))) continue;
    final ext = extOf(p);
    if (audioExtensions.contains(ext)) audio.add(p);
    if (textExtensions.contains(ext)) texts.add(p);
  }

  String dirOf(String p) => p.substring(0, p.lastIndexOf('/'));
  String section(String p) {
    final d = dirOf(p);
    if (d.length <= rootPath.length) return '';
    return d.substring(rootPath.length + 1);
  }

  // Prefer .srt/.vtt (timed) over .txt when both exist.
  int textRank(String p) => extOf(p) == '.txt' ? 1 : 0;
  final byKey = <String, List<String>>{};
  for (final t in texts) {
    byKey.putIfAbsent(matchKey(t), () => []).add(t);
  }
  final audioByDir = <String, List<String>>{};
  final textByDir = <String, List<String>>{};
  for (final a in audio) {
    audioByDir.putIfAbsent(dirOf(a), () => []).add(a);
  }
  for (final t in texts) {
    textByDir.putIfAbsent(dirOf(t), () => []).add(t);
  }

  String? transcriptFor(String a) {
    final same = byKey[matchKey(a)];
    if (same != null && same.isNotEmpty) {
      final sorted = [...same]
        ..sort((x, y) {
          final sameDirX = dirOf(x) == dirOf(a) ? 0 : 1;
          final sameDirY = dirOf(y) == dirOf(a) ? 0 : 1;
          if (sameDirX != sameDirY) return sameDirX - sameDirY;
          return textRank(x) - textRank(y);
        });
      return sorted.first;
    }
    final d = dirOf(a);
    final dirTexts = textByDir[d] ?? const [];
    final dirAudio = audioByDir[d] ?? const [];
    if (dirAudio.length == 1 && dirTexts.isNotEmpty) {
      final distinct = {for (final t in dirTexts) matchKey(t)};
      if (distinct.length == 1) {
        return ([...dirTexts]..sort((x, y) => textRank(x) - textRank(y))).first;
      }
    }
    return null;
  }

  audio.sort((a, b) {
    final c = naturalCompare(section(a), section(b));
    return c != 0 ? c : naturalCompare(baseName(a), baseName(b));
  });

  return ImportedCourse(
    id: courseId,
    name: name ?? prettyTitle(rootPath),
    root: rootPath,
    ownsFiles: ownsFiles,
    lessons: [
      for (var i = 0; i < audio.length; i++)
        ImportedLesson(
          id: '$courseId:$i',
          title: prettyTitle(audio[i]),
          section: section(audio[i]),
          audioPath: audio[i],
          transcriptPath: transcriptFor(audio[i]),
        ),
    ],
  );
}

/// The folder to scan inside an unpacked zip: skips wrappers that hold only
/// one folder (a zip usually holds one top folder).
Directory courseRoot(Directory out) {
  var root = out;
  while (true) {
    final kids = root
        .listSync()
        .where((e) => !baseName(e.path).startsWith('.'))
        .where((e) => baseName(e.path) != '__MACOSX')
        .toList();
    if (kids.length == 1 && kids.first is Directory) {
      root = kids.first as Directory;
    } else {
      return root;
    }
  }
}

Duration? _time(String s) {
  final m = RegExp(r'(?:(\d+):)?(\d{1,2}):(\d{2})[.,](\d{1,3})')
      .firstMatch(s.trim());
  if (m == null) return null;
  final ms = int.parse(m.group(4)!.padRight(3, '0'));
  return Duration(
    hours: int.tryParse(m.group(1) ?? '0') ?? 0,
    minutes: int.parse(m.group(2)!),
    seconds: int.parse(m.group(3)!),
    milliseconds: ms,
  );
}

String _clean(String s) => s
    .replaceAll(RegExp(r'<[^>]*>'), '')
    .replaceAll(RegExp(r'\{[^}]*\}'), '')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// Groups sentences into paragraphs of at most [size] sentences.
List<String> _chunk(String text, {int size = 5}) {
  final sents = splitSentences(text)
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty);
  final out = <String>[];
  var buf = <String>[];
  for (final s in sents) {
    buf.add(s);
    if (buf.length >= size) {
      out.add(buf.join(' '));
      buf = [];
    }
  }
  if (buf.isNotEmpty) out.add(buf.join(' '));
  return out;
}

/// Reads .txt, .srt or .vtt text into paragraphs (and timed cues).
Transcript parseTranscript(String raw, String ext) {
  raw = raw.replaceAll('﻿', '').replaceAll('\r\n', '\n');
  if (ext == '.srt' || ext == '.vtt') {
    final cues = <Cue>[];
    for (final block in raw.split(RegExp(r'\n\s*\n'))) {
      final lines = block.split('\n').where((l) => l.trim().isNotEmpty);
      Duration? start, end;
      final text = <String>[];
      for (final l in lines) {
        if (l.contains('-->')) {
          final parts = l.split('-->');
          start = _time(parts[0]);
          end = _time(parts[1].trim().split(' ').first);
        } else if (start != null) {
          text.add(l);
        }
      }
      final t = _clean(text.join(' '));
      if (start != null && end != null && t.isNotEmpty) {
        cues.add(Cue(start, end, t));
      }
    }
    final all = cues.map((c) => c.text).join(' ');
    return Transcript(paragraphs: _chunk(all), cues: cues);
  }
  final paragraphs = <String>[];
  for (final block in raw.split(RegExp(r'\n\s*\n'))) {
    final t = _clean(block);
    if (t.isEmpty) continue;
    paragraphs.addAll(_chunk(t));
  }
  return Transcript(paragraphs: paragraphs);
}

Future<Transcript?> loadTranscript(ImportedLesson l) async {
  final p = l.transcriptPath;
  if (p == null) return null;
  try {
    final bytes = await File(p).readAsBytes();
    final raw = utf8.decode(bytes, allowMalformed: true);
    final t = parseTranscript(raw, extOf(p));
    return t.isEmpty ? null : t;
  } catch (_) {
    return null;
  }
}

/// A practice lesson built from an imported transcript, so the reading check
/// and dictation screens can use it.
Lesson lessonFromTranscript(ImportedLesson l, Transcript t) => Lesson(
  id: l.id,
  title: l.title,
  titleVi: l.title,
  level: 2,
  summaryVi: '',
  paragraphs: t.timed ? [for (final c in t.cues) c.text] : t.paragraphs,
  vocab: const [],
  miniStory: const [],
  pov: PovStory('', '', const []),
  speakPrompts: const [],
);
