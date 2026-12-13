import 'dart:async';

import 'package:just_audio/just_audio.dart';

/// Plays one audio file. An interface so screens can be tested without audio.
abstract class LessonPlayer {
  Future<Duration?> load(String path);

  /// Plays straight from the internet while the file is not on the phone.
  Future<Duration?> loadUrl(String url);
  Stream<Duration> get position;
  Stream<bool> get playingStream;

  /// Fires each time the file plays to the end.
  Stream<void> get completed;
  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration to);
  Future<void> setSpeed(double speed);
  Future<void> dispose();
}

class DeviceLessonPlayer implements LessonPlayer {
  final AudioPlayer _p = AudioPlayer();
  final _done = StreamController<void>.broadcast();
  StreamSubscription<ProcessingState>? _sub;

  DeviceLessonPlayer() {
    _sub = _p.processingStateStream.listen((s) {
      if (s == ProcessingState.completed) _done.add(null);
    });
  }

  @override
  Future<Duration?> load(String path) => _p.setFilePath(path);
  @override
  Future<Duration?> loadUrl(String url) => _p.setUrl(url);
  @override
  Stream<Duration> get position => _p.positionStream;
  @override
  Stream<bool> get playingStream => _p.playingStream;
  @override
  Stream<void> get completed => _done.stream;
  @override
  Future<void> play() async {
    unawaited(_p.play());
  }

  @override
  Future<void> pause() => _p.pause();
  @override
  Future<void> seek(Duration to) => _p.seek(to);
  @override
  Future<void> setSpeed(double speed) => _p.setSpeed(speed);
  @override
  Future<void> dispose() async {
    await _sub?.cancel();
    await _done.close();
    await _p.dispose();
  }
}
