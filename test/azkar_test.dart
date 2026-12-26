import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:adhkari/azkar.dart';
import 'package:adhkari/alerts.dart';
import 'package:adhkari/store.dart';
import 'package:adhkari/quran.dart' show dayKey;

class MemoryAzkarStore extends LocalStore {
  final data = <String, String>{};
  @override
  Future<String?> readSection(String name) async => data[name];
  @override
  Future<void> writeSection(String name, String json) async {
    data[name] = json;
  }
}

void main() {
  test('adhkar preserve source excerpts and grades', () {
    final raw =
        jsonDecode(File('assets/azkar/azkar.json').readAsStringSync()) as List;
    final items = raw.map((j) => Dhikr.fromJson(j)).toList();
    expect(items.length, 24);
    expect(items.map((d) => d.group).toSet(), azkarGroups.toSet());
    for (final d in items) {
      expect(d.reference, isNotEmpty);
      expect(d.grade, isNotEmpty);
      expect(d.count, greaterThan(0));
      if (d.phrase != null) expect(d.narration, contains(d.phrase!));
    }
  });
  test('adhkar JSON validation rejects malformed entries', () {
    final valid = <String, dynamic>{
      'key': 'morning-test',
      'group': 'morning',
      'id': '1',
      'title': 'Test',
      'narration': 'Test narration',
      'grade': 'صحيح',
      'reference': 'Test source',
      'phrase': null,
      'count': 3,
    };

    expect(() => Dhikr.fromJson({...valid, 'count': 0}),
        throwsA(isA<FormatException>()));
    expect(() => Dhikr.fromJson({...valid, 'group': 'unknown'}),
        throwsA(isA<FormatException>()));
    expect(() => Dhikr.fromJson({...valid, 'title': ''}),
        throwsA(isA<FormatException>()));
    expect(() => Dhikr.fromJson({...valid, 'phrase': 12}),
        throwsA(isA<FormatException>()));
    expect(Dhikr.fromJson(valid).count, 3);
  });

  test('daily counters and notification preferences persist', () async {
    final store = MemoryAzkarStore();
    final p = AzkarProgress(store);
    await p.set('morning_6093', 2);
    final restored = AzkarProgress(store);
    await restored.load();
    expect(restored.value('morning_6093'), 2);
    final s = Settings()..azkarReminders = {'morning': 360, 'after': 0};
    final t = Settings()..load(s.toJson());
    expect(t.azkarReminders, s.azkarReminders);
  });
  test('counter storage clamps negative values and rejects empty keys', () async {
    final store = MemoryAzkarStore();
    final progress = AzkarProgress(store);
    await progress.set('morning-test', -5);
    expect(progress.value('morning-test'), 0);
    await expectLater(progress.set('', 1), throwsArgumentError);
  });

  test('rapid adhkar updates persist the latest counters and favorites', () async {
    final store = MemoryAzkarStore();
    final progress = AzkarProgress(store);
    await Future.wait([
      progress.set('morning-first', 1),
      progress.set('morning-second', 2),
      progress.set('evening-first', 3),
    ]);
    final restoredProgress = AzkarProgress(store);
    await restoredProgress.load();
    expect(restoredProgress.value('morning-first'), 1);
    expect(restoredProgress.value('morning-second'), 2);
    expect(restoredProgress.value('evening-first'), 3);

    final items = await loadAzkar();
    final favorites = AzkarFavorites(store);
    await Future.wait([
      favorites.toggle(items[0]),
      favorites.toggle(items[1]),
    ]);
    final restoredFavorites = AzkarFavorites(store);
    await restoredFavorites.load();
    expect(restoredFavorites.contains(items[0]), isTrue);
    expect(restoredFavorites.contains(items[1]), isTrue);
  });

  test('daily and rolling seven-day totals count saved repetitions', () async {
    final store = MemoryAzkarStore();
    final progress = AzkarProgress(store);
    final today = dayKey(DateTime.now());
    final yesterday = dayKey(DateTime.now().subtract(const Duration(days: 1)));
    progress.days = {
      today: {'morning': 3, 'evening': 2},
      yesterday: {'sleep': 4},
      dayKey(DateTime.now().subtract(const Duration(days: 8))): {'old': 99},
    };
    expect(progress.todayTotal, 5);
    expect(progress.lastSevenDaysTotal, 9);
  });
  test('adhkar favorites persist across reloads', () async {
    final store = MemoryAzkarStore();
    final items = await loadAzkar();
    final favorites = AzkarFavorites(store);
    await favorites.load();
    await favorites.toggle(items.first);
    final restored = AzkarFavorites(store);
    await restored.load();
    expect(restored.contains(items.first), isTrue);
    await restored.toggle(items.first);
    final cleared = AzkarFavorites(store);
    await cleared.load();
    expect(cleared.contains(items.first), isFalse);
  });
  test('damaged adhkar progress data falls back without crashing', () async {
    final store = MemoryAzkarStore()
      ..data['azkar'] = '{"2026-12-26":{"valid":3,"negative":-2,"wrong":"4"},"bad":"shape"}';
    final progress = AzkarProgress(store);
    await progress.load();
    expect(progress.days['2026-12-26'], {'valid': 3});
    expect(progress.todayTotal, greaterThanOrEqualTo(0));

    store.data['azkar'] = '{broken json';
    final corrupted = AzkarProgress(store);
    await corrupted.load();
    expect(corrupted.days, isEmpty);
  });

  test('missing adhkar sections clear previously loaded in-memory state', () async {
    final store = MemoryAzkarStore();
    final progress = AzkarProgress(store)
      ..days = {'2026-12-26': {'morning': 4}};
    final favorites = AzkarFavorites(store)..keys.add('morning-one');

    await progress.load();
    await favorites.load();

    expect(progress.days, isEmpty);
    expect(favorites.keys, isEmpty);
  });

  test('damaged adhkar favorites are ignored safely', () async {
    final store = MemoryAzkarStore()..data['azkarFavorites'] = '["morning-one", "", 7]';
    final favorites = AzkarFavorites(store);
    await favorites.load();
    expect(favorites.keys, {'morning-one'});

    store.data['azkarFavorites'] = 'not-json';
    final corrupted = AzkarFavorites(store);
    await corrupted.load();
    expect(corrupted.keys, isEmpty);
  });

  testWidgets('morning list displays and counts', (tester) async {
    // Read the JSON directly so this widget test does not depend on asset-bundle timing.
    final raw = jsonDecode(File('assets/azkar/azkar.json').readAsStringSync()) as List;
    final testItems = raw
        .map((item) => Dhikr.fromJson(item as Map<String, dynamic>))
        .toList();
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: AzkarScreen(
                store: MemoryAzkarStore(),
                settings: Settings(),
                alerts: Alerts(),
                ar: false,
                onSettingsChanged: () async {},
                loadItems: () async => testItems))));
    // Flush the FutureBuilder's asynchronous storage and asset-loading futures.
    for (var i = 0; i < 20 && find.text('Morning adhkar').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    // The group card and its reminder switch intentionally share this label.
    expect(find.text('Morning adhkar'), findsNWidgets(2));
    await tester.tap(find.text('Morning adhkar').first);
    await tester.pump();
    // The first adhkar has a target count of one; wait for its action to render.
    for (var i = 0; i < 20 && find.byIcon(Icons.add).evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byIcon(Icons.add), findsWidgets);
    await tester.tap(find.byIcon(Icons.add).first);
    await tester.pump();
    expect(find.text('1 / 1'), findsOneWidget);
  });

  testWidgets('adhkar reading size control is available and adjustable', (tester) async {
    final raw = jsonDecode(File('assets/azkar/azkar.json').readAsStringSync()) as List;
    final items = raw
        .map((item) => Dhikr.fromJson(item as Map<String, dynamic>))
        .toList();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: AzkarScreen(
          store: MemoryAzkarStore(),
          settings: Settings(),
          alerts: Alerts(),
          ar: false,
          onSettingsChanged: () async {},
          loadItems: () async => items,
        ),
      ),
    ));
    for (var i = 0; i < 20 && find.text('Morning adhkar').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(find.text('Morning adhkar').first);
    await tester.pump();
    final slider = find.byKey(const ValueKey('azkar-text-size'));
    for (var i = 0; i < 20 && slider.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(slider, findsOneWidget);
    await tester.drag(slider, const Offset(80, 0));
    await tester.pump();
    expect(tester.widget<Slider>(slider).value, greaterThan(1.0));
  });

  testWidgets('adhkar search filters entries by their title', (tester) async {
    final raw = jsonDecode(File('assets/azkar/azkar.json').readAsStringSync()) as List;
    final items = raw
        .map((item) => Dhikr.fromJson(item as Map<String, dynamic>))
        .toList();
    final first = items.firstWhere((item) => item.group == 'morning');
    final second = items.firstWhere((item) => item.group == 'morning' && item.key != first.key);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: AzkarScreen(
          store: MemoryAzkarStore(),
          settings: Settings(),
          alerts: Alerts(),
          ar: false,
          onSettingsChanged: () async {},
          loadItems: () async => items,
        ),
      ),
    ));
    for (var i = 0; i < 20 && find.text('Morning adhkar').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(find.text('Morning adhkar').first);
    await tester.pump();
    for (var i = 0; i < 20 && find.byKey(const ValueKey('azkar-search')).evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.enterText(find.byKey(const ValueKey('azkar-search')), first.title);
    await tester.pump();
    expect(find.text(first.title), findsWidgets);
    expect(find.text(second.title), findsNothing);
    await tester.enterText(find.byKey(const ValueKey('azkar-search')), 'zz-no-match-zz');
    await tester.pump();
    expect(find.text('No matching results found.'), findsOneWidget);
  });


  testWidgets('adhkar loading error offers a working retry', (tester) async {
    final raw = jsonDecode(File('assets/azkar/azkar.json').readAsStringSync()) as List;
    final items = raw
        .map((item) => Dhikr.fromJson(item as Map<String, dynamic>))
        .toList();
    var attempts = 0;
    Future<List<Dhikr>> loadItems() async {
      attempts++;
      if (attempts == 1) throw StateError('temporary load failure');
      return items;
    }

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: AzkarScreen(
          store: MemoryAzkarStore(),
          settings: Settings(),
          alerts: Alerts(),
          ar: false,
          onSettingsChanged: () async {},
          loadItems: loadItems,
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not load adhkar'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(attempts, 2);
    // A successful retry returns to the category overview; open the morning
    // section to verify that its entries are now available.
    expect(find.text('Morning adhkar'), findsWidgets);
    await tester.tap(find.text('Morning adhkar').first);
    await tester.pumpAndSettle();
    final firstMorning = items.firstWhere((item) => item.group == 'morning');
    expect(find.text(firstMorning.title), findsWidgets);
  });

  test('settings discard unsupported or invalid adhkar reminder values', () {
    final settings = Settings()
      ..load({
        'azkarReminders': {
          'morning': 360,
          'evening': 1439,
          'sleep': 1440,
          'after': 0,
          'unknown': 120,
          'after-invalid': 0,
        },
      });

    expect(settings.azkarReminders, {
      'morning': 360,
      'evening': 1439,
      'after': 0,
    });
    final restored = Settings()..load(settings.toJson());
    expect(restored.azkarReminders, settings.azkarReminders);
  });

}
