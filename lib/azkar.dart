import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'alerts.dart';
import 'quran.dart' show dayKey, searchArabic;
import 'store.dart';

const azkarGroups = ['morning', 'evening', 'sleep', 'after'];

class Dhikr {
  final String key, group, id, title, narration, grade, reference;
  final String? phrase;
  final int count;
  factory Dhikr.fromJson(Map<String, dynamic> j) {
    String requiredText(String field) {
      final value = j[field];
      if (value is! String || value.trim().isEmpty) {
        throw FormatException('Invalid adhkar entry: "$field" must be a non-empty string.');
      }
      return value;
    }

    final group = requiredText('group');
    if (!azkarGroups.contains(group)) {
      throw FormatException('Invalid adhkar entry: unknown group "$group".');
    }
    final count = j['count'];
    if (count is! int || count < 1) {
      throw const FormatException('Invalid adhkar entry: "count" must be a positive integer.');
    }
    final phrase = j['phrase'];
    if (phrase != null && phrase is! String) {
      throw const FormatException('Invalid adhkar entry: "phrase" must be text or null.');
    }

    return Dhikr(
      key: requiredText('key'),
      group: group,
      id: requiredText('id'),
      title: requiredText('title'),
      narration: requiredText('narration'),
      grade: requiredText('grade'),
      reference: requiredText('reference'),
      phrase: phrase as String?,
      count: count,
    );
  }

  const Dhikr({
    required this.key,
    required this.group,
    required this.id,
    required this.title,
    required this.narration,
    required this.grade,
    required this.reference,
    required this.phrase,
    required this.count,
  });
}

Future<List<Dhikr>> loadAzkar() async {
  final raw = await rootBundle.loadString('assets/azkar/azkar.json');
  return (jsonDecode(raw) as List).map((e) => Dhikr.fromJson(e)).toList();
}

class AzkarFavorites {
  final LocalStore store;
  final Set<String> keys = {};
  Future<void> _writeQueue = Future<void>.value();
  AzkarFavorites(this.store);

  Future<void> load() async {
    // A missing section means there are no saved favorites. Clear in-memory
    // state first so a reload cannot retain values from an earlier snapshot.
    keys.clear();
    final raw = await store.readSection('azkarFavorites');
    if (raw == null) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return;
      keys
        ..clear()
        ..addAll(decoded.whereType<String>().where((key) => key.isNotEmpty));
    } on FormatException {
      // Ignore a damaged optional favorites section without blocking the screen.
      keys.clear();
    }
  }

  bool contains(Dhikr dhikr) => keys.contains(dhikr.key);

  Future<void> toggle(Dhikr dhikr) async {
    if (!keys.add(dhikr.key)) keys.remove(dhikr.key);
    _writeQueue = _writeQueue
        .catchError((_) {})
        .then((_) => store.writeSection('azkarFavorites', jsonEncode(keys.toList())));
    await _writeQueue;
  }
}

class AzkarProgress {
  final LocalStore store;
  Map<String, Map<String, int>> days = {};
  Future<void> _writeQueue = Future<void>.value();
  AzkarProgress(this.store);
  Future<void> load() async {
    // Reset before reading: a deleted section must not leave stale counters.
    days = {};
    final raw = await store.readSection('azkar');
    if (raw == null) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      final restored = <String, Map<String, int>>{};
      for (final entry in decoded.entries) {
        if (entry.key is! String || entry.value is! Map) continue;
        final counts = <String, int>{};
        for (final count in (entry.value as Map).entries) {
          if (count.key is String &&
              count.key.isNotEmpty &&
              count.value is int &&
              (count.value as int) >= 0) {
            counts[count.key as String] = count.value as int;
          }
        }
        restored[entry.key as String] = counts;
      }
      days = restored;
    } on FormatException {
      // A corrupt optional counter history must not prevent adhkar from opening.
      days = {};
    } on TypeError {
      days = {};
    }
  }

  String get today => dayKey(DateTime.now());
  int value(String key) => days[today]?[key] ?? 0;

  int get todayTotal => (days[today]?.values ?? const <int>[]).fold(0, (a, b) => a + b);

  int get lastSevenDaysTotal {
    final now = DateTime.now();
    var total = 0;
    for (int offset = 0; offset < 7; offset++) {
      final key = dayKey(now.subtract(Duration(days: offset)));
      total += (days[key]?.values ?? const <int>[]).fold(0, (a, b) => a + b);
    }
    return total;
  }
  Future<void> set(String key, int n) async {
    if (key.isEmpty) {
      throw ArgumentError.value(key, 'key', 'Must not be empty');
    }
    // Keep persisted counters valid even when this API is called outside
    // the screen (for example by imports, tests, or future features).
    (days[today] ??= {})[key] = n < 0 ? 0 : n;
    // Serialize writes and encode the latest snapshot when each write runs.
    _writeQueue = _writeQueue
        .catchError((_) {})
        .then((_) => store.writeSection('azkar', jsonEncode(days)));
    await _writeQueue;
  }
}

class AzkarScreen extends StatefulWidget {
  final LocalStore store;
  final Settings settings;
  final Alerts alerts;
  final bool ar;
  final Future<void> Function() onSettingsChanged;
  final Future<List<Dhikr>> Function()? loadItems;
  const AzkarScreen(
      {super.key,
      required this.store,
      required this.settings,
      required this.alerts,
      required this.ar,
      required this.onSettingsChanged,
      this.loadItems});
  @override
  State<AzkarScreen> createState() => _AzkarScreenState();
}

class _AzkarScreenState extends State<AzkarScreen> {
  late final AzkarProgress progress = AzkarProgress(widget.store);
  late final AzkarFavorites favorites = AzkarFavorites(widget.store);
  late Future<List<Dhikr>> future = load();
  String? group;
  int prayer = 0;
  bool onlyFavorites = false;
  double textScale = 1.0;
  String searchQuery = '';

  String tr(String a, String e) => widget.ar ? a : e;
  String label(String g) => switch (g) {
        'morning' => tr('أذكار الصباح', 'Morning adhkar'),
        'evening' => tr('أذكار المساء', 'Evening adhkar'),
        'sleep' => tr('أذكار النوم', 'Bedtime adhkar'),
        _ => tr('أذكار بعد الصلاة', 'After-prayer adhkar'),
      };
  Future<List<Dhikr>> load() async {
    await progress.load();
    await favorites.load();
    return widget.loadItems?.call() ?? loadAzkar();
  }

  String progressKey(Dhikr d) =>
      d.group == 'after' ? '${d.key}_$prayer' : d.key;
  Future<void> change(Dhikr d, int n) async {
    final key = progressKey(d);
    final write = progress.set(key, n.clamp(0, d.count));
    if (mounted) setState(() {});
    await write;
  }

  Future<void> reminder(String g) async {
    final s = widget.settings;
    if (s.azkarReminders.containsKey(g)) {
      s.azkarReminders.remove(g);
    } else {
      final allowed = await widget.alerts.permission();
      if (!mounted) return;
      if (!allowed) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(tr('اسمح بالإشعارات من إعدادات الجهاز',
                'Allow notifications in device settings'))));
        return;
      }
      if (g == 'after') {
        s.azkarReminders[g] = 0;
      } else {
        final initial = TimeOfDay(
            hour: g == 'morning'
                ? 6
                : g == 'evening'
                    ? 16
                    : 22,
            minute: 0);
        final t = await showTimePicker(context: context, initialTime: initial);
        if (t == null || !mounted) return;
        s.azkarReminders[g] = t.hour * 60 + t.minute;
      }
    }
    await widget.onSettingsChanged();
    if (mounted) setState(() {});
  }

  Future<void> changeTime(String g) async {
    final m = widget.settings.azkarReminders[g]!;
    final t = await showTimePicker(
        context: context,
        initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60));
    if (t == null || !mounted) return;
    widget.settings.azkarReminders[g] = t.hour * 60 + t.minute;
    await widget.onSettingsChanged();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Dhikr>>(
      future: future,
      builder: (ctx, snap) {
        if (snap.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.wifi_off_outlined, size: 42),
                  const SizedBox(height: 12),
                  Text(
                    tr(
                      'تعذر تحميل الأذكار. تحقق من الملفات أو الاتصال ثم حاول مرة أخرى.',
                      'Could not load adhkar. Check the data or connection, then try again.',
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: () => setState(() {
                      future = load();
                    }),
                    icon: const Icon(Icons.refresh),
                    label: Text(tr('إعادة المحاولة', 'Retry')),
                  ),
                ],
              ),
            ),
          );
        }
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final all = snap.data!;
        if (group == null) {
          return ListView(padding: const EdgeInsets.all(16), children: [
            Text(
              tr('اختر وردك', 'Choose your remembrance'),
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final g in azkarGroups)
                  SizedBox(
                    width: (MediaQuery.sizeOf(context).width - 54) / 2,
                    child: Card(
                      margin: EdgeInsets.zero,
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () => setState(() => group = g),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .primaryContainer,
                                  borderRadius: BorderRadius.circular(15),
                                ),
                                child: Icon(
                                  switch (g) {
                                    'morning' => Icons.wb_sunny_rounded,
                                    'evening' => Icons.nights_stay_rounded,
                                    'sleep' => Icons.bedtime_rounded,
                                    _ => Icons.mosque_rounded,
                                  },
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                              ),
                              const SizedBox(height: 18),
                              Text(
                                label(g),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleSmall
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(height: 5),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${all.where((d) => d.group == g).length}${tr(' ذكر', ' entries')}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            color: Theme.of(context)
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                    ),
                                  ),
                                  Icon(
                                    Icons.arrow_outward_rounded,
                                    size: 17,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr('ملخص الذكر', 'Adhkar summary'),
                      style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        Column(children: [
                          Text('${progress.todayTotal}',
                            style: Theme.of(context).textTheme.headlineSmall),
                          Text(tr('اليوم', 'Today')),
                        ]),
                        Column(children: [
                          Text('${progress.lastSevenDaysTotal}',
                            style: Theme.of(context).textTheme.headlineSmall),
                          Text(tr('آخر 7 أيام', 'Last 7 days')),
                        ]),
                      ],
                    ),
                    Text(tr('إجمالي مرات العد المحفوظة، دون أهداف أو تقييم.', 'Saved counter totals only; no goals or scoring.'),
                      style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
            ),
            const Divider(),
            Text(tr('تنبيهات الأذكار', 'Adhkar reminders'),
                style: Theme.of(context).textTheme.titleLarge),
            for (final g in azkarGroups)
              SwitchListTile(
                  title: Text(label(g)),
                  value: widget.settings.azkarReminders.containsKey(g),
                  subtitle: g != 'after' &&
                          widget.settings.azkarReminders.containsKey(g)
                      ? TextButton(
                          onPressed: () => changeTime(g),
                          child: Text(TimeOfDay(
                                  hour:
                                      widget.settings.azkarReminders[g]! ~/ 60,
                                  minute:
                                      widget.settings.azkarReminders[g]! % 60)
                              .format(context)))
                      : g == 'after'
                          ? Text(tr('بعد الصلاة بخمس دقائق',
                              'Five minutes after prayer'))
                          : null,
                  onChanged: (_) => reminder(g)),
            ListTile(
                leading: const Icon(Icons.info_outline),
                title: Text(tr('المصدر', 'Source')),
                subtitle: const Text('HadeethEnc.com')),
          ]);
        }
        final g = group!;
        final query = searchArabic(searchQuery);
        final entries = all.where((d) {
          if (d.group != g || (onlyFavorites && !favorites.contains(d))) {
            return false;
          }
          if (query.isEmpty) return true;
          return [d.title, d.phrase ?? '', d.narration, d.reference, d.grade]
              .any((value) => searchArabic(value).contains(query));
        }).toList();
        return ListView(padding: const EdgeInsets.all(12), children: [
          TextButton.icon(
              onPressed: () => setState(() {
                    group = null;
                    searchQuery = '';
                  }),
              icon: const Icon(Icons.arrow_back),
              label: Text(label(g))),
          TextField(
            key: const ValueKey('azkar-search'),
            textInputAction: TextInputAction.search,
            onChanged: (value) => setState(() => searchQuery = value),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: tr('ابحث في الأذكار والنصوص والمصادر', 'Search adhkar, text and sources'),
              suffixIcon: searchQuery.isEmpty
                  ? null
                  : IconButton(
                      tooltip: tr('مسح البحث', 'Clear search'),
                      onPressed: () => setState(() => searchQuery = ''),
                      icon: const Icon(Icons.clear),
                    ),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: FilterChip(
              selected: onlyFavorites,
              avatar: const Icon(Icons.favorite, size: 18),
              label: Text(tr('المفضلة فقط', 'Favorites only')),
              onSelected: (v) => setState(() => onlyFavorites = v),
            ),
          ),
          Row(
            children: [
              const Icon(Icons.text_fields),
              const SizedBox(width: 8),
              Text(tr('حجم الخط', 'Text size')),
              Expanded(
                child: Slider(
                  key: const ValueKey('azkar-text-size'),
                  min: 1.0,
                  max: 2.0,
                  divisions: 4,
                  value: textScale,
                  label: (textScale * 100).round().toString() + '%',
                  onChanged: (value) => setState(() => textScale = value),
                ),
              ),
              IconButton(
                tooltip: tr('إعادة حجم الخط', 'Reset text size'),
                onPressed: () => setState(() => textScale = 1.0),
                icon: const Icon(Icons.restart_alt),
              ),
            ],
          ),
          if (entries.isEmpty)
            Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                searchQuery.trim().isNotEmpty
                    ? tr('لا توجد نتائج مطابقة لبحثك.', 'No matching results found.')
                    : onlyFavorites
                        ? tr('لا توجد أذكار مفضلة في هذه المجموعة.', 'No favorite adhkar in this group.')
                        : tr('لا توجد أذكار في هذه المجموعة.', 'No adhkar in this group.'),
              ),
            ),
          if (g == 'after')
            Padding(
                padding: const EdgeInsets.all(8),
                child: DropdownButton<int>(
                    value: prayer,
                    isExpanded: true,
                    items: [
                      for (int i = 0; i < 5; i++)
                        DropdownMenuItem(
                            value: i,
                            child: Text(widget.ar
                                ? [
                                    'الفجر',
                                    'الظهر',
                                    'العصر',
                                    'المغرب',
                                    'العشاء'
                                  ][i]
                                : [
                                    'Fajr',
                                    'Dhuhr',
                                    'Asr',
                                    'Maghrib',
                                    'Isha'
                                  ][i]))
                    ],
                    onChanged: (v) => setState(() => prayer = v!))),
          for (final d in entries)
            Card(
                child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(child: Text(d.title,
                                  style: Theme.of(context).textTheme.titleSmall)),
                              IconButton(
                                tooltip: favorites.contains(d)
                                    ? tr('إزالة من المفضلة', 'Remove from favorites')
                                    : tr('إضافة للمفضلة', 'Add to favorites'),
                                onPressed: () async {
                                  await favorites.toggle(d);
                                  if (mounted) setState(() {});
                                },
                                icon: Icon(favorites.contains(d)
                                    ? Icons.favorite
                                    : Icons.favorite_border),
                              ),
                            ],
                          ),
                          Directionality(
                              textDirection: TextDirection.rtl,
                              child: SelectableText(d.phrase ?? d.narration,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium
                                      ?.copyWith(
                                          fontSize: (Theme.of(context)
                                                      .textTheme
                                                      .titleMedium
                                                      ?.fontSize ??
                                                  16) *
                                              textScale),
                                  textAlign: TextAlign.start)),
                          const SizedBox(height: 8),
                          Row(children: [
                            FilledButton.icon(
                                onPressed: () => change(
                                    d, progress.value(progressKey(d)) + 1),
                                icon: const Icon(Icons.add),
                                label: Text(
                                    '${progress.value(progressKey(d))} / ${d.count}')),
                            IconButton(
                                tooltip: tr('إعادة العد', 'Reset'),
                                onPressed: () => change(d, 0),
                                icon: const Icon(Icons.refresh)),
                          ]),
                          ExpansionTile(
                              tilePadding: EdgeInsets.zero,
                              title: Text(
                                  tr('المصدر ودرجة الصحة', 'Source and grade')),
                              children: [
                                Directionality(
                                    textDirection: TextDirection.rtl,
                                    child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          if (d.phrase != null)
                                            SelectableText(d.narration),
                                          Text(d.reference),
                                          Text(
                                              '${tr('الدرجة', 'Grade')} · ${d.grade}'),
                                          SelectableText(
                                              'HadeethEnc.com · https://hadeethenc.com/ar/browse/hadith/${d.id}'),
                                        ]))
                              ]),
                        ]))),
        ]);
      });
}
