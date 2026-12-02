import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../l10n/l10n.dart';
import 'storage.dart';

/// Daily Challenge reminder: one local notification per day at the time the
/// player chose. Uses inexact scheduling, so no exact-alarm permission is
/// needed.
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  static const _id = 4611;
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  Future<void> init() async {
    try {
      tzdata.initializeTimeZones();
      final local = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(local.identifier));
      await _plugin.initialize(
        settings: const InitializationSettings(android: AndroidInitializationSettings('ic_stat_notify')),
      );
      _ready = true;
      await reschedule();
    } catch (e) {
      debugPrint('Notifications unavailable: $e');
    }
  }

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  /// Asks for POST_NOTIFICATIONS (Android 13+). Returns whether allowed.
  Future<bool> requestPermission() async {
    if (!_ready) return false;
    final granted = await _android?.requestNotificationsPermission();
    return granted ?? await _android?.areNotificationsEnabled() ?? false;
  }

  Future<bool> enable() async {
    final ok = await requestPermission();
    Storage.instance.reminderOn = ok;
    await reschedule();
    return ok;
  }

  Future<void> disable() async {
    Storage.instance.reminderOn = false;
    await reschedule();
  }

  Future<void> setTime(int hour, int minute) async {
    Storage.instance.setReminderTime(hour, minute);
    await reschedule();
  }

  /// (Re)creates the repeating reminder. If today's challenge is already
  /// done, the first reminder is tomorrow.
  Future<void> reschedule() async {
    if (!_ready) return;
    await _plugin.cancel(id: _id);
    final s = Storage.instance;
    if (!s.reminderOn) return;

    final now = tz.TZDateTime.now(tz.local);
    var at = tz.TZDateTime(tz.local, now.year, now.month, now.day, s.reminderHour, s.reminderMinute);
    final doneToday = s.isDailyDone(DateTime.now());
    if (!at.isAfter(now) || doneToday) at = at.add(const Duration(days: 1));

    await _plugin.zonedSchedule(
      id: _id,
      title: tr('notifTitle'),
      body: tr('notifBody'),
      scheduledDate: at,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          'daily_challenge',
          tr('dailyChallenge'),
          channelDescription: tr('dailyReminder'),
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
          icon: 'ic_stat_notify',
          color: const Color(0xFF6A4FE8),
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }
}
