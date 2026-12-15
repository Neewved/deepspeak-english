/// IPA for every word and how words join up in connected speech.
///
/// [IpaDictionary] holds American IPA for the app's words (built by
/// tool/build_ipa.py). [analyzeSentence] cuts a sentence into words, gives
/// each its IPA, finds where neighbouring words link (nối âm) and writes the
/// whole sentence the way it is said in connected speech, with a short tip in
/// Vietnamese for every link.
library;

import 'dart:convert';

import 'package:flutter/services.dart';

class IpaDictionary {
  IpaDictionary(this.words);

  final Map<String, String> words;

  static Future<IpaDictionary?> load(AssetBundle bundle) async {
    try {
      final raw = await bundle.loadString('assets/ipa.json');
      return IpaDictionary(
        (jsonDecode(raw) as Map<String, dynamic>).cast<String, String>(),
      );
    } catch (_) {
      return null;
    }
  }

  /// IPA without slashes, or null for a word the app doesn't know.
  String? operator [](String word) =>
      words[word.toLowerCase().replaceAll('’', "'")];
}

/// Splits IPA into sounds, keeping tʃ, dʒ, diphthongs, t̬ and length marks
/// with their sound. Stress marks are their own units.
List<String> ipaSounds(String ipa) {
  const two = ['tʃ', 'dʒ', 'eɪ', 'aɪ', 'oʊ', 'aʊ', 'ɔɪ', 't̬'];
  final out = <String>[];
  var i = 0;
  while (i < ipa.length) {
    var u = ipa[i];
    if (i + 1 < ipa.length && two.contains(ipa.substring(i, i + 2))) {
      u = ipa.substring(i, i + 2);
    }
    i += u.length;
    if (i < ipa.length && ipa[i] == 'ː') {
      u += 'ː';
      i++;
    }
    out.add(u);
  }
  return out;
}

const _vowelStarts = 'aeiouæɑɔəɛɜɪʊʌɚɝ';

bool isVowelSound(String u) => u.isNotEmpty && _vowelStarts.contains(u[0]);

bool _isStress(String u) => u == 'ˈ' || u == 'ˌ';

/// The sounds of [ipa] without stress marks.
List<String> _plain(String ipa) =>
    ipaSounds(ipa).where((u) => !_isStress(u)).toList();

enum LinkKind {
  /// Final consonant runs into the next word's vowel: "pick it up".
  consonantVowel,

  /// Final r runs into a vowel: "for a while".
  linkingR,

  /// t between vowels becomes a quick, soft d (flap): "get it".
  flap,

  /// Two vowels joined by a small /j/ or /w/: "I am", "go on".
  glide,

  /// The same consonant ends one word and starts the next: said once.
  sameSound,

  /// t or d between consonants is dropped: "next day", "and then".
  elision,

  /// t/d/s/z + you blend: "don't you", "did you", "miss you".
  blend,

  /// Weak h in him, her, his, have after a consonant: "tell him".
  hDrop,
}

class LinkSpot {
  const LinkSpot({
    required this.left,
    required this.right,
    required this.kind,
    required this.ipa,
    required this.tip,
  });

  /// Indexes into [SentencePron.words].
  final int left;
  final int right;
  final LinkKind kind;

  /// How the two words sound together, like "pɪ‿kɪt".
  final String ipa;

  /// A short explanation in Vietnamese.
  final String tip;
}

class WordPron {
  const WordPron({
    required this.text,
    required this.start,
    required this.end,
    required this.ipa,
    this.weak,
  });

  /// The word as written, and where it sits in the sentence.
  final String text;
  final int start;
  final int end;

  /// Dictionary IPA, or null when unknown.
  final String? ipa;

  /// The weak (reduced) form said in a sentence, when it differs.
  final String? weak;
}

class SentencePron {
  const SentencePron({
    required this.text,
    required this.words,
    required this.links,
    required this.connected,
  });

  final String text;
  final List<WordPron> words;
  final List<LinkSpot> links;

  /// The whole sentence in connected-speech IPA, links marked with ‿.
  final String connected;

  LinkSpot? linkAfter(int word) {
    for (final l in links) {
      if (l.left == word) return l;
    }
    return null;
  }

  /// Weak forms used in this sentence.
  List<WordPron> get weakWords => [
    for (final w in words)
      if (w.weak != null) w,
  ];
}

/// Function words that are said lightly inside a sentence.
const Map<String, String> weakForms = {
  'a': 'ə',
  'an': 'ən',
  'the': 'ðə',
  'to': 'tə',
  'and': 'ən',
  'of': 'əv',
  'for': 'fɚ',
  'from': 'frəm',
  'at': 'ət',
  'can': 'kən',
  'are': 'ɚ',
  'was': 'wəz',
  'were': 'wɚ',
  'have': 'həv',
  'has': 'həz',
  'had': 'həd',
  'do': 'də',
  'does': 'dəz',
  'your': 'jɚ',
  'them': 'ðəm',
  'him': 'ɪm',
  'her': 'hɚ',
  'some': 'səm',
  'as': 'əz',
  'than': 'ðən',
  'but': 'bət',
  'or': 'ɚ',
  'you': 'jə',
};

/// Words whose weak form is not used at the end of a sentence or clause,
/// where they keep their full sound ("Where are you from?").
final _token = RegExp(r"[A-Za-z]+(?:['’][A-Za-z]+)*");

final Map<String, SentencePron> _cache = {};

/// Words, IPA and links for [text]. Results are cached.
SentencePron analyzeSentence(String text, IpaDictionary? dict) {
  final hit = _cache[text];
  if (hit != null && dict != null) return hit;
  final words = <WordPron>[];
  final matches = _token.allMatches(text).toList();
  for (var i = 0; i < matches.length; i++) {
    final m = matches[i];
    final w = m.group(0)!;
    final ipa = dict?[w];
    // Weak forms only inside a clause: not before punctuation or at the end.
    final after = i + 1 < matches.length
        ? text.substring(m.end, matches[i + 1].start)
        : text.substring(m.end);
    final inside = i + 1 < matches.length && after.trim().isEmpty;
    String? weak;
    final lw = w.toLowerCase();
    if (inside && ipa != null && weakForms.containsKey(lw)) {
      weak = weakForms[lw];
      // "the" and "to" keep a clear vowel before a vowel.
      final next = dict?[matches[i + 1].group(0)!];
      final nextVowel = next != null && isVowelSound(_plain(next).first);
      if (nextVowel && lw == 'the') weak = 'ði';
      if (nextVowel && lw == 'to') weak = 'tu';
      if (nextVowel && lw == 'a') weak = null; // "an" is written instead
      // "and" keeps its d before a vowel: "and I" → ən‿daɪ.
      if (nextVowel && lw == 'and') weak = 'ənd';
      if (weak == ipa) weak = null;
    }
    words.add(
      WordPron(text: w, start: m.start, end: m.end, ipa: ipa, weak: weak),
    );
  }
  final links = <LinkSpot>[];
  final said = [for (final w in words) w.weak ?? w.ipa];
  final sounds = [for (final p in said) p == null ? null : ipaSounds(p)];
  for (var i = 0; i + 1 < words.length; i++) {
    final between = text.substring(words[i].end, words[i + 1].start);
    if (between.trim().isNotEmpty) continue; // punctuation: a pause
    final l = said[i];
    final r = said[i + 1];
    if (l == null || r == null) continue;
    final found = _link(i, words[i], l, words[i + 1], r);
    if (found == null) continue;
    final (spot, lastNew, firstNew) = found;
    links.add(spot);
    if (lastNew != null) {
      final s = sounds[i]!;
      final k = s.lastIndexWhere((u) => !_isStress(u));
      if (k >= 0) lastNew.isEmpty ? s.removeAt(k) : s[k] = lastNew;
    }
    if (firstNew != null) {
      final s = sounds[i + 1]!;
      final k = s.indexWhere((u) => !_isStress(u));
      if (k >= 0) firstNew.isEmpty ? s.removeAt(k) : s[k] = firstNew;
    }
  }
  final out = StringBuffer();
  for (var i = 0; i < words.length; i++) {
    out.write(sounds[i]?.join() ?? words[i].text.toLowerCase());
    if (i + 1 < words.length) {
      final linked = links.any((l) => l.left == i);
      final between = text.substring(words[i].end, words[i + 1].start).trim();
      out.write(linked ? '‿' : (between.isEmpty ? ' ' : ' | '));
    }
  }
  final res = SentencePron(
    text: text,
    words: words,
    links: links,
    connected: out.toString(),
  );
  if (dict != null) {
    if (_cache.length > 2000) _cache.clear();
    _cache[text] = res;
  }
  return res;
}

const _jEnd = ['i', 'iː', 'ɪ', 'eɪ', 'aɪ', 'ɔɪ'];
const _wEnd = ['u', 'uː', 'ʊ', 'oʊ', 'aʊ'];

String _last(List<String> s) => s.where((u) => !_isStress(u)).last;
String _first(List<String> s) => s.firstWhere((u) => !_isStress(u));

String _strip(String ipa) => ipa.replaceAll('ˈ', '').replaceAll('ˌ', '');

/// Finds the link between two words, if any, with the new last sound of the
/// left word and the new first sound of the right one (null: unchanged,
/// empty: dropped).
(LinkSpot, String?, String?)? _link(
  int i,
  WordPron lw,
  String l,
  WordPron rw,
  String r,
) {
  final ls = ipaSounds(l);
  final rs = ipaSounds(r);
  if (ls.isEmpty || rs.isEmpty) return null;
  final a = _last(ls);
  final b = _first(rs);
  final a0 = a.replaceAll('ː', '');
  final L = lw.text;
  final R = rw.text;
  String dropLast(List<String> s) {
    final k = s.lastIndexWhere((u) => !_isStress(u));
    return [...s.take(k), ...s.skip(k + 1)].join();
  }

  String dropFirst(List<String> s) {
    final k = s.indexWhere((u) => !_isStress(u));
    return [...s.take(k), ...s.skip(k + 1)].join();
  }

  String replaceLast(List<String> s, String n) {
    final k = s.lastIndexWhere((u) => !_isStress(u));
    return [...s.take(k), n, ...s.skip(k + 1)].join();
  }

  String replaceFirst(List<String> s, String n) {
    final k = s.indexWhere((u) => !_isStress(u));
    return [...s.take(k), n, ...s.skip(k + 1)].join();
  }

  LinkSpot spot(LinkKind k, String left, String right, String tip) => LinkSpot(
    left: i,
    right: i + 1,
    kind: k,
    ipa: '${_strip(left)}‿${_strip(right)}',
    tip: tip,
  );

  // t/d/s/z + y-sound: they blend into one new sound.
  if (b == 'j' && const ['t', 't̬', 'd', 's', 'z'].contains(a0)) {
    final n = switch (a0) {
      't' || 't̬' => 'tʃ',
      'd' => 'dʒ',
      's' => 'ʃ',
      _ => 'ʒ',
    };
    final left = dropLast(ls);
    final right = replaceFirst(rs, n);
    return (
      spot(
        LinkKind.blend,
        left,
        right,
        'Âm /$a0/ cuối "$L" gặp /j/ đầu "$R" hòa thành /$n/: '
        '"$L $R" đọc liền như /${_strip(left)}${_strip(right)}/.',
      ),
      '',
      n,
    );
  }
  // Weak h: "tell him", "ask her", "should have".
  if (!isVowelSound(a) &&
      b == 'h' &&
      const [
        'him',
        'her',
        'his',
        'have',
        'has',
        'had',
      ].contains(R.toLowerCase())) {
    final right = dropFirst(rs);
    return (
      spot(
        LinkKind.hDrop,
        l,
        right,
        'Trong câu, /h/ của "$R" thường bị nuốt, nên "$L" nối thẳng vào: '
        '/${_strip(l)}‿${_strip(right)}/.',
      ),
      null,
      '',
    );
  }
  if (!isVowelSound(a) && !isVowelSound(b)) {
    // Same consonant: said once, a little longer.
    if (a0 == b || (a0 == 't̬' && b == 't')) {
      return (
        spot(
          LinkKind.sameSound,
          l,
          r,
          '"$L" kết thúc và "$R" bắt đầu cùng âm /$b/: chỉ đọc một lần, '
          'giữ hơi dài hơn một chút, không ngắt giữa hai từ.',
        ),
        null,
        null,
      );
    }
    // t or d between two consonants drops out.
    final plain = _plain(l);
    if ((a0 == 't' || a0 == 'd') &&
        plain.length >= 2 &&
        !isVowelSound(plain[plain.length - 2]) &&
        b != 'h' &&
        b != 'j' &&
        b != 'w' &&
        b != 'r') {
      final left = dropLast(ls);
      return (
        spot(
          LinkKind.elision,
          left,
          r,
          'Âm /$a0/ cuối "$L" nằm giữa hai phụ âm nên gần như mất: '
          'đọc /${_strip(left)}‿${_strip(r)}/.',
        ),
        '',
        null,
      );
    }
    return null;
  }
  if ((a0 == 'r' || a0 == 'ɚ' || a0 == 'ɝ') && isVowelSound(b)) {
    return (
      spot(
        LinkKind.linkingR,
        l,
        r,
        'Âm /r/ cuối "$L" nối sang nguyên âm đầu "$R": '
        '/${_strip(l)}‿${_strip(r)}/, đọc như một từ.',
      ),
      null,
      null,
    );
  }
  if (!isVowelSound(a) && isVowelSound(b)) {
    // t after a vowel or r, before a vowel: flap.
    final plain = _plain(l);
    final before = plain.length >= 2 ? plain[plain.length - 2] : '';
    if ((a0 == 't' || a0 == 't̬') && (isVowelSound(before) || before == 'r')) {
      final left = replaceLast(ls, 't̬');
      return (
        spot(
          LinkKind.flap,
          left,
          r,
          'Âm /t/ cuối "$L" đứng giữa hai nguyên âm nên đọc nhẹ, nhanh như '
          '"đ" (Mỹ hay đọc vậy): "$L $R" nghe như /${_strip(left)}‿${_strip(r)}/.',
        ),
        't̬',
        null,
      );
    }
    return (
      spot(
        LinkKind.consonantVowel,
        l,
        r,
        'Phụ âm cuối /$a0/ của "$L" chuyển sang đầu "$R": '
        'đọc /${_strip(l)}‿${_strip(r)}/ như một từ, không ngắt.',
      ),
      null,
      null,
    );
  }
  if (isVowelSound(a) && isVowelSound(b)) {
    final g = _jEnd.contains(a)
        ? 'j'
        : _wEnd.contains(a)
        ? 'w'
        : null;
    if (g == null) return null;
    final right = replaceFirst(rs, '$g${_first(rs)}');
    return (
      spot(
        LinkKind.glide,
        l,
        right,
        'Hai nguyên âm gặp nhau: thêm một âm /$g/ rất nhẹ ở giữa cho trơn: '
        '"$L $R" thành /${_strip(l)}‿${_strip(right)}/.',
      ),
      null,
      '$g${_first(rs)}',
    );
  }
  return null;
}

/// A short Vietnamese name for each kind of link.
String linkKindName(LinkKind k) => switch (k) {
  LinkKind.consonantVowel => 'Nối phụ âm với nguyên âm',
  LinkKind.linkingR => 'Nối âm /r/',
  LinkKind.flap => 'T đọc nhẹ thành "đ"',
  LinkKind.glide => 'Thêm /j/ hoặc /w/ giữa hai nguyên âm',
  LinkKind.sameSound => 'Hai âm giống nhau đọc một lần',
  LinkKind.elision => 'Nuốt âm /t/, /d/',
  LinkKind.blend => 'Hòa âm với /j/',
  LinkKind.hDrop => 'Nuốt âm /h/',
};

/// Vietnamese note for weak forms.
String weakTip(WordPron w) =>
    '"${w.text}" là từ chức năng nên đọc nhẹ, lướt: /${_strip(w.weak!)}/ '
    'thay vì /${_strip(w.ipa!)}/.';
