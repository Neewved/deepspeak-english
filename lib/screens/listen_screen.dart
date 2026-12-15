import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../models/lesson.dart';
import '../services/speech.dart';
import '../ui/ipa_text.dart';
import '../ui/meaning.dart';
import '../ui/widgets.dart';

/// Plays the main story (or the point-of-view story) sentence by sentence,
/// highlighting each word as it is spoken.
class ListenScreen extends StatefulWidget {
  const ListenScreen({super.key, required this.lesson, this.pov = false});
  final Lesson lesson;
  final bool pov;

  @override
  State<ListenScreen> createState() => _ListenScreenState();
}

class _ListenScreenState extends State<ListenScreen> with PracticeClock {
  late final List<String> _sentences = widget.pov
      ? widget.lesson.pov.sentences
      : widget.lesson.sentences;
  late final List<List<int>> _paragraphStarts = _paraIndex();
  int _index = 0;
  bool _playing = false;
  bool _loop = false;
  int _repeatEach = 1;
  double _speed = 1.0;
  bool? _showText;
  final Set<int> _heard = {};
  int _passes = 0;
  final _scroll = ScrollController();
  final Map<int, GlobalKey> _keys = {};

  /// Sentences whose meaning the learner long-pressed open.
  final Set<int> _revealed = {};

  /// Tapping a word opens the dictionary instead of playing its sentence.
  bool _lookup = false;

  List<List<int>> _paraIndex() {
    final paras = widget.pov
        ? widget.lesson.pov.paragraphs
        : widget.lesson.paragraphs;
    final out = <List<int>>[];
    var k = 0;
    for (final p in paras) {
      final n = Lesson.fromParagraphCount(p);
      out.add([for (var i = 0; i < n; i++) k + i]);
      k += n;
    }
    return out;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final app = AppScope.read(context);
    _speed = app.settings.listenSpeed;
    _showText ??=
        !(app.settings.hideTextFirst &&
            (widget.pov
                ? app.progress.lesson(widget.lesson.id).povListens == 0
                : app.progress.lesson(widget.lesson.id).listens == 0));
  }

  @override
  void dispose() {
    _playing = false;
    appState.voice.stop();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _play({int? from}) async {
    final app = AppScope.read(context);
    if (from != null) {
      await app.voice.stop();
      _index = from;
    }
    setState(() => _playing = true);
    while (_playing && mounted) {
      _ensureVisible(_index);
      // A paragraph recorded in one take plays in one go, the way a person
      // tells a story; the highlight follows sentence by sentence.
      final voice = app.voice;
      if (_repeatEach == 1 && voice is FlowVoice) {
        final para = _paragraphStarts.firstWhere(
          (p) => p.contains(_index),
          orElse: () => [_index],
        );
        final start = para.indexOf(_index);
        final played = await (voice as FlowVoice).speakFlow(
          [for (final i in para) _sentences[i]],
          start,
          speed: _speed,
          onSentence: (k) {
            if (!mounted || !_playing) return;
            for (var j = para[start]; j < para[k]; j++) {
              _heard.add(j);
            }
            if (para[k] != _index) {
              setState(() => _index = para[k]);
              _ensureVisible(_index);
            }
          },
        );
        if (played) {
          if (!_playing || !mounted) break;
          _heard.addAll(para.skip(start));
          _index = para.last;
          if (!await _next(app, pause: 700)) break;
          continue;
        }
      }
      for (var r = 0; r < _repeatEach && _playing; r++) {
        await app.voice.speak(_sentences[_index], speed: _speed);
        if (r < _repeatEach - 1) {
          await Future.delayed(const Duration(milliseconds: 500));
        }
      }
      if (!_playing || !mounted) break;
      _heard.add(_index);
      if (!await _next(app, pause: 250)) break;
    }
  }

  /// Moves on after [_index] was heard. False when playing stops here.
  Future<bool> _next(AppState app, {required int pause}) async {
    if (_index < _sentences.length - 1) {
      setState(() => _index++);
      await Future.delayed(Duration(milliseconds: pause));
      return true;
    }
    _finishPass(app);
    if (_loop) {
      setState(() => _index = 0);
      await Future.delayed(const Duration(milliseconds: 1200));
      return true;
    }
    setState(() => _playing = false);
    return false;
  }

  void _finishPass(AppState app) {
    if (_heard.length >= (_sentences.length * 0.8).ceil()) {
      _passes++;
      app.recordListen(widget.lesson, pov: widget.pov);
      if (mounted) {
        showSnack(
          context,
          'Xong một lượt nghe. Hôm nay bạn đã nghe $_passes lượt. Nghe thêm một lần nữa nhé!',
        );
      }
    }
    _heard.clear();
  }

  Future<void> _pause() async {
    setState(() => _playing = false);
    await AppScope.read(context).voice.stop();
  }

  void _ensureVisible(int i) {
    final key = _keys[i];
    final ctx = key?.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 300),
        alignment: 0.3,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final lp = app.progress.lesson(widget.lesson.id);
    final cs = Theme.of(context).colorScheme;
    final title = widget.pov
        ? 'Góc nhìn: ${widget.lesson.pov.title}'
        : widget.lesson.title;
    final showText = _showText ?? true;
    final meaningAllowed =
        !app.settings.hideTextFirst ||
        (widget.pov ? lp.povListens : lp.listens) > 0;

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          const IpaModeButton(),
          IconButton(
            tooltip: showText ? 'Ẩn chữ' : 'Hiện chữ',
            icon: Icon(showText ? Icons.visibility : Icons.visibility_off),
            onPressed: () => setState(() => _showText = !showText),
          ),
          IconButton(
            key: const Key('word-lookup'),
            tooltip: _lookup ? 'Tắt tra từ' : 'Chạm từ để tra',
            isSelected: _lookup,
            icon: const Icon(Icons.menu_book_outlined),
            selectedIcon: const Icon(Icons.menu_book),
            onPressed: () => setState(() => _lookup = !_lookup),
          ),
          const MeaningModeButton(),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: Text(
              widget.pov
                  ? '${widget.lesson.pov.tense}. Cùng câu chuyện, kể theo cách khác. Đã nghe ${lp.povListens} lần.'
                  : 'Lần đầu hãy nghe mà không nhìn chữ. Đã nghe ${lp.listens} lần trong ${lp.deepDays} ngày.',
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
            ),
          ),
          const SizedBox(height: 6),
          MeaningHint(allowed: meaningAllowed),
          Expanded(
            child: ImageFiltered(
              enabled: !showText,
              imageFilter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
              child: ListView(
                controller: _scroll,
                padding: const EdgeInsets.all(16),
                children: [
                  for (final para in _paragraphStarts)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Wrap(
                        children: [
                          for (final i in para)
                            if (i < _sentences.length)
                              _SentenceView(
                                key: _keys.putIfAbsent(i, GlobalKey.new),
                                text: _sentences[i],
                                active: i == _index,
                                playing: _playing && i == _index,
                                onTap: () => _play(from: i),
                                onLongPress: () => setState(
                                  () => _revealed.contains(i)
                                      ? _revealed.remove(i)
                                      : _revealed.add(i),
                                ),
                                revealed: _revealed.contains(i),
                                meaningAllowed: meaningAllowed,
                                lookup: _lookup,
                              ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          _controls(cs),
        ],
      ),
    );
  }

  Widget _controls(ColorScheme cs) {
    return Material(
      color: cs.surfaceContainer,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              LinearProgressIndicator(
                value: _sentences.isEmpty
                    ? 0
                    : (_index + 1) / _sentences.length,
                borderRadius: BorderRadius.circular(4),
              ),
              const SizedBox(height: 8),
              SpeedPicker(
                value: _speed,
                onChanged: (v) => setState(() => _speed = v),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  IconButton(
                    tooltip: 'Lặp lại mỗi câu',
                    onPressed: () =>
                        setState(() => _repeatEach = _repeatEach % 3 + 1),
                    icon: Badge(
                      label: Text('×$_repeatEach'),
                      child: const Icon(Icons.repeat_one),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Câu trước',
                    onPressed: _index > 0
                        ? () => _play(from: _index - 1)
                        : null,
                    icon: const Icon(Icons.skip_previous_rounded, size: 32),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      shape: const CircleBorder(),
                      padding: const EdgeInsets.all(18),
                    ),
                    onPressed: _playing ? _pause : () => _play(),
                    child: Icon(
                      _playing ? Icons.pause : Icons.play_arrow,
                      size: 34,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Câu sau',
                    onPressed: _index < _sentences.length - 1
                        ? () => _play(from: _index + 1)
                        : null,
                    icon: const Icon(Icons.skip_next_rounded, size: 32),
                  ),
                  IconButton(
                    tooltip: 'Nghe lặp cả bài',
                    isSelected: _loop,
                    onPressed: () => setState(() => _loop = !_loop),
                    icon: const Icon(Icons.repeat),
                    selectedIcon: Icon(Icons.repeat_on, color: cs.primary),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SentenceView extends StatelessWidget {
  const _SentenceView({
    super.key,
    required this.text,
    required this.active,
    required this.playing,
    required this.onTap,
    this.onLongPress,
    this.revealed = false,
    this.meaningAllowed = true,
    this.lookup = false,
  });
  final bool lookup;
  final String text;
  final bool active;
  final bool playing;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool revealed;
  final bool meaningAllowed;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final app = AppScope.of(context);
    final style = TextStyle(
      fontSize: 20,
      height: 1.5,
      color: active ? cs.onSurface : cs.onSurface.withValues(alpha: 0.65),
      fontWeight: active ? FontWeight.w600 : FontWeight.w400,
    );
    final withMeaning =
        app.showsMeaning(revealed: revealed, allowed: meaningAllowed) &&
        app.meanings?.of(text) != null;
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        width: withMeaning ? double.infinity : null,
        margin: EdgeInsets.only(right: 4, bottom: withMeaning ? 8 : 2),
        padding: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(
          color: active ? cs.primaryContainer.withValues(alpha: 0.6) : null,
          borderRadius: BorderRadius.circular(8),
        ),
        child: withMeaning
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _english(app, style, cs),
                  MeaningText(
                    text,
                    revealed: revealed,
                    allowed: meaningAllowed,
                    fontSize: 15,
                  ),
                ],
              )
            : _english(app, style, cs),
      ),
    );
  }

  Widget _english(AppState app, TextStyle style, ColorScheme cs) {
    if (!playing) return EnglishText(text, style: style, lookup: lookup);
    return ValueListenableBuilder<(int, int)?>(
      valueListenable: app.voice.wordRange,
      builder: (context, r, _) =>
          EnglishText(text, style: style, range: r, linkButton: false),
    );
  }
}
