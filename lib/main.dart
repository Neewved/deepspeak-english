import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app_state.dart';
import 'logic/xp.dart';
import 'screens/home_screen.dart';
import 'screens/lessons_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/progress_screen.dart';
import 'screens/review_screen.dart';
import 'services/background_audio.dart';
import 'services/speech.dart';
import 'services/studio_voice.dart';
import 'ui/effects.dart';
import 'ui/widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final lessons = await AppState.loadLessons(rootBundle);
  final progress = await AppState.loadProgress();
  final courses = await AppState.loadCourses();
  final state = AppState(
    courses: courses,
    voice: StudioVoice(
      fallback: DeviceVoice(),
      library: await StudioLibrary.load(
        rootBundle,
        narrator: progress.settings.narrator,
      ),
      enabled: progress.settings.studioVoice,
      narrator: progress.settings.narrator,
      loader: (n) => StudioLibrary.load(rootBundle, narrator: n),
    ),
    ear: DeviceEar(),
    lessons: lessons,
    progress: progress,
  );
  await state.applyVoiceSettings();
  await BackgroundAudio.init();
  runApp(DeepSpeakApp(state: state));
  state.loadMeanings(rootBundle).ignore();
  state.loadIpa(rootBundle).ignore();
  if (progress.ajUnitId != null) {
    state.loadAj(rootBundle).then((_) => state.refreshReminder()).ignore();
  } else {
    state.refreshReminder().ignore();
  }
}

// Built once: a new ThemeData on every rebuild would restyle the whole app.
final _lightTheme = buildTheme(Brightness.light);
final _darkTheme = buildTheme(Brightness.dark);

class DeepSpeakApp extends StatelessWidget {
  const DeepSpeakApp({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: state,
      child: ListenableBuilder(
        listenable: state,
        builder: (context, _) => MaterialApp(
          title: 'DeepSpeak',
          debugShowCheckedModeBanner: false,
          theme: _lightTheme,
          darkTheme: _darkTheme,
          themeMode: switch (state.settings.theme) {
            'light' => ThemeMode.light,
            'dark' => ThemeMode.dark,
            _ => ThemeMode.system,
          },
          home: state.settings.onboarded
              ? const Shell()
              : const OnboardingScreen(),
        ),
      ),
    );
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _tab = 0;
  AppState? _app;
  OverlayEntry? _toast;
  final List<Celebration> _queue = [];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final app = AppScope.read(context);
    if (!identical(app, _app)) {
      _app?.levelUp.removeListener(_onLevelUp);
      _app?.celebration.removeListener(_onCelebration);
      _app = app
        ..levelUp.addListener(_onLevelUp)
        ..celebration.addListener(_onCelebration);
      // Shields cover yesterday if it was missed; checked once on opening.
      WidgetsBinding.instance.addPostFrameCallback((_) => app.checkStreak());
    }
  }

  @override
  void dispose() {
    _app?.levelUp.removeListener(_onLevelUp);
    _app?.celebration.removeListener(_onCelebration);
    _toast?.remove();
    super.dispose();
  }

  void _onLevelUp() {
    final level = _app?.levelUp.value;
    if (level == null || !mounted) return;
    _app!.levelUp.value = null;
    final title = levelFor(xpForLevel(level)).title;
    _enqueue(Celebration('🎉', 'Lên cấp $level!', title));
  }

  void _onCelebration() {
    final c = _app?.celebration.value;
    if (c == null || !mounted) return;
    _app!.celebration.value = null;
    _enqueue(c);
  }

  void _enqueue(Celebration c) {
    _queue.add(c);
    if (_toast == null) _next();
  }

  /// A banner on top of whatever screen is open, one at a time, with
  /// confetti; it takes no taps.
  void _next() {
    if (!mounted || _queue.isEmpty) return;
    final overlay = Navigator.of(context).overlay;
    if (overlay == null) return;
    final c = _queue.removeAt(0);
    Haptics.big();
    showConfetti(context);
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (context) => Positioned(
        top: MediaQuery.of(context).padding.top + 12,
        left: 16,
        right: 16,
        child: IgnorePointer(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 3200),
            onEnd: () {
              entry.remove();
              if (_toast == entry) _toast = null;
              _next();
            },
            builder: (context, t, child) {
              // Drop in with a bounce, stay, fade out.
              final o = t < 0.1 ? t / 0.1 : (t > 0.85 ? (1 - t) / 0.15 : 1.0);
              final drop = Curves.elasticOut.transform(
                (t / 0.25).clamp(0, 1).toDouble(),
              );
              return Opacity(
                opacity: o.clamp(0, 1),
                child: Transform.translate(
                  offset: Offset(0, -30 * (1 - drop)),
                  child: child,
                ),
              );
            },
            child: Material(
              color: Colors.transparent,
              child: HeroBanner(
                child: Row(
                  children: [
                    Text(c.icon, style: const TextStyle(fontSize: 30)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            c.title,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(c.detail),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    _toast = entry;
    overlay.insert(entry);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final due = app.dueCards().length;
    final pages = [
      HomeScreen(onOpenTab: (i) => setState(() => _tab = i)),
      const LessonsScreen(),
      const ReviewScreen(),
      const ProgressScreen(),
    ];
    return Scaffold(
      body: IndexedStack(index: _tab, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) {
          Haptics.tap();
          setState(() => _tab = i);
        },
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.wb_sunny_outlined),
            selectedIcon: Icon(Icons.wb_sunny),
            label: 'Hôm nay',
          ),
          const NavigationDestination(
            icon: Icon(Icons.headphones_outlined),
            selectedIcon: Icon(Icons.headphones),
            label: 'Bài học',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: due > 0,
              label: Text('$due'),
              child: const Icon(Icons.style_outlined),
            ),
            selectedIcon: const Icon(Icons.style),
            label: 'Ôn tập',
          ),
          const NavigationDestination(
            icon: Icon(Icons.insights_outlined),
            selectedIcon: Icon(Icons.insights),
            label: 'Tiến bộ',
          ),
        ],
      ),
    );
  }
}
