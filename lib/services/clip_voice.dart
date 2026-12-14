import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import '../logic/text_tools.dart';
import '../models/imported.dart';
import 'speech.dart';

/// Plays the original recording for a sentence when the transcript has
/// timings (.srt/.vtt, or recognised from the audio), and falls back to the
/// phone's voice otherwise. [audioPath] may be a file path or an https URL.
class ClipVoice implements Voice {
  ClipVoice({
    required this.audioPath,
    required this.cues,
    required this.fallback,
  });

  final String audioPath;
  final List<Cue> cues;
  final Voice fallback;

  AudioPlayer? _player;
  final _speaking = ValueNotifier<bool>(false);
  final _range = ValueNotifier<(int, int)?>(null);
  Duration _last = Duration.zero;
  Completer<void>? _done;

  late final List<String> _keys = [
    for (final c in cues) normalizeWords(c.text).join(' '),
  ];

  @override
  ValueListenable<(int, int)?> get wordRange => _range;
  @override
  ValueListenable<bool> get speaking => _speaking;
  @override
  Duration get lastDuration => _last;

  @override
  Future<void> configure({required String accent, double pitch = 1.0}) =>
      fallback.configure(accent: accent, pitch: pitch);

  /// The stretch of the recording that says [text], or null when there is
  /// none or its timing can't be right (too short for that many words), so
  /// the phone voice reads it instead.
  Cue? cueFor(String text) {
    final c = _match(text);
    if (c == null) return null;
    final n = normalizeWords(c.text).length;
    final min = n * 100 < 300 ? 300 : n * 100;
    return (c.end - c.start).inMilliseconds >= min ? c : null;
  }

  Cue? _match(String text) {
    final k = normalizeWords(text).join(' ');
    if (k.isEmpty) return null;
    for (var i = 0; i < cues.length; i++) {
      if (_keys[i] == k) return cues[i];
    }
    if (k.split(' ').length >= 3) {
      for (var i = 0; i < cues.length; i++) {
        if (' ${_keys[i]} '.contains(' $k ')) return cues[i];
      }
    }
    // Several timed lines in a row that together make up the text.
    for (var i = 0; i < cues.length; i++) {
      if (_keys[i].isEmpty || !k.startsWith(_keys[i])) continue;
      var joined = _keys[i];
      for (var j = i + 1; j < cues.length && joined.length < k.length; j++) {
        joined = '$joined ${_keys[j]}';
        if (joined == k) return Cue(cues[i].start, cues[j].end, text);
        if (!k.startsWith(joined)) break;
      }
    }
    // Close enough: most words shared (the recognised text may differ a bit).
    final want = k.split(' ').toSet();
    if (want.length < 3) return null;
    Cue? best;
    var bestScore = 0.0;
    for (var i = 0; i < cues.length; i++) {
      final have = _keys[i].split(' ').toSet();
      final common = want.intersection(have).length;
      final score =
          common / (want.length > have.length ? want.length : have.length);
      if (score > bestScore) {
        bestScore = score;
        best = cues[i];
      }
    }
    return bestScore >= 0.7 ? best : null;
  }

  @override
  Future<void> speak(String text, {double speed = 1.0}) async {
    final cue = cueFor(text);
    if (cue == null) {
      await fallback.speak(text, speed: speed);
      _last = fallback.lastDuration;
      return;
    }
    await stop();
    final p = _player ??= AudioPlayer();
    final done = _done = Completer<void>();
    _speaking.value = true;
    final sw = Stopwatch()..start();
    StreamSubscription<ProcessingState>? sub;
    try {
      if (audioPath.startsWith('http')) {
        await p.setUrl(audioPath);
      } else {
        await p.setFilePath(audioPath);
      }
      await p.setClip(start: cue.start, end: cue.end);
      await p.setSpeed(speed.clamp(0.5, 2.0));
      sub = p.processingStateStream.listen((s) {
        if (s == ProcessingState.completed && !done.isCompleted) {
          done.complete();
        }
      });
      unawaited(p.play());
      await done.future.timeout(
        cue.end - cue.start + const Duration(seconds: 30),
        onTimeout: () {},
      );
      await p.pause();
    } catch (_) {
      if (!done.isCompleted) done.complete();
      await fallback.speak(text, speed: speed);
    } finally {
      await sub?.cancel();
      _last = sw.elapsed;
      _speaking.value = false;
    }
  }

  @override
  Future<void> stop() async {
    final d = _done;
    if (d != null && !d.isCompleted) d.complete();
    await _player?.pause();
    await fallback.stop();
    _speaking.value = false;
  }

  Future<void> dispose() async {
    await _player?.dispose();
    _player = null;
  }
}
