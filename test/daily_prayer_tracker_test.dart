import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:adhkari/main.dart';
import 'package:adhkari/store.dart';

class MemorySectionStore extends LocalStore {
  final Map<String, String> sections = {};

  @override
  Future<String?> readSection(String name) async => sections[name];

  @override
  Future<void> writeSection(String name, String json) async {
    sections[name] = json;
  }
}

String todayKey() {
  final now = DateTime.now();
  return '${now.year.toString().padLeft(4, '0')}-'
      '${now.month.toString().padLeft(2, '0')}-'
      '${now.day.toString().padLeft(2, '0')}';
}

void main() {
  testWidgets('daily prayer check-ins persist under the same section key',
      (tester) async {
    final store = MemorySectionStore();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: DailyPrayerTracker(store: store, ar: true)),
    ));
    await tester.pumpAndSettle();

    final fajr = find.widgetWithText(CheckboxListTile, 'الفجر');
    expect(tester.widget<CheckboxListTile>(fajr).value, isFalse);
    await tester.tap(fajr);
    await tester.pumpAndSettle();

    expect(store.sections.containsKey('dailyPrayerLog'), isTrue);
    expect(store.sections.containsKey('prayerTracker'), isFalse);
    final saved = jsonDecode(store.sections['dailyPrayerLog']!) as Map;
    expect((saved[todayKey()] as List).contains('fajr'), isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: DailyPrayerTracker(store: store, ar: true)),
    ));
    await tester.pumpAndSettle();
    expect(tester.widget<CheckboxListTile>(fajr).value, isTrue);
  });

  testWidgets('legacy prayer tracker data remains readable after migration',
      (tester) async {
    final store = MemorySectionStore();
    store.sections['prayerTracker'] = jsonEncode({todayKey(): ['fajr']});
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: DailyPrayerTracker(store: store, ar: true)),
    ));
    await tester.pumpAndSettle();

    final fajr = find.widgetWithText(CheckboxListTile, 'الفجر');
    expect(tester.widget<CheckboxListTile>(fajr).value, isTrue);
    await tester.tap(find.widgetWithText(CheckboxListTile, 'الظهر'));
    await tester.pumpAndSettle();

    final saved = jsonDecode(store.sections['dailyPrayerLog']!) as Map;
    expect((saved[todayKey()] as List).toSet(), containsAll(['fajr', 'dhuhr']));
  });
}
