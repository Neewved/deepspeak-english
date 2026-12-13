import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../models/imported.dart';
import '../services/import_service.dart';
import '../ui/widgets.dart';
import 'imported_lesson_screen.dart';

/// The learner's own audio courses, imported from the phone.
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  String? _busy;

  Future<void> _run(Future<ImportedCourse?> Function() job) async {
    final app = AppScope.read(context);
    setState(() => _busy = 'Đang nhập...');
    try {
      final c = await job();
      if (!mounted) return;
      if (c != null) {
        app.addCourse(c);
        showSnack(
          context,
          'Đã nhập ${c.lessons.length} bài, ${c.transcriptCount} bài có lời.',
        );
      }
    } on ImportProblem catch (e) {
      if (mounted) showSnack(context, e.message);
    } catch (e) {
      if (mounted) showSnack(context, 'Nhập không được: $e');
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _remove(ImportedCourse c) async {
    final app = AppScope.read(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa khóa này khỏi app?'),
        content: Text(
          c.ownsFiles
              ? 'Bản sao file trong app sẽ bị xóa. File gốc trên máy (nếu có) vẫn giữ nguyên.'
              : 'App chỉ bỏ danh sách bài. File trong thư mục trên máy vẫn giữ nguyên.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Thôi'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ImportService.deleteFiles(c);
    app.removeCourse(c);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Bài nghe của bạn')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          HeroBanner(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text(
                  'Nhập bài nghe từ máy',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
                ),
                SizedBox(height: 6),
                Text(
                  'Mỗi file nghe thành một bài. Mỗi thư mục con thành một phần, '
                  'xếp theo số trong tên. File .txt, .srt hoặc .vtt trùng tên với '
                  'file nghe được dùng làm lời để luyện đọc và nghe chép.',
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (_busy != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 3),
                    ),
                    const SizedBox(width: 14),
                    Expanded(child: Text(_busy!)),
                  ],
                ),
              ),
            )
          else ...[
            FilledButton.icon(
              onPressed: () => _run(
                () => ImportService.importZip(
                  onStep: (s) {
                    if (mounted) setState(() => _busy = s);
                  },
                ),
              ),
              icon: const Icon(Icons.folder_zip),
              label: const Text('Nhập file .zip (khuyên dùng)'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => _run(ImportService.importFolder),
              icon: const Icon(Icons.folder_open),
              label: const Text('Chọn thư mục trên máy'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => _run(ImportService.importFiles),
              icon: const Icon(Icons.library_music),
              label: const Text('Chọn nhiều file'),
            ),
          ],
          const SizedBox(height: 16),
          const _LayoutHelp(),
          const SizedBox(height: 8),
          if (app.courses.isNotEmpty) const SectionTitle('Khóa đã nhập'),
          for (final c in app.courses)
            Card(
              child: ListTile(
                leading: const CircleAvatar(child: Icon(Icons.headphones)),
                title: Text(
                  c.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  '${c.lessons.length} bài · ${c.sections.length} phần · '
                  '${c.transcriptCount} bài có lời',
                ),
                trailing: IconButton(
                  tooltip: 'Xóa',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _remove(c),
                ),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => CourseScreen(course: c)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _LayoutHelp extends StatelessWidget {
  const _LayoutHelp();

  @override
  Widget build(BuildContext context) {
    final mono = TextStyle(
      fontFamily: 'monospace',
      fontSize: 12,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    return Card(
      child: ExpansionTile(
        leading: const Icon(Icons.account_tree_outlined),
        title: const Text('Cách xếp thư mục'),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Khoa hoc cua toi/\n'
            '  01 Bai mot/\n'
            '    01 Main story.mp3\n'
            '    01 Main story.txt\n'
            '    02 Mini story.mp3\n'
            '    02 Mini story.srt\n'
            '  02 Bai hai/\n'
            '    ...',
            style: mono,
          ),
          const SizedBox(height: 8),
          const Text(
            '• Nghe: mp3, m4a, wav, aac, ogg, flac.\n'
            '• Lời: .txt, .srt, .vtt cùng tên với file nghe, để cạnh nhau hoặc ở '
            'thư mục khác trong cùng khóa. File .srt/.vtt cho phép nghe chép bằng '
            'giọng gốc từng câu.\n'
            '• Thư mục chỉ có 1 file nghe và 1 file lời thì tự ghép dù khác tên.\n'
            '• File .zip: nén cả thư mục khóa học rồi chọn file đó.',
          ),
        ],
      ),
    );
  }
}

class CourseScreen extends StatelessWidget {
  const CourseScreen({super.key, required this.course});
  final ImportedCourse course;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final items = <Widget>[];
    String? section;
    for (var i = 0; i < course.lessons.length; i++) {
      final l = course.lessons[i];
      if (l.section != section) {
        section = l.section;
        items.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
            child: Text(
              section.isEmpty ? course.name : section,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        );
      }
      final lp = app.progress.lesson(l.id);
      items.add(
        Card(
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: lp.listens > 0
                  ? good.withValues(alpha: 0.18)
                  : null,
              child: Text('${i + 1}', style: const TextStyle(fontSize: 13)),
            ),
            title: Text(l.title, maxLines: 2, overflow: TextOverflow.ellipsis),
            subtitle: Text(
              [
                'Nghe ${lp.listens} lần',
                if (l.hasTranscript) 'có lời' else 'chưa có lời',
                if (lp.readBest > 0) 'đọc ${lp.readBest.round()}%',
                if (lp.dictBest > 0) 'chép ${lp.dictBest.round()}%',
              ].join(' · '),
            ),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ImportedLessonScreen(course: course, index: i),
              ),
            ),
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(course.name)),
      body: ListView(padding: const EdgeInsets.all(16), children: items),
    );
  }
}
