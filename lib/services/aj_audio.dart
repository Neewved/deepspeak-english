import 'dart:async';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../models/aj.dart';

/// Keeps downloaded AJ Hoge recordings in the app's own storage, so each
/// track is fetched once and then plays offline.
class AjAudioStore {
  AjAudioStore({Future<Directory> Function()? baseDir})
    : _baseDir = baseDir ?? _defaultDir;

  final Future<Directory> Function() _baseDir;
  final Map<String, Future<File>> _running = {};

  static Future<Directory> _defaultDir() async {
    final docs = await getApplicationDocumentsDirectory();
    return Directory('${docs.path}/ajhoge');
  }

  Future<Directory> _dir() async {
    final d = await _baseDir();
    if (!d.existsSync()) d.createSync(recursive: true);
    return d;
  }

  static String fileName(AjTrack t) =>
      '${t.id.replaceAll(RegExp(r'[^A-Za-z0-9_-]+'), '_')}.mp3';

  Future<File> fileFor(AjTrack t) async =>
      File('${(await _dir()).path}/${fileName(t)}');

  Future<bool> has(AjTrack t) async {
    final f = await fileFor(t);
    return f.existsSync() && (t.bytes == 0 || f.lengthSync() == t.bytes);
  }

  /// Downloads [t] unless it is already on the phone. [onProgress] gets 0..1.
  Future<File> fetch(AjTrack t, {void Function(double)? onProgress}) {
    return _running.putIfAbsent(t.id, () async {
      try {
        return await _download(t, onProgress);
      } finally {
        unawaited(Future<void>(() => _running.remove(t.id)));
      }
    });
  }

  Future<File> _download(AjTrack t, void Function(double)? onProgress) async {
    final out = await fileFor(t);
    if (await has(t)) {
      onProgress?.call(1);
      return out;
    }
    final url = t.url;
    if (url == null) {
      throw const FileSystemException('Bài này không có file nghe');
    }
    final part = File('${out.path}.part');
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    try {
      final req = await client.getUrl(Uri.parse(url));
      final res = await req.close();
      if (res.statusCode != 200) {
        throw HttpException('Máy chủ trả về mã ${res.statusCode}');
      }
      final total = res.contentLength > 0 ? res.contentLength : t.bytes;
      final sink = part.openWrite();
      var got = 0;
      try {
        await for (final chunk in res) {
          sink.add(chunk);
          got += chunk.length;
          if (total > 0) onProgress?.call((got / total).clamp(0, 1).toDouble());
        }
      } finally {
        await sink.close();
      }
      if (t.bytes > 0 && got != t.bytes) {
        throw const HttpException('Tải chưa hết file, hãy thử lại');
      }
      if (out.existsSync()) out.deleteSync();
      part.renameSync(out.path);
      onProgress?.call(1);
      return out;
    } catch (_) {
      if (part.existsSync()) part.deleteSync();
      rethrow;
    } finally {
      client.close(force: true);
    }
  }

  Future<void> remove(AjTrack t) async {
    final f = await fileFor(t);
    if (f.existsSync()) await f.delete();
  }

  /// Bytes used by all downloaded recordings.
  Future<int> usedBytes() async {
    final d = await _dir();
    var n = 0;
    for (final e in d.listSync()) {
      if (e is File) n += e.lengthSync();
    }
    return n;
  }

  Future<void> clear() async {
    final d = await _dir();
    for (final e in d.listSync()) {
      await e.delete(recursive: true);
    }
  }
}
