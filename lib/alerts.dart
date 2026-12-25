import 'dart:io';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'prayer.dart';
import 'store.dart';
import 'calendar.dart';

class _Event {
  final int id;
  final tz.TZDateTime at;
  final String title, body;
  final String? voice;
  final bool azkar;
  const _Event(this.id, this.at, this.title, this.body,
      {this.voice, this.azkar = false});
}

class Alerts {
  final plugin = FlutterLocalNotificationsPlugin();
  Future<void> _queue = Future.value();
  Future<void>? _initialization;
  Future<void> init() => _initialization ??= _initialize();

  Future<void> _initialize() async {
    await plugin.initialize(const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_prayer'),
        iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false)));
  }

  Future<bool> permission() async {
    await init();
    final android = plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) {
      return await android.requestNotificationsPermission() ?? false;
    }
    final ios = plugin.resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin>();
    return await ios?.requestPermissions(
            alert: true, sound: true, badge: false) ??
        false;
  }

  Future<bool> exactPermission() async {
    await init();
    final android = plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    return await android?.requestExactAlarmsPermission() ?? true;
  }

  Future<void> schedule(Settings s) {
    final work = _queue.then((_) => _schedule(s));
    _queue = work.catchError((Object _) {});
    return work;
  }

  Future<void> _schedule(Settings s) async {
    await init();
    final location = tz.getLocation(s.city.zone);
    final now = tz.TZDateTime.now(location);
    final ar = s.language == 'ar';
    final events = <_Event>[];
    final android = plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final exact = await android?.canScheduleExactNotifications() ?? true;
    const groups = ['morning', 'evening', 'sleep', 'after'];
    const titlesAr = [
      'أذكار الصباح',
      'أذكار المساء',
      'أذكار النوم',
      'أذكار بعد الصلاة'
    ];
    const titlesEn = [
      'Morning adhkar',
      'Evening adhkar',
      'Bedtime adhkar',
      'After-prayer adhkar'
    ];
    for (int d = 0; d < 6; d++) {
      final day = DateTime(now.year, now.month, now.day + d);
      final times =
          PrayerEngine().calculate(day, s.city, s.method, s.madhab, s.offsets);
      if (s.suhurAlert &&
          HijriDate.fromGregorian(day, adjustment: s.hijriAdjustment).month ==
              9) {
        final at =
            times[Salat.fajr]!.subtract(Duration(minutes: s.suhurMinutes));
        if (at.isAfter(now)) {
          events.add(_Event(
              3000 + d,
              at,
              ar ? 'تنبيه السحور' : 'Suhoor reminder',
              ar ? 'اقترب وقت الفجر' : 'Fajr is approaching'));
        }
      }
      for (final p in Salat.values) {
        final name = ar ? salatAr[p.index] : salatEn[p.index];
        for (int k = 0; k < 2; k++) {
          if (!(k == 0 ? s.alerts[p]! : s.reminders[p]!)) continue;
          final at = k == 0
              ? times[p]!
              : times[p]!.subtract(Duration(minutes: s.advance));
          if (at.isAfter(now)) {
            events.add(_Event(
                1000 + d * 10 + p.index * 2 + k,
                at,
                name,
                k == 0
                    ? (ar ? 'حان وقت الصلاة' : 'Prayer time')
                    : (ar ? 'اقترب موعد الصلاة' : 'Prayer is approaching'),
                voice: k == 0 ? s.selectedVoices[p] : null));
          }
        }
        if (s.azkarReminders.containsKey('after')) {
          final at = times[p]!.add(const Duration(minutes: 5));
          if (at.isAfter(now)) {
            events.add(_Event(2100 + d * 5 + p.index, at,
                ar ? titlesAr[3] : titlesEn[3], name,
                azkar: true));
          }
        }
      }
      for (int i = 0; i < 3; i++) {
        final minutes = s.azkarReminders[groups[i]];
        if (minutes == null) continue;
        final at = tz.TZDateTime(location, day.year, day.month, day.day,
            minutes ~/ 60, minutes % 60);
        if (at.isAfter(now)) {
          events.add(_Event(
              2000 + d * 3 + i,
              at,
              ar ? titlesAr[i] : titlesEn[i],
              ar ? 'حان وقت الأذكار' : 'Time for adhkar',
              azkar: true));
        }
      }
    }
    events.sort((a, b) => a.at.compareTo(b.at));
    await plugin.cancelAll();
    for (final e in events.take(Platform.isIOS ? 60 : events.length)) {
      final voice = e.voice;
      await plugin.zonedSchedule(
          e.id,
          e.title,
          e.body,
          e.at,
          NotificationDetails(
              android: AndroidNotificationDetails(
                  e.azkar
                      ? 'azkar'
                      : voice == null
                          ? 'prayers'
                          : 'prayers_voice_$voice',
                  e.azkar ? 'Adhkar reminders' : 'Prayer reminders',
                  channelDescription: e.azkar
                      ? 'Daily adhkar reminders'
                      : 'Prayer time notifications',
                  importance: Importance.high,
                  sound: voice == null
                      ? null
                      : UriAndroidNotificationSound(
                          'content://com.adhkari.adhkari.adhan/$voice')),
              iOS: DarwinNotificationDetails(
                  sound: voice == null ? null : 'adhan_$voice.wav')),
          androidScheduleMode: exact
              ? AndroidScheduleMode.exactAllowWhileIdle
              : AndroidScheduleMode.inexactAllowWhileIdle);
    }
  }
}
