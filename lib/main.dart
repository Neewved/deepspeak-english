import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app_state.dart';
import 'screens/home_screen.dart';
import 'screens/lessons_screen.dart';
import 'screens/progress_screen.dart';
import 'screens/review_screen.dart';
import 'services/background_audio.dart';
import 'services/speech.dart';
import 'ui/widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final lessons = await AppState.loadLessons(rootBundle);
  final progress = await AppState.loadProgress();
  final courses = await AppState.loadCourses();
  final state = AppState(
    courses: courses,
    voice: DeviceVoice(),
    ear: DeviceEar(),
    lessons: lessons,
    progress: progress,
  );
  await state.applyVoiceSettings();
  await BackgroundAudio.init();
  runApp(DeepSpeakApp(state: state));
  state.loadMeanings(rootBundle).ignore();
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
          home: const Shell(),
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
        onDestinationSelected: (i) => setState(() => _tab = i),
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
