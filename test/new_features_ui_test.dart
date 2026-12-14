import 'dart:convert';
import 'dart:io';

import 'package:deepspeak/app_state.dart';
import 'package:deepspeak/main.dart';
import 'package:deepspeak/models/lesson.dart';
import 'package:deepspeak/screens/settings_screen.dart';
import 'package:deepspeak/services/meanings.dart';
import 'package:deepspeak/ui/meaning.dart';
import 'package:deepspeak/ui/word_lookup.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

List<Lesson> _lessons() {
  final raw = jsonDecode(
    File('assets/lessons.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  return [
    for (final l in (raw['lessons'] as List).cast<Map<String, dynamic>>())
      Lesson.fromJson(l),
  ];
}

AppState _state() =>
    AppState(voice: FakeVoice(), ear: FakeEar(), lessons: _lessons())
      ..settings.onboarded = true;

Widget _wrap(AppState s, Widget child) => AppScope(
  state: s,
  child: MaterialApp(home: Scaffold(body: child)),
);

/// The dictionary was loaded outside the fake clock, so let its callbacks
/// run before settling.
Future<void> _settle(WidgetTester t) async {
  await t.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 50)),
  );
  await t.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('meaning shows by the learner setting', (t) async {
    final s = _state()
      ..meanings = Meanings({Meanings.key('Hello there.'): 'Xin chào.'});
    Future<void> show({bool revealed = false, bool allowed = true}) async {
      await t.pumpWidget(
        _wrap(
          s,
          MeaningText('Hello there.', revealed: revealed, allowed: allowed),
        ),
      );
      await t.pump();
    }

    s.settings.meaning = 'both';
    await show();
    expect(find.text('Xin chào.'), findsOneWidget);
    await show(allowed: false);
    expect(find.text('Xin chào.'), findsNothing, reason: 'not before a listen');

    s.settings.meaning = 'tap';
    await show();
    expect(find.text('Xin chào.'), findsNothing);
    await show(revealed: true);
    expect(find.text('Xin chào.'), findsOneWidget);

    s.settings.meaning = 'en';
    await show(revealed: true);
    expect(find.text('Xin chào.'), findsNothing);
  });

  testWidgets('settings switch theme and meaning mode', (t) async {
    final s = _state();
    await t.pumpWidget(DeepSpeakApp(state: s));
    await t.pumpAndSettle();
    MaterialApp app() => t.widget<MaterialApp>(find.byType(MaterialApp).first);
    expect(app().themeMode, ThemeMode.system);

    final nav = t.state<NavigatorState>(find.byType(Navigator).first);
    nav.push(MaterialPageRoute<void>(builder: (_) => const SettingsScreen()));
    await t.pumpAndSettle();
    await t.tap(find.text('Tối'));
    await t.pumpAndSettle();
    expect(s.settings.theme, 'dark');
    expect(app().themeMode, ThemeMode.dark);
    await t.tap(find.text('Sáng'));
    await t.pumpAndSettle();
    expect(app().themeMode, ThemeMode.light);

    await t.tap(find.text('Song ngữ'));
    await t.pumpAndSettle();
    expect(s.settings.meaning, 'both');
  });

  testWidgets('tapped word opens its meaning and goes to review', (t) async {
    final s = _state();
    await t.runAsync(() => s.loadDictionary(rootBundle));
    expect(s.dictionary, isNotNull);
    await t.pumpWidget(
      _wrap(
        s,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showWordSheet(context, 'Cities,'),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await _settle(t);
    expect(find.text('city'), findsWidgets);
    expect(find.text('Thêm vào ôn tập'), findsOneWidget);
    await t.tap(find.text('Thêm vào ôn tập'));
    await t.pumpAndSettle();
    expect(s.progress.cards.containsKey('w:city'), isTrue);
    expect(find.text('Đã thêm vào ôn tập'), findsOneWidget);
  });

  testWidgets('word text makes each word tappable', (t) async {
    final s = _state();
    await t.runAsync(() => s.loadDictionary(rootBundle));
    await t.pumpWidget(_wrap(s, const WordText('I went home.')));
    final rich = t.widget<RichText>(find.byType(RichText).first);
    final spans = <InlineSpan>[];
    rich.text.visitChildren((sp) {
      spans.add(sp);
      return true;
    });
    final went = spans.whereType<TextSpan>().firstWhere(
      (sp) => sp.text == 'went',
    );
    expect(went.recognizer, isA<TapGestureRecognizer>());
    (went.recognizer! as TapGestureRecognizer).onTap!();
    await _settle(t);
    expect(find.text('go'), findsWidgets);
  });

  testWidgets('a tapped word can save its whole sentence', (t) async {
    final s = _state()
      ..meanings = Meanings({Meanings.key('I went home.'): 'Tôi đã về nhà.'});
    await t.runAsync(() => s.loadDictionary(rootBundle));
    await t.pumpWidget(_wrap(s, const WordText('Hi there. I went home.')));
    final rich = t.widget<RichText>(find.byType(RichText).first);
    final spans = <InlineSpan>[];
    rich.text.visitChildren((sp) {
      spans.add(sp);
      return true;
    });
    final went = spans.whereType<TextSpan>().firstWhere(
      (sp) => sp.text == 'went',
    );
    (went.recognizer! as TapGestureRecognizer).onTap!();
    await _settle(t);
    expect(s.progress.lookups['go'], 1);
    await t.tap(find.text('Thêm vào ôn tập'));
    await t.pumpAndSettle();
    expect(s.progress.cards['w:go']!.example, 'I went home.');
    await t.tap(find.byKey(const Key('save-sentence')));
    await t.pumpAndSettle();
    expect(find.text('Đã lưu cả câu'), findsOneWidget);
    final card = s.progress.cards.values.firstWhere(
      (c) => c.group == 'sentence',
    );
    expect(card.front, 'Tôi đã về nhà.');
    expect(card.back, 'I went home.');
  });
}
