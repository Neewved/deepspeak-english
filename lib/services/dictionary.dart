import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// One part of speech of a dictionary word.
class Sense {
  const Sense(this.pos, this.meanings, this.examples);
  final String pos;
  final List<String> meanings;

  /// (English, Vietnamese) pairs.
  final List<(String, String)> examples;
}

class DictEntry {
  const DictEntry(this.word, this.ipa, this.senses);
  final String word;
  final String ipa;
  final List<Sense> senses;

  /// The first meaning, short enough for a review card.
  String get shortMeaning {
    for (final s in senses) {
      for (final m in s.meanings) {
        if (!m.startsWith('(xem)')) return m;
      }
    }
    return '';
  }
}

/// English-Vietnamese dictionary of the words in the lessons, from
/// Hồ Ngọc Đức's free dictionary (see tool/build_dictionary.py).
class Dictionary {
  Dictionary(this._words, this._forms);

  final Map<String, dynamic> _words;
  final Map<String, dynamic> _forms;

  int get length => _words.length;

  static final _edge = RegExp(r"^[^a-z]+|[^a-z]+$");

  /// Lower-case word without punctuation around it.
  static String clean(String w) =>
      w.toLowerCase().replaceAll('’', "'").replaceAll(_edge, '');

  DictEntry? lookUp(String word) {
    final w = clean(word);
    if (w.isEmpty) return null;
    final head = _words.containsKey(w) ? w : _forms[w] as String?;
    if (head == null) return null;
    final raw = _words[head] as List;
    return DictEntry(head, raw[0] as String, [
      for (final s in raw[1] as List)
        Sense(s[0] as String, (s[1] as List).cast<String>(), [
          for (final e in s[2] as List) (e[0] as String, e[1] as String),
        ]),
    ]);
  }

  static Future<Dictionary> load(AssetBundle bundle) async {
    final raw = await bundle.loadString('assets/dict.json', cache: false);
    final j = await compute(_decode, raw);
    return Dictionary(
      j['w'] as Map<String, dynamic>,
      j['f'] as Map<String, dynamic>,
    );
  }

  static Map<String, dynamic> _decode(String raw) =>
      jsonDecode(raw) as Map<String, dynamic>;
}
