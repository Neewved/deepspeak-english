import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import '../logic/text_tools.dart';
import '../models/imported.dart';
import 'speech.dart';

/// Plays the original recording for a sentence when the transcript has
/// timings (.srt/.vtt), and falls back to the phone's voice otherwise.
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

  Cue? cueFor(String text) {
    final k = normalizeWords(text).join(' ');
    if (k.isEmpty) return null;
    for (var i = 0; i < cues.length; i++) {
      if (_keys[i] == k) return cues[i];
    }
    for (var i = 0; i < cues.length; i++) {
      if (_keys[i].contains(k)) return cues[i];
    }
    return null;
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
      await p.setFilePath(audioPath);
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
