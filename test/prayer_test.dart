import 'package:flutter_test/flutter_test.dart';
import 'package:adhan/adhan.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:adhkari/prayer.dart';

void main() {
  setUpAll(tzdata.initializeTimeZones);
  final engine = PrayerEngine();
  test('Cairo prayers are ordered and in Cairo time', () {
    final t = engine.calculate(
      DateTime(2026, 12, 25),
      cities.first,
      CalculationMethod.egyptian,
      Madhab.shafi,
      {},
    );
    for (int i = 1; i < Salat.values.length; i++) {
      expect(t[Salat.values[i]]!.isAfter(t[Salat.values[i - 1]]!), isTrue);
    }
    expect(t[Salat.fajr]!.location.name, 'Africa/Cairo');
    expect(t[Salat.fajr]!.timeZoneOffset, const Duration(hours: 2));
  });
  test('per-prayer adjustments are applied independently', () {
    final d = DateTime(2026, 12, 25);
    final a = engine.calculate(
      d,
      cities.first,
      CalculationMethod.egyptian,
      Madhab.shafi,
      {},
    );
    final b = engine.calculate(
      d,
      cities.first,
      CalculationMethod.egyptian,
      Madhab.shafi,
      {Salat.fajr: 7},
    );
    expect(
      b[Salat.fajr]!.difference(a[Salat.fajr]!),
      const Duration(minutes: 7),
    );
    expect(b[Salat.asr], a[Salat.asr]);
  });
  test('different Asr madhab changes Asr time', () {
    final d = DateTime(2026, 6, 15);
    final a = engine.calculate(
      d,
      cities.first,
      CalculationMethod.egyptian,
      Madhab.shafi,
      {},
    );
    final b = engine.calculate(
      d,
      cities.first,
      CalculationMethod.egyptian,
      Madhab.hanafi,
      {},
    );
    expect(b[Salat.asr]!.isAfter(a[Salat.asr]!), isTrue);
  });
  test('city timezone follows daylight saving rules', () {
    final winter = engine.calculate(
      DateTime(2026, 1, 15),
      cities.last,
      CalculationMethod.egyptian,
      Madhab.shafi,
      {},
    );
    final summer = engine.calculate(
      DateTime(2026, 7, 15),
      cities.last,
      CalculationMethod.egyptian,
      Madhab.shafi,
      {},
    );
    expect(winter[Salat.dhuhr]!.timeZoneOffset, const Duration(hours: -5));
    expect(summer[Salat.dhuhr]!.timeZoneOffset, const Duration(hours: -4));
  });
}
