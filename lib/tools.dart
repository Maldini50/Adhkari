import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:adhan/adhan.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:geolocator/geolocator.dart';
import 'package:timezone/timezone.dart' as tz;
import 'alerts.dart';
import 'calendar.dart';
import 'prayer.dart';
import 'quran.dart' show dayKey, searchArabic;
import 'store.dart';
import 'tools_maps.dart';

enum Tool { tasbih, calendar, zakat, mosques, hadith, names, ramadan, tracker }

String toolTitle(Tool t, bool ar) => (switch (t) {
      Tool.tasbih => ['السبحة الإلكترونية', 'Digital counter'],
      Tool.calendar => ['التقويم الهجري', 'Hijri calendar'],
      Tool.zakat => ['حاسبة الزكاة', 'Zakat calculator'],
      Tool.mosques => ['المساجد القريبة', 'Nearby mosques'],
      Tool.hadith => ['الأحاديث', 'Hadith collections'],
      Tool.names => ['أسماء الله الحسنى', 'Names of Allah'],
      Tool.ramadan => ['وضع رمضان', 'Ramadan mode'],
      Tool.tracker => ['متتبع الصلاة والورد', 'Prayer and reading tracker'],
    })[ar ? 0 : 1];

class QiblaView extends StatefulWidget {
  final Settings settings;
  final bool ar;
  const QiblaView({super.key, required this.settings, required this.ar});
  @override
  State<QiblaView> createState() => _QiblaViewState();
}

class _QiblaViewState extends State<QiblaView> {
  double? declination;
  StreamSubscription<Position>? locationSubscription;
  @override
  void initState() {
    super.initState();
    loadDeclination();
  }

  @override
  void didUpdateWidget(covariant QiblaView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.settings.city != widget.settings.city) loadDeclination();
  }

  Future<void> loadDeclination() async {
    if (!Platform.isAndroid) {
      declination = 0;
      return;
    }
    final city = widget.settings.city;
    try {
      final value = await const MethodChannel('adhkari/compass')
          .invokeMethod<double>(
              'declination', {'lat': city.lat, 'lon': city.lon});
      if (mounted) setState(() => declination = value);
    } catch (_) {
      if (mounted) setState(() => declination = null);
    }
  }

  Future<void> enableTrueNorth() async {
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return;
      }
      locationSubscription ??= Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.low, distanceFilter: 1000),
      ).listen((_) {}, onError: (Object _) {
        locationSubscription?.cancel();
        locationSubscription = null;
      });
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) setState(() {});
    }
  }

  @override
  void dispose() {
    locationSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final city = widget.settings.city;
    final ar = widget.ar;
    final bearing = Qibla(Coordinates(city.lat, city.lon)).direction;
    String tr(String a, String e) => ar ? a : e;
    return StreamBuilder<CompassEvent>(
        stream: FlutterCompass.events,
        builder: (context, snapshot) {
          final raw = snapshot.data?.heading;
          final heading = raw == null || raw < 0 || declination == null
              ? null
              : (raw + declination! + 360) % 360;
          final angle = (bearing - (heading ?? 0) + 360) % 360;
          return ListView(padding: const EdgeInsets.all(24), children: [
            const SizedBox(height: 24),
            Center(
                child: Container(
                    width: 220,
                    height: 220,
                    decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                            color: const Color(0xffc5a55a), width: 3)),
                    child: Center(
                        child: Transform.rotate(
                            angle: angle * math.pi / 180,
                            child: const Icon(Icons.navigation,
                                size: 96, color: Color(0xff28745a)))))),
            const SizedBox(height: 24),
            Center(
                child: Text(
                    tr('اتجاه القبلة من الشمال', 'Qibla bearing from north'))),
            Center(
                child: Text('${bearing.toStringAsFixed(1)}°',
                    style: Theme.of(context).textTheme.headlineMedium)),
            Center(child: Text(ar ? city.ar : city.en)),
            const SizedBox(height: 16),
            Text(heading == null
                ? tr(
                    'البوصلة غير متاحة حاليًا. استخدم زاوية الاتجاه الموضحة أعلاه.',
                    'Compass unavailable. Use the bearing shown above.')
                : tr('حرّك الجهاز حتى يشير السهم إلى أعلى الشاشة.',
                    'Turn the device until the arrow points to the top of the screen.')),
            if (Platform.isIOS &&
                heading == null &&
                locationSubscription == null)
              OutlinedButton(
                  onPressed: enableTrueNorth,
                  child: Text(tr('تفعيل الشمال الحقيقي باستخدام الموقع',
                      'Enable true north using location'))),
            if (Platform.isIOS && heading == null)
              Text(tr(
                  'يحتاج iOS إلى صلاحية الموقع لحساب الشمال الحقيقي. يتوقف استخدام الموقع عند مغادرة البوصلة.',
                  'iOS needs location permission for true north. Location updates stop when you leave the compass.')),
            Text(tr(
                'للمعايرة، حرّك الجهاز على شكل رقم 8 وأبعده عن المعادن والمغناطيس.',
                'Calibrate by moving the device in a figure eight away from metal and magnets.')),
            Text(tr('قد تتأثر الدقة بالمجال المغناطيسي للجهاز ومحيطه.',
                'Magnetic interference can affect accuracy.')),
          ]);
        });
  }
}

class ToolsPage extends StatefulWidget {
  final Tool tool;
  final bool ar;
  final Settings settings;
  final LocalStore store;
  final Alerts alerts;
  final Future<void> Function() onSettingsChanged;
  const ToolsPage(
      {super.key,
      required this.tool,
      required this.ar,
      required this.settings,
      required this.store,
      required this.alerts,
      required this.onSettingsChanged});
  @override
  State<ToolsPage> createState() => _ToolsPageState();
}

class _ToolsPageState extends State<ToolsPage> {
  String tr(String a, String e) => widget.ar ? a : e;
  Settings get s => widget.settings;
  late DateTime selectedDate = DateTime.now();
  int count = 0, target = 33;
  bool ready = false, year = false;
  Map<String, dynamic> tracker = {};
  int readPages = 0;
  String book = 'nawawi', query = '';
  late final Future<dynamic> content = loadContent();
  final wealth = TextEditingController(),
      debts = TextEditingController(),
      gold = TextEditingController();
  ZakatEstimate? estimate;
  Timer? ticker;
  @override
  void initState() {
    super.initState();
    if (widget.tool == Tool.ramadan) {
      ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    }
    if (widget.tool == Tool.tasbih || widget.tool == Tool.tracker) {
      loadProgress();
    }
  }

  @override
  void dispose() {
    ticker?.cancel();
    wealth.dispose();
    debts.dispose();
    gold.dispose();
    super.dispose();
  }

  Future<dynamic> loadContent() async {
    if (widget.tool == Tool.hadith || widget.tool == Tool.names) {
      final file = widget.tool == Tool.hadith ? 'hadith' : 'names';
      return jsonDecode(await rootBundle.loadString('assets/tools/$file.json'));
    }
    return null;
  }

  Future<void> loadProgress() async {
    if (widget.tool == Tool.tasbih) {
      final raw = await widget.store.readSection('tasbih');
      if (raw != null) {
        final j = jsonDecode(raw) as Map;
        count = j['count'] ?? 0;
        target = j['target'] ?? 33;
      }
    } else {
      final raw = await widget.store.readSection('prayerTracker');
      if (raw != null) {
        tracker = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      }
      final q = await widget.store.readSection('quran');
      if (q != null) {
        final j = jsonDecode(q) as Map;
        readPages =
            (j['readPages']?[dayKey(DateTime.now())] as List? ?? []).length;
      }
    }
    if (mounted) setState(() => ready = true);
  }

  Future<void> saveCount() => widget.store
      .writeSection('tasbih', jsonEncode({'count': count, 'target': target}));
  Future<void> togglePrayer(Salat p) async {
    final key = dayKey(DateTime.now());
    final values = Set<String>.from(tracker[key] ?? []);
    if (!values.remove(p.name)) values.add(p.name);
    tracker[key] = values.toList();
    setState(() {});
    await widget.store.writeSection('prayerTracker', jsonEncode(tracker));
  }

  @override
  Widget build(BuildContext context) {
    if (widget.tool == Tool.mosques) {
      return MosqueMap(settings: s, store: widget.store, ar: widget.ar);
    }
    return Scaffold(
        appBar: AppBar(title: Text(toolTitle(widget.tool, widget.ar))),
        body: switch (widget.tool) {
          Tool.tasbih =>
            ready ? tasbih() : const Center(child: CircularProgressIndicator()),
          Tool.calendar => calendar(),
          Tool.zakat => zakat(),
          Tool.hadith || Tool.names => FutureBuilder<dynamic>(
              future: content,
              builder: (context, snap) {
                if (snap.hasError) {
                  return Center(
                      child:
                          Text(tr('تعذر تحميل المصدر', 'Source unavailable')));
                }
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                return widget.tool == Tool.hadith
                    ? hadith(snap.data as List)
                    : names(snap.data as List);
              }),
          Tool.ramadan => ramadan(),
          Tool.tracker => ready
              ? tracking()
              : const Center(child: CircularProgressIndicator()),
          Tool.mosques => const SizedBox.shrink(),
        });
  }

  Widget tasbih() => ListView(padding: const EdgeInsets.all(24), children: [
        const SizedBox(height: 24),
        Center(
            child: Text('$count',
                style: Theme.of(context).textTheme.displayLarge)),
        LinearProgressIndicator(value: (count % target) / target),
        Center(
            child: Text(
                '${tr('الدورات المكتملة', 'Completed cycles')} ${count ~/ target}')),
        const SizedBox(height: 20),
        FilledButton.icon(
            onPressed: () {
              setState(() => count++);
              saveCount();
            },
            icon: const Icon(Icons.touch_app),
            label: Text(tr('عدّ', 'Count'))),
        Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
          for (final n in [33, 99, 100])
            ChoiceChip(
                label: Text('$n'),
                selected: target == n,
                onSelected: (_) {
                  setState(() {
                    target = n;
                    count = 0;
                  });
                  saveCount();
                }),
        ]),
        TextButton(
            onPressed: () {
              setState(() => count = 0);
              saveCount();
            },
            child: Text(tr('إعادة العد', 'Reset counter'))),
      ]);

  static const occasions = <(int, int), List<String>>{
    (1, 1): ['رأس السنة الهجرية', 'Islamic New Year'],
    (1, 10): ['عاشوراء', 'Ashura'],
    (9, 1): ['بداية رمضان المتوقعة', 'Expected start of Ramadan'],
    (10, 1): ['عيد الفطر المتوقع', 'Expected Eid al-Fitr'],
    (12, 9): ['يوم عرفة المتوقع', 'Expected day of Arafah'],
    (12, 10): ['عيد الأضحى المتوقع', 'Expected Eid al-Adha'],
  };
  HijriDate hijri(DateTime d) =>
      HijriDate.fromGregorian(d, adjustment: s.hijriAdjustment);
  Widget calendar() {
    final h = hijri(selectedDate);
    final first = DateTime(selectedDate.year, selectedDate.month, 1);
    final days = DateTime(first.year, first.month + 1, 0).day;
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text(
          '${h.day} ${(widget.ar ? hijriMonthsAr : hijriMonthsEn)[h.month - 1]} ${h.year}',
          style: Theme.of(context).textTheme.headlineSmall),
      Text(tr('التقويم الحسابي قابل للضبط حسب الرؤية المحلية.',
          'The civil calendar can be adjusted for local observation.')),
      Row(children: [
        Expanded(child: Text(tr('ضبط اليوم', 'Day adjustment'))),
        DropdownButton<int>(
            value: s.hijriAdjustment,
            items: [
              for (int i = -2; i <= 2; i++)
                DropdownMenuItem(value: i, child: Text('$i'))
            ],
            onChanged: (v) {
              setState(() => s.hijriAdjustment = v!);
              widget.onSettingsChanged();
            }),
      ]),
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        IconButton(
            onPressed: () => setState(
                () => selectedDate = DateTime(first.year, first.month - 1, 1)),
            icon: const Icon(Icons.chevron_left)),
        Text(MaterialLocalizations.of(context).formatMonthYear(first)),
        IconButton(
            onPressed: () => setState(
                () => selectedDate = DateTime(first.year, first.month + 1, 1)),
            icon: const Icon(Icons.chevron_right)),
      ]),
      for (int i = 1; i <= days; i++)
        Builder(builder: (context) {
          final d = DateTime(first.year, first.month, i);
          final hd = hijri(d);
          final event = occasions[(hd.month, hd.day)];
          return ListTile(
              dense: true,
              selected: i == selectedDate.day,
              title: Text(
                  '$i · ${hd.day} ${(widget.ar ? hijriMonthsAr : hijriMonthsEn)[hd.month - 1]}'),
              subtitle: event == null ? null : Text(event[widget.ar ? 0 : 1]),
              onTap: () => setState(() => selectedDate = d));
        }),
    ]);
  }

  Widget zakat() {
    double? number(TextEditingController c) =>
        double.tryParse(c.text.trim().replaceAll(',', '.'));
    Widget field(TextEditingController c, String label) => TextField(
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: label));
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text(tr('تقدير زكاة المال المدخر', 'Savings zakat estimate'),
          style: Theme.of(context).textTheme.titleLarge),
      field(wealth, tr('إجمالي المال الخاضع للزكاة', 'Eligible wealth')),
      field(debts, tr('الخصومات التي تعتمدها', 'Applicable deductions')),
      field(
          gold,
          tr('سعر غرام الذهب عيار 21 بعملتك',
              'Price per gram of 21k gold in your currency')),
      CheckboxListTile(
          value: year,
          onChanged: (v) => setState(() => year = v ?? false),
          title: Text(tr('حال الحول القمري', 'A lunar year has passed'))),
      FilledButton(
          onPressed: () {
            final w = number(wealth),
                d = number(debts) ?? (debts.text.trim().isEmpty ? 0.0 : null),
                g = number(gold);
            if (w == null ||
                d == null ||
                g == null ||
                !w.isFinite ||
                !d.isFinite ||
                !g.isFinite ||
                w < 0 ||
                d < 0 ||
                g <= 0) {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content:
                      Text(tr('أدخل قيمًا صحيحة', 'Enter valid amounts'))));
              return;
            }
            setState(() => estimate = ZakatEstimate(w, d, g, year));
          },
          child: Text(tr('احسب', 'Calculate'))),
      if (estimate != null) ...[
        Text(
            '${tr('النصاب', 'Threshold')} ${estimate!.threshold.toStringAsFixed(2)}'),
        Text(
            '${tr('صافي المال', 'Net wealth')} ${estimate!.net.toStringAsFixed(2)}'),
        Text(
            '${tr('التقدير', 'Estimate')} ${estimate!.amount.toStringAsFixed(2)}',
            style: Theme.of(context).textTheme.headlineSmall),
      ],
      Text(tr(
          'وفق تقدير 85 غرامًا ونسبة 2.5٪ للحول القمري. راجع جهة إفتاء في تفاصيل الأموال والديون.',
          'Uses an 85 g threshold and 2.5% per lunar year. Consult a scholar on eligible assets and debts.')),
      const SelectableText(
          'Egyptian Dar al-Ifta · https://www.dar-alifta.org/en/fatwa/details/4585/'),
    ]);
  }

  Widget hadith(List data) {
    final items = data.where((v) =>
        v['book'] == book &&
        (query.isEmpty ||
            searchArabic(v['text'] as String).contains(searchArabic(query))));
    return ListView(padding: const EdgeInsets.all(16), children: [
      DropdownButton<String>(
          isExpanded: true,
          value: book,
          items: [
            for (final b in ['nawawi', 'bukhari', 'muslim'])
              DropdownMenuItem(
                  value: b,
                  child: Text(switch (b) {
                    'nawawi' => tr('الأربعون النووية', 'Nawawi’s Forty'),
                    'bukhari' =>
                      tr('مختارات من صحيح البخاري', 'Selections from Bukhari'),
                    _ => tr('مختارات من صحيح مسلم', 'Selections from Muslim'),
                  })),
          ],
          onChanged: (v) => setState(() {
                book = v!;
                query = '';
              })),
      TextField(
          key: ValueKey(book),
          decoration: InputDecoration(
              hintText: tr('بحث في النص', 'Search Arabic text')),
          onChanged: (v) => setState(() => query = v)),
      for (final h in items)
        Card(
            child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${tr('حديث', 'Hadith')} ${h['number']}',
                          style: Theme.of(context).textTheme.titleMedium),
                      Directionality(
                          textDirection: TextDirection.rtl,
                          child: SelectableText(h['text'] as String)),
                      Text(switch (book) {
                        'nawawi' => tr('المصدر: الأربعون النووية',
                            'Source: al-Nawawi’s Forty'),
                        'bukhari' => tr(
                            'المصدر: صحيح البخاري', 'Source: Sahih al-Bukhari'),
                        _ => tr('المصدر: صحيح مسلم', 'Source: Sahih Muslim'),
                      }),
                    ]))),
    ]);
  }

  Widget names(List data) =>
      ListView(padding: const EdgeInsets.all(16), children: [
        Text(tr(
            'القائمة وفق وزارة الأوقاف المصرية. تختلف قوائم الإحصاء بين العلماء.',
            'List from Egypt’s Ministry of Awqaf. Scholarly enumerations differ.')),
        for (int i = 0; i < data.length; i++)
          ListTile(
              leading: CircleAvatar(child: Text((i + 1).toString())),
              title: Directionality(
                  textDirection: TextDirection.rtl,
                  child: Text(data[i] as String))),
      ]);
  Widget tracking() => ListView(padding: const EdgeInsets.all(16), children: [
        Text(dayKey(DateTime.now()),
            style: Theme.of(context).textTheme.titleLarge),
        for (final p in Salat.values)
          CheckboxListTile(
              title: Text(widget.ar ? salatAr[p.index] : salatEn[p.index]),
              value: (tracker[dayKey(DateTime.now())] as List? ?? [])
                  .contains(p.name),
              onChanged: (_) => togglePrayer(p)),
        ListTile(
            leading: const Icon(Icons.menu_book_outlined),
            title: Text(
                tr('صفحات الورد المسجلة اليوم', 'Pages marked read today')),
            trailing: Text('$readPages')),
      ]);
  Widget ramadan() {
    final now = tz.TZDateTime.now(tz.getLocation(s.city.zone));
    final day = DateTime(now.year, now.month, now.day);
    final h = hijri(day);
    final engine = PrayerEngine();
    Map<Salat, tz.TZDateTime> times(DateTime d) =>
        engine.calculate(d, s.city, s.method, s.madhab, s.offsets);
    final today = times(day);
    var iftar = today[Salat.maghrib]!;
    if (!iftar.isAfter(now)) {
      iftar = times(DateTime(day.year, day.month, day.day + 1))[Salat.maghrib]!;
    }
    final diff = iftar.difference(now);
    String clock(DateTime d) =>
        '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    DateTime start = day;
    if (h.month == 9) {
      start = DateTime(day.year, day.month, day.day - h.day + 1);
    } else {
      for (int i = 1; i <= 400; i++) {
        final d = DateTime(day.year, day.month, day.day + i);
        final hd = hijri(d);
        if (hd.month == 9 && hd.day == 1) {
          start = d;
          break;
        }
      }
    }
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text(
          h.month == 9
              ? '${tr('رمضان', 'Ramadan')} ${h.day}'
              : tr('خارج رمضان حسب التقويم الحسابي',
                  'Outside Ramadan in the civil calendar'),
          style: Theme.of(context).textTheme.titleLarge),
      if (h.month == 9) ...[
        Text('${tr('الإفطار القادم', 'Next iftar')} · ${clock(iftar)}'),
        Text(
            '${diff.inHours.toString().padLeft(2, '0')}:${(diff.inMinutes % 60).toString().padLeft(2, '0')}:${(diff.inSeconds % 60).toString().padLeft(2, '0')}',
            style: Theme.of(context).textTheme.headlineMedium),
        Text(
            '${tr('الإمساك الاحتياطي', 'Optional imsak time')} · ${clock(today[Salat.fajr]!.subtract(Duration(minutes: s.imsakMinutes)))}'),
      ],
      Text(tr('دقائق قبل الفجر للإمساك الاحتياطي',
          'Optional imsak minutes before Fajr')),
      Slider(
          value: s.imsakMinutes.toDouble(),
          min: 0,
          max: 30,
          divisions: 30,
          label: s.imsakMinutes.toString(),
          onChanged: (v) => setState(() => s.imsakMinutes = v.round()),
          onChangeEnd: (_) => widget.onSettingsChanged()),
      SwitchListTile(
          title: Text(tr('تنبيه السحور', 'Suhoor reminder')),
          value: s.suhurAlert,
          onChanged: (v) async {
            if (v && !await widget.alerts.permission()) return;
            if (!mounted) return;
            setState(() => s.suhurAlert = v);
            await widget.onSettingsChanged();
          }),
      Text(tr('دقائق التنبيه قبل الفجر', 'Reminder minutes before Fajr')),
      Slider(
          value: s.suhurMinutes.toDouble(),
          min: 5,
          max: 180,
          divisions: 35,
          label: s.suhurMinutes.toString(),
          onChanged: (v) => setState(() => s.suhurMinutes = v.round()),
          onChangeEnd: (_) => widget.onSettingsChanged()),
      Text(tr('إمساكية رمضان الحسابية', 'Estimated Ramadan timetable'),
          style: Theme.of(context).textTheme.titleLarge),
      for (int i = 0; i < 30; i++)
        Builder(builder: (_) {
          final d = DateTime(start.year, start.month, start.day + i);
          if (hijri(d).month != 9) return const SizedBox.shrink();
          final t = times(d);
          return ListTile(
              dense: true,
              title: Text('${i + 1} · ${dayKey(d)}'),
              subtitle: Text(
                  '${tr('الفجر', 'Fajr')} ${clock(t[Salat.fajr]!)}  ·  ${tr('المغرب', 'Maghrib')} ${clock(t[Salat.maghrib]!)}'));
        }),
      Text(tr('تُراجع بداية الشهر مع إعلان الجهة المختصة.',
          'Confirm the month with the local authority.')),
    ]);
  }
}
