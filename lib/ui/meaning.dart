import 'package:material_ui/material_ui.dart';

import '../app_state.dart';

/// The Vietnamese meaning of [en], under the English, when the learner's
/// setting shows it. Nothing when it is hidden or unknown.
class MeaningText extends StatelessWidget {
  const MeaningText(
    this.en, {
    super.key,
    this.revealed = false,
    this.allowed = true,
    this.color,
    this.fontSize = 14,
    this.padding = const EdgeInsets.only(top: 2),
  });

  final String en;

  /// The learner long-pressed this sentence (for 'tap' mode).
  final bool revealed;

  /// False before the learner has heard the recording once.
  final bool allowed;
  final Color? color;
  final double fontSize;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    if (!app.showsMeaning(revealed: revealed, allowed: allowed)) {
      return const SizedBox.shrink();
    }
    final vi = app.meanings?.of(en);
    if (vi == null) return const SizedBox.shrink();
    return Padding(
      padding: padding,
      child: Text(
        vi,
        style: TextStyle(
          fontSize: fontSize,
          height: 1.35,
          fontStyle: FontStyle.italic,
          color: color ?? Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// App bar button to switch how meanings show: English only, tap to see,
/// or bilingual.
class MeaningModeButton extends StatelessWidget {
  const MeaningModeButton({super.key});

  static const modes = {
    'en': 'Chỉ tiếng Anh',
    'tap': 'Nhấn giữ câu để xem nghĩa',
    'both': 'Song ngữ Anh Việt',
  };

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final mode = app.settings.meaning;
    return PopupMenuButton<String>(
      key: const Key('meaning-mode'),
      tooltip: 'Nghĩa tiếng Việt',
      icon: Icon(mode == 'en' ? Icons.translate_outlined : Icons.translate),
      initialValue: mode,
      onSelected: (v) {
        app.settings.meaning = v;
        app.changed();
      },
      itemBuilder: (_) => [
        for (final e in modes.entries)
          CheckedPopupMenuItem(
            value: e.key,
            checked: e.key == mode,
            child: Text(e.value),
          ),
      ],
    );
  }
}

/// One line under a lesson's text telling how to see meanings, or why
/// they are hidden.
class MeaningHint extends StatelessWidget {
  const MeaningHint({super.key, this.allowed = true});
  final bool allowed;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final mode = app.settings.meaning;
    if (mode == 'en' || app.meanings == null) return const SizedBox.shrink();
    final text = !allowed
        ? 'Nghĩa tiếng Việt hiện sau lần nghe đầu.'
        : mode == 'tap'
        ? 'Nhấn giữ một câu để xem nghĩa tiếng Việt.'
        : null;
    if (text == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
