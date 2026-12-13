/// Lessons the learner brings in from their own phone (audio + transcript).
library;

class ImportedLesson {
  ImportedLesson({
    required this.id,
    required this.title,
    required this.section,
    required this.audioPath,
    this.transcriptPath,
  });

  final String id;
  final String title;

  /// Folder path inside the course ('' for the course's top folder).
  final String section;
  final String audioPath;
  final String? transcriptPath;

  bool get hasTranscript => transcriptPath != null;

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'section': section,
    'audio': audioPath,
    if (transcriptPath != null) 'text': transcriptPath,
  };

  factory ImportedLesson.fromJson(Map<String, dynamic> j) => ImportedLesson(
    id: j['id'] as String,
    title: j['title'] as String,
    section: j['section'] as String? ?? '',
    audioPath: j['audio'] as String,
    transcriptPath: j['text'] as String?,
  );
}

class ImportedCourse {
  ImportedCourse({
    required this.id,
    required this.name,
    required this.root,
    required this.lessons,
    this.ownsFiles = false,
    DateTime? added,
  }) : added = added ?? DateTime.now();

  final String id;
  String name;

  /// Folder the lessons were found in.
  final String root;
  final List<ImportedLesson> lessons;

  /// True when the files were copied into the app (zip or picked files), so
  /// removing the course also deletes them.
  final bool ownsFiles;
  final DateTime added;

  List<String> get sections {
    final seen = <String>{};
    return [
      for (final l in lessons)
        if (seen.add(l.section)) l.section,
    ];
  }

  int get transcriptCount => lessons.where((l) => l.hasTranscript).length;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'root': root,
    'owns': ownsFiles,
    'added': added.toIso8601String(),
    'lessons': [for (final l in lessons) l.toJson()],
  };

  factory ImportedCourse.fromJson(Map<String, dynamic> j) => ImportedCourse(
    id: j['id'] as String,
    name: j['name'] as String,
    root: j['root'] as String,
    ownsFiles: j['owns'] as bool? ?? false,
    added: DateTime.tryParse(j['added'] as String? ?? ''),
    lessons: [
      for (final l in (j['lessons'] as List).cast<Map<String, dynamic>>())
        ImportedLesson.fromJson(l),
    ],
  );
}

/// One timed line of a subtitle file.
class Cue {
  Cue(this.start, this.end, this.text);
  final Duration start;
  final Duration end;
  final String text;
}

class Transcript {
  Transcript({required this.paragraphs, this.cues = const []});
  final List<String> paragraphs;

  /// Timed lines when the transcript came from .srt or .vtt.
  final List<Cue> cues;

  bool get timed => cues.isNotEmpty;
  bool get isEmpty => paragraphs.isEmpty;
}
