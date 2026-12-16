import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../services/speech.dart';
import '../services/studio_voice.dart';
import '../ui/backup_actions.dart';
import '../ui/widgets.dart';

/// The phone's own voice, under the recorded one.
Voice phoneVoice(AppState app) {
  final v = app.voice;
  return v is StudioVoice ? v.fallback : v;
}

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

  static String _hm(int minutes) =>
      '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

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
          const SectionTitle('Giao diện'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Màu nền'),
                  const SizedBox(height: 8),
                  SegmentedButton<String>(
                    key: const Key('theme-choice'),
                    segments: const [
                      ButtonSegment(
                        value: 'light',
                        icon: Icon(Icons.light_mode),
                        label: Text('Sáng'),
                      ),
                      ButtonSegment(
                        value: 'dark',
                        icon: Icon(Icons.dark_mode),
                        label: Text('Tối'),
                      ),
                      ButtonSegment(
                        value: 'system',
                        icon: Icon(Icons.brightness_auto),
                        label: Text('Theo máy'),
                      ),
                    ],
                    selected: {s.theme},
                    onSelectionChanged: (v) {
                      s.theme = v.first;
                      app.changed();
                    },
                  ),
                  const SizedBox(height: 16),
                  const Text('Nghĩa tiếng Việt của từng câu'),
                  const SizedBox(height: 8),
                  SegmentedButton<String>(
                    key: const Key('meaning-choice'),
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: 'en', label: Text('Chỉ tiếng Anh')),
                      ButtonSegment(value: 'tap', label: Text('Chạm để xem')),
                      ButtonSegment(value: 'both', label: Text('Song ngữ')),
                    ],
                    selected: {s.meaning},
                    onSelectionChanged: (v) {
                      s.meaning = v.first;
                      app.changed();
                    },
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Ở lần nghe đầu, nghĩa luôn ẩn để bạn nghe bằng tai trước.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          const SectionTitle('Nhắc học mỗi ngày'),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  key: const Key('reminder-switch'),
                  title: const Text('Nhắc giờ nghe bài'),
                  subtitle: Text(
                    s.reminderMinutes == null
                        ? 'Đang tắt'
                        : 'Mỗi ngày lúc ${_hm(s.reminderMinutes!)}',
                  ),
                  value: s.reminderMinutes != null,
                  onChanged: (on) async {
                    final ok = await app.setReminder(
                      on ? (s.reminderMinutes ?? 20 * 60) : null,
                    );
                    if (!ok && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Cần cho phép DeepSpeak gửi thông báo trong cài đặt của điện thoại.',
                          ),
                        ),
                      );
                    }
                  },
                ),
                if (s.reminderMinutes != null)
                  ListTile(
                    leading: const Icon(Icons.schedule),
                    title: const Text('Đổi giờ nhắc'),
                    trailing: Text(_hm(s.reminderMinutes!)),
                    onTap: () async {
                      final m = s.reminderMinutes!;
                      final t = await showTimePicker(
                        context: context,
                        initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60),
                      );
                      if (t != null) {
                        await app.setReminder(t.hour * 60 + t.minute);
                      }
                    },
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const SectionTitle('Giọng đọc và nhận giọng'),
          Card(
            child: SwitchListTile(
              key: const Key('studio-voice'),
              value: s.studioVoice,
              title: const Text('Giọng đọc tự nhiên'),
              subtitle: const Text(
                'Bài có sẵn, từ vựng và trò chơi dùng giọng thu sẵn, có ngữ '
                'điệu và nhấn nhá. Tắt để dùng giọng của máy. Bài AJ Hoge '
                'luôn dùng giọng thật của AJ.',
              ),
              onChanged: (v) async {
                s.studioVoice = v;
                app.changed();
                await app.applyVoiceSettings();
                app.voice.speak('Hello! This is how I sound.');
              },
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                const ListTile(
                  dense: true,
                  title: Text('Người đọc bài có sẵn, mini-story và trò chơi'),
                ),
                for (final (id, name, about) in narrators)
                  ListTile(
                    key: Key('narrator-$id'),
                    enabled: s.studioVoice,
                    leading: Icon(
                      s.narrator == id
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      color: s.narrator == id
                          ? Theme.of(context).colorScheme.primary
                          : null,
                    ),
                    title: Text(name),
                    subtitle: Text(about),
                    trailing: const Icon(Icons.volume_up_outlined),
                    onTap: () async {
                      s.narrator = id;
                      app.changed();
                      await app.applyVoiceSettings();
                      app.voice.speak('Hello! This is how I sound.');
                    },
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                const ListTile(
                  dense: true,
                  title: Text(
                    'Giọng của máy, dùng cho câu chưa thu sẵn và để nhận giọng bạn nói',
                  ),
                ),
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
                      phoneVoice(app).speak('Hello! This is how I sound.');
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
            key: const Key('backup-card'),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Sao lưu tiến độ',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Lưu điểm, sổ từ, thời gian học và cài đặt ra một file. '
                    'Khi cài lại app hay đổi máy, mở file đó để học tiếp. '
                    '${lastBackupText(app.progress.lastBackup)}.',
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    key: const Key('backup-save'),
                    onPressed: () => backupNow(context),
                    icon: const Icon(Icons.save_alt),
                    label: const Text('Sao lưu ra file'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    key: const Key('backup-restore'),
                    onPressed: () => restoreFlow(context),
                    icon: const Icon(Icons.restore),
                    label: const Text('Khôi phục từ file'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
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
                'Các bài có sẵn là nội dung tự viết. Phần Effortless English dùng bài và giọng đọc của AJ Hoge, chỉ để học cá nhân. '
                'Điểm phát âm là mức máy nhận giọng nói nghe hiểu bạn, không phải chấm từng âm như giáo viên.',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
