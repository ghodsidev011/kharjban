import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../data/models.dart';
import '../core/utils/jalali.dart';
import '../core/utils/persian.dart';

/// یادآورهای محلی سررسید تراکنش‌های تکرارشونده.
class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();
  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  bool get isSupported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> init() async {
    if (!isSupported || _initialized) return;
    try {
      tz_data.initializeTimeZones();
      tz.setLocalLocation(tz.getLocation('Asia/Tehran'));
      const settings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      );
      await _plugin.initialize(settings: settings);
      _initialized = true;
    } catch (e) {
      debugPrint('Notification init failed: $e');
    }
  }

  Future<void> requestPermission() async {
    if (!isSupported) return;
    try {
      await _plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
    } catch (e) {
      debugPrint('Notification permission failed: $e');
    }
  }

  /// همهٔ یادآورها را از نو زمان‌بندی می‌کند.
  Future<void> syncAll(List<Recurring> items) async {
    if (!isSupported) return;
    await init();
    if (!_initialized) return;
    try {
      await _plugin.cancelAll();
      for (final r in items) {
        if (!r.active || !r.reminderEnabled || r.id == null) continue;
        final due = dateOnly(r.nextDueDate).subtract(Duration(days: r.reminderDaysBefore));
        final when = DateTime(due.year, due.month, due.day, r.reminderHour.clamp(0, 23), 0);
        if (!when.isAfter(DateTime.now())) continue;
        final scheduled = tz.TZDateTime.from(when, tz.local);
        final nextLabel = faDate(r.nextDueDate);
        await _plugin.zonedSchedule(
          id: 10000 + r.id!,
          title: 'یادآور ${r.isIncome ? 'درآمد' : 'هزینه'}: ${r.title}',
          body: '${Fa.toman(r.amount)} • سررسید $nextLabel',
          scheduledDate: scheduled,
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(
              'recurring_reminders',
              'یادآورهای تکرارشونده',
              channelDescription: 'یادآوری سررسید اجاره، اقساط، حقوق و سایر تراکنش‌های تکرارشونده',
              importance: Importance.high,
              priority: Priority.high,
            ),
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: 'recurring:${r.id}',
        );
      }
    } catch (e) {
      debugPrint('Notification schedule failed: $e');
    }
  }
}
