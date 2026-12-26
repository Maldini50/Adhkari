import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;

import 'package:adhkari/store.dart';
import 'package:adhkari/prayer.dart';

void main() {
  setUpAll(tzdata.initializeTimeZones);

  group('Settings serialization', () {
    test('round-trips the supported settings and selected city', () {
      final original = Settings()
        ..cityIndex = 3
        ..language = 'en'
        ..theme = 'dark'
        ..textScale = 1.2
        ..advance = 15
        ..hijriAdjustment = 1
        ..imsakMinutes = 12
        ..suhurMinutes = 50
        ..suhurAlert = true
        ..salawatReminderEnabled = true
        ..salawatPhraseIndex = 2
        ..salawatRepeatMinutes = 1440
        ..salawatIntervalMinutes = 5;

      final restored = Settings()..load(original.toJson());

      expect(restored.cityIndex, 3);
      expect(restored.language, 'en');
      expect(restored.theme, 'dark');
      expect(restored.textScale, 1.2);
      expect(restored.advance, 15);
      expect(restored.hijriAdjustment, 1);
      expect(restored.imsakMinutes, 12);
      expect(restored.suhurMinutes, 50);
      expect(restored.suhurAlert, isTrue);
      expect(restored.salawatReminderEnabled, isTrue);
      expect(restored.salawatPhraseIndex, 2);
      expect(restored.salawatRepeatMinutes, 1440);
      expect(restored.salawatIntervalMinutes, 5);
    });

    test('persistent salawat reminder survives reload without a session expiry', () {
      final original = Settings()
        ..salawatReminderEnabled = true
        ..salawatIntervalMinutes = 15
        ..salawatPhraseIndex = 4;

      final restored = Settings()
        ..load(original.toJson());

      expect(restored.salawatReminderEnabled, isTrue);
      expect(restored.salawatIntervalMinutes, 15);
      expect(restored.salawatPhraseIndex, 4);
      // Legacy time-of-day/session fields never switch off the new reminder.
      expect(restored.salawatReminderMinute, 12 * 60);
      expect(restored.salawatRepeatMinutes, 1440);
    });

    test('restores a valid custom city and its time zone', () {
      final settings = Settings()
        ..load({
          ...Settings().toJson(),
          'custom': {
            'ar': 'القاهرة',
            'en': 'Cairo',
            'lat': 30.0444,
            'lon': 31.2357,
            'zone': 'Africa/Cairo',
          },
        });

      expect(settings.city.ar, 'القاهرة');
      expect(settings.city.en, 'Cairo');
      expect(settings.city.lat, closeTo(30.0444, 0.0001));
      expect(settings.city.zone, 'Africa/Cairo');
    });

    test('rejects custom city coordinates outside geographic bounds', () {
      expect(
        () => Settings().load({
          ...Settings().toJson(),
          'custom': {
            'ar': 'مدينة غير صالحة',
            'en': 'Invalid city',
            'lat': 120,
            'lon': 31,
            'zone': 'Africa/Cairo',
          },
        }),
        throwsFormatException,
      );
    });

    test('rejects unknown custom city time zones', () {
      expect(
        () => Settings().load({
          ...Settings().toJson(),
          'custom': {
            'ar': 'مدينة',
            'en': 'City',
            'lat': 30,
            'lon': 31,
            'zone': 'Mars/Phobos',
          },
        }),
        throwsFormatException,
      );
    });

    test('clamps unsafe numeric values and ignores malformed optional settings', () {
      final settings = Settings()
        ..load({
          ...Settings().toJson(),
          'language': 'xx',
          'theme': 'neon',
          'scale': 9.5,
          'advance': 500,
          'hijriAdjustment': 99,
          'imsakMinutes': -20,
          'suhurMinutes': 999,
          'suhurAlert': 'yes',
          'azkarReminders': {
            'morning': 360,
            'evening': -1,
            'sleep': 2000,
            'invalid': 'later',
          },
          'offsets': {'fajr': 90},
          'alerts': {'fajr': 'enabled'},
          'reminders': {'fajr': true},
        });

      expect(settings.language, 'ar');
      expect(settings.theme, 'system');
      expect(settings.textScale, 1.6);
      expect(settings.advance, 60);
      expect(settings.hijriAdjustment, 2);
      expect(settings.imsakMinutes, 0);
      expect(settings.suhurMinutes, 180);
      expect(settings.suhurAlert, isFalse);
      expect(settings.salawatReminderEnabled, isFalse);
      expect(settings.salawatReminderMinute, 12 * 60);
      expect(settings.salawatPhraseIndex, 0);
      expect(settings.salawatRepeatMinutes, 1440);
      expect(settings.azkarReminders, {'morning': 360});
      expect(settings.offsets[Salat.fajr], 30);
      expect(settings.alerts[Salat.fajr], isFalse);
      expect(settings.reminders[Salat.fajr], isTrue);
    });

    test('ignores damaged custom sound entries and invalid city index', () {
      final settings = Settings()
        ..load({
          ...Settings().toJson(),
          'city': 'unknown',
          'voices': [
            {'id': 'valid', 'name': 'My adhan', 'extension': 'mp3'},
            {'id': '', 'name': 'Broken', 'extension': 'mp3'},
            {'id': 'bad-ext', 'name': 'Broken', 'extension': '../mp3'},
            'not-a-voice',
          ],
        });

      expect(settings.cityIndex, 0);
      expect(settings.voices.map((voice) => voice.id), ['valid']);
    });

    test('uses safe defaults for non-finite or wrongly typed settings', () {
      final settings = Settings()
        ..load({
          ...Settings().toJson(),
          'scale': double.nan,
          'advance': 'soon',
          'hijriAdjustment': 'tomorrow',
          'imsakMinutes': 2.5,
          'suhurMinutes': null,
        });

      expect(settings.textScale, 1.0);
      expect(settings.advance, 10);
      expect(settings.hijriAdjustment, 0);
      expect(settings.imsakMinutes, 10);
      expect(settings.suhurMinutes, 45);
    });
  });
}
