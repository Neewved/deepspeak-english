import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../models/aj.dart';
import 'widgets.dart';

/// Card that downloads every recording of a course or lesson at once.
class BulkDownloadCard extends StatefulWidget {
  const BulkDownloadCard({
    super.key,
    required this.id,
    required this.label,
    required this.tracks,
    this.what = 'khóa',
  });

  final String id;
  final String label;
  final List<AjTrack> tracks;

  /// 'khóa' or 'bài', for the button.
  final String what;

  @override
  State<BulkDownloadCard> createState() => _BulkDownloadCardState();
}

class _BulkDownloadCardState extends State<BulkDownloadCard> {
  Future<List<AjTrack>>? _missing;
  bool _wasRunning = false;

  void _refresh() =>
      _missing = AppScope.read(context).bulk.missing(widget.tracks);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _missing ??= AppScope.read(context).bulk.missing(widget.tracks);
  }

  static String mb(int bytes) => bytes >= 1e9
      ? '${(bytes / 1e9).toStringAsFixed(1)} GB'
      : '${(bytes / 1e6).round()} MB';

  Future<void> _start(List<AjTrack> missing) async {
    final app = AppScope.read(context);
    final bytes = missing.fold<int>(0, (a, t) => a + t.bytes);
    if (bytes > 200e6) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Tải ${mb(bytes)}?'),
          content: const Text(
            'Nên dùng Wi-Fi. Cứ để app mở, bạn vẫn học bài khác được trong lúc tải. '
            'Bài nào tải xong là nghe được ngay, không cần mạng.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Để sau'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Tải'),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    await app.bulk.start(widget.id, widget.label, missing);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: app.bulk,
      builder: (context, _) {
        final b = app.bulk;
        final mine = b.isRunning(widget.id);
        if (_wasRunning && !mine) _refresh();
        _wasRunning = mine;
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: FutureBuilder<List<AjTrack>>(
              future: _missing,
              builder: (context, snap) {
                if (mine) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.downloading),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Đang tải ${b.done}/${b.total} bài · ${(b.progress * 100).round()}%',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: b.stopping ? null : b.cancel,
                            child: Text(b.stopping ? 'Đang dừng' : 'Dừng'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      LinearProgressIndicator(
                        value: b.progress,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Cứ để app mở. Bài nào xong là nghe được ngay.',
                        style: TextStyle(
                          fontSize: 12,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  );
                }
                final missing = snap.data;
                if (missing == null) {
                  return Text(
                    'Đang xem bài nào đã có trên máy...',
                    style: TextStyle(color: cs.onSurfaceVariant),
                  );
                }
                final all = widget.tracks.where((t) => t.url != null).length;
                if (missing.isEmpty) {
                  return Row(
                    children: [
                      const Icon(Icons.offline_pin, color: good),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Đã tải đủ $all bài nghe, nghe được không cần mạng.',
                        ),
                      ),
                    ],
                  );
                }
                final bytes = missing.fold<int>(0, (a, t) => a + t.bytes);
                final busy = b.running;
                return Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Nghe không cần mạng',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          Text(
                            busy
                                ? 'Đang tải ${b.label}, xong sẽ tải tiếp ở đây được.'
                                : 'Còn ${missing.length}/$all bài chưa tải · ${mb(bytes)}',
                            style: TextStyle(
                              fontSize: 13,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.tonalIcon(
                      key: Key('download-all-${widget.id}'),
                      onPressed: busy ? null : () => _start(missing),
                      icon: const Icon(Icons.download),
                      label: Text('Tải cả ${widget.what}'),
                    ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }
}
