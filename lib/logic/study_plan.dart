import '../models/aj.dart';
import 'text_tools.dart';
import '../models/progress.dart';

/// One thing to do on a day of the 7-day plan.
class PlanStep {
  const PlanStep(this.act, this.title, this.hint, {this.kind});

  /// Activity id that marks it done (see Act, and 'aj:' plus the kind for a listen
  /// to that kind of AJ recording).
  final String act;
  final String title;
  final String hint;

  /// The AJ recording to open, for listening steps.
  final AjKind? kind;
}

String ajAct(AjKind k) => 'aj:${k.name}';

/// The 7-day plan for one Effortless English lesson: the main story every
/// other day, the mini-story answered aloud, points of view, then checks.
/// Empty for parts without a recorded main story (guides, reading-only).
List<PlanStep> planForDay(int day, AjUnit u) {
  if (!u.audioTracks.any((t) => t.kind == AjKind.main)) return const [];
  bool has(AjKind k) => u.audioTracks.any((t) => t.kind == k);
  final canMini = u.lesson.questionCount > 0;
  final canRead = u.hasReading;
  final canDict = u.lesson.dictationSentences.isNotEmpty;

  PlanStep listen(AjKind k, String title, String hint) =>
      PlanStep(ajAct(k), title, hint, kind: k);
  final main = listen(
    AjKind.main,
    'Nghe bài chính',
    'Nghe vài lượt, lượt đầu đừng nhìn lời',
  );
  final vocab = listen(
    AjKind.vocab,
    'Nghe bài từ vựng',
    'AJ giải thích từ mới bằng tiếng Anh dễ',
  );
  final ms = listen(
    AjKind.ms,
    'Nghe mini-story',
    'Trả lời thật nhanh, nói to, không cần đúng hết',
  );
  final pov = listen(
    AjKind.pov,
    'Nghe góc nhìn',
    'Cùng câu chuyện, kể ở thì khác',
  );
  final comm = listen(
    AjKind.commentary,
    'Nghe bình luận',
    'AJ nói về bài học và cách học',
  );
  const mini = PlanStep(
    'mini',
    'Mini-story: trả lời to',
    'Máy hỏi, bạn trả lời bằng giọng nói',
  );
  const shadow = PlanStep(
    'shadow',
    'Đọc theo, chấm phát âm',
    'Nhại theo giọng AJ từng câu',
  );
  const dict = PlanStep('dict', 'Nghe chép', 'Nghe câu rồi gõ hoặc nói lại');

  final days = <List<PlanStep>>[
    [main, vocab],
    [main, ms, if (canMini) mini],
    [main, pov, if (canRead) shadow],
    [ms, if (canMini) mini, if (canDict) dict],
    [main, has(AjKind.commentary) ? comm : pov, if (canRead) shadow],
    [ms, pov, if (canMini) mini],
    [main, if (canDict) dict, if (canMini) mini],
  ];
  final d = day.clamp(1, 7);
  final steps = days[d - 1]
      .where((s) => s.kind == null || has(s.kind!))
      .toList();
  return steps.isEmpty ? [main] : steps;
}

/// Which day of the plan today is: one more than the days already spent on
/// the lesson, or the same day if the learner already listened today.
int planDay(LessonProgress lp, DateTime now) {
  final today = dayKey(now);
  final before = lp.listenDays.where((d) => d != today).length;
  return (before + 1).clamp(1, 7);
}
