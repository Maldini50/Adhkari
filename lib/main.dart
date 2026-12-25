import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:adhan/adhan.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'package:geolocator/geolocator.dart';
import 'package:flutter_timezone/flutter_timezone.dart';

import 'prayer.dart';
import 'store.dart';
import 'alerts.dart';
import 'voices.dart';
import 'quran_screen.dart';
import 'azkar.dart';
import 'tools.dart';
import 'calendar.dart';
import 'prayer_widget.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  tzdata.initializeTimeZones();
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

  Future<void> refreshAlerts() async {
    try {
      await publishPrayerWidget(s);
    } catch (_) {
      // Widget support may be unavailable on the current platform.
    }
    try {
      await widget.alerts.schedule(s);
    } catch (_) {
      /* permissions may have changed */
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
    const green = Color(0xff123d32), gold = Color(0xffc5a55a);
    ThemeData theme(Brightness b) => ThemeData(
          useMaterial3: true,
          fontFamily: 'NotoSansArabic',
          colorScheme: ColorScheme.fromSeed(
            seedColor: green,
            brightness: b,
            secondary: gold,
            surface: b == Brightness.light
                ? const Color(0xfff7f5ee)
                : const Color(0xff14231f),
          ),
          cardTheme:
              const CardThemeData(margin: EdgeInsets.symmetric(vertical: 5)),
        );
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
                    if (tab == 0)
                      IconButton(
                        tooltip: tr('الإعدادات', 'Settings'),
                        onPressed: settingsPage,
                        icon: const Icon(Icons.tune),
                      ),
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
                bottomNavigationBar: NavigationBar(
                  selectedIndex: tab,
                  onDestinationSelected: (i) => setState(() => tab = i),
                  destinations: [
                    for (int i = 0; i < 5; i++)
                      NavigationDestination(
                          icon: Icon(icons[i]), label: labels[i]),
                  ],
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
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            const Icon(Icons.location_on_outlined),
            const SizedBox(width: 8),
            Expanded(
              child: Text(cityName, style: Theme.of(ui).textTheme.titleLarge),
            ),
            TextButton(
              onPressed: cityPicker,
              child: Text(tr('تغيير', 'Change')),
            ),
          ],
        ),
        Text(MaterialLocalizations.of(ui).formatFullDate(n)),
        Text(() {
          final h = HijriDate.fromGregorian(n, adjustment: s.hijriAdjustment);
          return '${h.day} ${(ar ? hijriMonthsAr : hijriMonthsEn)[h.month - 1]} ${h.year}';
        }()),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: const Color(0xff123d32),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xffc5a55a), width: 1.5),
          ),
          child: Column(
            children: [
              const Icon(Icons.access_time, color: Color(0xffc5a55a), size: 32),
              const SizedBox(height: 8),
              Text(
                tr('الصلاة القادمة', 'Next prayer'),
                style: const TextStyle(color: Color(0xfff2efe6)),
              ),
              Text(
                prayerName(next),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  countdown,
                  style: const TextStyle(
                    color: Color(0xffc5a55a),
                    fontSize: 34,
                    fontFeatures: [],
                  ),
                ),
              ),
              Text(
                clock(target),
                style: const TextStyle(color: Colors.white70),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Text(
          tr('مواقيت اليوم', 'Today’s prayers'),
          style: Theme.of(ui).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        for (final p in Salat.values)
          Card(
            child: ListTile(
              leading: Icon(
                p == next
                    ? Icons.notifications_active_outlined
                    : Icons.access_time,
              ),
              title: Text(prayerName(p)),
              trailing: Text(
                clock(today[p]!),
                textDirection: TextDirection.ltr,
              ),
              selected: p == next,
            ),
          ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: monthly,
          icon: const Icon(Icons.calendar_month),
          label: Text(tr('جدول الشهر', 'Monthly timetable')),
        ),
        OutlinedButton.icon(
          onPressed: settingsPage,
          icon: const Icon(Icons.notifications_outlined),
          label: Text(
            tr('إعدادات المواقيت والتنبيهات', 'Prayer and alert settings'),
          ),
        ),
      ],
    );
  }

  Widget more() => ListView(
        children: [
          for (final tool in Tool.values)
            ListTile(
              leading: Icon((const [
                Icons.touch_app_outlined,
                Icons.calendar_month_outlined,
                Icons.calculate_outlined,
                Icons.location_on_outlined,
                Icons.auto_stories_outlined,
                Icons.format_list_numbered,
                Icons.nights_stay_outlined,
                Icons.checklist,
              ])[tool.index]),
              title: Text(toolTitle(tool, ar)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => navKey.currentState!.push(MaterialPageRoute(
                builder: (_) => ToolsPage(
                    tool: tool,
                    ar: ar,
                    settings: s,
                    store: widget.store,
                    alerts: widget.alerts,
                    onSettingsChanged: save),
              )),
            ),
          ListTile(
            leading: const Icon(Icons.settings),
            title: Text(tr('الإعدادات', 'Settings')),
            onTap: settingsPage,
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
                          'تُحفظ إعداداتك وموقعك وتقدمك على جهازك. تُستخدم الشبكة عند طلب تنزيل تلاوة من مصدر تضيفه.',
                          'Settings, location and progress stay on your device. Network access is used when you request a download from a source you add.')),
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
  Future<void> cityPicker() async {
    await showModalBottomSheet<void>(
      context: ui,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(ctx).height * .7,
          child: ListView(
            children: [
              ListTile(
                leading: const Icon(Icons.my_location),
                title: Text(
                  tr('تحديد الموقع تلقائيًا', 'Use current location'),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  locate();
                },
              ),
              for (int i = 0; i < cities.length; i++)
                ListTile(
                  title: Text(ar ? cities[i].ar : cities[i].en),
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
      ),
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
            for (final v in s.voices)
              ListTile(
                title: Text(v.name),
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

  void settingsPage() {
    Navigator.of(ui).push(
      MaterialPageRoute<void>(
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, update) {
            Future<void> changed() async {
              await save();
              if (ctx.mounted) update(() {});
            }

            return Scaffold(
              appBar: AppBar(title: Text(tr('الإعدادات', 'Settings'))),
              body: ListView(
                padding: const EdgeInsets.all(16),
                children: [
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
