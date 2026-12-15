import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../logic/pronunciation.dart';
import 'widgets.dart';
import 'word_lookup.dart';

const linkColor = Color(0xFFE8590C);

/// An English sentence with its IPA under every word and the places where
/// words link (nối âm) marked. Falls back to plain text when the learner
/// turned IPA off.
///
/// [range] highlights the word being spoken (character offsets in [text]).
/// With [lookup], tapping a word opens the dictionary. With [linkButton], a
/// small button after the sentence opens the pronunciation sheet.
class EnglishText extends StatelessWidget {
  const EnglishText(
    this.text, {
    super.key,
    this.style,
    this.range,
    this.lookup = false,
    this.linkButton = true,
    this.alwaysIpa = false,
    this.center = false,
  });

  /// Center the words (cards).
  final bool center;

  /// Show IPA even when the learner turned it off (the pronunciation sheet).
  final bool alwaysIpa;

  final String text;
  final TextStyle? style;
  final (int, int)? range;
  final bool lookup;
  final bool linkButton;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final base = DefaultTextStyle.of(context).style.merge(style);
    final r = range;
    final validRange = r != null && r.$1 < r.$2 && r.$2 <= text.length;
    if (!(app.settings.showIpa || alwaysIpa) || app.ipa == null) {
      if (lookup && !validRange) return WordText(text, style: style);
      if (!validRange) {
        return Text(
          text,
          style: style,
          textAlign: center ? TextAlign.center : null,
        );
      }
      return Text.rich(
        TextSpan(
          style: style,
          children: [
            TextSpan(text: text.substring(0, r.$1)),
            TextSpan(text: text.substring(r.$1, r.$2), style: _spoken(cs)),
            TextSpan(text: text.substring(r.$2)),
          ],
        ),
      );
    }
    final p = analyzeSentence(text, app.ipa);
    final showLinks = app.settings.showLinks || alwaysIpa;
    final linkedLeft = {for (final l in p.links) l.left};
    final linkedRight = {for (final l in p.links) l.right};
    final ipaSize = ((base.fontSize ?? 16) * 0.68).clamp(11.0, 15.0);
    final ipaStyle = TextStyle(
      fontSize: ipaSize,
      height: 1.2,
      color: cs.onSurfaceVariant,
      fontWeight: FontWeight.w400,
      fontFamilyFallback: const ['Roboto', 'Noto Sans', 'sans-serif'],
    );
    final chunks = <Widget>[];
    var cursor = 0;
    for (var i = 0; i < p.words.length; i++) {
      final w = p.words[i];
      // Text before the word (quotes, dashes) and after it up to a space.
      final lead = text.substring(cursor, w.start).trimLeft();
      var tailEnd = w.end;
      final nextStart = i + 1 < p.words.length
          ? p.words[i + 1].start
          : text.length;
      while (tailEnd < nextStart && text[tailEnd] != ' ') {
        tailEnd++;
      }
      final tail = text.substring(w.end, tailEnd);
      cursor = tailEnd;
      final spoken = validRange && w.start < r.$2 && w.end > r.$1;
      final linkL = showLinks && linkedLeft.contains(i);
      final linkR = showLinks && linkedRight.contains(i);
      final word = w.text;
      final spans = <TextSpan>[if (lead.isNotEmpty) TextSpan(text: lead)];
      if (linkR || linkL) {
        final first = linkR ? 1 : 0;
        final last = linkL && word.length > first ? 1 : 0;
        if (first > 0) {
          spans.add(TextSpan(text: word.substring(0, 1), style: _linked()));
        }
        spans.add(TextSpan(text: word.substring(first, word.length - last)));
        if (last > 0) {
          spans.add(
            TextSpan(text: word.substring(word.length - 1), style: _linked()),
          );
        }
      } else {
        spans.add(TextSpan(text: word));
      }
      if (tail.isNotEmpty) spans.add(TextSpan(text: tail));
      final ipa = w.ipa;
      Widget chunk = Column(
        crossAxisAlignment: center
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text.rich(
            TextSpan(
              style: spoken ? base.merge(_spoken(cs)) : base,
              children: spans,
            ),
          ),
          Text.rich(
            TextSpan(
              style: ipaStyle,
              children: [
                TextSpan(text: ipa == null ? ' ' : '/$ipa/'),
                if (linkL)
                  const TextSpan(
                    text: ' ‿',
                    style: TextStyle(
                      color: linkColor,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
              ],
            ),
          ),
        ],
      );
      if (lookup) {
        chunk = GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => showWordSheet(context, word, sentence: text),
          child: chunk,
        );
      }
      chunks.add(chunk);
    }
    final rest = text.substring(cursor).trim();
    if (rest.isNotEmpty) chunks.add(Text(rest, style: base));
    if (linkButton && p.words.length > 1) {
      chunks.add(
        _LinkChip(
          count: showLinks ? p.links.length : 0,
          onTap: () => showPronunciationSheet(context, text),
        ),
      );
    }
    return Wrap(
      alignment: center ? WrapAlignment.center : WrapAlignment.start,
      spacing: 7,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.start,
      children: chunks,
    );
  }

  static TextStyle _spoken(ColorScheme cs) => TextStyle(
    backgroundColor: brandA.withValues(alpha: 0.25),
    color: cs.primary,
    fontWeight: FontWeight.w800,
  );

  static TextStyle _linked() => const TextStyle(
    color: linkColor,
    decoration: TextDecoration.underline,
    decorationColor: linkColor,
    decorationThickness: 2,
  );
}

class _LinkChip extends StatelessWidget {
  const _LinkChip({required this.count, required this.onTap});
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Phát âm và nối âm',
      child: InkWell(
        key: const Key('pron-chip'),
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.only(top: 4),
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: linkColor.withValues(alpha: 0.6)),
          ),
          child: Text(
            count > 0 ? '‿ $count' : '/ə/',
            style: const TextStyle(
              fontSize: 12,
              color: linkColor,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

/// Sentence by sentence: IPA of each word, the sentence as said in connected
/// speech, every link with a tip, and the words said lightly.
Future<void> showPronunciationSheet(BuildContext context, String text) async {
  final app = AppScope.read(context);
  if (app.ipa == null) await app.loadIpa(DefaultAssetBundle.of(context));
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => PronunciationSheet(text: text),
  );
}

class PronunciationSheet extends StatelessWidget {
  const PronunciationSheet({super.key, required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final p = analyzeSentence(text, app.ipa);
    final weak = p.weakWords;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.95,
      builder: (context, scroll) => ListView(
        key: const Key('pron-sheet'),
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        children: [
          Text(
            'Phát âm câu',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          EnglishText(
            text,
            style: const TextStyle(fontSize: 19, height: 1.3),
            linkButton: false,
            alwaysIpa: true,
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                onPressed: () => app.voice.speak(text),
                icon: const Icon(Icons.volume_up),
                label: const Text('Nghe'),
              ),
              OutlinedButton.icon(
                onPressed: () => app.voice.speak(text, speed: 0.7),
                icon: const Icon(Icons.slow_motion_video),
                label: const Text('Nghe chậm'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Khi đọc liền cả câu',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: cs.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: cs.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text.rich(
              TextSpan(
                style: const TextStyle(fontSize: 17, height: 1.5),
                children: _connected(p.connected),
              ),
              key: const Key('pron-connected'),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Dấu ‿ là chỗ hai từ đọc dính vào nhau. Dấu | là chỗ ngừng nghỉ.',
            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          if (p.links.isEmpty)
            Text(
              'Câu này không có chỗ nối âm rõ: đọc từng cụm cho trôi, '
              'nhấn vào từ mang nghĩa chính.',
              style: TextStyle(color: cs.onSurfaceVariant),
            )
          else ...[
            Text(
              'Mẹo nối âm (${p.links.length})',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            for (final l in p.links)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            '${p.words[l.left].text} ‿ ${p.words[l.right].text}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: linkColor,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              '/${l.ipa}/',
                              style: const TextStyle(fontSize: 15),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        linkKindName(l.kind),
                        style: TextStyle(
                          fontSize: 12,
                          color: cs.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(l.tip, style: const TextStyle(height: 1.35)),
                    ],
                  ),
                ),
              ),
          ],
          if (weak.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text(
              'Từ đọc nhẹ',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            for (final w in weak)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text('• ${weakTip(w)}'),
              ),
          ],
        ],
      ),
    );
  }

  static List<TextSpan> _connected(String s) => [
    for (final part in s.split(RegExp(r'(?=‿)|(?<=‿)')))
      part == '‿'
          ? const TextSpan(
              text: '‿',
              style: TextStyle(color: linkColor, fontWeight: FontWeight.w900),
            )
          : TextSpan(text: part),
  ];
}

/// App bar button: show IPA under words, mark linking.
class IpaModeButton extends StatelessWidget {
  const IpaModeButton({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = app.settings;
    return PopupMenuButton<String>(
      key: const Key('ipa-mode'),
      tooltip: 'IPA và nối âm',
      icon: Text(
        '/ə/',
        style: TextStyle(
          fontWeight: FontWeight.w800,
          fontSize: 16,
          color: s.showIpa
              ? Theme.of(context).colorScheme.primary
              : Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
      onSelected: (v) {
        if (v == 'ipa') s.showIpa = !s.showIpa;
        if (v == 'links') s.showLinks = !s.showLinks;
        app.changed();
      },
      itemBuilder: (_) => [
        CheckedPopupMenuItem(
          value: 'ipa',
          checked: s.showIpa,
          child: const Text('Hiện IPA dưới từng từ'),
        ),
        CheckedPopupMenuItem(
          value: 'links',
          checked: s.showLinks,
          enabled: s.showIpa,
          child: const Text('Tô sáng chỗ nối âm'),
        ),
      ],
    );
  }
}
