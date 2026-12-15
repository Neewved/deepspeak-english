import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../services/dictionary.dart';

/// Text whose words open the dictionary when tapped.
class WordText extends StatefulWidget {
  const WordText(this.text, {super.key, this.style});
  final String text;
  final TextStyle? style;

  @override
  State<WordText> createState() => _WordTextState();
}

class _WordTextState extends State<WordText> {
  static final _token = RegExp(r"[A-Za-z]+(?:['’][A-Za-z]+)*|[^A-Za-z]+");
  final List<TapGestureRecognizer> _taps = [];

  @override
  void dispose() {
    for (final t in _taps) {
      t.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    for (final t in _taps) {
      t.dispose();
    }
    _taps.clear();
    final spans = <TextSpan>[];
    for (final m in _token.allMatches(widget.text)) {
      final part = m.group(0)!;
      if (!RegExp('[A-Za-z]').hasMatch(part[0])) {
        spans.add(TextSpan(text: part));
        continue;
      }
      final at = m.start;
      final tap = TapGestureRecognizer()
        ..onTap = () => showWordSheet(
          context,
          part,
          sentence: sentenceAround(widget.text, at),
        );
      _taps.add(tap);
      spans.add(
        TextSpan(
          text: part,
          recognizer: tap,
          style: TextStyle(
            decoration: TextDecoration.underline,
            decorationStyle: TextDecorationStyle.dotted,
            decorationColor: Theme.of(context).colorScheme.primary
                .withValues(alpha: 0.5),
          ),
        ),
      );
    }
    return Text.rich(TextSpan(style: widget.style, children: spans));
  }
}

final _sentenceEnd = RegExp(r'[.!?]+["”’]?(?=\s|$)');

/// The sentence of [text] that holds the character at [offset].
String sentenceAround(String text, int offset) {
  var start = 0;
  for (final m in _sentenceEnd.allMatches(text)) {
    if (m.end <= offset) {
      start = m.end;
    } else {
      return text.substring(start, m.end).trim();
    }
  }
  return text.substring(start).trim();
}

/// Bottom sheet with a word's meanings, its sound and a button to review it.
/// With [sentence], the word is saved with that sentence as its example,
/// and the whole sentence can be saved too.
Future<void> showWordSheet(
  BuildContext context,
  String word, {
  String? sentence,
}) async {
  final app = AppScope.read(context);
  final dict = await app.loadDictionary(DefaultAssetBundle.of(context));
  if (!context.mounted) return;
  final entry = dict?.lookUp(word);
  app.noteLookup(entry?.word ?? Dictionary.clean(word));
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _WordSheet(
      word: Dictionary.clean(word),
      entry: entry,
      sentence: sentence,
    ),
  );
}

class _WordSheet extends StatefulWidget {
  const _WordSheet({required this.word, required this.entry, this.sentence});
  final String word;
  final DictEntry? entry;
  final String? sentence;

  @override
  State<_WordSheet> createState() => _WordSheetState();
}

class _WordSheetState extends State<_WordSheet> {
  bool _saved = false;
  bool _sentenceSaved = false;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final e = widget.entry;
    final saved =
        _saved || (e != null && app.progress.cards.containsKey('w:${e.word}'));
    final sentence = widget.sentence;
    final canSaveSentence =
        sentence != null &&
        sentence.split(' ').length > 1 &&
        (app.meanings?.of(sentence) ?? '').isNotEmpty;
    final sentenceSaved =
        _sentenceSaved || (sentence != null && app.hasSentenceCard(sentence));
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.5,
      maxChildSize: 0.9,
      builder: (context, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      e?.word ?? widget.word,
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if ((app.ipa?[e?.word ?? widget.word] ?? e?.ipa ?? '')
                        .isNotEmpty)
                      Text(
                        'Mỹ /${app.ipa?[e?.word ?? widget.word] ?? e!.ipa}/',
                        key: const Key('word-ipa'),
                        style: TextStyle(color: cs.onSurfaceVariant),
                      ),
                    if (widget.word.toLowerCase() !=
                            (e?.word ?? widget.word).toLowerCase() &&
                        app.ipa?[widget.word] != null)
                      Text(
                        '"${widget.word}" /${app.ipa![widget.word]}/',
                        style: TextStyle(color: cs.onSurfaceVariant),
                      ),
                    if (e != null && e.word != widget.word)
                      Text(
                        'Dạng gốc của "${widget.word}"',
                        style: TextStyle(
                          fontSize: 12,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
              IconButton.filledTonal(
                tooltip: 'Nghe',
                onPressed: () => app.voice.speak(e?.word ?? widget.word),
                icon: const Icon(Icons.volume_up),
              ),
            ],
          ),
          if (e != null) ...[
            const SizedBox(height: 10),
            FilledButton.tonalIcon(
              onPressed: saved
                  ? null
                  : () {
                      app.addWordCard(e, example: sentence);
                      setState(() => _saved = true);
                    },
              icon: Icon(saved ? Icons.check : Icons.bookmark_add_outlined),
              label: Text(saved ? 'Đã thêm vào ôn tập' : 'Thêm vào ôn tập'),
            ),
          ],
          if (canSaveSentence) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const Key('save-sentence'),
              onPressed: sentenceSaved
                  ? null
                  : () {
                      app.addSentenceCard(sentence);
                      setState(() => _sentenceSaved = true);
                    },
              icon: Icon(
                sentenceSaved ? Icons.check : Icons.format_quote_outlined,
              ),
              label: Text(sentenceSaved ? 'Đã lưu cả câu' : 'Lưu cả câu để ôn'),
            ),
          ],
          const SizedBox(height: 12),
          if (e == null)
            const Text('Từ điển chưa có từ này.')
          else
            for (final s in e.senses) ...[
              if (s.pos.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8, bottom: 4),
                  child: Text(
                    s.pos,
                    style: TextStyle(
                      color: cs.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              for (final m in s.meanings)
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text('• $m', style: const TextStyle(fontSize: 16)),
                ),
              for (final x in s.examples)
                Padding(
                  padding: const EdgeInsets.only(left: 12, top: 4),
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: x.$1,
                          style: const TextStyle(fontStyle: FontStyle.italic),
                        ),
                        TextSpan(
                          text: '  ${x.$2}',
                          style: TextStyle(color: cs.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
        ],
      ),
    );
  }
}
