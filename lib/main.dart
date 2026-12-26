import 'dart:convert';
import 'dart:async';
import 'dart:io';
import 'dart:ui' show FontFeature, PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:adhan/adhan.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'package:geolocator/geolocator.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:file_picker/file_picker.dart';
import 'package:just_audio_background/just_audio_background.dart';

import 'prayer.dart';
import 'store.dart';
import 'alerts.dart';
import 'voices.dart';
import 'quran_screen.dart';
import 'quran.dart' show dayKey;
import 'azkar.dart';
import 'tools.dart';
import 'calendar.dart';
import 'prayer_widget.dart';

final GlobalKey<ScaffoldMessengerState> appMessengerKey =
    GlobalKey<ScaffoldMessengerState>();

void reportAppError(Object error, StackTrace stack) {
  final details = error.toString().replaceAll(RegExp(r'\\s+'), ' ').trim();
  debugPrint('Adhkari runtime error: $error\\n$stack');
  // Show the actual exception in release builds too. A generic message hides
  // plugin, database and navigation failures and makes device-only bugs hard
  // to diagnose.
  appMessengerKey.currentState?.showSnackBar(
    SnackBar(
      content: Text(
        'تعذر تنفيذ العملية: ${details.isEmpty ? 'خطأ غير معروف' : details}',
        maxLines: 5,
        overflow: TextOverflow.ellipsis,
        textDirection: TextDirection.rtl,
      ),
      duration: const Duration(seconds: 12),
    ),
  );
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    reportAppError(details.exception, details.stack ?? StackTrace.current);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    reportAppError(error, stack);
    return true;
  };
  tzdata.initializeTimeZones();
  try {
    await JustAudioBackground.init(
      androidNotificationChannelId: 'com.adhkari.adhkari.channel.quran',
      androidNotificationChannelName: 'تشغيل القرآن الكريم',
      androidNotificationChannelDescription: 'التحكم في التلاوة أثناء استخدام تطبيقات أخرى',
      androidNotificationOngoing: true,
    ).timeout(const Duration(seconds: 15));
  } catch (error) {
    debugPrint('Background audio initialization unavailable: $error');
  }
  runApp(const StartupApp());
}

/// Shows a real Flutter loading/error screen while local data is opened.
/// Notification setup runs in the background so it cannot hold the app on
/// Android's native launch screen.
class StartupApp extends StatefulWidget {
  const StartupApp({super.key});

  @override
  State<StartupApp> createState() => _StartupAppState();
}

class _StartupAppState extends State<StartupApp> {
  late Future<Widget> startup;

  @override
  void initState() {
    super.initState();
    startup = _initialize();
  }

  Future<Widget> _initialize() async {
    final store = LocalStore();
    await store.open().timeout(const Duration(seconds: 20));
    final settings = await store.read().timeout(const Duration(seconds: 10));
    final alerts = Alerts();

    // Do not block the first screen on notification plugin initialization.
    alerts.init().timeout(const Duration(seconds: 10)).catchError((Object _) {});
    return AdhKari(store: store, settings: settings, alerts: alerts);
  }

  void retry() {
    setState(() => startup = _initialize());
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Widget>(
      future: startup,
      builder: (context, snapshot) {
        if (snapshot.hasData) return snapshot.data!;
        if (snapshot.hasError) {
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            home: Scaffold(
              backgroundColor: const Color(0xfff7f5ee),
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.error_outline,
                          color: Color(0xff123d32), size: 48),
                      const SizedBox(height: 16),
                      const Text(
                        'تعذر تشغيل اذكاري. حاول إعادة المحاولة.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 18),
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: retry,
                        child: const Text('إعادة المحاولة'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            backgroundColor: const Color(0xfff7f5ee),
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: const [
                  CircularProgressIndicator(color: Color(0xff123d32)),
                  SizedBox(height: 18),
                  Text('جاري تجهيز اذكاري...'),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class AdhKari extends StatefulWidget {
  final LocalStore store;
  final Settings settings;
  final Alerts alerts;
  const AdhKari({
    super.key,
    required this.store,
    required this.settings,
    required this.alerts,
  });
  @override
  State<AdhKari> createState() => _AdhKariState();
}

class _AdhKariState extends State<AdhKari> with WidgetsBindingObserver {
  Settings get s => widget.settings;
  bool get ar => s.language == 'ar';
  String tr(String a, String e) => ar ? a : e;
  final voiceLibrary = VoiceLibrary();
  final navKey = GlobalKey<NavigatorState>();
  BuildContext get ui => navKey.currentContext!;
  int tab = 0;
  Timer? timer;
  Future<void>? _defaultAdhanSetup;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && tab == 0) setState(() {});
    });
    voiceLibrary.prepare().catchError((Object _) {});
    refreshAlerts();
  }

  @override
  void dispose() {
    timer?.cancel();
    voiceLibrary.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      setState(() {});
      refreshAlerts();
    }
  }

  Future<void> _ensureDefaultAdhan() {
    // initState and lifecycle resume can request a refresh at nearly the same
    // time. Share one download so the first launch cannot create duplicate
    // recordings or race while saving the selected voice.
    final pending = _defaultAdhanSetup;
    if (pending != null) return pending;
    final work = _installDefaultAdhan();
    _defaultAdhanSetup = work;
    return work.whenComplete(() {
      if (identical(_defaultAdhanSetup, work)) _defaultAdhanSetup = null;
    });
  }

  Future<void> _installDefaultAdhan() async {
    // A fresh Android install previously had no adhan recording selected, so
    // enabled prayer alerts silently fell back to the generic system chime.
    // Add one openly licensed CC0 recording only when the user has not added
    // or selected any sound of their own. Existing choices are never replaced.
    if (!Platform.isAndroid ||
        s.voices.isNotEmpty ||
        s.selectedVoices.values.any((voice) => voice != null)) {
      return;
    }
    try {
      // Ensure the provider has granted access to the app's sound directory
      // before a notification channel is created with a content URI.
      await voiceLibrary.prepare();
      // The user may have selected/imported a sound while setup was waiting.
      if (s.voices.isNotEmpty ||
          s.selectedVoices.values.any((voice) => voice != null)) {
        return;
      }
      final voice = await voiceLibrary.downloadCommonsStarter(
        'الأذان الافتراضي (CC0)',
        'Adhan.ogg',
      );
      if (s.voices.isNotEmpty ||
          s.selectedVoices.values.any((selected) => selected != null)) {
        await voiceLibrary.remove(voice);
        return;
      }
      s.voices.add(voice);
      for (final prayer in Salat.values) {
        s.selectedVoices[prayer] = voice.id;
      }
      await widget.store.save(s);
      debugPrint('Default CC0 adhan installed and selected.');
    } catch (error) {
      // Offline first launch must not prevent text prayer reminders.
      debugPrint('Default adhan download unavailable: $error');
    }
  }

  Future<void> refreshAlerts() async {
    try {
      await _ensureDefaultAdhan();
    } catch (_) {
      // Keep scheduling text reminders even if optional audio setup fails.
    }
    try {
      await publishPrayerWidget(s);
    } catch (_) {
      // Widget support may be unavailable on the current platform.
    }
    try {
      await widget.alerts.schedule(s);
    } catch (error) {
      debugPrint('Prayer notification scheduling failed: $error');
    }
  }

  Future<void> save() async {
    setState(() {});
    await widget.store.save(s);
    await refreshAlerts();
  }

  void message(String text) {
    if (mounted) {
      ScaffoldMessenger.of(ui).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  String clock(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  String get cityName => ar ? s.city.ar : s.city.en;
  String prayerName(Salat p) => ar ? salatAr[p.index] : salatEn[p.index];
  tz.TZDateTime get now => tz.TZDateTime.now(tz.getLocation(s.city.zone));
  Map<Salat, tz.TZDateTime> times(DateTime d) =>
      PrayerEngine().calculate(d, s.city, s.method, s.madhab, s.offsets);
  @override
  Widget build(BuildContext context) {
    const green = Color(0xff176b58);
    const gold = Color(0xffc8a968);
    ThemeData theme(Brightness b) {
      final scheme = ColorScheme.fromSeed(
        seedColor: green,
        brightness: b,
        secondary: gold,
        surface: b == Brightness.light
            ? const Color(0xfff6f8f6)
            : const Color(0xff101b18),
      );
      final fieldFill = b == Brightness.light
          ? const Color(0xffeef3ef)
          : const Color(0xff1b2a25);
      const radius = 18.0;
      final rounded = RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
      );
      return ThemeData(
        useMaterial3: true,
        fontFamily: 'NotoSansArabic',
        colorScheme: scheme,
        scaffoldBackgroundColor: scheme.surface,
        appBarTheme: AppBarTheme(
          backgroundColor: scheme.surface,
          foregroundColor: scheme.onSurface,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          toolbarHeight: 66,
          titleTextStyle: TextStyle(
            color: scheme.onSurface,
            fontFamily: 'NotoSansArabic',
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
        cardTheme: CardThemeData(
          color: scheme.surfaceContainerLow,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          margin: const EdgeInsets.symmetric(vertical: 5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(
              color: scheme.outlineVariant.withValues(alpha: .55),
            ),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 48),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
            shape: rounded,
            textStyle: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(0, 48),
            elevation: 0,
            shape: rounded,
            textStyle: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 46),
            shape: rounded,
            side: BorderSide(color: scheme.outlineVariant),
            textStyle: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            minimumSize: const Size(0, 44),
            shape: rounded,
            textStyle: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        iconButtonTheme: IconButtonThemeData(
          style: IconButton.styleFrom(
            minimumSize: const Size(44, 44),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: fieldFill,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(radius),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(radius),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(radius),
            borderSide: BorderSide(color: scheme.primary, width: 1.6),
          ),
        ),
        navigationBarTheme: NavigationBarThemeData(
          height: 70,
          backgroundColor: Colors.transparent,
          elevation: 0,
          indicatorColor: scheme.primaryContainer,
          indicatorShape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          labelTextStyle: WidgetStateProperty.resolveWith<TextStyle?>(
            (states) => TextStyle(
              fontSize: 11,
              fontWeight: states.contains(WidgetState.selected)
                  ? FontWeight.w800
                  : FontWeight.w500,
            ),
          ),
        ),
        bottomSheetTheme: BottomSheetThemeData(
          backgroundColor: scheme.surface,
          surfaceTintColor: Colors.transparent,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
        ),
        snackBarTheme: SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        listTileTheme: ListTileThemeData(
          shape: rounded,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          minVerticalPadding: 10,
          iconColor: scheme.primary,
        ),
        chipTheme: ChipThemeData(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          side: BorderSide.none,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        ),
        dividerTheme: DividerThemeData(
          color: scheme.outlineVariant.withValues(alpha: .5),
          thickness: 1,
          space: 1,
        ),
      );
    }
    final labels = [
      tr('الرئيسية', 'Home'),
      tr('القرآن', 'Quran'),
      tr('الأذكار', 'Adhkar'),
      tr('القبلة', 'Qibla'),
      tr('المزيد', 'More'),
    ];
    final icons = [
      Icons.home_outlined,
      Icons.menu_book_outlined,
      Icons.favorite_border,
      Icons.explore_outlined,
      Icons.more_horiz,
    ];
    return MaterialApp(
      navigatorKey: navKey,
      scaffoldMessengerKey: appMessengerKey,
      debugShowCheckedModeBanner: false,
      locale: Locale(s.language),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: theme(Brightness.light),
      darkTheme: theme(Brightness.dark),
      themeMode: s.theme == 'light'
          ? ThemeMode.light
          : s.theme == 'dark'
              ? ThemeMode.dark
              : ThemeMode.system,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(
            (MediaQuery.textScalerOf(context).scale(14) / 14) * s.textScale,
          ),
        ),
        child: child!,
      ),
      home: Builder(
          builder: (_) => Scaffold(
                appBar: AppBar(
                  title: Text(tab == 0 ? tr('اذكاري', 'Adhkari') : labels[tab]),
                  actions: [
                    IconButton(
                      tooltip: tr('الإعدادات', 'Settings'),
                      onPressed: settingsPage,
                      icon: const Icon(Icons.tune_rounded),
                    ),
                    const SizedBox(width: 8),
                  ],
                ),
                body: tab == 0
                    ? home()
                    : tab == 1
                        ? QuranScreen(store: widget.store, ar: ar)
                        : tab == 2
                            ? AzkarScreen(
                                store: widget.store,
                                settings: s,
                                alerts: widget.alerts,
                                ar: ar,
                                onSettingsChanged: save)
                            : tab == 4
                                ? more()
                                : QiblaView(settings: s, ar: ar),
                bottomNavigationBar: Container(
                  margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                  decoration: BoxDecoration(
                    color: Theme.of(ui).colorScheme.surfaceContainer,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: Theme.of(ui)
                          .colorScheme
                          .outlineVariant
                          .withValues(alpha: .55),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: Theme.of(ui).brightness == Brightness.light
                              ? .06
                              : .18,
                        ),
                        blurRadius: 22,
                        offset: const Offset(0, 7),
                      ),
                    ],
                  ),
                  child: NavigationBar(
                    selectedIndex: tab,
                    labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
                    onDestinationSelected: (i) => setState(() => tab = i),
                    destinations: [
                      for (int i = 0; i < 5; i++)
                        NavigationDestination(
                          icon: Icon(icons[i]),
                          selectedIcon: Icon([
                            Icons.home_rounded,
                            Icons.menu_book_rounded,
                            Icons.favorite_rounded,
                            Icons.explore_rounded,
                            Icons.grid_view_rounded,
                          ][i]),
                          label: labels[i],
                        ),
                    ],
                  ),
                ),
              )),
    );
  }

  Widget home() {
    final n = now;
    final today = times(n);
    final tomorrow = times(DateTime(n.year, n.month, n.day + 1));
    final next = Salat.values.where((p) => today[p]!.isAfter(n)).firstOrNull ??
        Salat.fajr;
    final target = today[next]!.isAfter(n) ? today[next]! : tomorrow[next]!;
    final diff = target.difference(n);
    final countdown =
        '${diff.inHours.toString().padLeft(2, '0')}:${(diff.inMinutes % 60).toString().padLeft(2, '0')}:${(diff.inSeconds % 60).toString().padLeft(2, '0')}';
    final hijri = HijriDate.fromGregorian(n, adjustment: s.hijriAdjustment);
    final hijriLabel =
        '${hijri.day} ${(ar ? hijriMonthsAr : hijriMonthsEn)[hijri.month - 1]} ${hijri.year}';
    final width = MediaQuery.sizeOf(ui).width;
    final tileWidth = (width - 44) / 2;
    const ink = Color(0xff173f36);
    const gold = Color(0xffc8a968);
    const muted = Color(0xff73827a);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
      children: [
        Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: Theme.of(ui).colorScheme.secondaryContainer,
                borderRadius: BorderRadius.circular(15),
              ),
              child: Icon(Icons.location_on_outlined,
                  color: Theme.of(ui).colorScheme.primary),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(cityName,
                      style: Theme.of(ui).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          )),
                  Text(
                    MaterialLocalizations.of(ui).formatFullDate(n),
                    style: Theme.of(ui)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: muted),
                  ),
                ],
              ),
            ),
            TextButton.icon(
              onPressed: cityPicker,
              icon: const Icon(Icons.edit_location_alt_outlined, size: 18),
              label: Text(tr('تغيير', 'Change')),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
          decoration: BoxDecoration(
            color: const Color(0xff102f29),
            image: DecorationImage(
              image: NetworkImage(
                next.index.isEven
                    ? 'https://commons.wikimedia.org/wiki/Special:FilePath/Muhamed_Ali_Mosque.jpg?width=1280'
                    : 'https://commons.wikimedia.org/wiki/Special:FilePath/Muhamedali.jpg?width=1280',
              ),
              fit: BoxFit.cover,
              colorFilter: ColorFilter.mode(
                const Color(0xff09251f).withValues(alpha: .76),
                BlendMode.darken,
              ),
              onError: (_, __) {},
            ),
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [
                const Color(0xff17483d).withValues(alpha: .62),
                const Color(0xff071d18).withValues(alpha: .94),
              ],
            ),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: gold.withValues(alpha: .65)),
            boxShadow: [
              BoxShadow(
                color: ink.withValues(alpha: .16),
                blurRadius: 22,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .10),
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.calendar_month_outlined,
                            color: gold, size: 16),
                        const SizedBox(width: 6),
                        Text(hijriLabel,
                            style: const TextStyle(
                                color: Colors.white, fontSize: 12)),
                      ],
                    ),
                  ),
                  const Icon(Icons.nights_stay_outlined,
                      color: gold, size: 25),
                ],
              ),
              const SizedBox(height: 22),
              Text(tr('الصلاة القادمة', 'UP NEXT'),
                  style: const TextStyle(
                      color: Color(0xffd9c99f),
                      fontSize: 12,
                      letterSpacing: 1.2,
                      fontWeight: FontWeight.w600)),
              const SizedBox(height: 5),
              Text(
                prayerName(next),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(tr('متبقي على الأذان', 'TIME REMAINING'),
                            style: const TextStyle(
                                color: Colors.white70, fontSize: 11)),
                        const SizedBox(height: 4),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            countdown,
                            style: const TextStyle(
                              color: gold,
                              fontSize: 32,
                              fontWeight: FontWeight.w700,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(tr('موعد الصلاة', 'PRAYER TIME'),
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 10)),
                      const SizedBox(height: 5),
                      Text(clock(target),
                          textDirection: TextDirection.ltr,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 21,
                              fontWeight: FontWeight.w700)),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(tr('مواقيت الصلاة', 'Prayer times'),
                style: Theme.of(ui).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    )),
            TextButton(
              onPressed: monthly,
              child: Text(tr('عرض الشهر', 'Monthly')),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final p in Salat.values)
              SizedBox(
                width: tileWidth,
                child: Card(
                  margin: EdgeInsets.zero,
                  elevation: p == next ? 1.5 : 0,
                  color: p == next
                      ? Theme.of(ui).colorScheme.secondaryContainer
                      : Theme.of(ui).colorScheme.surfaceContainerLow,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: BorderSide(
                      color: p == next
                          ? gold.withValues(alpha: .8)
                          : Theme.of(ui).dividerColor.withValues(alpha: .25),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 13, vertical: 14),
                    child: Row(
                      children: [
                        Icon(
                          p == next
                              ? Icons.notifications_active_outlined
                              : Icons.access_time_rounded,
                          size: 19,
                          color: p == next
                              ? Theme.of(ui).colorScheme.primary
                              : muted,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            prayerName(p),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontWeight: FontWeight.w600, fontSize: 13),
                          ),
                        ),
                        Text(
                          clock(today[p]!),
                          textDirection: TextDirection.ltr,
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: p == next
                                ? Theme.of(ui).colorScheme.primary
                                : null,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 24),
        DailyPrayerTracker(store: widget.store, ar: ar),
        const SizedBox(height: 12),
        DailyWirdCard(
          store: widget.store,
          ar: ar,
          onOpen: () => setState(() => tab = 1),
        ),
        const SizedBox(height: 18),
        Text(tr('مساحتك الإيمانية', 'Your daily worship'),
            style: Theme.of(ui).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                )),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _homeShortcut(
                icon: Icons.menu_book_rounded,
                title: tr('القرآن الكريم', 'Al-Quran'),
                subtitle: tr('تابع وردك', 'Continue reading'),
                onTap: () => setState(() => tab = 1),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _homeShortcut(
                icon: Icons.favorite_rounded,
                title: tr('الأذكار', 'Adhkar'),
                subtitle: tr('أذكار اليوم', 'Daily remembrance'),
                onTap: () => setState(() => tab = 2),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _homeShortcut(
          icon: Icons.explore_rounded,
          title: tr('اتجاه القبلة', 'Qibla direction'),
          subtitle: tr('اعرف اتجاه القبلة من موقعك', 'Find the Qibla direction'),
          onTap: () => setState(() => tab = 3),
          horizontal: true,
        ),
        const SizedBox(height: 14),
        OutlinedButton.icon(
          onPressed: settingsPage,
          icon: const Icon(Icons.notifications_active_outlined),
          label: Text(tr('إعدادات الصلاة والتنبيهات',
              'Prayer and notification settings')),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
        ),
      ],
    );
  }

  Widget _homeShortcut({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    bool horizontal = false,
  }) {
    final scheme = Theme.of(ui).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(19),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: .55)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(19),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Row(
            children: [
              Container(
                width: 43,
                height: 43,
                decoration: BoxDecoration(
                  color: scheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: scheme.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 3),
                    Text(subtitle,
                        style: Theme.of(ui).textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            )),
                  ],
                ),
              ),
              if (horizontal)
                Icon(Icons.arrow_forward_ios_rounded,
                    size: 15, color: scheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }

  Widget more() {
    Widget heading(String title, String subtitle) => Padding(
          padding: const EdgeInsets.fromLTRB(18, 22, 18, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(ui).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 3),
              Text(subtitle, style: Theme.of(ui).textTheme.bodySmall?.copyWith(color: Theme.of(ui).colorScheme.onSurfaceVariant)),
            ],
          ),
        );
    Widget group(List<Tool> tools) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.55,
            children: [
              for (final tool in tools)
                Card(
                  margin: EdgeInsets.zero,
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => navKey.currentState!.push(MaterialPageRoute(
                      builder: (_) => ToolsPage(
                        tool: tool,
                        ar: ar,
                        settings: s,
                        store: widget.store,
                        alerts: widget.alerts,
                        onSettingsChanged: save,
                      ),
                    )),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: Theme.of(ui)
                                      .colorScheme
                                      .primaryContainer,
                                  borderRadius: BorderRadius.circular(15),
                                ),
                                child: Icon(
                                  (const [
                                    Icons.touch_app_rounded,
                                    Icons.calendar_month_rounded,
                                    Icons.calculate_rounded,
                                    Icons.mosque_rounded,
                                    Icons.auto_stories_rounded,
                                    Icons.menu_book_rounded,
                                    Icons.nights_stay_rounded,
                                    Icons.checklist_rounded,
                                  ])[tool.index],
                                  color: Theme.of(ui).colorScheme.primary,
                                  size: 23,
                                ),
                              ),
                              const Spacer(),
                              Icon(
                                Icons.arrow_outward_rounded,
                                size: 18,
                                color: Theme.of(ui).colorScheme.onSurfaceVariant,
                              ),
                            ],
                          ),
                          const Spacer(),
                          Text(
                            toolTitle(tool, ar),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(ui).textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            tr('افتح القسم', 'Open section'),
                            style: Theme.of(ui).textTheme.labelSmall?.copyWith(
                                  color: Theme.of(ui)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: const LinearGradient(
                colors: [Color(0xff205448), Color(0xff102f29)],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
            ),
            child: Row(children: [
              const Icon(Icons.account_balance_outlined, color: Color(0xffe2c98e), size: 38),
              const SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('كل عباداتك في مكان واحد', 'Your worship, organized'), style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
                const SizedBox(height: 5),
                Text(tr('أدوات يومية مرتبة لتسهيل الوصول', 'Daily tools, organized for quick access'), style: const TextStyle(color: Colors.white70, fontSize: 12)),
              ])),
            ]),
          ),
        ),
        heading(tr('العبادات اليومية', 'Daily worship'), tr('تابع صلاتك ووردك وذكرك', 'Track prayer, reading and remembrance')),
        group([Tool.tracker, Tool.tasbih, Tool.ramadan, Tool.calendar]),
        heading(tr('العلم والمعرفة', 'Knowledge'), tr('محتوى وأدوات للمراجعة والتدبر', 'Reference tools for learning and reflection')),
        group([Tool.hadith, Tool.names]),
        heading(tr('خدمات ومساعدة', 'Places and utilities'), tr('ابحث عن مسجد واحسب زكاتك', 'Find a mosque and estimate zakat')),
        group([Tool.mosques, Tool.zakat]),
        heading(tr('الصلاة والضبط', 'Prayer and settings'), tr('تحكم في المواقيت والتنبيهات والموقع', 'Manage times, alerts and location')),
        Card(
          margin: const EdgeInsets.symmetric(horizontal: 14),
          child: Column(children: [
            ListTile(leading: const Icon(Icons.explore_outlined), title: Text(tr('اتجاه القبلة', 'Qibla direction')), trailing: const Icon(Icons.chevron_right), onTap: () => setState(() => tab = 3)),
            const Divider(height: 1),
            ListTile(leading: const Icon(Icons.notifications_active_outlined), title: Text(tr('مواقيت الصلاة والتنبيهات', 'Prayer times and alerts')), trailing: const Icon(Icons.chevron_right), onTap: settingsPage),
            const Divider(height: 1),
            ListTile(leading: const Icon(Icons.settings_outlined), title: Text(tr('الإعدادات العامة', 'General settings')), trailing: const Icon(Icons.chevron_right), onTap: settingsPage),
          ]),
        ),
          ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: Text(tr('الخصوصية والمصادر', 'Privacy and sources')),
            onTap: () => navKey.currentState!.push(MaterialPageRoute(
                builder: (_) => Scaffold(
                    appBar: AppBar(
                        title: Text(
                            tr('الخصوصية والمصادر', 'Privacy and sources'))),
                    body:
                        ListView(padding: const EdgeInsets.all(20), children: [
                      Text(tr(
                          'تُحفظ الإعدادات والتقدم والمفضلة والمدينة المختارة محليًا على جهازك. لا يتطلب التطبيق إنشاء حساب أو مزامنة سحابية. لا يُطلب موقعك الدقيق إلا عند اختيار «تحديد الموقع تلقائيًا»؛ ويمكنك اختيار المدينة يدويًا بدلًا من ذلك.',
                          'Settings, progress, favorites and your selected city are stored locally on your device. The app does not require an account or cloud sync. Precise location is requested only when you choose “Use current location”; you can select a city manually instead.')),
                      const SizedBox(height: 12),
                      Text(tr(
                          'يتصل التطبيق بالإنترنت عند البحث عن قراء أو بث التلاوات أو تنزيلها، وقد يحاول تنزيل صورة مسجد لإشعارات الصلاة على Android. قد لا تعمل هذه الوظائف دون اتصال. ملفات النسخ الاحتياطي بصيغة JSON غير مشفرة؛ احتفظ بها في مكان آمن.',
                          'The app uses the internet to search for reciters, stream or download recitations, and may download a mosque image for Android prayer notifications. These features may not work offline. Backup files are unencrypted JSON; keep them in a secure place.')),
                      const SizedBox(height: 16),
                      FutureBuilder<String>(
                          future: rootBundle
                              .loadString('assets/licenses/SOURCES.md'),
                          builder: (context, snapshot) => snapshot.hasData
                              ? Directionality(
                                  textDirection: TextDirection.ltr,
                                  child: SelectableText(snapshot.data!))
                              : Text(
                                  tr('جار تحميل المصادر', 'Loading sources'))),
                    ])))),
          ),
        ],
      );
  }
  Future<void> cityPicker() async {
    await showModalBottomSheet<void>(
      context: ui,
      isScrollControlled: true,
      builder: (ctx) {
        String query = '';
        return StatefulBuilder(
          builder: (ctx, update) {
            final matches = searchCityIndices(query);
            return SafeArea(
              child: SizedBox(
                height: MediaQuery.sizeOf(ctx).height * .78,
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                      child: TextField(
                        autofocus: false,
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.search),
                          hintText: tr('ابحث عن مدينة', 'Search city'),
                          border: const OutlineInputBorder(),
                          suffixIcon: query.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: tr('مسح البحث', 'Clear search'),
                                  onPressed: () => update(() => query = ''),
                                  icon: const Icon(Icons.clear)),
                        ),
                        onChanged: (value) => update(() => query = value),
                      ),
                    ),
                    ListTile(
                      leading: const Icon(Icons.my_location),
                      title: Text(tr('تحديد الموقع تلقائيًا', 'Use current location')),
                      onTap: () {
                        Navigator.pop(ctx);
                        locate();
                      },
                    ),
                    Expanded(
                      child: matches.isEmpty
                          ? Center(
                              child: Text(tr('لا توجد مدينة مطابقة', 'No matching city')))
                          : ListView(
                              children: [
                                for (final i in matches)
                                  ListTile(
                                    title: Text(ar ? cities[i].ar : cities[i].en),
                                    selected: s.cityIndex == i && s.customCity == null,
                                    onTap: () {
                                      s.cityIndex = i;
                                      s.customCity = null;
                                      Navigator.pop(ctx);
                                      save();
                                    },
                                  ),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> locate() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        message(
          tr(
            'فعّل خدمات الموقع أو اختر مدينة',
            'Enable location services or choose a city',
          ),
        );
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        message(
          tr(
            'لم تُمنح صلاحية الموقع. يمكنك اختيار المدينة يدويًا.',
            'Location denied. Choose a city manually.',
          ),
        );
        return;
      }
      final pos = await Geolocator.getCurrentPosition();
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.getLocation(zone);
      s.customCity = City(
        'موقعي',
        'My location',
        pos.latitude,
        pos.longitude,
        zone,
      );
      await save();
    } catch (_) {
      message(
        tr(
          'تعذر تحديد الموقع أو المنطقة الزمنية',
          'Could not determine location or time zone',
        ),
      );
    }
  }

  void monthly() {
    final n = now;
    showDialog<void>(
      context: ui,
      builder: (ctx) => AlertDialog(
        title: Text(tr('مواقيت الشهر', 'Monthly prayer times')),
        content: SizedBox(
          width: double.maxFinite,
          height: MediaQuery.sizeOf(ctx).height * .6,
          child: ListView(
            children: [
              for (int d = 1;
                  d <= DateUtils.getDaysInMonth(n.year, n.month);
                  d++)
                Builder(
                  builder: (_) {
                    final t = times(DateTime(n.year, n.month, d));
                    return ExpansionTile(
                      title: Text('$d/${n.month}'),
                      children: [
                        for (final p in Salat.values)
                          ListTile(
                            title: Text(prayerName(p)),
                            trailing: Text(clock(t[p]!)),
                          ),
                      ],
                    );
                  },
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(tr('إغلاق', 'Close')),
          ),
        ],
      ),
    );
  }

  Future<void> selectTimeZone() async {
    final zones = tz.timeZoneDatabase.locations.keys.toList()..sort();
    String query = '';
    final zone = await showDialog<String>(
      context: ui,
      builder: (ctx) => StatefulBuilder(
          builder: (ctx, update) => AlertDialog(
                title: Text(tr('المنطقة الزمنية', 'Time zone')),
                content: SizedBox(
                    width: 360,
                    height: 360,
                    child: Column(children: [
                      TextField(
                          decoration: InputDecoration(
                              hintText: tr('ابحث عن مدينة', 'Search city')),
                          onChanged: (v) =>
                              update(() => query = v.toLowerCase())),
                      Expanded(
                          child: ListView(children: [
                        for (final z in zones
                            .where((z) => z.toLowerCase().contains(query)))
                          ListTile(
                              title: Text(z),
                              selected: z == s.city.zone,
                              onTap: () => Navigator.pop(ctx, z)),
                      ])),
                    ])),
              )),
    );
    if (zone == null) return;
    final city = s.city;
    s.customCity = City(city.ar, city.en, city.lat, city.lon, zone);
    await save();
  }

  Future<void> enableAlert(Salat p, bool value, bool early) async {
    if (value) {
      final allowed = await widget.alerts.permission();
      if (!allowed) {
        message(
          tr(
            'اسمح بالإشعارات من إعدادات الجهاز',
            'Allow notifications in device settings',
          ),
        );
        return;
      }
      if (!early) {
        final exact = await widget.alerts.exactPermission();
        if (!exact) {
          message(
            tr(
              'قد تتأخر التنبيهات دون صلاحية المنبه الدقيق',
              'Alerts may be delayed without exact alarm permission',
            ),
          );
        }
      }
    }
    (early ? s.reminders : s.alerts)[p] = value;
    await save();
  }

  Future<void> voiceLibraryPage() async {
    await Navigator.of(ui).push(MaterialPageRoute<void>(
      builder: (routeContext) => StatefulBuilder(builder: (ctx, update) {
        Future<void> addVoice() async {
          final controller = TextEditingController();
          final name = await showDialog<String>(
              context: ctx,
              builder: (dialog) => AlertDialog(
                    title: Text(tr(
                        'اسم المؤذن أو التسجيل', 'Muezzin or recording name')),
                    content: TextField(controller: controller, autofocus: true),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(dialog),
                          child: Text(tr('إلغاء', 'Cancel'))),
                      TextButton(
                          onPressed: () =>
                              Navigator.pop(dialog, controller.text.trim()),
                          child: Text(tr('متابعة', 'Continue'))),
                    ],
                  ));
          controller.dispose();
          if (name == null || name.isEmpty) return;
          try {
            final v = await voiceLibrary.importVoice(name);
            if (v != null) {
              s.voices.add(v);
              await save();
            }
          } catch (_) {
            if (ctx.mounted) {
              message(tr(
                  'تعذر الاستيراد. على iOS اختر WAV بصيغة PCM أقل من 30 ثانية.',
                  'Import failed. On iOS choose a PCM WAV shorter than 30 seconds.'));
            }
          }
          if (ctx.mounted) update(() {});
        }

        Future<void> downloadStarter(String name, String fileName) async {
          if (s.voices.any((v) => v.name == name)) {
            message(tr('الصوت موجود بالفعل.', 'This sound is already added.'));
            return;
          }
          try {
            final voice = await voiceLibrary.downloadCommonsStarter(name, fileName);
            s.voices.add(voice);
            await save();
            if (ctx.mounted) {
              update(() {});
              message(tr('تم تنزيل الصوت وإضافته. اختره لكل صلاة من الإعدادات.',
                  'Sound downloaded. Select it for each prayer in Settings.'));
            }
          } catch (_) {
            message(tr('تعذر تنزيل الصوت. تحقق من الإنترنت وحاول مجددًا.',
                'Could not download the sound. Check your connection and retry.'));
          }
        }

        return Scaffold(
          appBar: AppBar(title: Text(tr('أصوات الأذان', 'Adhan sounds'))),
          body: ListView(children: [
            Padding(
                padding: const EdgeInsets.all(16),
                child: Text(tr(
                    'أضف تسجيلات تملك حق استخدامها. على iOS يلزم ملف WAV بصيغة PCM أقصر من 30 ثانية.',
                    'Add recordings you have permission to use. iOS requires a PCM WAV shorter than 30 seconds.'))),
            ListTile(
                leading: const Icon(Icons.add),
                title: Text(tr('إضافة تسجيل', 'Add recording')),
                onTap: addVoice),
            if (Platform.isAndroid) ...[
              const Divider(),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: Text(tr('مكتبة أذان بتراخيص واضحة', 'Adhan library with clear licenses'),
                    style: Theme.of(ctx).textTheme.titleSmall),
              ),
              ListTile(
                leading: const Icon(Icons.cloud_download_outlined),
                title: const Text('أذان قصير · 42 ثانية'),
                subtitle: const Text('Wikimedia Commons · CC0 1.0'),
                onTap: () => downloadStarter('أذان قصير (CC0)', 'Adhan.ogg'),
              ),
              ListTile(
                leading: const Icon(Icons.cloud_download_outlined),
                title: const Text('أذان جميل · 2:34 دقيقة'),
                subtitle: const Text('Wikimedia Commons · CC0 1.0'),
                onTap: () => downloadStarter('أذان جميل (CC0)', 'Beautiful_adhan.ogg'),
              ),
              ListTile(
                leading: const Icon(Icons.cloud_download_outlined),
                title: const Text('أذان بصوت عاقب عزيز · 1:27 دقيقة'),
                subtitle: const Text('Atcovi / Aaqib Azeez · Wikimedia Commons · CC0 1.0'),
                onTap: () => downloadStarter('أذان عاقب عزيز (CC0)', 'The_Adhan_-_Muslim_Call_to_Prayer_-_Aaqib_Azeez.mp3'),
              ),
              ListTile(
                leading: const Icon(Icons.cloud_download_outlined),
                title: const Text('أذان · 3:03 دقائق'),
                subtitle: const Text('Andrewler · Wikimedia Commons · CC BY-SA 4.0'),
                onTap: () => downloadStarter('أذان Andrewler (CC BY-SA 4.0)', 'Azan.ogg'),
              ),
            ],
            for (final v in s.voices)
              ListTile(
                title: Text(v.name),
                subtitle: v.source.isEmpty
                    ? null
                    : Text('${v.source} · ${v.license}'),
                leading: IconButton(
                    icon: const Icon(Icons.play_arrow),
                    onPressed: () async {
                      try {
                        await voiceLibrary.preview(v);
                      } catch (_) {
                        message(tr('تعذر تشغيل الملف', 'Could not play file'));
                      }
                    }),
                trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () async {
                      final yes = await showDialog<bool>(
                          context: ctx,
                          builder: (d) => AlertDialog(
                                title: Text(
                                    tr('حذف التسجيل؟', 'Delete recording?')),
                                actions: [
                                  TextButton(
                                      onPressed: () => Navigator.pop(d, false),
                                      child: Text(tr('إلغاء', 'Cancel'))),
                                  TextButton(
                                      onPressed: () => Navigator.pop(d, true),
                                      child: Text(tr('حذف', 'Delete'))),
                                ],
                              ));
                      if (yes != true) return;
                      for (final p in Salat.values) {
                        if (s.selectedVoices[p] == v.id) {
                          s.selectedVoices[p] = null;
                        }
                      }
                      s.voices.remove(v);
                      await save();
                      await voiceLibrary.remove(v);
                      if (ctx.mounted) update(() {});
                    }),
              ),
            ListTile(
                leading: const Icon(Icons.stop),
                title: Text(tr('إيقاف المعاينة', 'Stop preview')),
                onTap: voiceLibrary.stop),
          ]),
        );
      }),
    ));
    await voiceLibrary.stop();
  }


  Future<void> exportLocalBackup() async {
    try {
      final contents = await widget.store.exportBackup();
      final destination = await FilePicker.platform.saveFile(
        fileName: 'adhkari-backup.json',
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (destination == null) return;
      await File(destination).writeAsString(contents, flush: true);
      message(tr('تم حفظ النسخة الاحتياطية على جهازك.',
          'Backup saved on your device.'));
    } catch (_) {
      message(tr('تعذر حفظ النسخة الاحتياطية.',
          'Could not save the backup.'));
    }
  }

  Future<void> importLocalBackup() async {
    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
        withData: true,
      );
      if (picked == null) return;
      final file = picked.files.single;
      final bytes = file.bytes;
      if (bytes == null || bytes.length > 20 * 1024 * 1024) {
        throw const FormatException('Invalid backup size');
      }
      final contents = utf8.decode(bytes, allowMalformed: false);
      if (!mounted) return;
      final confirmed = await showDialog<bool>(
        context: ui,
        builder: (dialogContext) => AlertDialog(
          title: Text(tr('استبدال البيانات الحالية؟', 'Replace current data?')),
          content: Text(tr(
            'سيتم استبدال الإعدادات والتقدم والمفضلة الموجودة على هذا الجهاز بمحتويات النسخة الاحتياطية. لا يمكن التراجع عن هذه الخطوة.',
            'This will replace the settings, progress and favorites on this device with the backup contents. This cannot be undone.',
          )),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(tr('إلغاء', 'Cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(tr('استبدال البيانات', 'Replace data')),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
      await widget.store.importBackup(contents);
      s.load((await widget.store.read()).toJson());
      await save();
      if (mounted) {
        message(tr('تم استيراد النسخة الاحتياطية. راجع إعداداتك.',
            'Backup imported. Review your settings.'));
        setState(() {});
      }
    } on FormatException {
      message(tr('ملف النسخة الاحتياطية غير صالح أو غير مدعوم.',
          'The backup file is invalid or unsupported.'));
    } catch (_) {
      message(tr('تعذر استيراد النسخة الاحتياطية.',
          'Could not import the backup.'));
    }
  }

  void settingsPage() {
    Navigator.of(ui).push(
      MaterialPageRoute<void>(
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, update) {
            Future<void> changed() async {
              await save();
              if (ctx.mounted) update(() {});
            }

            Widget sectionTitle(String arabic, String english) => Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(4, 22, 4, 8),
                  child: Text(
                    tr(arabic, english),
                    style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: Theme.of(ctx).colorScheme.primary,
                        ),
                  ),
                );

            return Scaffold(
              appBar: AppBar(title: Text(tr('الإعدادات', 'Settings'))),
              body: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  sectionTitle('التخصيص', 'Personalization'),
                  ListTile(
                    title: Text(tr('اللغة', 'Language')),
                    trailing: DropdownButton<String>(
                      value: s.language,
                      items: const [
                        DropdownMenuItem(value: 'ar', child: Text('العربية')),
                        DropdownMenuItem(value: 'en', child: Text('English')),
                      ],
                      onChanged: (v) {
                        s.language = v!;
                        changed();
                      },
                    ),
                  ),
                  ListTile(
                    title: Text(tr('المظهر', 'Appearance')),
                    trailing: DropdownButton<String>(
                      value: s.theme,
                      items: [
                        for (final v in ['system', 'light', 'dark'])
                          DropdownMenuItem(
                            value: v,
                            child: Text(
                              v == 'system'
                                  ? tr('النظام', 'System')
                                  : v == 'light'
                                      ? tr('نهاري', 'Light')
                                      : tr('ليلي', 'Dark'),
                            ),
                          ),
                      ],
                      onChanged: (v) {
                        s.theme = v!;
                        changed();
                      },
                    ),
                  ),
                  sectionTitle('البيانات والنسخ الاحتياطي', 'Data and backup'),
                  ListTile(
                    leading: const Icon(Icons.backup_outlined),
                    title: Text(tr('تصدير نسخة احتياطية',
                        'Export local backup')),
                    subtitle: Text(tr(
                        'يحفظ الإعدادات والتقدم والمفضلة في ملف JSON عادي غير مشفر؛ لا تشاركه لأنه قد يحتوي على بياناتك.',
                        'Saves settings, progress and favorites as unencrypted JSON; keep the file private because it may contain your data.')),
                    onTap: exportLocalBackup,
                  ),
                  ListTile(
                    leading: const Icon(Icons.restore_outlined),
                    title: Text(tr('استيراد نسخة احتياطية',
                        'Import local backup')),
                    subtitle: Text(tr(
                        'تحقق من الملف قبل استبدال البيانات المحلية الحالية.',
                        'The file is validated before replacing current local data.')),
                    onTap: importLocalBackup,
                  ),
                  Text(tr('حجم الخط', 'Text size')),
                  Slider(
                    value: s.textScale,
                    min: 1,
                    max: 1.6,
                    divisions: 6,
                    onChanged: (v) {
                      s.textScale = v;
                      setState(() {});
                      update(() {});
                    },
                    onChangeEnd: (_) => changed(),
                  ),
                  sectionTitle('الموقع ومواقيت الصلاة', 'Location and prayer times'),
                  ListTile(
                    title: Text(tr('المدينة', 'City')),
                    subtitle: Text(cityName),
                    onTap: cityPicker,
                  ),
                  ListTile(
                    title: Text(tr('المنطقة الزمنية', 'Time zone')),
                    subtitle: Text(s.city.zone +
                        tr(' · يمكن تعديلها عند السفر',
                            ' · Adjust when travelling')),
                    onTap: () async {
                      await selectTimeZone();
                      if (ctx.mounted) update(() {});
                    },
                  ),
                  ListTile(
                    title: Text(tr('طريقة الحساب', 'Calculation method')),
                    trailing: DropdownButton<CalculationMethod>(
                      value: s.method,
                      items: [
                        for (final m in CalculationMethod.values.where(
                          (m) => m != CalculationMethod.other,
                        ))
                          DropdownMenuItem(
                              value: m,
                              child: Text(calculationMethodName(m, ar))),
                      ],
                      onChanged: (v) {
                        s.method = v!;
                        changed();
                      },
                    ),
                  ),
                  SwitchListTile(
                    title: Text(tr('المذهب الحنفي للعصر', 'Hanafi Asr')),
                    value: s.madhab == Madhab.hanafi,
                    onChanged: (v) {
                      s.madhab = v ? Madhab.hanafi : Madhab.shafi;
                      changed();
                    },
                  ),
                  ListTile(
                    title: Text(
                      tr('التنبيه المسبق بالدقائق', 'Reminder minutes before'),
                    ),
                    trailing: DropdownButton<int>(
                      value: s.advance,
                      items: [
                        for (final n in [5, 10, 15, 20, 30])
                          DropdownMenuItem(value: n, child: Text(n.toString())),
                      ],
                      onChanged: (v) {
                        s.advance = v!;
                        changed();
                      },
                    ),
                  ),
                  sectionTitle('الأذان والتنبيهات', 'Adhan and notifications'),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            Icon(Icons.volunteer_activism_rounded,
                                color: Theme.of(ctx).colorScheme.primary, size: 30),
                            const SizedBox(width: 12),
                            Expanded(child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(tr('صلِّ على محمد ﷺ', 'Send blessings upon Muhammad ﷺ'),
                                    style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                                Text(tr('ابدأ جلسة تذكير الآن، وتتوقف تلقائيًا بعد المدة.', 'Start a reminder session now; it stops automatically when time is up.')),
                              ],
                            )),
                            Icon(
                              s.salawatReminderEnabled &&
                                      (s.salawatSessionEndMillis ?? 0) >
                                          DateTime.now().millisecondsSinceEpoch
                                  ? Icons.notifications_active_rounded
                                  : Icons.notifications_off_outlined,
                              color: Theme.of(ctx).colorScheme.primary,
                            ),
                          ]),
                          const SizedBox(height: 16),
                          Text(tr('ذكّرني كل كام؟', 'How often should I be reminded?'),
                              style: Theme.of(ctx).textTheme.labelLarge),
                          const SizedBox(height: 8),
                          DropdownButtonFormField<int>(
                            value: s.salawatIntervalMinutes,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              border: OutlineInputBorder(),
                              prefixIcon: Icon(Icons.repeat_rounded),
                            ),
                            items: [
                              for (final minutes in [1, 2, 5, 10, 15])
                                DropdownMenuItem(
                                  value: minutes,
                                  child: Text(tr('كل $minutes دقيقة', 'Every $minutes minutes')),
                                ),
                            ],
                            onChanged: (value) async {
                              if (value == null) return;
                              s.salawatIntervalMinutes = value;
                              await changed();
                            },
                          ),
                          const SizedBox(height: 14),
                          Text(tr('الجلسة تستمر قد إيه؟', 'How long should the session last?'),
                              style: Theme.of(ctx).textTheme.labelLarge),
                          const SizedBox(height: 8),
                          DropdownButtonFormField<int>(
                            value: s.salawatRepeatMinutes,
                            isExpanded: true,
                            decoration: InputDecoration(
                              border: const OutlineInputBorder(),
                              prefixIcon: const Icon(Icons.hourglass_bottom_rounded),
                              helperText: tr(
                                'بعد انتهاء المدة، التذكيرات تتوقف تلقائيًا.',
                                'Reminders stop automatically when the duration ends.',
                              ),
                            ),
                            items: [
                              for (final minutes in [5, 10, 15, 20, 25, 30])
                                DropdownMenuItem(
                                  value: minutes,
                                  child: Text(tr('$minutes دقائق', '$minutes minutes')),
                                ),
                            ],
                            onChanged: (value) async {
                              if (value == null) return;
                              s.salawatRepeatMinutes = value;
                              await changed();
                            },
                          ),
                          const SizedBox(height: 12),
                          Text(tr('صيغة الإشعار', 'Notification wording'),
                              style: Theme.of(ctx).textTheme.labelLarge),
                          const SizedBox(height: 8),
                          DropdownButtonFormField<int>(
                            value: s.salawatPhraseIndex.clamp(0, salawatPhrasesAr.length - 1),
                            isExpanded: true,
                            decoration: const InputDecoration(border: OutlineInputBorder()),
                            items: [
                              for (var i = 0; i < salawatPhrasesAr.length; i++)
                                DropdownMenuItem(
                                  value: i,
                                  child: Text(ar ? salawatPhrasesAr[i] : salawatPhrasesEn[i],
                                      maxLines: 2, overflow: TextOverflow.ellipsis),
                                ),
                            ],
                            onChanged: (value) async {
                              if (value == null) return;
                              s.salawatPhraseIndex = value;
                              await changed();
                            },
                          ),
                          const SizedBox(height: 16),
                          if (s.salawatReminderEnabled &&
                              (s.salawatSessionEndMillis ?? 0) >
                                  DateTime.now().millisecondsSinceEpoch)
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton.icon(
                                onPressed: () async {
                                  s.salawatReminderEnabled = false;
                                  s.salawatSessionEndMillis = null;
                                  await changed();
                                  message(tr('تم إيقاف التذكير.', 'Reminder session stopped.'));
                                },
                                icon: const Icon(Icons.stop_circle_outlined),
                                label: Text(tr('إيقاف التذكير', 'Stop reminders')),
                              ),
                            )
                          else
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton.icon(
                                onPressed: () async {
                                  final allowed = await widget.alerts.permission();
                                  if (!allowed) {
                                    message(tr('اسمح بإشعارات التطبيق من إعدادات الجهاز أولًا', 'Allow app notifications in device settings first'));
                                    return;
                                  }
                                  await widget.alerts.exactPermission();
                                  s.salawatReminderEnabled = true;
                                  s.salawatSessionEndMillis =
                                      DateTime.now().add(Duration(minutes: s.salawatRepeatMinutes)).millisecondsSinceEpoch;
                                  await changed();
                                  message(tr('بدأت جلسة الصلاة على النبي ﷺ، وستتوقف تلقائيًا.', 'Salawat reminder session started and will stop automatically.'));
                                },
                                icon: const Icon(Icons.play_arrow_rounded),
                                label: Text(tr('ابدأ التذكير الآن', 'Start reminders now')),
                              ),
                            ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: () => widget.alerts.previewSalawat(s),
                            icon: const Icon(Icons.notifications_active_outlined),
                            label: Text(tr('جرّب الإشعار الآن', 'Preview notification')),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                          DropdownButtonFormField<int>(
                            value: s.salawatPhraseIndex.clamp(0, salawatPhrasesAr.length - 1),
                            isExpanded: true,
                            decoration: const InputDecoration(border: OutlineInputBorder()),
                            items: [
                              for (var i = 0; i < salawatPhrasesAr.length; i++)
                                DropdownMenuItem(
                                  value: i,
                                  child: Text(ar ? salawatPhrasesAr[i] : salawatPhrasesEn[i],
                                      maxLines: 2, overflow: TextOverflow.ellipsis),
                                ),
                            ],
                            onChanged: (value) async {
                              if (value == null) return;
                              s.salawatPhraseIndex = value;
                              await changed();
                            },
                          ),
                          const SizedBox(height: 10),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Theme.of(ctx).colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Text(
                              ar ? salawatPhrasesAr[s.salawatPhraseIndex.clamp(0, salawatPhrasesAr.length - 1)] : salawatPhrasesEn[s.salawatPhraseIndex.clamp(0, salawatPhrasesEn.length - 1)],
                              textAlign: TextAlign.center,
                              style: Theme.of(ctx).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                          const SizedBox(height: 10),
                          OutlinedButton.icon(
                            onPressed: () async {
                              final allowed = await widget.alerts.permission();
                              if (!allowed) {
                                message(tr('اسمح بإشعارات التطبيق أولًا لتجربة التنبيه', 'Allow app notifications first to preview the reminder'));
                                return;
                              }
                              try {
                                await widget.alerts.previewSalawat(s);
                                message(tr('تم إرسال إشعار تجريبي', 'Test notification sent'));
                              } catch (error) {
                                message(tr('تعذر عرض الإشعار: $error', 'Could not show notification: $error'));
                              }
                            },
                            icon: const Icon(Icons.notifications_active_outlined),
                            label: Text(tr('جرّب الإشعار الآن', 'Preview notification now')),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            tr('يظهر كتذكير إشعار يومي ويتبع التوقيت المحلي. لا ينطق بصوت بشري تلقائيًا.', 'Appears as a daily notification using local time. It does not speak aloud automatically.'),
                            style: Theme.of(ctx).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.library_music_outlined),
                    title:
                        Text(tr('مكتبة أصوات الأذان', 'Adhan sound library')),
                    onTap: () async {
                      await voiceLibraryPage();
                      if (ctx.mounted) update(() {});
                    },
                  ),
                  if (Platform.isAndroid)
                    ListTile(
                      leading: const Icon(Icons.battery_saver_outlined),
                      title: Text(tr('إعدادات توفير البطارية',
                          'Battery optimization settings')),
                      subtitle: Text(tr(
                          'قد تؤخر قيود البطارية التنبيهات. راجع إعدادات الجهاز عند الحاجة.',
                          'Battery restrictions may delay alerts. Review device settings if needed.')),
                      onTap: () async {
                        try {
                          await const MethodChannel('adhkari/device')
                              .invokeMethod<bool>('batterySettings');
                        } catch (_) {
                          message(tr(
                              'تعذر فتح الإعدادات', 'Could not open settings'));
                        }
                      },
                    ),
                  if (Platform.isIOS)
                    Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(tr(
                            'يحد iOS عدد الإشعارات المجدولة ومدة صوت الإشعار. افتح التطبيق دوريًا لتجديد الجدول.',
                            'iOS limits scheduled notifications and notification sound duration. Open the app periodically to refresh the schedule.'))),
                  sectionTitle('تخصيص كل صلاة', 'Per-prayer settings'),
                  for (final p in Salat.values) ...[
                    const Divider(),
                    Text(
                      prayerName(p),
                      style: Theme.of(ctx).textTheme.titleLarge,
                    ),
                    ListTile(
                      title: Text(tr('تعديل الدقائق', 'Minute adjustment')),
                      trailing: DropdownButton<int>(
                        value: s.offsets[p] ?? 0,
                        items: [
                          for (int n = -15; n <= 15; n++)
                            DropdownMenuItem(
                              value: n,
                              child: Text(n.toString()),
                            ),
                        ],
                        onChanged: (v) {
                          s.offsets[p] = v!;
                          changed();
                        },
                      ),
                    ),
                    ListTile(
                      title: Text(tr('المؤذن', 'Muezzin')),
                      trailing: DropdownButton<String>(
                        value: s.voices.any((v) => v.id == s.selectedVoices[p])
                            ? s.selectedVoices[p]!
                            : '',
                        items: [
                          DropdownMenuItem(
                              value: '',
                              child: Text(tr('صوت النظام', 'System sound'))),
                          for (final v in s.voices)
                            DropdownMenuItem(value: v.id, child: Text(v.name)),
                        ],
                        onChanged: (v) {
                          s.selectedVoices[p] = v == '' ? null : v;
                          changed();
                        },
                      ),
                    ),
                    SwitchListTile(
                      title: Text(tr('تنبيه الصلاة', 'Prayer alert')),
                      value: s.alerts[p]!,
                      onChanged: (v) async {
                        await enableAlert(p, v, false);
                        if (ctx.mounted) update(() {});
                      },
                    ),
                    SwitchListTile(
                      title: Text(tr('تنبيه مسبق', 'Advance reminder')),
                      value: s.reminders[p]!,
                      onChanged: (v) async {
                        await enableAlert(p, v, true);
                        if (ctx.mounted) update(() {});
                      },
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}


/// Optional private daily prayer log. It records only the user's own check-ins
/// on this device; it does not infer or verify whether a prayer was performed.
class DailyPrayerTracker extends StatefulWidget {
  final LocalStore store;
  final bool ar;
  const DailyPrayerTracker({super.key, required this.store, required this.ar});

  @override
  State<DailyPrayerTracker> createState() => _DailyPrayerTrackerState();
}

class _DailyPrayerTrackerState extends State<DailyPrayerTracker> {
  Map<String, bool> completed = {};
  bool loading = true;
  late final String dateKey = _dateKey(DateTime.now());

  String _dateKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final raw = await widget.store.readSection('dailyPrayerLog') ??
          await widget.store.readSection('prayerTracker');
      if (raw != null) {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        final today = decoded[dateKey];
        if (today is List) {
          completed = {
            for (final key in ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'])
              key: today.whereType<String>().contains(key),
          };
        } else if (today is Map) {
          // Migrate the short-lived boolean-map format introduced in the first
          // home-screen tracker build.
          completed = {
            for (final entry in today.entries)
              if (entry.key is String && entry.value is bool)
                entry.key as String: entry.value as bool,
          };
        }
      }
    } catch (_) {
      // A damaged optional log must never prevent the home screen from opening.
      completed = {};
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _toggle(String key, bool value) async {
    setState(() => completed[key] = value);
    try {
      final raw = await widget.store.readSection('dailyPrayerLog') ??
          await widget.store.readSection('prayerTracker');
      final all = raw == null
          ? <String, dynamic>{}
          : Map<String, dynamic>.from(jsonDecode(raw) as Map);
      all[dateKey] = completed.entries
          .where((entry) => entry.value)
          .map((entry) => entry.key)
          .toList();
      // Keep a compact rolling history rather than growing forever.
      final cutoff = DateTime.now().subtract(const Duration(days: 90));
      all.removeWhere((day, _) {
        final parsed = DateTime.tryParse(day);
        return parsed == null || parsed.isBefore(cutoff);
      });
      await widget.store.writeSection('dailyPrayerLog', jsonEncode(all));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(widget.ar
            ? 'تعذر حفظ السجل. حاول مرة أخرى.'
            : 'Could not save the log. Please try again.'),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final ar = widget.ar;
    final names = ar
        ? const ['الفجر', 'الظهر', 'العصر', 'المغرب', 'العشاء']
        : const ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'];
    const keys = ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'];
    final count = keys.where((key) => completed[key] == true).length;
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: .55)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.checklist_rounded, color: scheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    ar ? 'متابعة صلوات اليوم' : 'Today’s prayer log',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ),
                Text('$count/5',
                    style: TextStyle(
                        color: scheme.primary, fontWeight: FontWeight.w800)),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              ar
                  ? 'سجل اختياري خاص بك — يُحفظ على جهازك فقط'
                  : 'An optional private check-in, saved only on this device',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
            if (loading)
              const Padding(
                padding: EdgeInsets.all(12),
                child: LinearProgressIndicator(),
              )
            else ...[
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: count / 5,
                  minHeight: 6,
                  backgroundColor: scheme.surfaceContainerHighest,
                ),
              ),
              const SizedBox(height: 6),
              for (int i = 0; i < keys.length; i++)
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(names[i]),
                  value: completed[keys[i]] ?? false,
                  onChanged: (value) => _toggle(keys[i], value ?? false),
                ),
            ],
          ],
        ),
      ),
    );
  }
}


/// Shows the user's saved Quran position and today's page activity.
class DailyWirdCard extends StatefulWidget {
  final LocalStore store;
  final bool ar;
  final VoidCallback onOpen;
  const DailyWirdCard({
    super.key,
    required this.store,
    required this.ar,
    required this.onOpen,
  });

  @override
  State<DailyWirdCard> createState() => _DailyWirdCardState();
}

class _DailyWirdCardState extends State<DailyWirdCard> {
  int lastPage = 1;
  int pagesRead = 0;
  Set<int> pagesReadToday = {};
  int? planFirst;
  int? planLast;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final raw = await widget.store.readSection('quran');
      if (raw != null) {
        final data = jsonDecode(raw) as Map<String, dynamic>;
        lastPage = (data['lastPage'] as int? ?? 1).clamp(1, 604);
        final today = dayKey(DateTime.now());
        final pages = data['readPages'];
        if (pages is Map) {
          final values = pages[today];
          if (values is List) {
            pagesReadToday = values.whereType<int>().toSet();
            pagesRead = pagesReadToday.length;
          }
        }
        final startText = data['planStart'] as String?;
        final days = data['planDays'] as int? ?? 30;
        if (startText != null && days > 0) {
          final start = DateTime.tryParse(startText);
          if (start != null) {
            final now = DateTime.now();
            final elapsed = DateTime.utc(now.year, now.month, now.day)
                .difference(DateTime.utc(start.year, start.month, start.day))
                .inDays;
            if (elapsed >= 0 && elapsed < days) {
              planFirst = (604 * elapsed / days).floor() + 1;
              planLast = (604 * (elapsed + 1) / days).floor();
            }
          }
        }
      }
    } catch (_) {
      // Keep the home screen usable if optional progress data is malformed.
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final ar = widget.ar;
    final scheme = Theme.of(context).colorScheme;
    final hasPlan = planFirst != null && planLast != null;
    final target = hasPlan ? planLast! - planFirst! + 1 : 0;
    final plannedPagesRead = hasPlan
        ? pagesReadToday.where((page) => page >= planFirst! && page <= planLast!).length
        : 0;
    final progress = hasPlan && target > 0
        ? (plannedPagesRead / target).clamp(0.0, 1.0).toDouble()
        : 0.0;
    return Card(
      margin: EdgeInsets.zero,
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: .55)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: widget.onOpen,
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Icon(Icons.menu_book_rounded, color: scheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    ar ? 'وردك القرآني' : 'Your Quran reading',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ),
                const Icon(Icons.chevron_right),
              ]),
              const SizedBox(height: 6),
              if (loading)
                const LinearProgressIndicator()
              else ...[
                Text(
                  ar
                      ? 'آخر موضع: الصفحة $lastPage'
                      : 'Last position: page $lastPage',
                ),
                Text(
                  ar
                      ? 'صفحات قرأتها اليوم: $pagesRead'
                      : 'Pages read today: $pagesRead',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (hasPlan) ...[
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(ar
                          ? 'ورد الختمة اليوم: $planFirst – $planLast'
                          : 'Today’s plan: $planFirst – $planLast'),
                      Text('$plannedPagesRead/$target'),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 6,
                    ),
                  ),
                ] else
                  Text(
                    ar
                        ? 'ابدأ خطة ختمة وحدد المدة من قسم القرآن.'
                        : 'Set a Quran completion plan in the Quran section.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
              ],
              const SizedBox(height: 8),
              Align(
                alignment:
                    AlignmentDirectional.centerStart,
                child: Text(
                  ar ? 'افتح المصحف' : 'Open Quran',
                  style: TextStyle(
                    color: scheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
