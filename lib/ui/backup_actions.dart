import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../logic/insights.dart';
import '../services/backup.dart';
import 'widgets.dart';

String _date(DateTime t) =>
    '${t.day.toString().padLeft(2, '0')}/${t.month.toString().padLeft(2, '0')}/${t.year}';

/// "Lần cuối: 15/12/2026" or a nudge when there is none.
String lastBackupText(DateTime? at) =>
    at == null ? 'Chưa sao lưu lần nào' : 'Lần sao lưu gần nhất: ${_date(at)}';

/// Saves the progress to a file the learner picks.
Future<void> backupNow(BuildContext context) async {
  final app = AppScope.read(context);
  try {
    final now = DateTime.now();
    final ok = await Backup.save(app.progress, at: now);
    if (!context.mounted) return;
    if (!ok) return;
    app.markBackedUp(now);
    showSnack(
      context,
      'Đã lưu bản sao lưu. Giữ file này để khôi phục khi cài lại app.',
    );
  } catch (e) {
    if (context.mounted) showSnack(context, 'Chưa lưu được: $e');
  }
}

/// Picks a backup file, shows what it holds and restores it on a yes.
/// Returns true when the progress was replaced.
Future<bool> restoreFlow(BuildContext context) async {
  final app = AppScope.read(context);
  RestoredBackup? r;
  try {
    r = await Backup.pick();
  } on BackupProblem catch (e) {
    if (context.mounted) showSnack(context, e.message);
    return false;
  } catch (e) {
    if (context.mounted) showSnack(context, 'Không mở được file: $e');
    return false;
  }
  if (r == null || !context.mounted) return false;
  final s = r.summary;
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      key: const Key('restore-dialog'),
      title: const Text('Khôi phục bản sao lưu?'),
      content: Text(
        '${s.savedAt == null ? '' : 'Lưu ngày ${_date(s.savedAt!)}. '}'
        'Gồm ${s.days} ngày học, ${formatDuration(s.minutes * 60)}, '
        '${s.xp} XP và ${s.cards} thẻ trong sổ từ.\n\n'
        'Tiến độ hiện có trên máy sẽ được thay bằng bản này.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c, false),
          child: const Text('Hủy'),
        ),
        FilledButton(
          key: const Key('restore-confirm'),
          onPressed: () => Navigator.pop(c, true),
          child: const Text('Khôi phục'),
        ),
      ],
    ),
  );
  if (ok != true) return false;
  await app.restore(r.progress);
  if (context.mounted) showSnack(context, 'Đã khôi phục tiến độ của bạn.');
  return true;
}
