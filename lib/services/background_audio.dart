import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';

/// Keeps an AJ recording playing with the screen off and shows its
/// controls on the lock screen and in notifications.
///
/// One handler for the app; the player of the open recording attaches to it.
class BackgroundAudio extends BaseAudioHandler with SeekHandler {
  BackgroundAudio._();

  /// Null until [init] succeeds (tests and desktop run without it).
  static BackgroundAudio? instance;

  static Future<void> init() async {
    try {
      instance = await AudioService.init(
        builder: BackgroundAudio._,
        config: const AudioServiceConfig(
          androidNotificationChannelId: 'app.deepspeak.audio',
          androidNotificationChannelName: 'Nghe bài học',
          androidNotificationOngoing: true,
          androidStopForegroundOnPause: true,
          fastForwardInterval: Duration(seconds: 10),
          rewindInterval: Duration(seconds: 10),
        ),
      );
    } catch (_) {
      instance = null;
    }
  }

  AudioPlayer? _player;
  StreamSubscription<PlaybackEvent>? _events;

  /// Shows [player] on the lock screen as [title] from [album].
  void attach(AudioPlayer player, {required String title, String? album}) {
    detach();
    _player = player;
    mediaItem.add(
      MediaItem(
        id: title,
        title: title,
        album: album,
        artist: 'DeepSpeak',
        duration: player.duration,
      ),
    );
    _events = player.playbackEventStream.listen(
      (_) => _broadcast(),
      onError: (Object _) {},
    );
    player.durationStream.listen((d) {
      final item = mediaItem.value;
      if (item != null && d != null && _player == player) {
        mediaItem.add(item.copyWith(duration: d));
      }
    });
    _broadcast();
  }

  void detach() {
    _events?.cancel();
    _events = null;
    _player = null;
    playbackState.add(
      playbackState.value.copyWith(
        playing: false,
        processingState: AudioProcessingState.idle,
      ),
    );
  }

  /// Takes [player] off the lock screen if it is the one shown.
  void release(AudioPlayer player) {
    if (identical(_player, player)) detach();
  }

  void _broadcast() {
    final p = _player;
    if (p == null) return;
    final playing = p.playing;
    playbackState.add(
      playbackState.value.copyWith(
        controls: [
          MediaControl.rewind,
          playing ? MediaControl.pause : MediaControl.play,
          MediaControl.fastForward,
        ],
        systemActions: const {MediaAction.seek},
        androidCompactActionIndices: const [0, 1, 2],
        processingState: switch (p.processingState) {
          ProcessingState.idle => AudioProcessingState.idle,
          ProcessingState.loading => AudioProcessingState.loading,
          ProcessingState.buffering => AudioProcessingState.buffering,
          ProcessingState.ready => AudioProcessingState.ready,
          ProcessingState.completed => AudioProcessingState.completed,
        },
        playing: playing,
        updatePosition: p.position,
        bufferedPosition: p.bufferedPosition,
        speed: p.speed,
      ),
    );
  }

  @override
  Future<void> play() async => _player?.play();

  @override
  Future<void> pause() async => _player?.pause();

  @override
  Future<void> seek(Duration position) async => _player?.seek(position);

  @override
  Future<void> stop() async {
    await _player?.pause();
    await super.stop();
  }
}
