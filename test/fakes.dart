import 'dart:async';

import 'dart:io';

import 'package:deepspeak/models/aj.dart';
import 'package:deepspeak/services/aj_audio.dart';
import 'package:deepspeak/services/lesson_player.dart';
import 'package:deepspeak/services/speech.dart';
import 'package:flutter/foundation.dart';

class FakeVoice implements Voice {
  final spoken = <String>[];
  final _range = ValueNotifier<(int, int)?>(null);
  final _speaking = ValueNotifier<bool>(false);

  @override
  ValueListenable<(int, int)?> get wordRange => _range;
  @override
  ValueListenable<bool> get speaking => _speaking;
  @override
  Duration get lastDuration => const Duration(seconds: 2);
  @override
  Future<void> configure({required String accent, double pitch = 1.0}) async {}
  @override
  Future<void> speak(String text, {double speed = 1.0}) async {
    spoken.add(text);
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }

  @override
  Future<void> stop() async {}
}

/// Answers every listen with whatever [answer] returns.
class FakeEar implements Ear {
  FakeEar({this.ok = true, this.answer});
  final bool ok;
  String Function()? answer;
  final _listening = ValueNotifier<bool>(false);
  final _level = ValueNotifier<double>(0);
  final _partial = ValueNotifier<String>('');

  @override
  Future<bool> available() async => ok;
  @override
  ValueListenable<bool> get listening => _listening;
  @override
  ValueListenable<double> get level => _level;
  @override
  ValueListenable<String> get partial => _partial;
  @override
  Future<HeardSpeech> listen({
    required String accent,
    Duration listenFor = const Duration(seconds: 15),
    Duration pauseFor = const Duration(seconds: 3),
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 10));
    return HeardSpeech(
      text: answer?.call() ?? '',
      speechTime: const Duration(seconds: 2),
      reaction: const Duration(milliseconds: 900),
    );
  }

  @override
  Future<void> stop() async {}
  @override
  Future<void> cancel() async {}
}

class FakePlayer implements LessonPlayer {
  final pos = StreamController<Duration>.broadcast();
  final playing = StreamController<bool>.broadcast();
  final done = StreamController<void>.broadcast();
  bool isPlaying = false;
  double speed = 1;
  Duration at = Duration.zero;

  @override
  Future<Duration?> load(String path) async => const Duration(minutes: 3);
  String? url;
  @override
  Future<Duration?> loadUrl(String url) async {
    this.url = url;
    return const Duration(minutes: 3);
  }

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

/// Never touches the disk or network: tracks in [have] count as downloaded.
class FakeAjStore extends AjAudioStore {
  FakeAjStore({this.have = const {}});
  final Set<String> have;
  final fetched = <String>[];

  @override
  Future<bool> has(AjTrack t) async => have.contains(t.id);
  @override
  Future<File> fileFor(AjTrack t) async => File('/tmp/aj/${t.id}.mp3');
  @override
  Future<File> fetch(AjTrack t, {void Function(double)? onProgress}) async {
    fetched.add(t.id);
    onProgress?.call(1);
    return File('/tmp/aj/${t.id}.mp3');
  }

  @override
  Future<int> usedBytes() async => 0;
}
