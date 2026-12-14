import 'package:deepspeak/logic/study_plan.dart';
import 'package:deepspeak/logic/text_tools.dart';
import 'package:deepspeak/models/progress.dart';
import 'package:deepspeak/services/reminders.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('plan day counts the days already spent on the lesson', () {
    final lp = LessonProgress();
    final now = DateTime(2026, 12, 14, 9);
    expect(planDay(lp, now), 1);
    lp.listenDays.add(dayKey(DateTime(2026, 12, 12)));
    expect(planDay(lp, now), 2);
    lp.listenDays.add(dayKey(now));
    expect(planDay(lp, now), 2, reason: 'today stays the same day');
    for (var d = 1; d <= 10; d++) {
      lp.listenDays.add(dayKey(DateTime(2026, 11, d)));
    }
    expect(planDay(lp, now), 7);
  });

  test('next reminder time is later today or tomorrow', () {
    final now = DateTime(2026, 12, 14, 19, 30);
    expect(Reminders.nextAt(20, 0, now), DateTime(2026, 12, 14, 20));
    expect(Reminders.nextAt(7, 0, now), DateTime(2026, 12, 15, 7));
  });
}
