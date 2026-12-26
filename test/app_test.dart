import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:adhkari/main.dart';
import 'package:adhkari/store.dart';
import 'package:adhkari/alerts.dart';
import 'package:adhkari/prayer.dart';

class MemoryStore extends LocalStore {
  @override
  Future<void> save(Settings s) async {}
}

class NoAlerts extends Alerts {
  @override
  Future<void> schedule(Settings s) async {}
}

void main() {
  setUpAll(tzdata.initializeTimeZones);
  testWidgets('Arabic home, navigation and settings open', (tester) async {
    await tester.pumpWidget(AdhKari(
        store: MemoryStore(), settings: Settings(), alerts: NoAlerts()));
    await tester.pumpAndSettle();
    expect(find.text('الصلاة القادمة'), findsOneWidget);
    await tester.tap(find.byTooltip('الإعدادات'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('طريقة الحساب'),
      300,
      scrollable: find.descendant(
        of: find.byType(ListView).last,
        matching: find.byType(Scrollable),
      ).first,
    );
    expect(find.text('طريقة الحساب'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('المزيد'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('الخصوصية والمصادر'), 350,
        scrollable: find.descendant(
            of: find.byType(ListView).first,
            matching: find.byType(Scrollable)).first);
    expect(find.text('الخصوصية والمصادر'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  test('settings round trip preserves choices', () {
    final s = Settings()
      ..language = 'en'
      ..theme = 'dark'
      ..advance = 15;
    final restored = Settings()..load(s.toJson());
    expect(restored.language, 'en');
    expect(restored.theme, 'dark');
    expect(restored.advance, 15);
  });
  test('valid custom city survives settings serialization', () {
    final original = Settings()
      ..customCity = const City(
          'الإسماعيلية', 'Ismailia Custom', 30.5965, 32.2715, 'Africa/Cairo');
    final restored = Settings()..load(original.toJson());
    expect(restored.city.en, 'Ismailia Custom');
    expect(restored.city.lat, 30.5965);
    expect(restored.city.zone, 'Africa/Cairo');
  });

  test('custom city settings reject invalid coordinates and time zones', () {
    final invalidCoordinates = Settings().toJson()
      ..['custom'] = {
        'ar': 'مدينة',
        'en': 'City',
        'lat': 120,
        'lon': 30,
        'zone': 'Africa/Cairo',
      };
    expect(() => Settings().load(invalidCoordinates), throwsFormatException);

    final invalidZone = Settings().toJson()
      ..['custom'] = {
        'ar': 'مدينة',
        'en': 'City',
        'lat': 25,
        'lon': 30,
        'zone': 'Not/A_Time_Zone',
      };
    expect(() => Settings().load(invalidZone), throwsFormatException);
  });

  test('loading built-in city settings clears a previous custom city', () {
    final restored = Settings()
      ..customCity = const City('مدينة مخصصة', 'Custom City', 25, 30,
          'Africa/Cairo');

    restored.load(Settings().toJson());

    expect(restored.customCity, isNull);
    expect(restored.city.en, 'Cairo');
  });

}
