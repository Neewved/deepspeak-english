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
