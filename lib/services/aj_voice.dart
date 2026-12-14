import 'package:flutter/foundation.dart';

import '../app_state.dart';
import '../models/aj.dart';
import 'clip_voice.dart';
import 'speech.dart';

/// Builds the voice that plays one track's sentences from its recording.
/// Tests swap this out so no real audio player is created.
Voice Function(AjTrack track, String source, Voice fallback) ajClipFactory = (
  t,
  source,
  fallback,
) => ClipVoice(audioPath: source, cues: t.cues, fallback: fallback);

/// Plays each sentence in AJ's own voice from whichever track holds it, and
/// falls back to the phone's voice for text that no recording covers.
class AjVoice implements Voice {
  AjVoice(this.parts, this.fallback);

  /// Clip voices in the order to look for a sentence.
  final List<Voice> parts;
  final Voice fallback;

  final _speaking = ValueNotifier<bool>(false);
  final _range = ValueNotifier<(int, int)?>(null);
  Duration _last = Duration.zero;

  bool get hasRecording => parts.isNotEmpty;

  @override
  ValueListenable<(int, int)?> get wordRange => _range;
  @override
  ValueListenable<bool> get speaking => _speaking;
  @override
  Duration get lastDuration => _last;

  @override
  Future<void> configure({required String accent, double pitch = 1.0}) =>
      fallback.configure(accent: accent, pitch: pitch);

  Voice _pick(String text) {
    for (final p in parts) {
      if (p is ClipVoice && p.cueFor(text) != null) return p;
      if (p is! ClipVoice) return p;
    }
    return fallback;
  }

  @override
  Future<void> speak(String text, {double speed = 1.0}) async {
    final v = _pick(text);
    _speaking.value = true;
    try {
      await v.speak(text, speed: speed);
      _last = v.lastDuration;
    } finally {
      _speaking.value = false;
    }
  }

  @override
  Future<void> stop() async {
    for (final p in parts) {
      await p.stop();
    }
    await fallback.stop();
    _speaking.value = false;
  }

  Future<void> dispose() async {
    for (final p in parts) {
      if (p is ClipVoice) await p.dispose();
    }
  }

  /// A voice for [tracks] (those with sentence timings), playing the
  /// downloaded file when there is one and streaming otherwise.
  static Future<AjVoice> forTracks(AppState app, List<AjTrack> tracks) async {
    final parts = <Voice>[];
    for (final t in tracks) {
      final url = t.url;
      if (!t.hasCues || url == null) continue;
      var source = url;
      try {
        if (await app.ajAudio.has(t)) {
          source = (await app.ajAudio.fileFor(t)).path;
        }
      } catch (_) {}
      parts.add(ajClipFactory(t, source, app.voice));
    }
    return AjVoice(parts, app.voice);
  }
}
