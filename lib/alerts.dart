import 'dart:async';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'prayer.dart';
import 'store.dart';
import 'calendar.dart';

const salawatPhrasesAr = [
  'صلِّ على محمد ﷺ',
  'اللهم صلِّ وسلم على سيدنا محمد',
  'اللهم صلِّ على سيدنا محمد وعلى آله وصحبه وسلم',
  'اللهم صلِّ وسلم وبارك على نبينا محمد',
  'أكثروا من الصلاة والسلام على رسول الله ﷺ',
  'اللهم صلِّ صلاةً كاملةً وسلم سلامًا تامًا على سيدنا محمد',
];
const salawatPhrasesEn = [
  'Send blessings upon Muhammad ﷺ',
  'O Allah, send blessings and peace upon our master Muhammad',
  'O Allah, bless Muhammad, his family and companions',
  'O Allah, send blessings, peace and grace upon Prophet Muhammad',
  'Send abundant blessings and peace upon the Messenger of Allah ﷺ',
  'O Allah, bestow complete blessings and peace upon Muhammad',
];

/// Keep the reminder interval within the choices exposed by the settings UI.
/// Android may defer alarms during Doze/battery restrictions, so this is a
/// requested cadence rather than a hard real-time delivery guarantee.
int salawatIntervalFor(Settings settings) =>
    settings.salawatIntervalMinutes >= 1 &&
            settings.salawatIntervalMinutes <= 1440
        ? settings.salawatIntervalMinutes
        : 5;

/// Resolve the selected phrase safely for both preview and recurring alerts.
String salawatPhraseFor(Settings settings) {
  final phrases = settings.language == 'ar' ? salawatPhrasesAr : salawatPhrasesEn;
  final index = settings.salawatPhraseIndex.clamp(0, phrases.length - 1).toInt();
  return phrases[index];
}

class AlertEvent {
  final int id;
  final tz.TZDateTime at;
  final String title, body;
  final String? voice;
  final bool azkar, salawat;
  const AlertEvent(this.id, this.at, this.title, this.body,
      {this.voice, this.azkar = false, this.salawat = false});
}

/// Builds the next six days of reminders without touching notification APIs.
/// Keeping this pure makes date boundaries, event IDs and timezone behavior testable.
List<AlertEvent> buildAlertEvents(Settings s, tz.TZDateTime now) {
  final location = now.location;
  final ar = s.language == 'ar';
  final events = <AlertEvent>[];
  const groups = ['morning', 'evening', 'sleep', 'after'];
  const titlesAr = [
    'أذكار الصباح',
    'أذكار المساء',
    'أذكار النوم',
    'أذكار بعد الصلاة'
  ];
  const titlesEn = [
    'Morning adhkar',
    'Evening adhkar',
    'Bedtime adhkar',
    'After-prayer adhkar'
  ];

  for (int d = 0; d < 6; d++) {
    // Advance calendar days in the selected city's timezone, not the
    // device timezone. This keeps prayer dates correct when the user selected
    // a city in another timezone or crosses a DST boundary.
    final day = tz.TZDateTime(location, now.year, now.month, now.day + d);
    final times =
        PrayerEngine().calculate(day, s.city, s.method, s.madhab, s.offsets);
    if (s.suhurAlert &&
        HijriDate.fromGregorian(day, adjustment: s.hijriAdjustment).month ==
            9) {
      final at =
          times[Salat.fajr]!.subtract(Duration(minutes: s.suhurMinutes));
      if (at.isAfter(now)) {
        events.add(AlertEvent(
            3000 + d,
            at,
            ar ? 'تنبيه السحور' : 'Suhoor reminder',
            ar ? 'اقترب وقت الفجر' : 'Fajr is approaching'));
      }
    }
    for (final p in Salat.values) {
      final name = ar ? salatAr[p.index] : salatEn[p.index];
      for (int k = 0; k < 2; k++) {
        if (!(k == 0 ? s.alerts[p]! : s.reminders[p]!)) continue;
        final at = k == 0
            ? times[p]!
            : times[p]!.subtract(Duration(minutes: s.advance));
        if (at.isAfter(now)) {
          events.add(AlertEvent(
              1000 + d * 10 + p.index * 2 + k,
              at,
              k == 0
                  ? (ar ? 'حان الآن وقت أذان $name' : "It's time for the $name adhan")
                  : name,
              k == 0
                  ? (ar ? 'حان الآن وقت الصلاة' : 'It is now prayer time')
                  : (ar ? 'اقترب موعد الصلاة' : 'Prayer is approaching'),
              voice: k == 0 ? s.selectedVoices[p] : null));
        }
      }
      if (s.azkarReminders['after'] == 0) {
        final at = times[p]!.add(const Duration(minutes: 5));
        if (at.isAfter(now)) {
          events.add(AlertEvent(2100 + d * 5 + p.index, at,
              ar ? titlesAr[3] : titlesEn[3], name,
              azkar: true));
        }
      }
    }
    for (int i = 0; i < 3; i++) {
      final minutes = s.azkarReminders[groups[i]];
      if (minutes == null) continue;
      if (minutes < 0 || minutes >= 24 * 60) continue;
      final at = tz.TZDateTime(location, day.year, day.month, day.day,
          minutes ~/ 60, minutes % 60);
      if (at.isAfter(now)) {
        events.add(AlertEvent(
            2000 + d * 3 + i,
            at,
            ar ? titlesAr[i] : titlesEn[i],
            ar ? 'حان وقت الأذكار' : 'Time for adhkar',
            azkar: true));
      }
    }
  }
  events.sort((a, b) => a.at.compareTo(b.at));
  return events;
}

class Alerts {
  final plugin = FlutterLocalNotificationsPlugin();
  Future<void> _queue = Future.value();
  Future<void>? _initialization;
  Future<String?>? _mosqueImage;
  Future<void> init() => _initialization ??= _initialize();

  /// Cache one openly licensed mosque photograph for expanded Android prayer
  /// notifications. If the network is unavailable, alerts remain text-only.
  Future<String?> _loadMosqueImage() async {
    final cached = _mosqueImage;
    if (cached != null) return cached;

    // Do not permanently cache a temporary network failure. A later schedule
    // can retry the optional image while the prayer notification itself
    // remains available as a text notification.
    final pending = _downloadMosqueImage();
    _mosqueImage = pending;
    final result = await pending;
    if (result == null && identical(_mosqueImage, pending)) {
      _mosqueImage = null;
    }
    return result;
  }

  /// Read only an already downloaded image during notification scheduling.
  /// Never make an imminent prayer alert wait for a network request.
  Future<String?> _cachedMosqueImage() async {
    try {
      final directory = await getApplicationSupportDirectory();
      final file = File('${directory.path}/mosque-prayer-notification.jpg');
      if (await file.exists() && await file.length() > 10000) {
        return file.path;
      }
    } catch (_) {
      // The notification remains usable without its optional photograph.
    }
    return null;
  }

  Future<String?> _downloadMosqueImage() async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 8);
    try {
      final directory = await getApplicationSupportDirectory();
      final file = File('${directory.path}/mosque-prayer-notification.jpg');
      if (await file.exists() && await file.length() > 10000) {
        return file.path;
      }
      final request = await client
          .getUrl(Uri.parse(
              'https://commons.wikimedia.org/wiki/Special:FilePath/Muhamed_Ali_Mosque.jpg?width=1280'))
          .timeout(const Duration(seconds: 8));
      request.headers.set(HttpHeaders.userAgentHeader, 'Adhkari/0.1 (mosque prayer notification)');
      final response = await request.close().timeout(const Duration(seconds: 10));
      if (response.statusCode != HttpStatus.ok) return null;
      final bytes = await response.fold<List<int>>(<int>[], (buffer, chunk) {
        if (buffer.length + chunk.length > 5 * 1024 * 1024) {
          throw const FormatException('Mosque image is too large');
        }
        buffer.addAll(chunk);
        return buffer;
      }).timeout(const Duration(seconds: 12));
      if (bytes.length < 10000) return null;
      await file.writeAsBytes(bytes, flush: true);
      return file.path;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  Future<void> _initialize() async {
    await plugin.initialize(const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_prayer'),
        iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false)));
  }

  Future<bool> permission() async {
    await init();
    final android = plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) {
      return await android.requestNotificationsPermission() ?? false;
    }
    final ios = plugin.resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin>();
    return await ios?.requestPermissions(
            alert: true, sound: true, badge: false) ??
        false;
  }

  Future<bool> exactPermission() async {
    await init();
    final android = plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    return await android?.requestExactAlarmsPermission() ?? true;
  }

  /// Shows the currently selected salawat text immediately so the user can
  /// verify notification permission, wording and presentation on this device.
  Future<void> previewSalawat(Settings s) async {
    await init();
    await plugin.show(
      9999,
      s.language == 'ar' ? 'تذكير بالصلاة على النبي ﷺ' : 'Salawat reminder',
      salawatPhraseFor(s),
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'salawat',
          'Salawat reminders',
          channelDescription: 'Daily reminders to send blessings upon Prophet Muhammad',
          importance: Importance.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
    );
  }

  Future<void> schedule(Settings s) {
    final work = _queue.then((_) => _schedule(s));
    _queue = work.catchError((Object _) {});
    return work;
  }

  Future<void> _schedule(Settings s) async {
    await init();
    final location = tz.getLocation(s.city.zone);
    final now = tz.TZDateTime.now(location);
    final events = buildAlertEvents(s, now);

    // Remove the previous schedule before any optional network work. The
    // mosque photo can take several seconds to download on a slow connection;
    // an old prayer notification must not fire during that delay after the
    // user has changed or disabled a reminder.
    await plugin.cancelAll();

    final android = plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final exact = await android?.canScheduleExactNotifications() ?? true;
    final hasPrayerNotifications =
        Platform.isAndroid && events.any((event) => !event.azkar && !event.salawat);
    // Use a cached photograph only. A first-run download must never delay
    // scheduling prayer times or adhkar on a slow/mobile connection.
    final mosqueImage =
        hasPrayerNotifications ? await _cachedMosqueImage() : null;
    for (final e in events.where((event) => !event.salawat).take(Platform.isIOS ? 60 : events.length)) {
      final voice = e.voice;
      await plugin.zonedSchedule(
          e.id,
          e.title,
          e.body,
          e.at,
          NotificationDetails(
              android: AndroidNotificationDetails(
                  e.salawat
                      ? 'salawat'
                      : e.azkar
                          ? 'azkar'
                          : voice == null
                              ? 'prayers'
                              : 'prayers_voice_$voice',
                  e.salawat
                      ? 'Salawat reminders'
                      : e.azkar
                          ? 'Adhkar reminders'
                          : 'Prayer reminders',
                  channelDescription: e.salawat
                      ? 'Daily reminders to send blessings upon Prophet Muhammad'
                      : e.azkar
                          ? 'Daily adhkar reminders'
                          : 'Prayer time notifications',
                  importance: Importance.high,
                  sound: voice == null
                      ? null
                      : UriAndroidNotificationSound(
                          'content://com.adhkari.adhkari.adhan/$voice'),
                  styleInformation:
                      mosqueImage == null || e.azkar || e.salawat
                          ? null
                      : BigPictureStyleInformation(
                          FilePathAndroidBitmap(mosqueImage),
                          largeIcon: FilePathAndroidBitmap(mosqueImage),
                          contentTitle: e.title,
                          summaryText: e.body,
                          hideExpandedLargeIcon: true,
                        )),
              iOS: DarwinNotificationDetails(
                  sound: voice == null ? null : 'adhan_$voice.wav')),
          androidScheduleMode: exact
              ? AndroidScheduleMode.exactAllowWhileIdle
              : AndroidScheduleMode.inexactAllowWhileIdle);
    }
    // Fetch the optional image in the background for a future refresh. Prayer
    // notifications above have already been scheduled as text notifications.
    if (hasPrayerNotifications && mosqueImage == null) {
      unawaited(_loadMosqueImage());
    }
    if (s.salawatReminderEnabled) {
      final interval = salawatIntervalFor(s);
      await plugin.periodicallyShowWithDuration(
        5000,
        s.language == 'ar'
            ? 'صلِّ على محمد ﷺ'
            : 'Send blessings upon Muhammad ﷺ',
        salawatPhraseFor(s),
        Duration(minutes: interval),
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'salawat',
            'Salawat reminders',
            channelDescription: 'Recurring reminders to send blessings upon Prophet Muhammad',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: exact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }
}
