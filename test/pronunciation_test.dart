import 'dart:convert';
import 'dart:io';

import 'package:deepspeak/app_state.dart';
import 'package:deepspeak/logic/pronunciation.dart';
import 'package:deepspeak/ui/ipa_text.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  widgetTests();
  final dict = IpaDictionary(
    (jsonDecode(
      File('assets/ipa.json').readAsStringSync(),
    ) as Map<String, dynamic>).cast<String, String>(),
  );

  SentencePron a(String t) => analyzeSentence(t, dict);

  test('every word has IPA in Cambridge style', () {
    expect(dict['listen'], 'ˈlɪsən');
    expect(dict['Water'], 'ˈwɔːt̬ɚ');
    expect(dict['see'], 'siː');
    expect(dict["don't"], 'doʊnt');
    expect(dict['Thu'], 'tuː');
    final p = a('Most people learn English with their eyes.');
    expect(p.words.length, 7);
    expect(p.words.every((w) => w.ipa != null), isTrue);
  });

  test('links: consonant to vowel, flap, glide, linking r', () {
    final p = a('Pick it up and get it out.');
    final kinds = p.links.map((l) => l.kind).toList();
    expect(kinds, contains(LinkKind.consonantVowel));
    expect(kinds, contains(LinkKind.flap));
    expect(p.connected, contains('‿'));
    expect(a('I am happy.').links.single.kind, LinkKind.glide);
    expect(a('Go on.').links.single.ipa, contains('w'));
    expect(a('After all.').links.single.kind, LinkKind.linkingR);
  });

  test('links: blend, elision, same sound, weak h', () {
    expect(a("Don't you know?").links.first.kind, LinkKind.blend);
    expect(a("Don't you know?").connected, startsWith('doʊn‿tʃ'));
    expect(a('Did you go?').links.first.ipa, contains('dʒ'));
    expect(
      a('The next day.').links.any((l) => l.kind == LinkKind.elision),
      isTrue,
    );
    expect(
      a('A big girl.').links.any((l) => l.kind == LinkKind.sameSound),
      isTrue,
    );
    expect(a('Tell him.').links.single.kind, LinkKind.hDrop);
  });

  test('no link across punctuation, weak forms inside a sentence', () {
    expect(a('Stop, it hurts.').links.where((l) => l.left == 0), isEmpty);
    final p = a('I want to go to the park.');
    expect(p.weakWords.map((w) => w.text), containsAll(['to', 'the']));
    // Strong at the end of a sentence.
    expect(a('Where are you from?').words.last.weak, isNull);
  });

  test('connected IPA reads naturally', () {
    for (final t in [
      'Most people learn English with their eyes.',
      'Did Ben want to speak English? Yes, of course he did.',
      'Listen to this story many times. Relax.',
      'Did you get it?',
    ]) {
      final p = a(t);
      // ignore: avoid_print
      print('$t\n  ${p.connected}\n  ${p.links.map((l) => l.ipa).join('  ')}');
    }
  });
}

AppState _state(IpaDictionary dict) =>
    AppState(voice: FakeVoice(), ear: FakeEar(), lessons: const [])
      ..settings.onboarded = true
      ..ipa = dict;

Widget _wrap(AppState s, Widget child) => AppScope(
  state: s,
  child: MaterialApp(
    home: Scaffold(body: SingleChildScrollView(child: child)),
  ),
);

void widgetTests() {
  final dict = IpaDictionary(
    (jsonDecode(
      File('assets/ipa.json').readAsStringSync(),
    ) as Map<String, dynamic>).cast<String, String>(),
  );

  testWidgets('IPA shows under every word, links are marked', (t) async {
    final s = _state(dict);
    await t.pumpWidget(_wrap(s, const EnglishText('Pick it up, please.')));
    expect(find.text('/pɪk/ ‿', findRichText: true), findsOneWidget);
    expect(find.text('/ɪt/ ‿', findRichText: true), findsOneWidget);
    expect(find.text('/ʌp/', findRichText: true), findsOneWidget);
    expect(find.text('/pliːz/', findRichText: true), findsOneWidget);
    expect(find.byKey(const Key('pron-chip')), findsOneWidget);

    s.settings.showLinks = false;
    await t.pumpWidget(_wrap(s, const EnglishText('Pick it up, please.')));
    await t.pump();
    expect(find.text('/pɪk/', findRichText: true), findsOneWidget);

    s.settings.showIpa = false;
    await t.pumpWidget(_wrap(s, const EnglishText('Pick it up, please.')));
    await t.pump();
    expect(find.text('Pick it up, please.'), findsOneWidget);
    expect(find.text('/pɪk/', findRichText: true), findsNothing);
  });

  testWidgets('the sheet explains each link in Vietnamese', (t) async {
    t.view.physicalSize = const Size(1080, 3200);
    addTearDown(t.view.reset);
    final s = _state(dict);
    await t.pumpWidget(_wrap(s, const EnglishText('Did you get it?')));
    await t.tap(find.byKey(const Key('pron-chip')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('pron-sheet')), findsOneWidget);
    expect(find.textContaining('Mẹo nối âm'), findsOneWidget);
    expect(find.textContaining('Hòa âm với /j/'), findsOneWidget);
    expect(find.textContaining('T đọc nhẹ'), findsOneWidget);
    await t.tap(find.text('Nghe chậm'));
    await t.pump();
    expect((s.voice as FakeVoice).spoken.last, 'Did you get it?');
    await t.pump(const Duration(seconds: 5));
  });
}
