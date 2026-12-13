import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../ui/widgets.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String? _micStatus;

  static const accents = {
    'en-US': 'Giọng Mỹ',
    'en-GB': 'Giọng Anh',
    'en-AU': 'Giọng Úc',
    'en-IN': 'Giọng Ấn Độ',
  };

  Future<void> _testMic(AppState app) async {
    setState(() => _micStatus = 'Đang nghe, hãy nói "Hello, how are you?"');
    final heard = await app.ear.listen(
      accent: app.settings.accent,
      listenFor: const Duration(seconds: 8),
      pauseFor: const Duration(seconds: 2),
    );
    if (!mounted) return;
    setState(
      () => _micStatus = heard.empty
          ? 'Không nghe được. ${heard.error ?? ''}'
          : 'Máy nghe được: "${heard.text}"',
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = app.settings;
    return Scaffold(
      appBar: AppBar(title: const Text('Cài đặt')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const SectionTitle('Giọng đọc và nhận giọng'),
          Card(
            child: Column(
              children: [
                for (final e in accents.entries)
                  ListTile(
                    leading: Icon(
                      s.accent == e.key
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      color: s.accent == e.key
                          ? Theme.of(context).colorScheme.primary
                          : null,
                    ),
                    title: Text(e.value),
                    subtitle: Text(e.key),
                    onTap: () async {
                      s.accent = e.key;
                      app.changed();
                      await app.applyVoiceSettings();
                      app.voice.speak('Hello! This is how I sound.');
                    },
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tốc độ nghe mặc định: ${s.listenSpeed.toStringAsFixed(1)}×',
                  ),
                  Slider(
                    value: s.listenSpeed,
                    min: 0.5,
                    max: 1.5,
                    divisions: 10,
                    label: '${s.listenSpeed.toStringAsFixed(1)}×',
                    onChanged: (v) {
                      s.listenSpeed = v;
                      app.changed();
                    },
                  ),
                  Text('Mục tiêu mỗi ngày: ${s.dailyGoalMinutes} phút'),
                  Slider(
                    value: s.dailyGoalMinutes.toDouble(),
                    min: 10,
                    max: 90,
                    divisions: 8,
                    label: '${s.dailyGoalMinutes}',
                    onChanged: (v) {
                      s.dailyGoalMinutes = v.round();
                      app.changed();
                    },
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Ẩn chữ ở lần nghe đầu'),
                    subtitle: const Text('Nghe bằng tai trước, đọc sau'),
                    value: s.hideTextFirst,
                    onChanged: (v) {
                      s.hideTextFirst = v;
                      app.changed();
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Kiểm tra micro',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Chấm phát âm dùng dịch vụ nhận giọng nói có sẵn trên điện thoại. '
                    'Trên Android, nên cài "Speech Recognition & Synthesis" của Google và tải gói tiếng Anh ngoại tuyến '
                    'để chạy nhanh và không cần mạng.',
                  ),
                  const SizedBox(height: 10),
                  FilledButton.tonalIcon(
                    onPressed: () => _testMic(app),
                    icon: const Icon(Icons.mic),
                    label: const Text('Thử nhận giọng'),
                  ),
                  if (_micStatus != null) ...[
                    const SizedBox(height: 8),
                    Text(_micStatus!),
                  ],
                ],
              ),
            ),
          ),
          const SectionTitle('Dữ liệu'),
          Card(
            child: ListTile(
              leading: const Icon(Icons.delete_outline, color: bad),
              title: const Text('Xóa toàn bộ tiến độ'),
              subtitle: const Text(
                'Giữ cài đặt, xóa điểm, thẻ ôn và thời gian học',
              ),
              onTap: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (c) => AlertDialog(
                    title: const Text('Xóa toàn bộ tiến độ?'),
                    content: const Text('Không lấy lại được sau khi xóa.'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(c, false),
                        child: const Text('Hủy'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(c, true),
                        child: const Text('Xóa'),
                      ),
                    ],
                  ),
                );
                if (ok == true) app.resetAll();
              },
            ),
          ),
          const SectionTitle('Giới thiệu'),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'DeepSpeak học theo tinh thần "học bằng tai": nghe nhiều, lặp sâu một bài trong nhiều ngày, '
                'mini-story hỏi đáp để luyện phản xạ, nghe câu chuyện ở góc nhìn và thì khác, học cụm từ thay vì từ rời. '
                'Mọi bài học trong app là nội dung tự viết, không sao chép bài của khóa học nào. '
                'Điểm phát âm là mức máy nhận giọng nói nghe hiểu bạn, không phải chấm từng âm như giáo viên.',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
