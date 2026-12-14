import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Vietnamese meanings of the English sentences in the lessons.
///
/// Built by tool/build_meanings.py from machine translations; keys are
/// [key] of the English sentence.
class Meanings {
  Meanings(this._vi);

  final Map<String, String> _vi;

  int get length => _vi.length;

  static final _junk = RegExp(r"[^a-z0-9' ]+");
  static final _space = RegExp(r'\s+');
  static final _sentence = RegExp(r'''(?<=[.!?])["”’]?\s+(?=["“‘A-Z0-9])''');

  /// Lower case, letters, digits and apostrophes only; the same as
  /// key() in tool/build_meanings.py.
  static String key(String s) => s
      .toLowerCase()
      .replaceAll('’', "'")
      .replaceAll(_junk, ' ')
      .replaceAll(_space, ' ')
      .trim();

  /// The meaning of [en], or null when it has none. Text with several
  /// sentences gets their meanings joined, if every one has a meaning.
  String? of(String en) {
    final k = key(en);
    if (k.isEmpty) return null;
    final whole = _vi[k];
    if (whole != null) return whole;
    final parts = en.split(_sentence).where((p) => key(p).isNotEmpty).toList();
    if (parts.length < 2) return null;
    final out = <String>[];
    for (final p in parts) {
      final v = _vi[key(p)];
      if (v == null) return null;
      out.add(v);
    }
    return out.join(' ');
  }

  static Future<Meanings> load(AssetBundle bundle) async {
    final raw = await bundle.loadString('assets/vi.json', cache: false);
    final map = await compute(_decode, raw);
    return Meanings(map);
  }

  static Map<String, String> _decode(String raw) =>
      (jsonDecode(raw) as Map<String, dynamic>).cast<String, String>();
}
