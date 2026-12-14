import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Daily study reminder, shown at the time the learner picked.
class Reminders {
  Reminders._();

  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static const _id = 7;

  static Future<bool> _init() async {
    if (_ready) return true;
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      tzdata.initializeTimeZones();
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
      );
      _ready = true;
    } catch (_) {
      _ready = false;
    }
    return _ready;
  }

  /// Asks Android for permission to show notifications (Android 13+).
  static Future<bool> askPermission() async {
    if (!await _init()) return false;
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.requestNotificationsPermission() ?? true;
  }

  /// The next time [hour]:[minute] comes, local time.
  static DateTime nextAt(int hour, int minute, DateTime now) {
    var at = DateTime(now.year, now.month, now.day, hour, minute);
    if (!at.isAfter(now)) at = at.add(const Duration(days: 1));
    return at;
  }

  /// Shows [body] every day at [hour]:[minute]; replaces the earlier one.
  static Future<void> schedule(int hour, int minute, String body) async {
    if (!await _init()) return;
    await _plugin.cancel(id: _id);
    final at = nextAt(hour, minute, DateTime.now());
    await _plugin.zonedSchedule(
      id: _id,
      scheduledDate: tz.TZDateTime.from(at.toUtc(), tz.UTC),
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'app.deepspeak.reminder',
          'Nhắc học mỗi ngày',
          channelDescription: 'Nhắc giờ nghe bài mỗi ngày',
          importance: Importance.defaultImportance,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      title: 'Đến giờ nghe tiếng Anh rồi',
      body: body,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  static Future<void> cancel() async {
    if (!await _init()) return;
    await _plugin.cancel(id: _id);
  }
}
