/// Points (XP), levels and the five practice skills.
library;

import 'dart:math' as math;

/// The skills that time is counted under.
class Skill {
  static const listen = 'listen';
  static const speak = 'speak';
  static const pron = 'pron';
  static const dict = 'dict';
  static const vocab = 'vocab';

  static const all = [listen, speak, pron, dict, vocab];

  static String label(String s) => switch (s) {
    listen => 'Nghe',
    speak => 'Nói',
    pron => 'Phát âm',
    dict => 'Nghe chép',
    vocab => 'Từ vựng',
    _ => 'Khác',
  };
}

/// XP for each kind of practice.
class Xp {
  /// Per full minute of practice.
  static const perMinute = 2;
  static const fullListen = 10;
  static const newCard = 2;
  static const selfCheck = 1;
  static const selfRemembered = 1;

  /// A review answer: Quên 1, Khó 2, Được 3, Dễ 4.
  static int review(int gradeIndex) => gradeIndex + 1;

  /// A measured result: 5 for trying, up to 10 more for doing it well.
  static int forEntry(String kind, double value, double wpm) {
    if (kind == 'talk') return 5 + (wpm / 15).clamp(0, 10).round();
    return 5 + (value / 10).clamp(0, 10).round();
  }
}

/// XP needed to reach [level] (level 1 starts at 0): 100, 300, 600, ...
int xpForLevel(int level) => 50 * level * (level - 1);

class LevelInfo {
  const LevelInfo(this.level, this.xp);
  final int level;
  final int xp;

  int get floor => xpForLevel(level);
  int get ceiling => xpForLevel(level + 1);

  /// 0..1 of the way to the next level.
  double get progress => (xp - floor) / (ceiling - floor);
  int get toNext => ceiling - xp;

  String get title {
    if (level <= 2) return 'Người mới bắt đầu';
    if (level <= 5) return 'Người nghe chăm chỉ';
    if (level <= 9) return 'Người nói tự tin';
    if (level <= 14) return 'Người dùng thành thạo';
    if (level <= 20) return 'Gần như bản xứ';
    return 'Bậc thầy tiếng Anh';
  }
}

LevelInfo levelFor(int xp) {
  // Solve 50 n (n - 1) <= xp for the largest n.
  var n = ((1 + math.sqrt(1 + xp / 12.5)) / 2).floor();
  while (xpForLevel(n + 1) <= xp) {
    n++;
  }
  while (n > 1 && xpForLevel(n) > xp) {
    n--;
  }
  return LevelInfo(math.max(1, n), xp);
}
