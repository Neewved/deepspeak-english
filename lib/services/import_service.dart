import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

import '../logic/importer.dart';
import '../models/imported.dart';

class ImportProblem implements Exception {
  ImportProblem(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Brings audio lessons in from the phone. Files are read where they are
/// (folder) or copied into the app's own storage (zip, picked files).
class ImportService {
  static String _newId() => 'c${DateTime.now().millisecondsSinceEpoch}';

  static Future<Directory> _libraryDir() async {
    final docs = await getApplicationDocumentsDirectory();
    final d = Directory('${docs.path}/imports');
    if (!d.existsSync()) d.createSync(recursive: true);
    return d;
  }

  static Future<void> _copy(PlatformFile f, File to) async {
    final sink = to.openWrite();
    try {
      await sink.addStream(f.readAsByteStream());
    } finally {
      await sink.close();
    }
  }

  static ImportedCourse _checked(ImportedCourse c) {
    if (c.lessons.isEmpty) {
      throw ImportProblem(
        'Không tìm thấy file nghe nào (mp3, m4a, wav, aac, ogg, flac).',
      );
    }
    return c;
  }

  /// A .zip, for example a folder zipped on a computer or downloaded as zip.
  static Future<ImportedCourse?> importZip({
    void Function(String)? onStep,
  }) async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['zip'],
    );
    if (files.isEmpty) return null;
    final f = files.first;
    final id = _newId();
    final out = Directory('${(await _libraryDir()).path}/$id');
    out.createSync(recursive: true);
    final tmp = File('${out.path}.zip');
    try {
      onStep?.call('Đang chép file zip...');
      await _copy(f, tmp);
      onStep?.call('Đang giải nén...');
      await extractFileToDisk(tmp.path, out.path);
    } catch (e) {
      if (out.existsSync()) out.deleteSync(recursive: true);
      throw ImportProblem('Không giải nén được file này: $e');
    } finally {
      if (tmp.existsSync()) tmp.deleteSync();
    }
    final root = courseRoot(out);
    onStep?.call('Đang xếp bài...');
    final course = scanFolder(
      root,
      courseId: id,
      name: prettyTitle(f.name),
      ownsFiles: true,
    );
    if (course.lessons.isEmpty) out.deleteSync(recursive: true);
    return _checked(course);
  }

  /// Several audio and transcript files picked at once.
  static Future<ImportedCourse?> importFiles({String? name}) async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: [
        for (final e in {...audioExtensions, ...textExtensions}) e.substring(1),
      ],
    );
    if (files.isEmpty) return null;
    final id = _newId();
    final out = Directory('${(await _libraryDir()).path}/$id');
    out.createSync(recursive: true);
    for (final f in files) {
      await _copy(f, File('${out.path}/${baseName(f.name)}'));
    }
    final course = scanFolder(
      out,
      courseId: id,
      name: name ?? 'Bài nhập ${files.length} file',
      ownsFiles: true,
    );
    if (course.lessons.isEmpty) out.deleteSync(recursive: true);
    return _checked(course);
  }

  /// A folder on the phone, read in place (needs access to all files).
  static Future<ImportedCourse?> importFolder() async {
    var ok = false;
    if (Platform.isAndroid) {
      ok = await Permission.manageExternalStorage.request().isGranted;
      if (!ok) ok = await Permission.storage.request().isGranted;
      if (!ok) {
        throw ImportProblem(
          'App cần quyền đọc file để mở thư mục. Bạn có thể bật quyền "Truy cập mọi tệp" '
          'cho DeepSpeak trong Cài đặt, hoặc dùng cách nhập file .zip.',
        );
      }
    }
    // ignore: deprecated_member_use
    final path = await FilePicker.getDirectoryPath();
    if (path == null) return null;
    final dir = Directory(path);
    if (!dir.existsSync()) {
      throw ImportProblem(
        'Không đọc được thư mục này. Hãy thử cách nhập file .zip.',
      );
    }
    try {
      return _checked(scanFolder(dir, courseId: _newId()));
    } on FileSystemException {
      throw ImportProblem(
        'Không đọc được thư mục này. Hãy thử cách nhập file .zip.',
      );
    }
  }

  static Future<void> deleteFiles(ImportedCourse c) async {
    if (!c.ownsFiles) return;
    final lib = await _libraryDir();
    final d = Directory('${lib.path}/${c.id}');
    if (d.existsSync()) await d.delete(recursive: true);
  }
}
