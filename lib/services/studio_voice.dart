import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';

import '../logic/text_tools.dart';
import 'speech.dart';

/// One recorded line: which file, where it starts and ends, and when each
/// of its words starts (from the line's start), all in milliseconds.
class StudioClip {
  const StudioClip(this.file, this.start, this.end, this.words);
  final int file;
  final int start;
  final int end;
  final List<int> words;

  Duration get length => Duration(milliseconds: end - start);
}

/// The narrators the learner can pick in Settings: id, name, how it sounds.
/// Each one has its own lines and paragraphs in assets/voice/ID/; single
/// words are shared.
const narrators = <(String, String, String)>[
  ('ryan', 'Ryan', 'Giọng Mỹ sôi nổi, lên xuống giọng nhiều'),
  ('dan', 'Dan', 'Giọng Mỹ tự nhiên như đang trò chuyện'),
  ('brit', 'Giọng Anh', 'Giọng Anh hăng hái, nhấn mạnh từ quan trọng'),
];

const defaultNarrator = 'ryan';

/// The recorded lines: an index from the line's words to its clip.
class StudioLibrary {
  StudioLibrary(this.files, this.clips);

  /// Asset paths of the audio files.
  final List<String> files;
  final Map<String, StudioClip> clips;

  static String key(String text) => normalizeWords(text).join(' ');

  StudioClip? operator [](String text) => clips[key(text)];

  factory StudioLibrary.fromJson(Map<String, dynamic> j) {
    final files = (j['files'] as List).cast<String>();
    final items = j['items'] as Map<String, dynamic>;
    return StudioLibrary(files, {
      for (final e in items.entries)
        e.key: () {
          final v = e.value as List;
          return StudioClip(
            v[0] as int,
            v[1] as int,
            v[2] as int,
            (v[3] as List).cast<int>(),
          );
        }(),
    });
  }

  /// [over] laid on top of this library: its clips win, its files follow.
  StudioLibrary merge(StudioLibrary over) {
    final shift = files.length;
    return StudioLibrary(
      [...files, ...over.files],
      {
        ...clips,
        for (final e in over.clips.entries)
          e.key: StudioClip(
            e.value.file + shift,
            e.value.start,
            e.value.end,
            e.value.words,
          ),
      },
    );
  }

  /// The shared recordings (single words) with [narrator]'s lines and
  /// paragraphs on top. Without that narrator, the shared ones alone.
  static Future<StudioLibrary?> load(
    AssetBundle bundle, {
    String narrator = defaultNarrator,
  }) async {
    StudioLibrary? base;
    try {
      final raw = await bundle.loadString('assets/voice/index.json');
      base = StudioLibrary.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {}
    try {
      final raw = await bundle.loadString('assets/voice/$narrator/index.json');
      final own = StudioLibrary.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
      return base == null ? own : base.merge(own);
    } catch (_) {
      return base;
    }
  }
}

/// Where each spoken word of [text] sits, as character ranges. A token that
/// normalizes to several words (like "50%") repeats its range.
List<(int, int)> wordSpans(String text) {
  final out = <(int, int)>[];
  for (final m in RegExp(r'[^\s\-–—/]+').allMatches(text)) {
    final n = normalizeWords(m.group(0)!).length;
    for (var i = 0; i < n; i++) {
      out.add((m.start, m.end));
    }
  }
  return out;
}

/// A natural recorded voice for the app's own lessons, words and games.
/// Lines that were recorded play from the bundled audio, with the spoken word
/// highlighted; anything else is read by [fallback], the phone's voice.
class StudioVoice implements Voice, FlowVoice {
  StudioVoice({
    required this.fallback,
    this.library,
    this.enabled = true,
    this.narrator = defaultNarrator,
    this.loader,
  }) {
    // While the phone reads, its word and state show through this voice.
    fallback.wordRange.addListener(() {
      final r = fallback.wordRange.value;
      if (_usingFallback) {
        _range.value = r;
      } else if (_partAt != null && r != null) {
        _range.value = (_partAt! + r.$1, _partAt! + r.$2);
      }
    });
    fallback.speaking.addListener(() {
      if (_usingFallback) _speaking.value = fallback.speaking.value;
    });
  }

  final Voice fallback;
  StudioLibrary? library;

  /// Who reads the recorded lines (an id from [narrators]).
  String narrator;

  /// Loads a narrator's library, for [useNarrator].
  final Future<StudioLibrary?> Function(String narrator)? loader;

  /// Switches to another narrator's recordings.
  Future<void> useNarrator(String id) async {
    final load = loader;
    if (id == narrator || load == null) return;
    final lib = await load(id);
    await stop();
    for (final p in _players) {
      await p?.dispose();
    }
    _players.clear();
    _loaded.clear();
    narrator = id;
    library = lib;
  }

  /// Off: always use the phone's voice.
  bool enabled;

  /// Short lines the app says outside the lessons.
  static const uiLines = [
    'Hello! Nice to meet you.',
    'Hello! This is how I sound.',
    'Hello, this is a test.',
    'I feel great! I love speaking English!',
    "Let's go!",
  ];

  /// How a long text is cut into recorded lines.
  static List<String> pieces(String text) {
    final parts = splitSentences(text);
    return parts.isEmpty ? [text.trim()] : parts;
  }

  final List<AudioPlayer?> _players = [];
  final List<bool> _loaded = [];
  final _speaking = ValueNotifier<bool>(false);
  final _range = ValueNotifier<(int, int)?>(null);
  Duration _last = Duration.zero;
  int _run = 0;
  AudioPlayer? _current;

  bool _usingFallback = false;

  /// How many recorded clips played to the end (for checks on a phone).
  int playedClips = 0;

  /// Where the line the phone is reading starts, when it reads one line in
  /// the middle of recorded ones.
  int? _partAt;

  @override
  ValueListenable<(int, int)?> get wordRange => _range;

  @override
  ValueListenable<bool> get speaking => _speaking;

  @override
  Duration get lastDuration => _last;

  @override
  Future<void> configure({required String accent, double pitch = 1.0}) =>
      fallback.configure(accent: accent, pitch: pitch);

  /// The recorded clips that together say [text], each with where its text
  /// starts in [text]. A line that was not recorded has no clip: the phone
  /// reads just that line. Null when nothing of [text] was recorded.
  List<(StudioClip?, int, String)>? plan(String text) {
    final lib = library;
    if (!enabled || lib == null) return null;
    final whole = lib[text];
    if (whole != null) return [(whole, 0, text)];
    final out = <(StudioClip?, int, String)>[];
    var from = 0;
    for (final p in pieces(text)) {
      final at = text.indexOf(p, from);
      final start = at < 0 ? from : at;
      out.add((lib[p], start, p));
      from = start + p.length;
    }
    return out.any((s) => s.$1 != null) ? out : null;
  }

  /// Whether every line of [text] was recorded.
  bool hasRecording(String text) =>
      plan(text)?.every((s) => s.$1 != null) ?? false;

  Future<AudioPlayer> _player(int file) async {
    while (_players.length <= file) {
      _players.add(null);
      _loaded.add(false);
    }
    final p = _players[file] ??= AudioPlayer();
    if (!_loaded[file]) {
      await p.setAudioSource(
        AudioSource.asset(library!.files[file]),
        preload: true,
      );
      _loaded[file] = true;
    }
    return p;
  }

  @override
  Future<void> speak(String text, {double speed = 1.0}) async {
    final steps = plan(text);
    if (steps == null) {
      await stop();
      _usingFallback = true;
      await fallback.speak(text, speed: speed);
      _last = fallback.lastDuration;
      return;
    }
    await stop();
    _usingFallback = false;
    final run = ++_run;
    final sw = Stopwatch()..start();
    _speaking.value = true;
    try {
      for (final (clip, offset, part) in steps) {
        if (run != _run) break;
        if (clip == null) {
          _partAt = offset;
          try {
            await fallback.speak(part, speed: speed);
          } finally {
            _partAt = null;
          }
          continue;
        }
        final ok = await _play(clip, offset, part, speed, run);
        if (!ok) {
          // The recording could not play: let the phone read the rest.
          if (run == _run) {
            _usingFallback = true;
            await fallback.speak(text.substring(offset), speed: speed);
          }
          break;
        }
      }
    } finally {
      if (run == _run) {
        _speaking.value = false;
        _range.value = null;
      }
      _last = sw.elapsed;
    }
  }

  /// The take of a whole paragraph made of [sentences], with where each
  /// sentence's first word sits in it. Null when there is none.
  (StudioClip, List<int>)? flowPlan(List<String> sentences) {
    final lib = library;
    if (!enabled || lib == null || sentences.isEmpty) return null;
    final clip = lib[sentences.join(' ')];
    if (clip == null) return null;
    final firsts = <int>[];
    var n = 0;
    for (final s in sentences) {
      firsts.add(n);
      n += normalizeWords(s).length;
    }
    // The take's words must be the paragraph's words, one for one.
    if (n != clip.words.length) return null;
    return (clip, firsts);
  }

  @override
  Future<bool> speakFlow(
    List<String> sentences,
    int from, {
    double speed = 1.0,
    void Function(int sentence)? onSentence,
  }) async {
    final plan = flowPlan(sentences);
    if (plan == null || from < 0 || from >= sentences.length) return false;
    final (clip, firsts) = plan;
    await stop();
    _usingFallback = false;
    final run = ++_run;
    final sw = Stopwatch()..start();
    _speaking.value = true;
    final spans = [for (final s in sentences) wordSpans(s)];
    // Start a little before the sentence's first word, never inside the
    // word before it.
    final first = clip.words[firsts[from]];
    final prev = firsts[from] > 0 ? clip.words[firsts[from] - 1] : 0;
    final skip = from == 0 ? 0 : (first - 120).clamp(prev + 1, first);
    var current = -1;
    try {
      final p = await _player(clip.file);
      if (run != _run) return true;
      _current = p;
      await p.setClip(
        start: Duration(milliseconds: clip.start + skip),
        end: Duration(milliseconds: clip.end),
      );
      await p.setSpeed(speed.clamp(0.5, 2.0));
      await p.seek(Duration.zero);
      void at(int ms) {
        var i = -1;
        for (var k = 0; k < clip.words.length; k++) {
          if (clip.words[k] <= ms) i = k;
        }
        if (i < firsts[from]) i = firsts[from];
        var s = from;
        while (s + 1 < sentences.length && firsts[s + 1] <= i) {
          s++;
        }
        if (s != current) {
          current = s;
          onSentence?.call(s);
        }
        final w = i - firsts[s];
        if (w >= 0 && w < spans[s].length) _range.value = spans[s][w];
      }

      at(skip);
      final done = Completer<void>();
      final subs = <StreamSubscription<dynamic>>[
        p.processingStateStream.listen((st) {
          if (st == ProcessingState.completed && !done.isCompleted) {
            done.complete();
          }
        }),
        p.positionStream.listen((pos) {
          if (run == _run) at(skip + pos.inMilliseconds);
        }),
      ];
      unawaited(p.play());
      final limit = Duration(
        milliseconds:
            ((clip.end - clip.start - skip) / speed.clamp(0.5, 2.0)).round() +
            8000,
      );
      await done.future.timeout(limit, onTimeout: () {});
      for (final s in subs) {
        await s.cancel();
      }
      if (run == _run) await p.pause();
      if (done.isCompleted) playedClips++;
      return true;
    } catch (_) {
      if (run == _run) {
        _speaking.value = false;
        _range.value = null;
      }
      return false;
    } finally {
      if (run == _run) {
        _speaking.value = false;
        _range.value = null;
      }
      _last = sw.elapsed;
    }
  }

  Future<bool> _play(
    StudioClip clip,
    int offset,
    String part,
    double speed,
    int run,
  ) async {
    final spans = wordSpans(part);
    try {
      final p = await _player(clip.file);
      if (run != _run) return true;
      _current = p;
      await p.setClip(
        start: Duration(milliseconds: clip.start),
        end: Duration(milliseconds: clip.end),
      );
      await p.setSpeed(speed.clamp(0.5, 2.0));
      await p.seek(Duration.zero);
      final done = Completer<void>();
      final subs = <StreamSubscription<dynamic>>[
        p.processingStateStream.listen((s) {
          if (s == ProcessingState.completed && !done.isCompleted) {
            done.complete();
          }
        }),
        p.positionStream.listen((pos) {
          if (run != _run) return;
          final ms = pos.inMilliseconds;
          var i = -1;
          for (var k = 0; k < clip.words.length; k++) {
            if (clip.words[k] <= ms) i = k;
          }
          if (i >= 0 && i < spans.length) {
            final (a, b) = spans[i];
            _range.value = (offset + a, offset + b);
          }
        }),
      ];
      unawaited(p.play());
      final limit = Duration(
        milliseconds:
            ((clip.end - clip.start) / speed.clamp(0.5, 2.0)).round() + 8000,
      );
      await done.future.timeout(limit, onTimeout: () {});
      for (final s in subs) {
        await s.cancel();
      }
      if (run == _run) await p.pause();
      if (done.isCompleted) playedClips++;
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> stop() async {
    _run++;
    _speaking.value = false;
    _range.value = null;
    await _current?.pause();
    await fallback.stop();
  }

  Future<void> dispose() async {
    for (final p in _players) {
      await p?.dispose();
    }
  }
}
