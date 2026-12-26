import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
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

  test('daily salawat reminder uses the chosen phrase and local time', () {
    final settings = Settings()
      ..salawatReminderEnabled = true
      ..salawatReminderMinute = 9 * 60 + 15
      ..salawatPhraseIndex = 1;
    final now = tz.TZDateTime(tz.getLocation('Africa/Cairo'), 2026, 12, 26, 8);
    final events = buildAlertEvents(settings, now);
    final reminder = events.firstWhere((event) => event.id == 4000);

    expect(reminder.salawat, isTrue);
    expect(reminder.azkar, isFalse);
    expect(reminder.at.hour, 9);
    expect(reminder.at.minute, 15);
    expect(reminder.body, 'اللهم صلِّ وسلم على سيدنا محمد');
    expect(reminder.at.location.name, 'Africa/Cairo');
  });

  test('salawat reminder repeats every five minutes for the selected duration', () {
    final settings = Settings()
      ..salawatReminderEnabled = true
      ..salawatReminderMinute = 9 * 60
      ..salawatRepeatMinutes = 30;
    final now = tz.TZDateTime(tz.getLocation('Africa/Cairo'), 2026, 12, 26, 8);
    final events = buildAlertEvents(settings, now)
        .where((event) => event.salawat && event.at.day == 26)
        .toList();

    expect(events, hasLength(7));
    for (var i = 0; i < events.length; i++) {
      expect(events[i].id, 4000 + i);
      expect(events[i].at.hour, 9);
      expect(events[i].at.minute, i * 5);
      expect(events[i].body, 'صلِّ على محمد ﷺ');
    }
  });

  test('salawat repeat duration is optional and a five-minute duration gives two alerts', () {
    final settings = Settings()
      ..salawatReminderEnabled = true
      ..salawatReminderMinute = 9 * 60
      ..salawatRepeatMinutes = 5;
    final now = tz.TZDateTime(tz.getLocation('Africa/Cairo'), 2026, 12, 26, 8);
    final events = buildAlertEvents(settings, now)
        .where((event) => event.salawat && event.at.day == 26)
        .toList();

    expect(events, hasLength(2));
    expect(events.last.at.difference(events.first.at),
        const Duration(minutes: 5));
  });

  test('salawat repetition skips elapsed notifications without duplicating IDs', () {
    final settings = Settings()
      ..salawatReminderEnabled = true
      ..salawatReminderMinute = 9 * 60
      ..salawatRepeatMinutes = 30;
    final now = tz.TZDateTime(tz.getLocation('Africa/Cairo'), 2026, 12, 26, 9, 12);
    final events = buildAlertEvents(settings, now)
        .where((event) => event.salawat && event.at.day == 26)
        .toList();

    expect(events.map((event) => event.at.minute), [15, 20, 25, 30]);
    expect(events.map((event) => event.id).toSet(), hasLength(4));
  });

  test('salawat reminder schedules the next day after its daily time', () {
    final settings = Settings()
      ..salawatReminderEnabled = true
      ..salawatReminderMinute = 8 * 60;
    final now = tz.TZDateTime(tz.getLocation('Africa/Cairo'), 2026, 12, 26, 8, 1);
    final events = buildAlertEvents(settings, now);
    final reminder = events.firstWhere((event) => event.salawat);
    expect(reminder.at.day, 27);
    expect(reminder.at.hour, 8);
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
  test('midnight reminders are scheduled on the next local calendar day', () {
    final settings = Settings()
      ..azkarReminders = {'morning': 5};
    final now =
        tz.TZDateTime(tz.getLocation('Africa/Cairo'), 2026, 12, 26, 23, 59);
    final events = buildAlertEvents(settings, now);
    final morning = events.firstWhere((event) => event.title == 'أذكار الصباح');
    expect(morning.at.year, 2026);
    expect(morning.at.month, 12);
    expect(morning.at.day, 27);
    expect(morning.at.hour, 0);
    expect(morning.at.minute, 5);
  });

  test('daily adhkar reminder keeps its local wall-clock time across DST', () {
    final settings = Settings()
      ..customCity = const City('لندن', 'London', 51.5074, -0.1278,
          'Europe/London')
      ..azkarReminders = {'morning': 6 * 60};
    final now =
        tz.TZDateTime(tz.getLocation('Europe/London'), 2026, 3, 28, 23, 30);
    final events = buildAlertEvents(settings, now);
    final morning = events.firstWhere((event) => event.title == 'أذكار الصباح');
    expect(morning.at.day, 29);
    expect(morning.at.hour, 6);
    expect(morning.at.timeZoneOffset, const Duration(hours: 1));
  });

  test('after-prayer adhkar are five minutes after each prayer', () {
    final settings = Settings()..azkarReminders = {'after': 0};
    final now =
        tz.TZDateTime(tz.getLocation('Africa/Cairo'), 2026, 12, 26, 0);
    final events = buildAlertEvents(settings, now);
    final afterPrayer = events
        .where((event) =>
            event.title == 'أذكار بعد الصلاة' &&
            event.id >= 2100 &&
            event.id <= 2104)
        .toList();
    expect(afterPrayer, hasLength(5));
    final prayerTimes = PrayerEngine().calculate(
        DateTime(2026, 12, 26),
        settings.city,
        settings.method,
        settings.madhab,
        settings.offsets);
    for (final event in afterPrayer) {
      final matching = prayerTimes.values
          .where((time) => event.at.difference(time) == const Duration(minutes: 5));
      expect(matching, hasLength(1));
    }
  });


  test('prayer alert and advance reminder are independent and only alert uses adhan', () {
    final settings = Settings()
      ..alerts = {for (final p in Salat.values) p: false}
      ..reminders = {for (final p in Salat.values) p: false}
      ..selectedVoices = {Salat.fajr: 'mecca'}
      ..alerts[Salat.fajr] = true
      ..reminders[Salat.fajr] = true;
    final now =
        tz.TZDateTime(tz.getLocation('Africa/Cairo'), 2026, 12, 26, 0);
    final events = buildAlertEvents(settings, now);
    final fajrAlert = events.where((event) => event.id == 1000).single;
    final fajrReminder = events.where((event) => event.id == 1001).single;

    expect(fajrAlert.voice, 'mecca');
    expect(fajrReminder.voice, isNull);
    expect(fajrAlert.title, 'حان الآن وقت أذان الفجر');
    expect(fajrAlert.body, 'حان الآن وقت الصلاة');
    expect(fajrReminder.body, 'اقترب موعد الصلاة');
    expect(fajrReminder.at.isBefore(fajrAlert.at), isTrue);
  });

  test('only enabled prayers receive their own alert and advance reminder', () {
    final settings = Settings()
      ..alerts = {for (final p in Salat.values) p: false}
      ..reminders = {for (final p in Salat.values) p: false}
      ..alerts[Salat.asr] = true
      ..reminders[Salat.maghrib] = true
      // Keep optional after-prayer adhkar disabled in this prayer-only test.
      ..azkarReminders = {};
    final now =
        tz.TZDateTime(tz.getLocation('Africa/Cairo'), 2026, 12, 26, 0);
    final events = buildAlertEvents(settings, now);

    // The planner schedules six days ahead. Only Asr alerts and Maghrib
    // advance reminders should exist on each of those days.
    final expectedIds = {
      for (var day = 0; day < 6; day++) ...{
        1000 + day * 10 + Salat.asr.index * 2,
        1000 + day * 10 + Salat.maghrib.index * 2 + 1,
      },
    };
    expect(events.map((event) => event.id).toSet(), expectedIds);
    expect(events, hasLength(12));
    expect(events.every((event) => !event.azkar), isTrue);
  });

  test('after-prayer adhkar ignore invalid non-zero sentinel values', () {
    final settings = Settings()
      ..alerts = {for (final p in Salat.values) p: false}
      ..reminders = {for (final p in Salat.values) p: false}
      ..azkarReminders = {'after': 15};
    final now =
        tz.TZDateTime(tz.getLocation('Africa/Cairo'), 2026, 12, 26, 0);
    final events = buildAlertEvents(settings, now);

    expect(events.where((event) => event.azkar), isEmpty);
  });

  test('after-prayer adhkar are opt-in and do not appear when disabled', () {
    final settings = Settings()
      ..alerts = {for (final p in Salat.values) p: false}
      ..reminders = {for (final p in Salat.values) p: false};
    final now =
        tz.TZDateTime(tz.getLocation('Africa/Cairo'), 2026, 12, 26, 0);
    final events = buildAlertEvents(settings, now);

    expect(events.where((event) => event.azkar), isEmpty);
    expect(events, isEmpty);
  });


  test('six-day planner keeps IDs unique when every reminder type is enabled', () {
    final settings = Settings()
      ..alerts = {for (final p in Salat.values) p: true}
      ..reminders = {for (final p in Salat.values) p: true}
      ..azkarReminders = {
        'morning': 6 * 60,
        'evening': 18 * 60,
        'sleep': 22 * 60,
        'after': 0,
      }
      ..suhurAlert = true;
    final now =
        tz.TZDateTime(tz.getLocation('Africa/Cairo'), 2026, 12, 26, 0);
    final events = buildAlertEvents(settings, now);
    final ids = events.map((event) => event.id).toList();

    expect(ids.toSet(), hasLength(ids.length));
    expect(events, isNotEmpty);
    expect(events.every((event) => event.at.location.name == 'Africa/Cairo'),
        isTrue);
    for (var i = 1; i < events.length; i++) {
      expect(events[i].at.isBefore(events[i - 1].at), isFalse);
    }
  });

  test('changing the selected city changes the planner timezone', () {
    final settings = Settings()
      ..customCity = const City(
          'لندن', 'London', 51.5074, -0.1278, 'Europe/London')
      ..azkarReminders = {'morning': 6 * 60};
    final londonNow =
        tz.TZDateTime(tz.getLocation('Europe/London'), 2026, 12, 26, 5);
    final londonEvents = buildAlertEvents(settings, londonNow);
    final londonMorning =
        londonEvents.firstWhere((event) => event.title == 'أذكار الصباح');
    expect(londonMorning.at.location.name, 'Europe/London');
    expect(londonMorning.at.hour, 6);

    settings.customCity = null;
    final cairoNow =
        tz.TZDateTime(tz.getLocation('Africa/Cairo'), 2026, 12, 26, 5);
    final cairoEvents = buildAlertEvents(settings, cairoNow);
    final cairoMorning =
        cairoEvents.firstWhere((event) => event.title == 'أذكار الصباح');
    expect(cairoMorning.at.location.name, 'Africa/Cairo');
    expect(cairoMorning.at.hour, 6);
  });

}
