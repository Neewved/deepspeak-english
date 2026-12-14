/// Spaced review in the SM-2 family, simplified to four buttons.
library;

import 'dart:math' as math;

enum Grade { again, hard, good, easy }

/// Where a card stands in the learner's memory.
enum MemoryStage { fresh, learning, known, mastered }

/// Codes kept in a card's log besides the four grades.
const int logSelfRemembered = 10;
const int logSelfForgot = 11;

class SrsCard {
  SrsCard({
    required this.id,
    required this.kind,
    required this.front,
    required this.back,
    this.example = '',
    this.lessonId = '',
    this.ease = 2.5,
    this.intervalDays = 0,
    this.reps = 0,
    this.lapses = 0,
    DateTime? due,
    DateTime? created,
    this.lastReviewed,
    List<(DateTime, int)>? log,
  }) : due = due ?? DateTime.now(),
       created = created ?? DateTime.now(),
       log = log ?? [];

  final String id;

  /// 'vocab': front is the Vietnamese meaning, back the English phrase.
  /// 'pron': front and back are an English word to say clearly.
  final String kind;
  final String front;
  final String back;
  final String example;
  final String lessonId;
  double ease;
  double intervalDays;
  int reps;
  int lapses;
  DateTime due;

  /// When the card was added (cards from before 1.4 read as the epoch).
  final DateTime created;

  /// Last review or self-check, null when never practised.
  DateTime? lastReviewed;

  /// Recent answers: a [Grade] index, [logSelfRemembered] or [logSelfForgot].
  final List<(DateTime, int)> log;

  bool isDue(DateTime now) => !due.isAfter(now);

  /// 'word' (from the dictionary), 'sentence' (saved from a lesson),
  /// 'pron' (hard to say) or 'phrase' (a lesson phrase).
  String get group => kind == 'pron'
      ? 'pron'
      : id.startsWith('w:')
      ? 'word'
      : id.startsWith('s:')
      ? 'sentence'
      : 'phrase';

  void note(int code, DateTime now) {
    lastReviewed = now;
    log.add((now, code));
    if (log.length > 30) log.removeRange(0, log.length - 30);
  }

  /// Chance (0..1) the learner still remembers it now: 90% on the due day,
  /// fading the longer it waits.
  double strength(DateTime now) {
    final last = lastReviewed;
    if (last == null) return 0;
    final stability = math.max(intervalDays, 10 / (24 * 60));
    final elapsed = now.difference(last).inMinutes / (24 * 60);
    if (elapsed <= 0) return 1;
    return math.pow(0.9, elapsed / stability).toDouble().clamp(0, 1);
  }

  MemoryStage get stage {
    if (lastReviewed == null) return MemoryStage.fresh;
    if (intervalDays < 3) return MemoryStage.learning;
    if (intervalDays < 21) return MemoryStage.known;
    return MemoryStage.mastered;
  }

  /// Forgotten again and again.
  bool get leech => lapses >= 2;

  Map<String, dynamic> toJson() => {
    'id': id,
    'kind': kind,
    'front': front,
    'back': back,
    'example': example,
    'lessonId': lessonId,
    'ease': ease,
    'interval': intervalDays,
    'reps': reps,
    'lapses': lapses,
    'due': due.millisecondsSinceEpoch,
    'created': created.millisecondsSinceEpoch,
    'last': lastReviewed?.millisecondsSinceEpoch,
    'log': [
      for (final (t, g) in log) [t.millisecondsSinceEpoch ~/ 60000, g],
    ],
  };

  factory SrsCard.fromJson(Map<String, dynamic> j) {
    final c = _fromJson(j);
    // Cards from before 1.4 kept no review time: work it back from the due
    // date so they don't read as never practised.
    if (c.lastReviewed == null && (c.reps > 0 || c.lapses > 0)) {
      c.lastReviewed = c.due.subtract(
        Duration(minutes: (c.intervalDays * 24 * 60).round()),
      );
    }
    return c;
  }

  static SrsCard _fromJson(Map<String, dynamic> j) => SrsCard(
    id: j['id'] as String,
    kind: j['kind'] as String? ?? 'vocab',
    front: j['front'] as String,
    back: j['back'] as String,
    example: j['example'] as String? ?? '',
    lessonId: j['lessonId'] as String? ?? '',
    ease: (j['ease'] as num?)?.toDouble() ?? 2.5,
    intervalDays: (j['interval'] as num?)?.toDouble() ?? 0,
    reps: j['reps'] as int? ?? 0,
    lapses: j['lapses'] as int? ?? 0,
    due: DateTime.fromMillisecondsSinceEpoch(j['due'] as int? ?? 0),
    created: DateTime.fromMillisecondsSinceEpoch(j['created'] as int? ?? 0),
    lastReviewed: j['last'] == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(j['last'] as int),
    log: [
      for (final e in (j['log'] as List?) ?? const [])
        (
          DateTime.fromMillisecondsSinceEpoch(((e as List)[0] as int) * 60000),
          e[1] as int,
        ),
    ],
  );
}

/// The interval a grade would give, without changing the card.
double previewInterval(SrsCard c, Grade g) {
  switch (g) {
    case Grade.again:
      return 0;
    case Grade.hard:
      return c.reps == 0 ? 1 : (c.intervalDays * 1.2).clamp(1, 3650).toDouble();
    case Grade.good:
      if (c.reps == 0) return 1;
      if (c.reps == 1) return 3;
      return (c.intervalDays * c.ease).clamp(1, 3650).toDouble();
    case Grade.easy:
      if (c.reps == 0) return 3;
      return (c.intervalDays * c.ease * 1.3).clamp(2, 3650).toDouble();
  }
}

void review(SrsCard c, Grade g, DateTime now) {
  final next = previewInterval(c, g);
  c.note(g.index, now);
  switch (g) {
    case Grade.again:
      c.reps = 0;
      c.lapses++;
      c.ease = (c.ease - 0.2).clamp(1.3, 3.0);
      c.intervalDays = 0;
      c.due = now.add(const Duration(minutes: 10));
      return;
    case Grade.hard:
      c.ease = (c.ease - 0.15).clamp(1.3, 3.0);
    case Grade.good:
      break;
    case Grade.easy:
      c.ease = (c.ease + 0.15).clamp(1.3, 3.0);
  }
  c.reps++;
  c.intervalDays = next;
  c.due = now.add(Duration(minutes: (next * 24 * 60).round()));
}

String describeInterval(double days) {
  if (days <= 0) return '10 phút';
  if (days < 1.5) return '1 ngày';
  if (days < 30) return '${days.round()} ngày';
  if (days < 365) return '${(days / 30).round()} tháng';
  return '${(days / 365).toStringAsFixed(1)} năm';
}

String stageLabel(MemoryStage s) => switch (s) {
  MemoryStage.fresh => 'Mới',
  MemoryStage.learning => 'Đang học',
  MemoryStage.known => 'Đã nhớ',
  MemoryStage.mastered => 'Thuộc lòng',
};
