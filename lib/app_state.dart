import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'logic/games.dart';
import 'logic/pronunciation.dart';
import 'logic/insights.dart';
import 'logic/quests.dart';
import 'logic/srs.dart';
import 'logic/study_plan.dart';
import 'logic/text_tools.dart';
import 'logic/xp.dart';
import 'models/aj.dart';
import 'models/imported.dart';
import 'models/lesson.dart';
import 'models/progress.dart';
import 'services/aj_audio.dart';
import 'services/bulk_download.dart';
import 'services/dictionary.dart';
import 'services/meanings.dart';
import 'services/reminders.dart';
import 'services/studio_voice.dart';
import 'services/speech.dart';

/// Activity ids used for the daily plan.
class Act {
  static const peak = 'peak';
  static const listen = 'listen';
  static const mini = 'mini';
  static const pov = 'pov';
  static const shadow = 'shadow';
  static const dict = 'dict';
  static const review = 'review';
  static const talk = 'talk';
}

class AppState extends ChangeNotifier {
  AppState({
    required this.voice,
    required this.ear,
    required this.lessons,
    Progress? progress,
    List<ImportedCourse>? courses,
    this.aj,
    AjAudioStore? ajAudio,
  }) : progress = progress ?? Progress(),
       courses = courses ?? [],
       ajAudio = ajAudio ?? AjAudioStore();

  /// AJ Hoge courses; loaded the first time the learner opens them.
  AjLibrary? aj;

  /// Downloaded AJ Hoge recordings.
  final AjAudioStore ajAudio;

  /// Downloads a whole AJ course or lesson in the background.
  late final BulkDownload bulk = BulkDownload(ajAudio);

  Future<AjLibrary>? _ajLoading;

  /// Vietnamese meanings of lesson sentences; null until loaded.
  Meanings? meanings;

  Future<void>? _meaningsLoading;

  /// Loads the Vietnamese meanings once, in the background.
  /// American IPA for every word; null until loaded.
  IpaDictionary? ipa;
  Future<void>? _ipaLoading;

  Future<void> loadIpa(AssetBundle bundle) =>
      _ipaLoading ??= IpaDictionary.load(bundle).then((d) {
        ipa = d;
        notifyListeners();
      }, onError: (Object _) {});

  Future<void> loadMeanings(AssetBundle bundle) =>
      _meaningsLoading ??= Meanings.load(bundle).then((m) {
        meanings = m;
        notifyListeners();
      }, onError: (Object _) {});

  /// English-Vietnamese dictionary for tapped words; null until loaded.
  Dictionary? dictionary;

  Future<Dictionary?>? _dictLoading;

  /// Loads the dictionary once; null if it can't be read.
  Future<Dictionary?> loadDictionary(AssetBundle bundle) =>
      _dictLoading ??= Dictionary.load(bundle).then<Dictionary?>((d) {
        dictionary = d;
        return d;
      }, onError: (Object _) => null);

  /// Puts a looked-up word into spaced review (once).
  /// [example] is the lesson sentence the word was met in, if any.
  bool addWordCard(DictEntry e, {String? example}) {
    final id = 'w:${e.word}';
    if (progress.cards.containsKey(id)) return false;
    progress.cards[id] = SrsCard(
      id: id,
      kind: 'vocab',
      front: e.shortMeaning,
      back: e.word,
      example:
          example ??
          e.senses
              .expand((s) => s.examples)
              .map((x) => x.$1)
              .firstWhere((_) => true, orElse: () => ''),
    );
    _gain(Xp.newCard);
    progress.bump(QuestMetric.newCards);
    changed();
    return true;
  }

  /// Saves a whole sentence (with its Vietnamese meaning) for review.
  /// Returns false when it is already saved or has no meaning to show.
  bool addSentenceCard(String sentence, {String example = ''}) {
    final text = sentence.trim();
    final id = 's:${Meanings.key(text)}';
    if (text.isEmpty || progress.cards.containsKey(id)) return false;
    final vi = meanings?.of(text) ?? '';
    if (vi.isEmpty) return false;
    progress.cards[id] = SrsCard(
      id: id,
      kind: 'vocab',
      front: vi,
      back: text,
      example: example,
    );
    _gain(Xp.newCard);
    progress.bump(QuestMetric.newCards);
    changed();
    return true;
  }

  bool hasSentenceCard(String sentence) =>
      progress.cards.containsKey('s:${Meanings.key(sentence.trim())}');

  /// Counts a dictionary look-up, for the word book.
  void noteLookup(String word) {
    if (word.isEmpty) return;
    progress.lookups[word] = (progress.lookups[word] ?? 0) + 1;
    progress.bump(QuestMetric.lookups);
    changed();
  }

  /// Level before the last XP gain; the shell shows a level-up when it rises.
  final ValueNotifier<int?> levelUp = ValueNotifier<int?>(null);

  void _gain(int xp) {
    if (xp <= 0) return;
    final before = levelFor(progress.totalXp).level;
    progress.addXp(xp);
    final after = levelFor(progress.totalXp).level;
    if (after > before) levelUp.value = after;
  }

  LevelInfo get level => levelFor(progress.totalXp);

  /// Moments worth a cheer (award, shield, chest); the shell shows them.
  final ValueNotifier<Celebration?> celebration = ValueNotifier(null);

  void celebrate(String icon, String title, String detail) =>
      celebration.value = Celebration(icon, title, detail);

  /// Answers in a row that were right, in the current sitting.
  int combo = 0;

  /// Combo bonus: every 5 right answers in a row earn this much.
  static const comboBonus = 5;

  /// Counts a right or wrong answer toward the combo. Returns the bonus XP.
  int noteAnswer(bool right) {
    if (!right) {
      combo = 0;
      return 0;
    }
    combo++;
    progress.bump(QuestMetric.remembered);
    progress.best(QuestMetric.combo, combo);
    if (combo % 5 == 0) {
      _gain(comboBonus);
      return comboBonus;
    }
    return 0;
  }

  void resetCombo() => combo = 0;

  List<Quest> get todayQuests => dailyQuests(progress, DateTime.now());

  /// Collects a finished quest's XP. Returns false if not done or taken.
  bool claimQuest(Quest q) {
    final now = DateTime.now();
    if (!q.done(progress, now) || q.claimed(progress, now)) return false;
    progress.claimedQuests.putIfAbsent(dayKey(now), () => {}).add(q.id);
    _gain(q.reward);
    changed();
    return true;
  }

  bool get chestReady {
    final now = DateTime.now();
    return allQuestsClaimed(progress, now) &&
        !progress.chests.contains(dayKey(now));
  }

  bool get chestOpened => progress.chests.contains(dayKey(DateTime.now()));

  /// Opens today's chest once all quests are claimed.
  ChestReward? openChest() {
    if (!chestReady) return null;
    final now = DateTime.now();
    final r = chestFor(progress, now);
    progress.chests.add(dayKey(now));
    if (r.freeze) progress.freezes++;
    _gain(r.xp);
    changed();
    return r;
  }

  /// Uses shields on missed days and hands out a shield every 7 days.
  void checkStreak([DateTime? at]) {
    final now = at ?? DateTime.now();
    final covered = applyFreezes(progress, now);
    if (covered > 0) {
      celebrate(
        '🛡️',
        'Chuỗi ngày được giữ',
        covered == 1
            ? 'Khiên đã che hôm bạn nghỉ, chuỗi ${progress.streak(now)} ngày vẫn còn.'
            : 'Khiên đã che $covered ngày bạn nghỉ, chuỗi vẫn còn.',
      );
    }
    if (awardStreakFreeze(progress, now)) {
      celebrate(
        '🛡️',
        'Nhận 1 khiên bảo vệ chuỗi',
        'Thưởng cho ${progress.streak(now)} ngày học liên tiếp. Khiên tự che một ngày bạn lỡ nghỉ.',
      );
    }
    if (covered > 0) changed();
  }

  /// Celebrates awards earned since the last check.
  void _checkAwards() {
    final earned = {
      for (final a in badges(progress, DateTime.now()))
        if (a.earned) a.title: a,
    };
    final seen = progress.seenAwards;
    if (seen == null) {
      // First run with awards: what was already earned needs no cheer.
      progress.seenAwards = earned.keys.toSet();
      return;
    }
    for (final e in earned.entries) {
      if (seen.add(e.key)) {
        celebrate(e.value.icon, 'Huy hiệu mới: ${e.key}', e.value.detail);
      }
    }
  }

  /// Records a finished play of a game: XP, the record and the quest.
  GameResult finishGame(String game, GameSession s) {
    final before = progress.gameBest[game] ?? 0;
    final record = s.score > before;
    if (record) progress.gameBest[game] = s.score;
    progress.gamePlays[game] = (progress.gamePlays[game] ?? 0) + 1;
    progress.bump(QuestMetric.games);
    if (s.right + s.wrong >= 5 && s.accuracy >= 85) {
      progress.bump(QuestMetric.good);
    }
    final xp = gameXp(s.score) + (record && before > 0 ? recordBonusXp : 0);
    _gain(xp);
    changed();
    return GameResult(
      score: s.score,
      best: progress.gameBest[game] ?? 0,
      previousBest: before,
      xp: xp,
    );
  }

  /// Counts a minimal-pair answer for the weak-sounds list.
  void noteSound(String focus, bool right) {
    progress.noteSound(focus, right);
    changed();
  }

  /// Notes that the progress was saved to a backup file just now.
  void markBackedUp([DateTime? at]) {
    progress.lastBackup = at ?? DateTime.now();
    changed();
  }

  /// Puts a restored backup in place of the current progress.
  Future<void> restore(Progress p) async {
    p.settings.onboarded = true;
    p.seenAwards ??= {
      for (final a in badges(p, DateTime.now()))
        if (a.earned) a.title,
    };
    progress = p;
    combo = 0;
    changed();
    await applyVoiceSettings();
    await refreshReminder();
  }

  /// The reminder's line: what to study today.
  String reminderText() {
    final u = currentAjUnit;
    if (u == null) return 'Nghe bài hôm nay vài lượt, chỉ cần 30 phút.';
    return '${u.title}: nghe vài lượt và làm bước tiếp theo trong kế hoạch 7 ngày.';
  }

  /// Sets (or with null, turns off) the daily reminder.
  Future<bool> setReminder(int? minutes) async {
    if (minutes != null && !await Reminders.askPermission()) return false;
    settings.reminderMinutes = minutes;
    changed();
    await refreshReminder();
    return true;
  }

  /// Re-schedules the reminder with today's lesson in its text.
  Future<void> refreshReminder() async {
    final m = settings.reminderMinutes;
    try {
      if (m == null) {
        await Reminders.cancel();
      } else {
        await Reminders.schedule(m ~/ 60, m % 60, reminderText());
      }
    } catch (_) {}
  }

  /// Whether a sentence's meaning shows: always in 'both' mode, after a
  /// long press in 'tap' mode, never in 'en' mode or when not [allowed]
  /// (the learner hasn't heard the recording yet).
  bool showsMeaning({bool revealed = false, bool allowed = true}) {
    if (!allowed || meanings == null) return false;
    return switch (settings.meaning) {
      'both' => true,
      'tap' => revealed,
      _ => false,
    };
  }

  /// Loads the AJ Hoge catalog once; screens waiting on it rebuild after.
  Future<AjLibrary> loadAj(AssetBundle bundle) {
    final ready = aj;
    if (ready != null) return Future.value(ready);
    return _ajLoading ??= AjLibrary.load(bundle).then((lib) {
      aj = lib;
      notifyListeners();
      return lib;
    });
  }

  AjUnit? get currentAjUnit {
    final id = progress.ajUnitId;
    return id == null ? null : aj?.unit(id);
  }

  void setCurrentAj(AjUnit u) {
    if (progress.ajUnitId == u.id) return;
    progress.ajUnitId = u.id;
    changed();
  }

  int ajListens(AjTrack t) => progress.ajTrackListens[t.id] ?? 0;

  /// One full listen of a track. Listens to any part of a unit count toward
  /// the unit's days of deep listening.
  void recordAjListen(AjUnit u, AjTrack t) {
    progress.ajTrackListens[t.id] = ajListens(t) + 1;
    final lp = progress.lesson(u.id);
    if (t.kind == AjKind.pov) {
      lp.povListens++;
    } else {
      lp.listens++;
    }
    lp.listenDays.add(dayKey(DateTime.now()));
    progress.ajUnitId = u.id;
    progress.dailyActivities
        .putIfAbsent(dayKey(DateTime.now()), () => {})
        .add(ajAct(t.kind));
    _gain(Xp.fullListen);
    progress.bump(QuestMetric.listens);
    markActivity(t.kind == AjKind.pov ? Act.pov : Act.listen);
  }

  /// How much of a listen the learner understood, at the speed they heard it.
  void recordAjUnderstanding(
    AjUnit u,
    AjTrack t, {
    required double percent,
    required double speed,
  }) {
    final w = t.wpm;
    record(
      ScoreEntry(
        time: DateTime.now(),
        kind: 'listen',
        lessonId: u.id,
        value: percent,
        wpm: w == null ? 0 : w * speed,
        speed: speed,
      ),
    );
  }

  static const _key = 'deepspeak_progress_v1';
  static const _libraryKey = 'deepspeak_library_v1';

  /// Audio courses the learner imported from their phone.
  final List<ImportedCourse> courses;

  final Voice voice;
  final Ear ear;
  final List<Lesson> lessons;

  /// Replaced as a whole when a backup is restored.
  Progress progress;

  static Future<List<Lesson>> loadLessons(AssetBundle bundle) async {
    final raw = await bundle.loadString('assets/lessons.json');
    final j = jsonDecode(raw) as Map<String, dynamic>;
    return [
      for (final l in (j['lessons'] as List).cast<Map<String, dynamic>>())
        Lesson.fromJson(l),
    ];
  }

  static Future<Progress> loadProgress() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return Progress();
    try {
      return Progress.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return Progress();
    }
  }

  static Future<List<ImportedCourse>> loadCourses() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_libraryKey);
    if (raw == null) return [];
    try {
      return [
        for (final c in (jsonDecode(raw) as List).cast<Map<String, dynamic>>())
          ImportedCourse.fromJson(c),
      ];
    } catch (_) {
      return [];
    }
  }

  Future<void> saveCourses() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _libraryKey,
      jsonEncode([for (final c in courses) c.toJson()]),
    );
  }

  void addCourse(ImportedCourse c) {
    courses.insert(0, c);
    notifyListeners();
    saveCourses();
  }

  void removeCourse(ImportedCourse c) {
    courses.remove(c);
    notifyListeners();
    saveCourses();
  }

  void recordImportedListen(String lessonId) {
    final lp = progress.lesson(lessonId);
    lp.listens++;
    _gain(Xp.fullListen);
    progress.bump(QuestMetric.listens);
    lp.listenDays.add(dayKey(DateTime.now()));
    markActivity(Act.listen);
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(progress.toJson()));
  }

  void changed() {
    _checkAwards();
    notifyListeners();
    save();
  }

  Settings get settings => progress.settings;

  Lesson get currentLesson {
    final id = progress.currentLessonId;
    return lessons.firstWhere((l) => l.id == id, orElse: () => lessons.first);
  }

  Lesson lessonById(String id) =>
      lessons.firstWhere((l) => l.id == id, orElse: () => lessons.first);

  void setCurrent(Lesson l) {
    progress.currentLessonId = l.id;
    changed();
  }

  Future<void> applyVoiceSettings() async {
    final v = voice;
    if (v is StudioVoice) {
      v.enabled = settings.studioVoice;
      await v.useNarrator(settings.narrator);
    }
    return voice.configure(accent: settings.accent, pitch: settings.pitch);
  }

  void addSeconds(int s, {String skill = Skill.listen}) {
    if (s <= 0) return;
    final now = DateTime.now();
    final k = dayKey(now);
    final add = s.clamp(0, 1800);
    final before = progress.dailySeconds[k] ?? 0;
    progress.dailySeconds[k] = before + add;
    final per = progress.skillSeconds.putIfAbsent(k, () => {});
    per[skill] = (per[skill] ?? 0) + add;
    progress.hourSeconds[now.hour] += add;
    // XP for each full minute the day's total crosses.
    _gain((before + add) ~/ 60 * Xp.perMinute - before ~/ 60 * Xp.perMinute);
    if (before < 60 && before + add >= 60) checkStreak(now);
    changed();
  }

  void markActivity(String act) {
    final k = dayKey(DateTime.now());
    progress.dailyActivities.putIfAbsent(k, () => {}).add(act);
    changed();
  }

  bool doneToday(String act) =>
      progress.activitiesOn(DateTime.now()).contains(act);

  void recordListen(Lesson l, {bool pov = false}) {
    final lp = progress.lesson(l.id);
    if (pov) {
      lp.povListens++;
    } else {
      lp.listens++;
      lp.listenDays.add(dayKey(DateTime.now()));
    }
    _gain(Xp.fullListen);
    progress.bump(QuestMetric.listens);
    markActivity(pov ? Act.pov : Act.listen);
  }

  void record(ScoreEntry e) {
    progress.history.add(e);
    switch (e.kind) {
      case 'read' || 'mini' || 'talk':
        progress.bump(QuestMetric.speak);
      case 'dict' || 'repeat' || 'gap':
        progress.bump(QuestMetric.dict);
    }
    if (e.kind != 'talk' && e.kind != 'self' && e.value >= 85) {
      progress.bump(QuestMetric.good);
    }
    _gain(Xp.forEntry(e.kind, e.value, e.wpm));
    if (progress.history.length > 3000) {
      progress.history.removeRange(0, progress.history.length - 3000);
    }
    final lp = progress.lesson(e.lessonId);
    switch (e.kind) {
      case 'read':
        if (e.value > lp.readBest) lp.readBest = e.value;
        markActivity(Act.shadow);
      case 'dict':
      case 'repeat':
      case 'gap':
        if (e.value > lp.dictBest) lp.dictBest = e.value;
        markActivity(Act.dict);
      case 'mini':
        if (e.value > lp.miniBest) lp.miniBest = e.value;
        markActivity(Act.mini);
      case 'talk':
        markActivity(Act.talk);
    }
    changed();
  }

  /// Puts a lesson's phrases into spaced review (once).
  void addVocabCards(Lesson l) {
    var added = false;
    for (final v in l.vocab) {
      final id = 'v:${l.id}:${v.phrase}';
      if (progress.cards.containsKey(id)) continue;
      progress.cards[id] = SrsCard(
        id: id,
        kind: 'vocab',
        front: v.meaning,
        back: v.phrase,
        example: v.example,
        lessonId: l.id,
      );
      _gain(Xp.newCard);
      progress.bump(QuestMetric.newCards);
      added = true;
    }
    if (added) changed();
  }

  /// Words the learner struggled to say become pronunciation cards.
  void addPronCards(Iterable<String> words, String lessonId) {
    var added = false;
    for (final w in words) {
      if (w.length < 3) continue;
      final id = 'p:$w';
      if (progress.cards.containsKey(id)) {
        // Struggled again: bring it back sooner.
        progress.cards[id]!.due = DateTime.now();
        continue;
      }
      progress.cards[id] = SrsCard(
        id: id,
        kind: 'pron',
        front: w,
        back: w,
        lessonId: lessonId,
      );
      added = true;
    }
    if (added) changed();
  }

  List<SrsCard> dueCards() {
    final now = DateTime.now();
    final list = progress.cards.values.where((c) => c.isDue(now)).toList()
      ..sort((a, b) => a.due.compareTo(b.due));
    return list;
  }

  void grade(SrsCard c, Grade g) {
    review(c, g, DateTime.now());
    progress.answers++;
    progress.bump(QuestMetric.answers);
    noteAnswer(g.index >= Grade.good.index);
    _gain(Xp.review(g.index));
    markActivity(Act.review);
  }

  /// The learner's own answer to "do I remember this?". A miss sends the
  /// card back to the start; a hit moves a due or new card on, and leaves
  /// one that isn't due yet where it is.
  void selfAssess(SrsCard c, {required bool remembered}) {
    final now = DateTime.now();
    if (!remembered) {
      review(c, Grade.again, now);
      c.log.last = (now, logSelfForgot);
    } else if (c.isDue(now) || c.lastReviewed == null) {
      review(c, Grade.good, now);
      c.log.last = (now, logSelfRemembered);
    } else {
      c.note(logSelfRemembered, now);
    }
    progress.answers++;
    progress.bump(QuestMetric.answers);
    noteAnswer(remembered);
    _gain(Xp.selfCheck + (remembered ? Xp.selfRemembered : 0));
    markActivity(Act.review);
  }

  void removeCard(SrsCard c) {
    progress.cards.remove(c.id);
    changed();
  }

  void resetAll() {
    final s = progress.settings;
    progress
      ..lessons.clear()
      ..history.clear()
      ..dailySeconds.clear()
      ..dailyActivities.clear()
      ..cards.clear()
      ..dailyXp.clear()
      ..skillSeconds.clear()
      ..hourSeconds = List<int>.filled(24, 0)
      ..lookups.clear()
      ..answers = 0
      ..dayCounts.clear()
      ..claimedQuests.clear()
      ..chests.clear()
      ..freezes = 0
      ..frozenDays.clear()
      ..freezeAwardedAt = 0
      ..seenAwards = null
      ..gameBest.clear()
      ..gamePlays.clear()
      ..soundStats.clear()
      ..currentLessonId = null
      ..dictationSpeed = 0.8;
    progress.settings = s;
    changed();
  }
}

class GameResult {
  const GameResult({
    required this.score,
    required this.best,
    required this.previousBest,
    required this.xp,
  });
  final int score;
  final int best;
  final int previousBest;
  final int xp;

  /// A new record that beats an earlier play (not the very first).
  bool get newRecord => score > previousBest && previousBest > 0;
}

/// A cheer the shell shows on top of any screen.
class Celebration {
  const Celebration(this.icon, this.title, this.detail);
  final String icon;
  final String title;
  final String detail;
}

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
    : super(notifier: state);

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  static AppState read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}

/// Adds time spent on a practice screen to today's minutes.
mixin PracticeClock<T extends StatefulWidget> on State<T> {
  final DateTime _openedAt = DateTime.now();
  AppState? _app;

  /// The skill this screen's time counts under.
  String get practiceSkill => Skill.listen;

  /// The app state, safe to use in [dispose].
  AppState get appState => _app!;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _app ??= AppScope.read(context);
  }

  @override
  void dispose() {
    final secs = DateTime.now().difference(_openedAt).inSeconds;
    final app = _app;
    // Notify after the tree has finished unmounting this screen.
    final skill = practiceSkill;
    if (app != null) {
      scheduleMicrotask(() => app.addSeconds(secs, skill: skill));
    }
    super.dispose();
  }
}
