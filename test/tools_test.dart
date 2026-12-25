import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:adhkari/calendar.dart';
import 'package:adhkari/prayer_widget.dart';
import 'package:adhkari/store.dart';
import 'package:adhkari/tools_maps.dart';

void main() {
  setUpAll(tzdata.initializeTimeZones);
  test('civil Hijri dates and manual adjustment', () {
    final h = HijriDate.fromGregorian(DateTime(2024, 3, 11));
    expect([h.year, h.month, h.day], [1445, 9, 1]);
    final adjusted =
        HijriDate.fromGregorian(DateTime(2024, 3, 11), adjustment: 1);
    expect(adjusted.day, 2);
    for (int i = 0; i < 366; i++) {
      final d = HijriDate.fromGregorian(DateTime(2024, 1, 1 + i));
      expect(d.month, inInclusiveRange(1, 12));
      expect(
          d.day, inInclusiveRange(1, HijriDate.monthLength(d.year, d.month)));
    }
  });
  test('zakat estimate respects threshold, deductions and lunar year', () {
    expect(const ZakatEstimate(10000, 1000, 100, true).amount, 225);
    expect(const ZakatEstimate(8000, 0, 100, true).amount, 0);
    expect(const ZakatEstimate(10000, 0, 100, false).amount, 0);
    expect(const ZakatEstimate(1, 100, 1, true).net, 0);
  });
  test('source collections and offline map data are valid', () {
    final hadith =
        jsonDecode(File('assets/tools/hadith.json').readAsStringSync()) as List;
    expect(hadith.where((h) => h['book'] == 'nawawi').length, 42);
    expect(hadith.where((h) => h['book'] == 'bukhari').length, 25);
    expect(hadith.where((h) => h['book'] == 'muslim').length, 25);
    expect(hadith.every((h) => (h['text'] as String).isNotEmpty), isTrue);
    final names =
        jsonDecode(File('assets/tools/names.json').readAsStringSync()) as List;
    expect(names.length, 99);
    expect(names.toSet().length, 99);
    final maps =
        jsonDecode(File('assets/tools/maps.json').readAsStringSync()) as List;
    expect(maps.length, 10);
    for (final m in maps) {
      final area = MapArea.fromJson(m);
      expect(area.bounds.length, 4);
      expect(area.roads, isNotEmpty);
    }
    expect(distanceKm(30, 31, 30, 31), closeTo(0, 0.001));
  });
  test('mosque name search filters case-insensitively and handles blanks', () {
    final mosques = [
      {'name': 'Al-Azhar Mosque', 'point': [31.3, 30.0]},
      {'name': 'مسجد الحسين', 'point': [31.2, 30.0]},
      {'name': '', 'point': [31.1, 30.0]},
    ];
    expect(filterMosquesByName(mosques, 'AZHAR').length, 1);
    expect(filterMosquesByName(mosques, 'مسجد').length, 1);
    expect(filterMosquesByName(mosques, '   ').length, 3);
    expect(filterMosquesByName(mosques, 'unknown'), isEmpty);
  });
  test('widget timeline contains sorted future prayer events', () {
    final now = DateTime.utc(2026, 12, 25, 12);
    final events = widgetTimeline(Settings(), now);
    expect(events, isNotEmpty);
    int previous = now.millisecondsSinceEpoch;
    for (final e in events) {
      expect(e['at'] as int, greaterThan(previous));
      expect(e['zone'], 'Africa/Cairo');
      previous = e['at'] as int;
    }
  });
  test('regional mosque GeoJSON accepts valid points and rejects other places',
      () {
    final data = parseMosqueGeoJson({
      'type': 'FeatureCollection',
      'features': [
        {
          'geometry': {
            'type': 'Point',
            'coordinates': [31.2, 30.0]
          },
          'properties': {'type': 'mosque', 'name': 'Test'}
        },
        {
          'geometry': {
            'type': 'Point',
            'coordinates': [0, 0]
          },
          'properties': {'type': 'shop'}
        },
      ]
    });
    final area = MapArea.fromJson(data);
    expect(area.mosques.length, 1);
    expect(area.contains(30, 31.2), isTrue);
    expect(
        () => parseMosqueGeoJson({'type': 'FeatureCollection', 'features': []}),
        throwsFormatException);
  });
}
