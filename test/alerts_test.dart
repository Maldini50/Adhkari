import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'package:adhan/adhan.dart';
import 'package:adhkari/alerts.dart';
import 'package:adhkari/prayer.dart';
import 'package:adhkari/store.dart';

void main() {
  setUpAll(tzdata.initializeTimeZones);

  test('notification planner returns unique, chronological future events', () {
    final settings = Settings()
      ..alerts = {for (final p in Salat.values) p: true}
      ..reminders = {for (final p in Salat.values) p: true}
      ..azkarReminders = {
        'morning': 6 * 60,
        'evening': 18 * 60,
        'sleep': 22 * 60,
        'after': 0,
      };
    final now = tz.TZDateTime(tz.getLocation('Africa/Cairo'), 2026, 12, 26, 0);
    final events = buildAlertEvents(settings, now);

    expect(events, isNotEmpty);
    expect(events.map((event) => event.id).toSet().length, events.length);
    for (final event in events) {
      expect(event.at.isAfter(now), isTrue);
      expect(event.at.location.name, 'Africa/Cairo');
    }
    for (var i = 1; i < events.length; i++) {
      expect(events[i].at.isBefore(events[i - 1].at), isFalse);
    }
  });

  test('disabling prayer and adhkar reminders produces no events', () {
    final settings = Settings();
    final now = tz.TZDateTime(tz.getLocation('Africa/Cairo'), 2026, 12, 26);
    expect(buildAlertEvents(settings, now), isEmpty);
  });

  test('invalid adhkar clock values are ignored safely', () {
    final settings = Settings()
      ..azkarReminders = {'morning': -1, 'evening': 1440, 'sleep': 22 * 60};
    final now = tz.TZDateTime(tz.getLocation('Africa/Cairo'), 2026, 12, 26);
    final events = buildAlertEvents(settings, now);
    expect(events.where((event) => event.title == 'أذكار الصباح'), isEmpty);
    expect(events.where((event) => event.title == 'أذكار المساء'), isEmpty);
    expect(events.where((event) => event.title == 'أذكار النوم'), isNotEmpty);
  });
}
