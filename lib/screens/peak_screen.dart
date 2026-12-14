import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../logic/xp.dart';
import '../ui/widgets.dart';

/// One minute to get into a strong, happy state before learning.
class PeakScreen extends StatefulWidget {
  const PeakScreen({super.key});

  @override
  State<PeakScreen> createState() => _PeakScreenState();
}

class _PeakScreenState extends State<PeakScreen>
    with SingleTickerProviderStateMixin, PracticeClock {
  @override
  String get practiceSkill => Skill.speak;

  static const steps = [
    (
      'Đứng dậy',
      'Đứng thẳng, vai mở, ngẩng cao đầu như người tự tin nhất phòng.',
      10,
      '',
    ),
    (
      'Hít thở sâu',
      'Hít vào thật sâu bằng mũi, thở ra thật chậm. Ba lần.',
      15,
      '',
    ),
    (
      'Cười thật tươi',
      'Cười to, cười cả bằng mắt. Cơ thể vui thì não mở.',
      10,
      '',
    ),
    (
      'Nói thật to',
      'Nói to theo máy, dùng cả cơ thể!',
      15,
      'I feel great! I love speaking English!',
    ),
    ('Vỗ tay ba cái', 'Bạn đã sẵn sàng. Vào bài thôi!', 10, 'Let\'s go!'),
  ];

  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat(reverse: true);
  Timer? _timer;
  int _step = -1;
  int _left = 0;

  @override
  void dispose() {
    _timer?.cancel();
    _pulse.dispose();
    appState.voice.stop();
    super.dispose();
  }

  void _start() {
    _go(0);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _left--);
      if (_left <= 0) {
        if (_step < steps.length - 1) {
          _go(_step + 1);
        } else {
          _timer?.cancel();
          AppScope.read(context).markActivity(Act.peak);
          setState(() => _step = steps.length);
        }
      }
    });
  }

  void _go(int i) {
    setState(() {
      _step = i;
      _left = steps[i].$3;
    });
    final say = steps[i].$4;
    if (say.isNotEmpty) {
      AppScope.read(context).voice.speak(say, speed: 0.95);
    }
  }

  @override
  Widget build(BuildContext context) {
    final done = _step >= steps.length;
    final s = _step >= 0 && !done ? steps[_step] : null;
    return Scaffold(
      backgroundColor: brandA,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        title: const Text('Trạng thái đỉnh'),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [brandA, brandB],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const Spacer(),
                AnimatedBuilder(
                  animation: _pulse,
                  builder: (context, _) => Transform.scale(
                    scale: 1 + 0.08 * math.sin(_pulse.value * math.pi),
                    child: ScoreRing(
                      value: s == null ? (done ? 1 : 0) : 1 - _left / s.$3,
                      label: done
                          ? 'Sẵn sàng'
                          : (s == null ? '1:00' : '$_left'),
                      sub: s == null ? null : 'giây',
                      color: Colors.white,
                      track: Colors.white24,
                      size: 200,
                    ),
                  ),
                ),
                const SizedBox(height: 32),
                Text(
                  done ? 'Tuyệt vời!' : (s?.$1 ?? 'Một phút khởi động'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 30,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  done
                      ? 'Giữ cảm giác này khi học. Năng lượng tốt giúp bạn nhớ lâu hơn.'
                      : (s?.$2 ??
                            'Cảm xúc ảnh hưởng mạnh tới việc học. Dành một phút để cơ thể và tâm trí ở trạng thái tốt nhất.'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 17),
                ),
                if (s != null && s.$4.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    '“${s.$4}”',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
                const Spacer(),
                if (_step < 0)
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: brandA,
                    ),
                    onPressed: _start,
                    child: const Text(
                      'Bắt đầu',
                      style: TextStyle(fontSize: 18),
                    ),
                  ),
                if (done)
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: brandA,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text(
                      'Vào học',
                      style: TextStyle(fontSize: 18),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
