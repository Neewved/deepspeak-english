import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

/// The voice that reads lessons aloud.
abstract class Voice {
  /// Word range being spoken right now (start, end) in the current text.
  ValueListenable<(int, int)?> get wordRange;
  ValueListenable<bool> get speaking;

  /// How long the last finished utterance took to say.
  Duration get lastDuration;

  Future<void> configure({required String accent, double pitch = 1.0});

  /// Speaks [text] and completes when it is done (or stopped).
  Future<void> speak(String text, {double speed = 1.0});
  Future<void> stop();
}

/// A voice that can read a story paragraph in one take, so that it flows
/// from sentence to sentence like a person telling the story.
abstract class FlowVoice {
  /// Reads [sentences] (one paragraph, in order) from [from] to the end in
  /// one go. [onSentence] says which sentence is being read, and the word
  /// range is given within that sentence. Returns false, having said
  /// nothing, when the paragraph was not recorded in one take.
  Future<bool> speakFlow(
    List<String> sentences,
    int from, {
    double speed = 1.0,
    void Function(int sentence)? onSentence,
  });
}

class HeardSpeech {
  HeardSpeech({
    required this.text,
    this.alternates = const [],
    this.confidence = 0,
    this.speechTime = Duration.zero,
    this.reaction,
    this.error,
  });

  final String text;
  final List<String> alternates;
  final double confidence;

  /// Estimated time the learner was actually speaking.
  final Duration speechTime;

  /// Time from opening the mic until the learner started speaking.
  final Duration? reaction;
  final String? error;

  bool get empty => text.trim().isEmpty;
}

/// The ear that listens to the learner.
abstract class Ear {
  Future<bool> available();
  ValueListenable<bool> get listening;
  ValueListenable<double> get level;
  ValueListenable<String> get partial;

  Future<HeardSpeech> listen({
    required String accent,
    Duration listenFor = const Duration(seconds: 15),
    Duration pauseFor = const Duration(seconds: 3),
  });

  /// Ends listening early; the pending [listen] completes with what was heard.
  Future<void> stop();
  Future<void> cancel();
}

class DeviceVoice implements Voice {
  final FlutterTts _tts = FlutterTts();
  final _range = ValueNotifier<(int, int)?>(null);
  final _speaking = ValueNotifier<bool>(false);
  Duration _last = Duration.zero;
  bool _ready = false;

  @override
  ValueListenable<(int, int)?> get wordRange => _range;
  @override
  ValueListenable<bool> get speaking => _speaking;
  @override
  Duration get lastDuration => _last;

  Future<void> _init() async {
    if (_ready) return;
    _ready = true;
    await _tts.awaitSpeakCompletion(true);
    _tts.setStartHandler(() {
      _speaking.value = true;
    });
    _tts.setCompletionHandler(() {
      _speaking.value = false;
      _range.value = null;
    });
    _tts.setCancelHandler(() {
      _speaking.value = false;
      _range.value = null;
    });
    _tts.setErrorHandler((_) {
      _speaking.value = false;
      _range.value = null;
    });
    _tts.setProgressHandler((text, start, end, word) {
      _range.value = (start, end);
    });
  }

  @override
  Future<void> configure({required String accent, double pitch = 1.0}) async {
    await _init();
    try {
      await _tts.setLanguage(accent);
      await _tts.setPitch(pitch);
    } catch (_) {}
  }

  @override
  Future<void> speak(String text, {double speed = 1.0}) async {
    await _init();
    // On both Android and iOS 0.5 is the engine's normal speed.
    await _tts.setSpeechRate((0.5 * speed).clamp(0.1, 1.0));
    final t0 = DateTime.now();
    await _tts.speak(text);
    _last = DateTime.now().difference(t0);
  }

  @override
  Future<void> stop() async {
    _speaking.value = false;
    _range.value = null;
    await _tts.stop();
  }
}

class DeviceEar implements Ear {
  final stt.SpeechToText _s = stt.SpeechToText();
  bool? _ok;
  final _listening = ValueNotifier<bool>(false);
  final _level = ValueNotifier<double>(0);
  final _partial = ValueNotifier<String>('');

  Completer<HeardSpeech>? _done;
  DateTime _opened = DateTime.now();
  DateTime? _firstWords, _lastWords;
  final List<(DateTime, double)> _levels = [];
  String _text = '';
  List<String> _alts = [];
  double _conf = 0;
  String? _error;

  @override
  ValueListenable<bool> get listening => _listening;
  @override
  ValueListenable<double> get level => _level;
  @override
  ValueListenable<String> get partial => _partial;

  @override
  Future<bool> available() async {
    if (_ok != null) return _ok!;
    try {
      _ok = await _s.initialize(onError: _onError, onStatus: _onStatus);
    } catch (_) {
      _ok = false;
    }
    return _ok!;
  }

  void _onError(SpeechRecognitionError e) {
    _error = e.errorMsg;
    if (e.permanent) _finish();
  }

  void _onStatus(String s) {
    if (s == 'done' || s == 'notListening') {
      Future.delayed(const Duration(milliseconds: 500), _finish);
    }
  }

  @override
  Future<HeardSpeech> listen({
    required String accent,
    Duration listenFor = const Duration(seconds: 15),
    Duration pauseFor = const Duration(seconds: 3),
  }) async {
    if (!await available()) {
      return HeardSpeech(
        text: '',
        error: 'Máy chưa có dịch vụ nhận giọng nói hoặc chưa cho phép micro.',
      );
    }
    if (_s.isListening) await _s.cancel();
    _done = Completer<HeardSpeech>();
    _opened = DateTime.now();
    _firstWords = null;
    _lastWords = null;
    _levels.clear();
    _text = '';
    _alts = [];
    _conf = 0;
    _error = null;
    _partial.value = '';
    _listening.value = true;
    try {
      await _s.listen(
        onResult: (r) {
          final now = DateTime.now();
          final words = r.recognizedWords;
          if (words.isNotEmpty) {
            _firstWords ??= now;
            if (words != _text) _lastWords = now;
            _text = words;
            _alts = [for (final a in r.alternates) a.recognizedWords];
            _conf = r.confidence;
            _partial.value = words;
          }
          if (r.finalResult) _finish();
        },
        onSoundLevelChange: (l) {
          _level.value = l;
          _levels.add((DateTime.now(), l));
        },
        listenOptions: stt.SpeechListenOptions(
          listenFor: listenFor,
          pauseFor: pauseFor,
          localeId: accent.replaceAll('-', '_'),
          partialResults: true,
          cancelOnError: true,
          listenMode: stt.ListenMode.dictation,
        ),
      );
    } catch (e) {
      _error = e.toString();
      _finish();
    }
    final pending = _done!;
    return pending.future.timeout(
      listenFor + const Duration(seconds: 8),
      onTimeout: () {
        _finish();
        return pending.future;
      },
    );
  }

  /// Picks start and end of speech from the microphone level when it varies
  /// enough to trust, otherwise from when words appeared.
  (Duration, Duration?) _timing() {
    DateTime? start, end;
    if (_levels.length > 5) {
      final vals = _levels.map((e) => e.$2);
      final lo = vals.reduce((a, b) => a < b ? a : b);
      final hi = vals.reduce((a, b) => a > b ? a : b);
      if (hi - lo >= 3) {
        final th = lo + 0.4 * (hi - lo);
        for (final e in _levels) {
          if (e.$2 >= th) {
            start ??= e.$1;
            end = e.$1;
          }
        }
      }
    }
    if (start == null && _firstWords != null) {
      // Partial results lag the voice by roughly half a second.
      start = _firstWords!.subtract(const Duration(milliseconds: 600));
      end = _lastWords ?? _firstWords;
    }
    if (start == null || end == null) return (Duration.zero, null);
    var d = end.difference(start) + const Duration(milliseconds: 300);
    if (d.isNegative) d = Duration.zero;
    final reaction = start.difference(_opened);
    return (d, reaction.isNegative ? Duration.zero : reaction);
  }

  void _finish() {
    final c = _done;
    if (c == null || c.isCompleted) return;
    _listening.value = false;
    final (d, reaction) = _timing();
    c.complete(
      HeardSpeech(
        text: _text,
        alternates: _alts,
        confidence: _conf,
        speechTime: d,
        reaction: _text.isEmpty ? null : reaction,
        error: _text.isEmpty ? _error : null,
      ),
    );
  }

  @override
  Future<void> stop() async {
    await _s.stop();
    Future.delayed(const Duration(milliseconds: 1200), _finish);
  }

  @override
  Future<void> cancel() async {
    await _s.cancel();
    _finish();
  }
}
