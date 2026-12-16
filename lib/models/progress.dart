import '../logic/srs.dart';
import '../logic/text_tools.dart';
import '../logic/xp.dart';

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

  /// Whether the welcome screens were seen. Saved settings from before 1.7
  /// count as seen.
  bool onboarded = false;

  /// Read the app's own lessons with the recorded natural voice (true) or
  /// the phone's voice (false).
  bool studioVoice = true;

  /// Who reads the recorded lines: ryan, dan or brit.
  String narrator = 'ryan';

  /// Show American IPA under every English word.
  bool showIpa = true;

  /// Mark where words link in connected speech (nối âm).
  bool showLinks = true;

  Map<String, dynamic> toJson() => {
    'accent': accent,
    'listenSpeed': listenSpeed,
    'goal': dailyGoalMinutes,
    'hideText': hideTextFirst,
    'pitch': pitch,
    'theme': theme,
    'meaning': meaning,
    'reminder': reminderMinutes,
    'onboarded': onboarded,
    'studio': studioVoice,
    'narrator': narrator,
    'ipa': showIpa,
    'links': showLinks,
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
    onboarded = j['onboarded'] as bool? ?? true;
    studioVoice = j['studio'] as bool? ?? true;
    narrator = j['narrator'] as String? ?? narrator;
    showIpa = j['ipa'] as bool? ?? true;
    showLinks = j['links'] as bool? ?? true;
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

  /// XP earned per day.
  Map<String, int> dailyXp = {};

  /// Seconds per day per [Skill].
  Map<String, Map<String, int>> skillSeconds = {};

  /// Seconds practised in each hour of the day (0..23), all time.
  List<int> hourSeconds = List<int>.filled(24, 0);

  /// Words looked up in the dictionary, with how many times.
  Map<String, int> lookups = {};

  /// Review and self-check answers, all time.
  int answers = 0;

  /// Per-day counters for the daily quests: answers, listens, combo, ...
  Map<String, Map<String, int>> dayCounts = {};

  /// Quest ids claimed per day.
  Map<String, Set<String>> claimedQuests = {};

  /// Days whose quest chest has been opened.
  Set<String> chests = {};

  /// Streak shields in hand (at most [maxFreezes]).
  int freezes = 0;

  /// Missed days a shield covered: they keep the streak alive.
  Set<String> frozenDays = {};

  /// The streak length that last earned a shield (every 7 days).
  int freezeAwardedAt = 0;

  /// Awards already celebrated; null until first checked.
  Set<String>? seenAwards;

  static const maxFreezes = 2;

  /// Best score per game (see GameId in games.dart).
  Map<String, int> gameBest = {};

  /// Plays finished per game.
  Map<String, int> gamePlays = {};

  int get totalGamePlays => gamePlays.values.fold(0, (a, b) => a + b);

  /// Minimal-pair answers per sound (the pair's focus): [right, wrong].
  Map<String, List<int>> soundStats = {};

  void noteSound(String focus, bool right) {
    final s = soundStats.putIfAbsent(focus, () => [0, 0]);
    s[right ? 0 : 1]++;
  }

  /// When the progress was last saved to a backup file.
  DateTime? lastBackup;

  /// A per-day counter.
  int count(DateTime day, String key) => dayCounts[dayKey(day)]?[key] ?? 0;

  void bump(String key, [int n = 1, DateTime? when]) {
    final m = dayCounts.putIfAbsent(dayKey(when ?? DateTime.now()), () => {});
    m[key] = (m[key] ?? 0) + n;
  }

  /// Keeps the largest value seen today for [key].
  void best(String key, int value, [DateTime? when]) {
    final m = dayCounts.putIfAbsent(dayKey(when ?? DateTime.now()), () => {});
    if (value > (m[key] ?? 0)) m[key] = value;
  }

  bool keptOn(DateTime day) =>
      secondsOn(day) >= 60 || frozenDays.contains(dayKey(day));

  int get totalXp => dailyXp.values.fold(0, (a, b) => a + b);

  int xpOn(DateTime day) => dailyXp[dayKey(day)] ?? 0;

  void addXp(int n, [DateTime? when]) {
    if (n <= 0) return;
    final k = dayKey(when ?? DateTime.now());
    dailyXp[k] = (dailyXp[k] ?? 0) + n;
  }

  /// Seconds on a day under one skill.
  int skillOn(DateTime day, String skill) =>
      skillSeconds[dayKey(day)]?[skill] ?? 0;

  /// Days with at least a minute of practice.
  int get studyDays => dailySeconds.values.where((s) => s >= 60).length;

  /// Longest run of days with at least a minute of practice.
  int get longestStreak {
    final days =
        dailySeconds.entries
            .where((e) => e.value >= 60)
            .map((e) => DateTime.tryParse(e.key))
            .whereType<DateTime>()
            .map((d) => DateTime(d.year, d.month, d.day))
            .toSet()
            .toList()
          ..sort();
    var best = 0, run = 0;
    DateTime? prev;
    for (final d in days) {
      run = prev != null && d.difference(prev).inHours.round() <= 25
          ? run + 1
          : 1;
      if (run > best) best = run;
      prev = d;
    }
    return best;
  }

  LessonProgress lesson(String id) =>
      lessons.putIfAbsent(id, LessonProgress.new);

  int secondsOn(DateTime day) => dailySeconds[dayKey(day)] ?? 0;

  Set<String> activitiesOn(DateTime day) => dailyActivities[dayKey(day)] ?? {};

  /// Consecutive days (ending today, or yesterday if today has no practice
  /// yet) with at least a minute of practice.
  int streak(DateTime now) {
    var d = DateTime(now.year, now.month, now.day);
    if (!keptOn(d)) d = DateTime(d.year, d.month, d.day - 1);
    var n = 0;
    while (keptOn(d)) {
      n++;
      d = DateTime(d.year, d.month, d.day - 1);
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
    'xp': dailyXp,
    'skills': skillSeconds,
    'hours': hourSeconds,
    'lookups': lookups,
    'answers': answers,
    'counts': dayCounts,
    'quests': claimedQuests.map((k, v) => MapEntry(k, v.toList())),
    'chests': chests.toList(),
    'freezes': freezes,
    'frozen': frozenDays.toList(),
    'freezeAt': freezeAwardedAt,
    if (seenAwards != null) 'seenAwards': seenAwards!.toList(),
    'gameBest': gameBest,
    'gamePlays': gamePlays,
    'sounds': soundStats,
    if (lastBackup != null) 'backupAt': lastBackup!.millisecondsSinceEpoch,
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
    final xp = j['xp'] as Map<String, dynamic>?;
    if (xp != null) {
      xp.forEach((k, v) => p.dailyXp[k] = (v as num).toInt());
    } else {
      p._backfillXp();
    }
    (j['skills'] as Map<String, dynamic>?)?.forEach((k, v) {
      p.skillSeconds[k] = {
        for (final e in (v as Map<String, dynamic>).entries)
          e.key: (e.value as num).toInt(),
      };
    });
    final hours = j['hours'] as List?;
    if (hours != null && hours.length == 24) {
      p.hourSeconds = [for (final h in hours) (h as num).toInt()];
    }
    (j['lookups'] as Map<String, dynamic>?)?.forEach((k, v) {
      p.lookups[k] = (v as num).toInt();
    });
    p.answers = j['answers'] as int? ?? 0;
    (j['counts'] as Map<String, dynamic>?)?.forEach((k, v) {
      p.dayCounts[k] = {
        for (final e in (v as Map<String, dynamic>).entries)
          e.key: (e.value as num).toInt(),
      };
    });
    (j['quests'] as Map<String, dynamic>?)?.forEach((k, v) {
      p.claimedQuests[k] = (v as List).cast<String>().toSet();
    });
    p.chests = ((j['chests'] as List?) ?? const []).cast<String>().toSet();
    p.freezes = (j['freezes'] as int? ?? 0).clamp(0, maxFreezes);
    p.frozenDays = ((j['frozen'] as List?) ?? const []).cast<String>().toSet();
    p.freezeAwardedAt = j['freezeAt'] as int? ?? 0;
    final seen = j['seenAwards'] as List?;
    p.seenAwards = seen?.cast<String>().toSet();
    (j['gameBest'] as Map<String, dynamic>?)?.forEach((k, v) {
      p.gameBest[k] = (v as num).toInt();
    });
    (j['gamePlays'] as Map<String, dynamic>?)?.forEach((k, v) {
      p.gamePlays[k] = (v as num).toInt();
    });
    (j['sounds'] as Map<String, dynamic>?)?.forEach((k, v) {
      final l = (v as List).map((x) => (x as num).toInt()).toList();
      if (l.length == 2) p.soundStats[k] = l;
    });
    final at = j['backupAt'] as int?;
    if (at != null) p.lastBackup = DateTime.fromMillisecondsSinceEpoch(at);
    return p;
  }

  /// Progress saved before XP existed: give credit for what was done.
  void _backfillXp() {
    dailySeconds.forEach((k, v) {
      if (v >= 60) dailyXp[k] = (dailyXp[k] ?? 0) + v ~/ 60 * Xp.perMinute;
    });
    for (final e in history) {
      addXp(Xp.forEntry(e.kind, e.value, e.wpm), e.time);
    }
    for (final l in lessons.values) {
      final n = l.listens + l.povListens;
      if (n == 0) continue;
      final day = l.listenDays.isEmpty
          ? null
          : DateTime.tryParse(l.listenDays.first);
      addXp(n * Xp.fullListen, day);
    }
  }
}
