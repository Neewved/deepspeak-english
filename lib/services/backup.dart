import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

import '../logic/text_tools.dart';
import '../models/progress.dart';

class BackupProblem implements Exception {
  BackupProblem(this.message);
  final String message;
  @override
  String toString() => message;
}

/// What a backup file holds, shown before it replaces the progress.
class BackupSummary {
  const BackupSummary({
    required this.savedAt,
    required this.days,
    required this.xp,
    required this.cards,
    required this.minutes,
  });
  final DateTime? savedAt;
  final int days;
  final int xp;
  final int cards;
  final int minutes;

  factory BackupSummary.of(Progress p, DateTime? savedAt) => BackupSummary(
    savedAt: savedAt,
    days: p.studyDays,
    xp: p.totalXp,
    cards: p.cards.length,
    minutes: p.totalMinutes,
  );
}

class RestoredBackup {
  const RestoredBackup(this.progress, this.summary);
  final Progress progress;
  final BackupSummary summary;
}

/// Saves the whole progress (settings, XP, word book, records) to a JSON
/// file the learner keeps, and reads it back after a reinstall.
class Backup {
  static const format = 'deepspeak-backup';
  static const version = 1;

  static String encode(Progress p, {DateTime? at}) => jsonEncode({
    'format': format,
    'version': version,
    'savedAt': (at ?? DateTime.now()).millisecondsSinceEpoch,
    'progress': p.toJson(),
  });

  static RestoredBackup decode(String raw) {
    Object? j;
    try {
      j = jsonDecode(raw);
    } catch (_) {
      throw BackupProblem('File này không phải bản sao lưu của DeepSpeak.');
    }
    if (j is! Map<String, dynamic> || j['format'] != format) {
      throw BackupProblem('File này không phải bản sao lưu của DeepSpeak.');
    }
    if ((j['version'] as int? ?? 0) > version) {
      throw BackupProblem(
        'Bản sao lưu này từ phiên bản DeepSpeak mới hơn. Hãy cập nhật app rồi thử lại.',
      );
    }
    final pj = j['progress'];
    if (pj is! Map<String, dynamic>) {
      throw BackupProblem('Bản sao lưu bị thiếu dữ liệu tiến độ.');
    }
    final Progress p;
    try {
      p = Progress.fromJson(pj);
    } catch (_) {
      throw BackupProblem('Bản sao lưu bị hỏng, không đọc được.');
    }
    final at = j['savedAt'] as int?;
    final savedAt = at == null ? null : DateTime.fromMillisecondsSinceEpoch(at);
    p.lastBackup = savedAt;
    return RestoredBackup(p, BackupSummary.of(p, savedAt));
  }

  static String fileName(DateTime t) => 'deepspeak-sao-luu-${dayKey(t)}.json';

  /// Writes [bytes] to a file the learner picks. Returns false when they
  /// cancel. Tests replace it.
  static Future<bool> Function(String name, Uint8List bytes, String mime)
  saver = _save;

  /// Lets the learner pick a file and returns its text, or null when they
  /// cancel. Tests replace it.
  static Future<String?> Function() picker = _pick;

  static Future<bool> _save(String name, Uint8List bytes, String mime) async {
    final uri = await FilePicker.saveFile(
      fileName: name,
      bytes: bytes,
      mimeType: mime,
    );
    return uri != null;
  }

  static Future<String?> _pick() async {
    final files = await FilePicker.pickFiles(type: FileType.any);
    if (files.isEmpty) return null;
    final bytes = await files.first.readAsBytes();
    if (bytes.length > 50 * 1024 * 1024) {
      throw BackupProblem('File quá lớn, không phải bản sao lưu.');
    }
    return utf8.decode(bytes, allowMalformed: true);
  }

  /// Saves [p] to a file. Returns false when the learner cancels.
  static Future<bool> save(Progress p, {DateTime? at}) {
    final now = at ?? DateTime.now();
    return saver(
      fileName(now),
      Uint8List.fromList(utf8.encode(encode(p, at: now))),
      'application/json',
    );
  }

  /// Picks and reads a backup, or null when the learner cancels.
  static Future<RestoredBackup?> pick() async {
    final raw = await picker();
    if (raw == null) return null;
    return decode(raw);
  }
}
