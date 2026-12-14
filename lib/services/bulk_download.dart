import 'package:flutter/foundation.dart';

import '../models/aj.dart';
import 'aj_audio.dart';

/// Downloads many AJ recordings one after another (a whole course or
/// lesson), so they all play offline later. One runs at a time.
class BulkDownload extends ChangeNotifier {
  BulkDownload(this.store);

  final AjAudioStore store;

  /// What is being downloaded (a course or unit id), or null.
  String? key;
  String label = '';
  List<AjTrack> _tracks = const [];
  int done = 0;
  int failed = 0;
  int _bytesBefore = 0;
  double _current = 0;
  bool running = false;
  bool _stop = false;

  int get total => _tracks.length;

  int get totalBytes => _tracks.fold<int>(0, (a, t) => a + t.bytes);

  /// 0..1 by bytes, so long recordings count for more.
  double get progress {
    final all = totalBytes;
    if (all == 0) return total == 0 ? 0 : done / total;
    final cur = done < total ? _tracks[done].bytes * _current : 0;
    return ((_bytesBefore + cur) / all).clamp(0, 1).toDouble();
  }

  bool isRunning(String k) => running && key == k;

  /// Recordings in [tracks] not on the phone yet.
  Future<List<AjTrack>> missing(List<AjTrack> tracks) async => [
    for (final t in tracks)
      if (t.url != null && !await store.has(t)) t,
  ];

  Future<void> start(String k, String name, List<AjTrack> tracks) async {
    if (running) return;
    key = k;
    label = name;
    _tracks = tracks.where((t) => t.url != null).toList();
    done = 0;
    failed = 0;
    _bytesBefore = 0;
    _current = 0;
    running = true;
    _stop = false;
    notifyListeners();
    for (final t in _tracks) {
      if (_stop) break;
      _current = 0;
      try {
        await store.fetch(
          t,
          onProgress: (p) {
            _current = p;
            notifyListeners();
          },
        );
      } catch (_) {
        failed++;
      }
      _bytesBefore += t.bytes;
      done++;
      notifyListeners();
    }
    running = false;
    notifyListeners();
  }

  /// Stops after the recording being downloaded now.
  void cancel() {
    if (_stop || !running) return;
    _stop = true;
    notifyListeners();
  }

  bool get stopping => running && _stop;
}
