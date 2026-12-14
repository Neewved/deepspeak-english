import 'dart:async';

import 'package:just_audio/just_audio.dart';

import 'background_audio.dart';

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

/// A player that can keep going with the screen off, with lock-screen
/// controls.
abstract interface class LockScreenPlayer {
  void showOnLockScreen({required String title, String? album});
}

class DeviceLessonPlayer implements LessonPlayer, LockScreenPlayer {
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

  /// Shows this player on the lock screen, so it keeps going there.
  @override
  void showOnLockScreen({required String title, String? album}) =>
      BackgroundAudio.instance?.attach(_p, title: title, album: album);

  @override
  Future<void> dispose() async {
    BackgroundAudio.instance?.release(_p);
    await _sub?.cancel();
    await _done.close();
    await _p.dispose();
  }
}
