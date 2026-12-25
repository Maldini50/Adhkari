import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'store.dart';

class Ayah {
  final int id, surah, aya, page, juz;
  final String text;
  final String? tafsir;
  Ayah.fromJson(Map<String, dynamic> j)
      : id = j['id'],
        surah = j['surah'],
        aya = j['aya'],
        page = j['page'],
        juz = j['juz'],
        text = j['text'],
        tafsir = j['tafsir'] as String?;
  String get key => '$surah:$aya';
}

class Surah {
  final int number, count, start;
  final String name, english;
  Surah.fromJson(Map<String, dynamic> j)
      : number = j['number'],
        count = j['count'],
        start = j['start'],
        name = j['name'],
        english = j['english'];
}

String searchArabic(String s) => s
    .toLowerCase()
    .replaceAll(RegExp(r'[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED]'), '')
    .replaceAll(RegExp('[أإآٱ]'), 'ا')
    .replaceAll('ى', 'ي')
    .replaceAll('ـ', '')
    .trim();

class QuranCorpus {
  final List<Surah> surahs;
  final List<Ayah> ayahs;
  late final Map<int, List<Ayah>> pages;
  late final List<String> searchIndex;
  QuranCorpus(this.surahs, this.ayahs) {
    pages = {};
    for (final a in ayahs) {
      (pages[a.page] ??= []).add(a);
    }
    searchIndex = ayahs.map((a) => searchArabic(a.text)).toList();
  }
  static Future<QuranCorpus> load() async {
    final raw = await rootBundle.loadString('assets/quran/corpus.json');
    return compute(parseCorpus, raw);
  }

  Ayah byId(int id) => ayahs[id - 1];
  List<Ayah> search(String query) {
    final q = searchArabic(query);
    if (q.isEmpty) return [];
    return [
      for (int i = 0; i < ayahs.length; i++)
        if (searchIndex[i].contains(q)) ayahs[i]
    ];
  }
}

QuranCorpus parseCorpus(String raw) {
  final j = jsonDecode(raw) as Map<String, dynamic>;
  return QuranCorpus(
      (j['surahs'] as List).map((e) => Surah.fromJson(e)).toList(),
      (j['ayahs'] as List).map((e) => Ayah.fromJson(e)).toList());
}

String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class QuranState extends ChangeNotifier {
  final LocalStore store;
  int lastPage = 1, lastId = 1, planDays = 30;
  String? planStart;
  Set<int> bookmarks = {};
  Map<String, Set<int>> readPages = {};
  QuranState(this.store);
  Future<void> load() async {
    final raw = await store.readSection('quran');
    if (raw == null) return;
    final j = jsonDecode(raw) as Map<String, dynamic>;
    lastPage = j['lastPage'] ?? 1;
    lastId = j['lastId'] ?? 1;
    planDays = j['planDays'] ?? 30;
    planStart = j['planStart'];
    bookmarks = Set<int>.from(j['bookmarks'] ?? []);
    final r = j['readPages'] as Map? ?? {};
    readPages = {
      for (final e in r.entries) e.key as String: Set<int>.from(e.value as List)
    };
  }

  Future<void> persist() async {
    notifyListeners();
    await store.writeSection(
        'quran',
        jsonEncode({
          'lastPage': lastPage,
          'lastId': lastId,
          'planDays': planDays,
          'planStart': planStart,
          'bookmarks': bookmarks.toList(),
          'readPages': {
            for (final e in readPages.entries) e.key: e.value.toList()
          },
        }));
  }

  Future<void> openPage(int page, int id) async {
    lastPage = page;
    lastId = id;
    await persist();
  }

  Future<void> toggleBookmark(int id) async {
    if (!bookmarks.remove(id)) bookmarks.add(id);
    await persist();
  }

  Future<void> markRead(int page) async {
    (readPages[dayKey(DateTime.now())] ??= {}).add(page);
    await persist();
  }

  Future<void> setPlan(int days) async {
    planDays = days;
    planStart = dayKey(DateTime.now());
    await persist();
  }

  (int, int)? todayPlan() {
    if (planStart == null) return null;
    final start = DateTime.parse(planStart!);
    final n = DateTime.now();
    final elapsed = DateTime.utc(n.year, n.month, n.day)
        .difference(DateTime.utc(start.year, start.month, start.day))
        .inDays;
    if (elapsed < 0 || elapsed >= planDays) return null;
    final first = (604 * elapsed / planDays).floor() + 1;
    final last = (604 * (elapsed + 1) / planDays).floor();
    return (first, last);
  }
}
