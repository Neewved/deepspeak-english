/// Spaced review in the SM-2 family, simplified to four buttons.
library;

enum Grade { again, hard, good, easy }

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
  }) : due = due ?? DateTime.now();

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

  bool isDue(DateTime now) => !due.isAfter(now);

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
  };

  factory SrsCard.fromJson(Map<String, dynamic> j) => SrsCard(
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
