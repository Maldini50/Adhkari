import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:adhkari/alerts.dart';
import 'package:adhkari/store.dart';
import 'package:adhkari/tools.dart';

class ToolMemoryStore extends LocalStore {
  final data = <String, String>{};
  @override
  Future<String?> readSection(String name) async => data[name];
  @override
  Future<void> writeSection(String name, String json) async {
    data[name] = json;
  }
}

void main() {
  setUpAll(tzdata.initializeTimeZones);
  testWidgets('counter saves progress and resets', (tester) async {
    final store = ToolMemoryStore();
    await tester.pumpWidget(MaterialApp(
        home: ToolsPage(
            tool: Tool.tasbih,
            ar: false,
            settings: Settings(),
            store: store,
            alerts: Alerts(),
            onSettingsChanged: () async {})));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Count'));
    await tester.pumpAndSettle();
    expect(find.text('1'), findsOneWidget);
    expect(store.data['tasbih'], contains('"count":1'));
    await tester.tap(find.text('Reset counter'));
    await tester.pumpAndSettle();
    expect(find.text('0'), findsOneWidget);
  });
  testWidgets('zakat calculator and tracker work locally', (tester) async {
    final store = ToolMemoryStore();
    Widget page(Tool tool) => MaterialApp(
        home: ToolsPage(
            key: ValueKey(tool),
            tool: tool,
            ar: false,
            settings: Settings(),
            store: store,
            alerts: Alerts(),
            onSettingsChanged: () async {}));
    await tester.pumpWidget(page(Tool.zakat));
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '10000');
    await tester.enterText(fields.at(1), '1000');
    await tester.enterText(fields.at(2), '100');
    tester.testTextInput.hide();
    await tester.ensureVisible(find.text('A lunar year has passed'));
    await tester.tap(find.text('A lunar year has passed'));
    await tester.ensureVisible(find.text('Calculate'));
    await tester.tap(find.text('Calculate'));
    await tester.pumpAndSettle();
    expect(find.text('Estimate 225.00'), findsOneWidget);
    await tester.pumpWidget(page(Tool.tracker));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fajr'));
    await tester.pumpAndSettle();
    expect(store.data['prayerTracker'], contains('fajr'));
  });
  testWidgets('hadith source and names load from bundled data', (tester) async {
    Widget page(Tool tool) => MaterialApp(
        home: ToolsPage(
            key: ValueKey(tool),
            tool: tool,
            ar: false,
            settings: Settings(),
            store: ToolMemoryStore(),
            alerts: Alerts(),
            onSettingsChanged: () async {}));
    await tester.pumpWidget(page(Tool.hadith));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pumpAndSettle();
    expect(find.text('Nawawi’s Forty'), findsOneWidget);
    await tester.pumpWidget(page(Tool.names));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pumpAndSettle();
    expect(find.text('الله'), findsOneWidget);
  });
}
