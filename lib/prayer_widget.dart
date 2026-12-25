import 'dart:convert';
import 'dart:io';
import 'package:home_widget/home_widget.dart';
import 'package:timezone/timezone.dart' as tz;
import 'prayer.dart';
import 'store.dart';

List<Map<String, dynamic>> widgetTimeline(Settings s, DateTime now) {
  final events = <Map<String, dynamic>>[];
  for (int i = 0; i < 4; i++) {
    final day = DateTime(now.year, now.month, now.day + i);
    final times =
        PrayerEngine().calculate(day, s.city, s.method, s.madhab, s.offsets);
    for (final p in Salat.values) {
      final at = times[p]!;
      if (at.isAfter(now)) {
        events.add({
          'at': at.millisecondsSinceEpoch,
          'name': (s.language == 'ar' ? salatAr : salatEn)[p.index],
          'city': s.language == 'ar' ? s.city.ar : s.city.en,
          'zone': s.city.zone,
          'label': s.language == 'ar' ? 'الصلاة القادمة' : 'Next prayer',
        });
      }
    }
  }
  events.sort((a, b) => (a['at'] as int).compareTo(b['at'] as int));
  return events;
}

Future<void> publishPrayerWidget(Settings s) async {
  if (Platform.isIOS) {
    await HomeWidget.setAppGroupId('group.com.adhkari.adhkari');
  }
  final now = tz.TZDateTime.now(tz.getLocation(s.city.zone));
  await HomeWidget.saveWidgetData<String>(
      'prayer_timeline', jsonEncode(widgetTimeline(s, now)));
  await HomeWidget.updateWidget(
      qualifiedAndroidName: 'com.adhkari.adhkari.PrayerWidgetProvider',
      iOSName: 'AdhkariPrayerWidget');
}
