import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../ui/backup_actions.dart';
import '../ui/effects.dart';
import '../ui/widgets.dart';
import 'settings_screen.dart' show phoneVoice;

/// The welcome screens on first launch: the method, a daily goal, a voice.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pages = PageController();
  int _page = 0;
  int _goal = 30;
  String _accent = 'en-US';
  bool _remind = false;

  static const goals = {
    10: 'Nhẹ nhàng',
    20: 'Đều đặn',
    30: 'Nghiêm túc',
    45: 'Tăng tốc',
    60: 'Toàn lực',
  };

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final s = AppScope.read(context).settings;
    _accent = s.accent;
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int page) {
    Haptics.tap();
    _pages.animateToPage(
      page,
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _finish() async {
    final app = AppScope.read(context);
    final s = app.settings
      ..dailyGoalMinutes = _goal
      ..accent = _accent;
    Haptics.big();
    if (_remind) await app.setReminder(20 * 60);
    s.onboarded = true;
    app.changed();
    await app.applyVoiceSettings();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final last = _page == 2;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PageView(
                key: const Key('onboarding'),
                controller: _pages,
                onPageChanged: (p) => setState(() => _page = p),
                children: [_welcome(cs), _goalPage(cs), _voicePage(cs)],
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < 3; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    margin: const EdgeInsets.all(4),
                    width: i == _page ? 22 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: i == _page ? cs.primary : cs.outlineVariant,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  key: Key(last ? 'onboard-start' : 'onboard-next'),
                  onPressed: last ? _finish : () => _go(_page + 1),
                  child: Text(
                    last ? 'Bắt đầu học' : 'Tiếp',
                    style: const TextStyle(fontSize: 17),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _welcome(ColorScheme cs) => ListView(
    padding: const EdgeInsets.fromLTRB(24, 32, 24, 16),
    children: [
      const Entrance(
        child: Center(child: Text('🎧', style: TextStyle(fontSize: 80))),
      ),
      const SizedBox(height: 12),
      const Text(
        'Chào mừng đến DeepSpeak',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
      ),
      const SizedBox(height: 8),
      Text(
        'Học nói tiếng Anh bằng đôi tai, theo phương pháp Effortless English.',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 16, color: cs.onSurfaceVariant),
      ),
      const SizedBox(height: 24),
      for (final (i, (icon, title, text)) in const [
        ('🔁', 'Nghe sâu', 'Nghe một bài nhiều lần trong 7 ngày.'),
        ('💬', 'Trả lời nhanh', 'Mini-story hỏi liên tục để bạn phản xạ.'),
        ('🗣️', 'Nói theo', 'Nhại giọng, máy chấm phát âm và tốc độ.'),
        ('🎮', 'Chơi mà học', 'Nhiệm vụ, chuỗi ngày, trò chơi và kỷ lục.'),
      ].indexed)
        Entrance(
          index: i + 1,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              children: [
                Text(icon, style: const TextStyle(fontSize: 28)),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(text),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      const SizedBox(height: 8),
      TextButton.icon(
        key: const Key('onboard-restore'),
        onPressed: () => restoreFlow(context),
        icon: const Icon(Icons.restore),
        label: const Text('Đã có bản sao lưu? Khôi phục tiến độ'),
      ),
    ],
  );

  Widget _goalPage(ColorScheme cs) => ListView(
    padding: const EdgeInsets.fromLTRB(24, 32, 24, 16),
    children: [
      const Center(child: Text('🎯', style: TextStyle(fontSize: 64))),
      const SizedBox(height: 12),
      const Text(
        'Mỗi ngày bạn học bao lâu?',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
      ),
      const SizedBox(height: 6),
      Text(
        'Học ít mà đều tốt hơn học nhiều một hôm. Đổi lại được trong Cài đặt.',
        textAlign: TextAlign.center,
        style: TextStyle(color: cs.onSurfaceVariant),
      ),
      const SizedBox(height: 20),
      for (final e in goals.entries)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _Choice(
            key: Key('goal-${e.key}'),
            selected: _goal == e.key,
            title: '${e.key} phút mỗi ngày',
            sub: e.value,
            onTap: () {
              Haptics.tap();
              setState(() => _goal = e.key);
            },
          ),
        ),
    ],
  );

  Widget _voicePage(ColorScheme cs) {
    final app = AppScope.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 16),
      children: [
        const Center(child: Text('🗣️', style: TextStyle(fontSize: 64))),
        const SizedBox(height: 12),
        const Text(
          'Bạn muốn nghe giọng nào?',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 6),
        Text(
          'Bài Effortless English dùng giọng thật của AJ Hoge, các bài '
          'khác dùng giọng thu sẵn tự nhiên. Giọng bạn chọn dùng cho câu '
          'máy đọc và để nhận giọng bạn nói.',
          textAlign: TextAlign.center,
          style: TextStyle(color: cs.onSurfaceVariant),
        ),
        const SizedBox(height: 20),
        for (final (code, name) in const [
          ('en-US', 'Giọng Mỹ'),
          ('en-GB', 'Giọng Anh'),
          ('en-AU', 'Giọng Úc'),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _Choice(
              key: Key('accent-$code'),
              selected: _accent == code,
              title: name,
              sub: 'Chạm để nghe thử',
              onTap: () async {
                Haptics.tap();
                setState(() => _accent = code);
                app.settings.accent = code;
                await app.applyVoiceSettings();
                phoneVoice(app).speak('Hello! Nice to meet you.');
              },
            ),
          ),
        const SizedBox(height: 8),
        Card(
          child: SwitchListTile(
            key: const Key('onboard-remind'),
            value: _remind,
            onChanged: (v) => setState(() => _remind = v),
            title: const Text('Nhắc tôi học lúc 20:00 mỗi ngày'),
            subtitle: const Text('Đổi giờ hoặc tắt trong Cài đặt'),
          ),
        ),
      ],
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    super.key,
    required this.selected,
    required this.title,
    required this.sub,
    required this.onTap,
  });
  final bool selected;
  final String title;
  final String sub;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return AnimatedScale(
      scale: selected ? 1.02 : 1,
      duration: const Duration(milliseconds: 180),
      child: Material(
        color: selected
            ? cs.primaryContainer
            : cs.surfaceContainerHighest.withValues(alpha: 0.5),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: selected ? cs.primary : cs.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(sub, style: TextStyle(color: cs.onSurfaceVariant)),
                    ],
                  ),
                ),
                Icon(
                  selected ? Icons.check_circle : Icons.circle_outlined,
                  color: selected ? good : cs.outline,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
