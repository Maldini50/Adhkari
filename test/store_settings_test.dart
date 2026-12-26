import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;

import '../lib/store.dart';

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
        ..suhurAlert = true;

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
  });
}
