import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../logic/insights.dart';
import '../logic/srs.dart';
import '../ui/charts.dart';
import '../ui/widgets.dart';
import '../ui/word_lookup.dart';
import 'self_check_screen.dart';

Color stageColor(MemoryStage s) => switch (s) {
  MemoryStage.fresh => Colors.blueGrey,
  MemoryStage.learning => warn,
  MemoryStage.known => brandB,
  MemoryStage.mastered => good,
};

String groupLabel(String g) => switch (g) {
  'word' => 'Từ',
  'sentence' => 'Câu',
  'pron' => 'Phát âm',
  _ => 'Cụm từ',
};

enum _Filter { all, fading, leech, fresh, learning, known, mastered, looked }

enum _Sort { fading, newest, az }

/// Every word, phrase and sentence the learner keeps, with how well each
/// is remembered right now.
class WordBookScreen extends StatefulWidget {
  const WordBookScreen({super.key});

  @override
  State<WordBookScreen> createState() => _WordBookScreenState();
}

class _WordBookScreenState extends State<WordBookScreen> {
  _Filter _filter = _Filter.all;
  _Sort _sort = _Sort.fading;
  String _type = 'all';
  String _query = '';

  bool _keep(SrsCard c, DateTime now) {
    if (_type != 'all') {
      final g = c.group;
      if (_type == 'phrase'
          ? !(g == 'phrase' || g == 'sentence')
          : g != _type) {
        return false;
      }
    }
    if (_query.isNotEmpty) {
      final q = _query.toLowerCase();
      if (!c.back.toLowerCase().contains(q) &&
          !c.front.toLowerCase().contains(q)) {
        return false;
      }
    }
    return switch (_filter) {
      _Filter.all || _Filter.looked => true,
      _Filter.fading => c.lastReviewed != null && c.strength(now) < 0.8,
      _Filter.leech => c.leech,
      _Filter.fresh => c.stage == MemoryStage.fresh,
      _Filter.learning => c.stage == MemoryStage.learning,
      _Filter.known => c.stage == MemoryStage.known,
      _Filter.mastered => c.stage == MemoryStage.mastered,
    };
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final all = app.progress.cards.values.toList();
    final counts = stageCounts(all);
    final reviewed = all.where((c) => c.lastReviewed != null).toList();
    final avgStrength = reviewed.isEmpty
        ? 0.0
        : reviewed.map((c) => c.strength(now)).reduce((a, b) => a + b) /
              reviewed.length;
    final remembered =
        counts[MemoryStage.known]! + counts[MemoryStage.mastered]!;
    final list = all.where((c) => _keep(c, now)).toList();
    switch (_sort) {
      case _Sort.fading:
        list.sort((a, b) {
          final sa = a.lastReviewed == null ? 2.0 : a.strength(now);
          final sb = b.lastReviewed == null ? 2.0 : b.strength(now);
          return sa.compareTo(sb);
        });
      case _Sort.newest:
        list.sort((a, b) => b.created.compareTo(a.created));
      case _Sort.az:
        list.sort(
          (a, b) => a.back.toLowerCase().compareTo(b.back.toLowerCase()),
        );
    }
    final looked = app.progress.lookups.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final lookedShown = looked
        .where((e) => _query.isEmpty || e.key.contains(_query.toLowerCase()))
        .toList();

    final filters = <(_Filter, String, int)>[
      (_Filter.all, 'Tất cả', all.length),
      (
        _Filter.fading,
        'Sắp quên',
        reviewed.where((c) => c.strength(now) < 0.8).length,
      ),
      (_Filter.leech, 'Hay quên', all.where((c) => c.leech).length),
      (_Filter.fresh, 'Mới', counts[MemoryStage.fresh]!),
      (_Filter.learning, 'Đang học', counts[MemoryStage.learning]!),
      (_Filter.known, 'Đã nhớ', counts[MemoryStage.known]!),
      (_Filter.mastered, 'Thuộc lòng', counts[MemoryStage.mastered]!),
      (_Filter.looked, 'Đã tra', looked.length),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sổ từ'),
        actions: [
          PopupMenuButton<_Sort>(
            tooltip: 'Sắp xếp',
            icon: const Icon(Icons.sort),
            initialValue: _sort,
            onSelected: (s) => setState(() => _sort = s),
            itemBuilder: (_) => const [
              PopupMenuItem(value: _Sort.fading, child: Text('Sắp quên trước')),
              PopupMenuItem(value: _Sort.newest, child: Text('Mới thêm trước')),
              PopupMenuItem(value: _Sort.az, child: Text('Theo chữ cái')),
            ],
          ),
        ],
      ),
      floatingActionButton: all.isEmpty
          ? null
          : FloatingActionButton.extended(
              key: const Key('self-check-fab'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const SelfCheckScreen(),
                ),
              ),
              icon: const Icon(Icons.psychology_alt),
              label: const Text('Tự kiểm tra'),
            ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  DonutChart(
                    parts: [
                      for (final s in MemoryStage.values)
                        (counts[s]!.toDouble(), stageColor(s)),
                    ],
                    center: '$remembered',
                    sub: 'đã nhớ',
                    size: 116,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${all.length} mục trong sổ',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Trí nhớ lúc này: ${(avgStrength * 100).round()}%',
                          style: TextStyle(color: cs.onSurfaceVariant),
                        ),
                        const SizedBox(height: 8),
                        for (final s in MemoryStage.values)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 3),
                            child: LegendDot(
                              color: stageColor(s),
                              label: '${stageLabel(s)}: ${counts[s]}',
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            decoration: InputDecoration(
              hintText: 'Tìm từ, cụm từ hoặc nghĩa',
              prefixIcon: const Icon(Icons.search),
              filled: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
              isDense: true,
            ),
            onChanged: (v) => setState(() => _query = v.trim()),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final (f, label, n) in filters)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text('$label $n'),
                      selected: _filter == f,
                      onSelected: (_) => setState(() => _filter = f),
                    ),
                  ),
              ],
            ),
          ),
          if (_filter != _Filter.looked) ...[
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'all', label: Text('Tất cả')),
                ButtonSegment(value: 'word', label: Text('Từ')),
                ButtonSegment(value: 'phrase', label: Text('Cụm, câu')),
                ButtonSegment(value: 'pron', label: Text('Phát âm')),
              ],
              selected: {_type},
              showSelectedIcon: false,
              onSelectionChanged: (v) => setState(() => _type = v.first),
            ),
          ],
          const SizedBox(height: 12),
          if (_filter == _Filter.looked) ...[
            if (lookedShown.isEmpty)
              _empty(
                cs,
                'Chạm vào một từ trong bài để tra, từ đó sẽ hiện ở đây.',
              ),
            for (final e in lookedShown)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  child: ListTile(
                    title: Text(
                      e.key,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text('Đã tra ${e.value} lần'),
                    trailing: app.progress.cards.containsKey('w:${e.key}')
                        ? const Icon(Icons.check_circle, color: good)
                        : const Icon(Icons.add_circle_outline),
                    onTap: () => showWordSheet(context, e.key),
                  ),
                ),
              ),
          ] else ...[
            if (list.isEmpty)
              _empty(
                cs,
                all.isEmpty
                    ? 'Sổ từ còn trống. Chạm vào từ trong bài để tra và thêm, mở phần Cụm từ của bài, hoặc lưu cả câu.'
                    : 'Không có mục nào khớp.',
              ),
            for (final c in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: CardTile(card: c, now: now),
              ),
          ],
        ],
      ),
    );
  }

  Widget _empty(ColorScheme cs, String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: TextStyle(color: cs.onSurfaceVariant),
    ),
  );
}

/// A word book row: the English, its meaning and how well it's kept.
class CardTile extends StatelessWidget {
  const CardTile({super.key, required this.card, required this.now});
  final SrsCard card;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final s = card.strength(now);
    final fresh = card.lastReviewed == null;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => showCardSheet(context, card),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
          child: Row(
            children: [
              ScoreRing(
                value: fresh ? 0 : s,
                label: fresh ? 'Mới' : '${(s * 100).round()}',
                size: 46,
                color: fresh ? Colors.blueGrey : scoreColor(s * 100),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      card.back,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                    if (card.kind != 'pron' && card.front.isNotEmpty)
                      Text(
                        card.front,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: cs.onSurfaceVariant),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _Pill(stageLabel(card.stage), stageColor(card.stage)),
                  const SizedBox(height: 4),
                  Text(
                    card.leech ? 'Hay quên' : groupLabel(card.group),
                    style: TextStyle(
                      fontSize: 11,
                      color: card.leech ? bad : cs.onSurfaceVariant,
                    ),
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

class _Pill extends StatelessWidget {
  const _Pill(this.text, this.color);
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.15),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(
      text,
      style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700),
    ),
  );
}

Color _logColor(int code) => switch (code) {
  0 || logSelfForgot => bad,
  1 => warn,
  _ => good,
};

String _when(DateTime due, DateTime now) {
  if (!due.isAfter(now)) return 'Đến hạn';
  final d = due.difference(now);
  if (d.inHours < 1) return '${d.inMinutes + 1} phút nữa';
  if (d.inDays < 1) return '${d.inHours} giờ nữa';
  return describeInterval(d.inHours / 24);
}

/// A word's details, its review history and the "do I remember it" check.
Future<void> showCardSheet(BuildContext context, SrsCard card) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _CardSheet(card: card),
    );

class _CardSheet extends StatelessWidget {
  const _CardSheet({required this.card});
  final SrsCard card;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final s = card.strength(now);
    final fresh = card.lastReviewed == null;
    final reviews = card.log.length;

    Widget fact(String value, String label) => Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
          ),
        ],
      ),
    );

    void answer(bool remembered) {
      final messenger = ScaffoldMessenger.of(context);
      app.selfAssess(card, remembered: remembered);
      Navigator.of(context).pop();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              remembered
                  ? 'Ghi nhận: bạn nhớ "${card.back}".'
                  : 'Ghi nhận: "${card.back}" sẽ quay lại sớm để ôn.',
            ),
          ),
        );
    }

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.62,
      maxChildSize: 0.92,
      builder: (context, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  card.back,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              IconButton.filledTonal(
                tooltip: 'Nghe',
                onPressed: () => app.voice.speak(card.back, speed: 0.85),
                icon: const Icon(Icons.volume_up),
              ),
            ],
          ),
          if (card.kind != 'pron' && card.front.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(card.front, style: TextStyle(fontSize: 16, color: cs.primary)),
          ],
          if (card.example.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              card.example,
              style: const TextStyle(fontStyle: FontStyle.italic),
            ),
          ],
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Row(
                children: [
                  fact(
                    fresh ? 'Mới' : '${(s * 100).round()}%',
                    'Trí nhớ lúc này',
                  ),
                  fact('$reviews', 'Lần ôn'),
                  fact('${card.lapses}', 'Lần quên'),
                  fact(_when(card.due, now), 'Ôn tiếp'),
                ],
              ),
            ),
          ),
          if (card.log.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'Các lần ôn gần đây',
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 5,
              runSpacing: 5,
              children: [
                for (final (_, g) in card.log)
                  Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: _logColor(g),
                      shape: BoxShape.circle,
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 20),
          Text(
            'Bạn còn nhớ mục này không?',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: bad,
                    side: const BorderSide(color: bad),
                  ),
                  onPressed: () => answer(false),
                  icon: const Icon(Icons.close),
                  label: const Text('Chưa nhớ'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: good),
                  onPressed: () => answer(true),
                  icon: const Icon(Icons.check),
                  label: const Text('Đã nhớ'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Align(
            child: TextButton.icon(
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (d) => AlertDialog(
                    title: const Text('Bỏ khỏi sổ từ?'),
                    content: Text(
                      '"${card.back}" sẽ không còn trong ôn tập nữa.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(d, false),
                        child: const Text('Giữ lại'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(d, true),
                        child: const Text('Bỏ đi'),
                      ),
                    ],
                  ),
                );
                if (ok == true && context.mounted) {
                  app.removeCard(card);
                  Navigator.of(context).pop();
                }
              },
              icon: const Icon(Icons.delete_outline),
              label: const Text('Bỏ khỏi sổ từ'),
            ),
          ),
        ],
      ),
    );
  }
}
