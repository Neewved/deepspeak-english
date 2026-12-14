import '../logic/srs.dart';
import '../logic/text_tools.dart';

/// Days of listening that make a lesson "deep" (the method's repetition).
const int deepDaysTarget = 7;

class LessonProgress {
  LessonProgress();

  int listens = 0;
  int povListens = 0;
  Set<String> listenDays = {};
  double miniBest = 0;
  double readBest = 0;
  double dictBest = 0;

  int get deepDays => listenDays.length;

  /// 0..1 blend of repetition and the three skill checks.
  double get mastery {
    final depth = (deepDays / deepDaysTarget).clamp(0, 1).toDouble();
    return 0.4 * depth +
        0.2 * (miniBest / 100) +
        0.2 * (readBest / 100) +
        0.2 * (dictBest / 100);
  }

  Map<String, dynamic> toJson() => {
    'listens': listens,
    'povListens': povListens,
    'days': listenDays.toList(),
    'mini': miniBest,
    'read': readBest,
    'dict': dictBest,
  };

  factory LessonProgress.fromJson(Map<String, dynamic> j) => LessonProgress()
    ..listens = j['listens'] as int? ?? 0
    ..povListens = j['povListens'] as int? ?? 0
    ..listenDays = ((j['days'] as List?) ?? const []).cast<String>().toSet()
    ..miniBest = (j['mini'] as num?)?.toDouble() ?? 0
    ..readBest = (j['read'] as num?)?.toDouble() ?? 0
    ..dictBest = (j['dict'] as num?)?.toDouble() ?? 0;
}

/// One measured result, kept for the progress charts.
class ScoreEntry {
  ScoreEntry({
    required this.time,
    required this.kind,
    required this.lessonId,
    required this.value,
    this.wpm = 0,
    this.speed = 0,
    this.extra = 0,
  });

  final DateTime time;

  /// read | dict | repeat | mini | talk | listen (self-check) | gap
  final String kind;
  final String lessonId;

  /// Accuracy 0..100 (for talk: words spoken).
  final double value;

  /// Speaking speed, or for dictation the audio's words per minute.
  final double wpm;

  /// Playback speed multiplier used.
  final double speed;

  /// Mini-story: average reaction time in ms.
  final double extra;

  Map<String, dynamic> toJson() => {
    't': time.millisecondsSinceEpoch,
    'k': kind,
    'l': lessonId,
    'v': value,
    'w': wpm,
    's': speed,
    'x': extra,
  };

  factory ScoreEntry.fromJson(Map<String, dynamic> j) => ScoreEntry(
    time: DateTime.fromMillisecondsSinceEpoch(j['t'] as int),
    kind: j['k'] as String,
    lessonId: j['l'] as String? ?? '',
    value: (j['v'] as num).toDouble(),
    wpm: (j['w'] as num?)?.toDouble() ?? 0,
    speed: (j['s'] as num?)?.toDouble() ?? 0,
    extra: (j['x'] as num?)?.toDouble() ?? 0,
  );
}

class Settings {
  String accent = 'en-US';
  double listenSpeed = 1.0;
  int dailyGoalMinutes = 30;
  bool hideTextFirst = true;
  double pitch = 1.0;

  /// 'system', 'light' or 'dark'.
  String theme = 'system';

  /// How Vietnamese meanings show under English sentences:
  /// 'en' (English only), 'both' (always) or 'tap' (tap a sentence).
  String meaning = 'tap';

  /// Daily reminder time in minutes after midnight, or null when off.
  int? reminderMinutes;

  Map<String, dynamic> toJson() => {
    'accent': accent,
    'listenSpeed': listenSpeed,
    'goal': dailyGoalMinutes,
    'hideText': hideTextFirst,
    'pitch': pitch,
    'theme': theme,
    'meaning': meaning,
    'reminder': reminderMinutes,
  };

  void load(Map<String, dynamic> j) {
    accent = j['accent'] as String? ?? accent;
    listenSpeed = (j['listenSpeed'] as num?)?.toDouble() ?? listenSpeed;
    dailyGoalMinutes = j['goal'] as int? ?? dailyGoalMinutes;
    hideTextFirst = j['hideText'] as bool? ?? hideTextFirst;
    pitch = (j['pitch'] as num?)?.toDouble() ?? pitch;
    theme = j['theme'] as String? ?? theme;
    meaning = j['meaning'] as String? ?? meaning;
    reminderMinutes = j['reminder'] as int?;
  }
}

class Progress {
  Progress();

  Map<String, LessonProgress> lessons = {};
  List<ScoreEntry> history = [];
  Map<String, int> dailySeconds = {};
  Map<String, Set<String>> dailyActivities = {};
  Map<String, SrsCard> cards = {};
  Settings settings = Settings();
  String? currentLessonId;

  /// The AJ Hoge unit the learner is working on.
  String? ajUnitId;

  /// Listens per AJ Hoge track id.
  Map<String, int> ajTrackListens = {};

  /// Adaptive dictation speed: rises when the learner hears well.
  double dictationSpeed = 0.8;

  LessonProgress lesson(String id) =>
      lessons.putIfAbsent(id, LessonProgress.new);

  int secondsOn(DateTime day) => dailySeconds[dayKey(day)] ?? 0;

  Set<String> activitiesOn(DateTime day) => dailyActivities[dayKey(day)] ?? {};

  /// Consecutive days (ending today, or yesterday if today has no practice
  /// yet) with at least a minute of practice.
  int streak(DateTime now) {
    var d = DateTime(now.year, now.month, now.day);
    if (secondsOn(d) < 60) d = d.subtract(const Duration(days: 1));
    var n = 0;
    while (secondsOn(d) >= 60) {
      n++;
      d = d.subtract(const Duration(days: 1));
    }
    return n;
  }

  int get totalMinutes => dailySeconds.values.fold(0, (a, b) => a + b) ~/ 60;

  List<ScoreEntry> entries(String kind) =>
      history.where((e) => e.kind == kind).toList();

  /// Average of the last [n] values of a kind.
  double recentAverage(String kind, {int n = 5, bool wpm = false}) {
    final list = entries(kind);
    if (list.isEmpty) return 0;
    final tail = list.sublist(list.length > n ? list.length - n : 0);
    final vals = tail.map((e) => wpm ? e.wpm : e.value).where((v) => v > 0);
    if (vals.isEmpty) return 0;
    return vals.reduce((a, b) => a + b) / vals.length;
  }

  /// Highest audio speed (words per minute) heard with at least 85% right.
  double get listeningWpm {
    final good = history
        .where(
          (e) =>
              (e.kind == 'dict' ||
                  e.kind == 'repeat' ||
                  e.kind == 'listen' ||
                  e.kind == 'gap') &&
              e.value >= 85 &&
              e.wpm > 0,
        )
        .toList();
    if (good.isEmpty) return 0;
    final tail = good.sublist(good.length > 10 ? good.length - 10 : 0);
    return tail.map((e) => e.wpm).reduce((a, b) => a > b ? a : b);
  }

  Map<String, dynamic> toJson() => {
    'lessons': lessons.map((k, v) => MapEntry(k, v.toJson())),
    'history': history.map((e) => e.toJson()).toList(),
    'daily': dailySeconds,
    'acts': dailyActivities.map((k, v) => MapEntry(k, v.toList())),
    'cards': cards.values.map((c) => c.toJson()).toList(),
    'settings': settings.toJson(),
    'current': currentLessonId,
    'ajUnit': ajUnitId,
    'ajTracks': ajTrackListens,
    'dictSpeed': dictationSpeed,
  };

  factory Progress.fromJson(Map<String, dynamic> j) {
    final p = Progress();
    (j['lessons'] as Map<String, dynamic>?)?.forEach((k, v) {
      p.lessons[k] = LessonProgress.fromJson(v as Map<String, dynamic>);
    });
    p.history = [
      for (final e in (j['history'] as List?) ?? const [])
        ScoreEntry.fromJson(e as Map<String, dynamic>),
    ];
    (j['daily'] as Map<String, dynamic>?)?.forEach((k, v) {
      p.dailySeconds[k] = v as int;
    });
    (j['acts'] as Map<String, dynamic>?)?.forEach((k, v) {
      p.dailyActivities[k] = (v as List).cast<String>().toSet();
    });
    for (final c in (j['cards'] as List?) ?? const []) {
      final card = SrsCard.fromJson(c as Map<String, dynamic>);
      p.cards[card.id] = card;
    }
    final s = j['settings'] as Map<String, dynamic>?;
    if (s != null) p.settings.load(s);
    p.currentLessonId = j['current'] as String?;
    p.ajUnitId = j['ajUnit'] as String?;
    (j['ajTracks'] as Map<String, dynamic>?)?.forEach((k, v) {
      p.ajTrackListens[k] = (v as num).toInt();
    });
    p.dictationSpeed = (j['dictSpeed'] as num?)?.toDouble() ?? 0.8;
    return p;
  }
}
