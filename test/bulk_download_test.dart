import 'dart:io';

import 'package:deepspeak/models/aj.dart';
import 'package:deepspeak/services/aj_audio.dart';
import 'package:deepspeak/services/bulk_download.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeStore extends AjAudioStore {
  FakeStore() : super(baseDir: () async => Directory.systemTemp);
  final Set<String> have = {};
  final List<String> fetched = [];
  String? failOn;

  @override
  Future<bool> has(AjTrack t) async => have.contains(t.id);

  @override
  Future<File> fetch(AjTrack t, {void Function(double)? onProgress}) async {
    onProgress?.call(0.5);
    if (t.id == failOn) throw const HttpException('mất mạng');
    fetched.add(t.id);
    have.add(t.id);
    onProgress?.call(1);
    return File('${Directory.systemTemp.path}/${t.id}');
  }
}

AjTrack track(String id, {String? url = 'https://x/a.mp3'}) => AjTrack(
  id: id,
  kind: AjKind.values.first,
  title: id,
  url: url,
  bytes: 1000,
  seconds: 60,
  words: 0,
  text: const [],
);

void main() {
  test('downloads only what is missing, then all are there', () async {
    final store = FakeStore()..have.add('a');
    final b = BulkDownload(store);
    final tracks = [track('a'), track('b'), track('c'), track('d', url: null)];
    final missing = await b.missing(tracks);
    expect(missing.map((t) => t.id), ['b', 'c']);
    await b.start('course', 'Khóa 1', missing);
    expect(store.fetched, ['b', 'c']);
    expect(b.done, 2);
    expect(b.progress, 1);
    expect(b.running, isFalse);
    expect(await b.missing(tracks), isEmpty);
  });

  test('a failed recording is counted and the rest go on', () async {
    final store = FakeStore()..failOn = 'b';
    final b = BulkDownload(store);
    await b.start('k', 'x', [track('a'), track('b'), track('c')]);
    expect(store.fetched, ['a', 'c']);
    expect(b.failed, 1);
  });

  test('stop ends after the current recording', () async {
    final store = FakeStore();
    final b = BulkDownload(store);
    b.addListener(() {
      if (b.done == 1) b.cancel();
    });
    await b.start('k', 'x', [track('a'), track('b'), track('c')]);
    expect(store.fetched, ['a']);
  });
}
