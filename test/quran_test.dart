import 'dart:io';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:adhkari/quran.dart';
import 'package:adhkari/quran_audio.dart';
import 'package:adhkari/online_reciters.dart';
import 'package:adhkari/quran_screen.dart';
import 'package:adhkari/store.dart';

void main() {
  test('page navigation accepts Arabic and Western digits within range', () {
    expect(parseQuranPage('1'), 1);
    expect(parseQuranPage(' 604 '), 604);
    expect(parseQuranPage('١'), 1);
    expect(parseQuranPage('٦٠٤'), 604);
    expect(parseQuranPage('٠'), isNull);
    expect(parseQuranPage('٦٠٥'), isNull);
    expect(parseQuranPage('abc'), isNull);
    expect(parseQuranPage(''), isNull);
  });

  late QuranCorpus corpus;
  setUpAll(() {
    corpus = parseCorpus(File('assets/quran/corpus.json').readAsStringSync());
  });
  test('corpus has all chapters, verses, pages and stable IDs', () {
    expect(corpus.surahs.length, 114);
    expect(corpus.ayahs.length, 6236);
    expect(corpus.pages.length, 604);
    for (int i = 0; i < corpus.ayahs.length; i++) {
      final a = corpus.ayahs[i];
      expect(a.id, i + 1);
      expect(a.text, isNotEmpty);
      expect(a.aya, lessThanOrEqualTo(corpus.surahs[a.surah - 1].count));
    }
    expect(corpus.ayahs.where((a) => a.tafsir == null).length, 6);
  });
  test('Arabic search normalization ignores harakat and alef variants', () {
    expect(searchArabic('إِنَّ ٱللَّهَ'), searchArabic('ان الله'));
    expect(searchArabic('هُدًى'), searchArabic('هدي'));
    expect(searchArabic('الرَّحْمَٰن'), searchArabic('الرحمن'));
  });
  test('search indexes display text without changing it', () {
    final a = corpus.ayahs.first;
    final original = a.text;
    expect(corpus.search(a.text).any((v) => v.id == a.id), isTrue);
    expect(a.text, original);
    expect(corpus.search(''), isEmpty);
  });
  test('recitation references are bounded by chapter length', () {
    final cat = AudioCatalog(LocalStore());
    expect(cat.validKey('1:1', corpus), isTrue);
    expect(cat.validKey('1:999', corpus), isFalse);
    expect(cat.validKey('0:1', corpus), isFalse);
    expect(cat.validKey('../1:1', corpus), isFalse);
  });
  test('reciter catalog skips malformed entries and restores a safe default', () async {
    final store = MemorySections();
    store.values['recitations'] = jsonEncode({
      'active': 'missing-reciter',
      'reciters': [
        {'id': 'broken', 'name': '', 'source': 'source', 'license': 'license'},
        {
          'id': 'custom',
          'name': 'قارئ تجريبي',
          'source': 'Test',
          'license': 'CC0',
          'urls': {'1:1': 'https://example.com/audio.mp3', 'bad': 42},
        },
      ],
    });

    final catalog = AudioCatalog(store);
    await catalog.load();

    expect(catalog.reciters.map((r) => r.id), contains('900001'));
    expect(catalog.reciters.map((r) => r.id), contains('custom'));
    expect(catalog.reciters.map((r) => r.id), isNot(contains('broken')));
    expect(catalog.active, '900001');
    expect(jsonDecode(store.values['recitations']!)['active'], '900001');
  });

  test('reciter parser rejects missing required identity fields', () {
    expect(
      () => Reciter.fromJson({
        'id': 'custom',
        'name': ' ',
        'source': 'Test',
        'license': 'CC0',
      }),
      throwsFormatException,
    );
  });

  test('playlist resume maps a saved surah and track offset after missing items', () {
    final rebuiltSources = [1, 1, 3, 3, 3, 5, 5];
    expect(playlistResumeIndex(rebuiltSources, 3, 0), 2);
    expect(playlistResumeIndex(rebuiltSources, 3, 2), 4);
    expect(playlistResumeIndex(rebuiltSources, 2, 0), isNull);
    expect(playlistResumeIndex(rebuiltSources, 3, -1), isNull);
  });

  test('reading plan covers all pages', () async {
    final state = QuranState(MemorySections());
    await state.setPlan(30);
    final range = state.todayPlan()!;
    expect(range.$1, 1);
    expect(range.$2, greaterThan(1));
    await state.markRead(1);
    expect(state.readPages[dayKey(DateTime.now())], contains(1));
    state.dispose();
  });

  test('online catalogue accepts only trusted CDN URLs', () {
    expect(
      trustedMp3QuranCdnUri('https://cdn.mp3quran.net/audio/test.mp3'),
      Uri.parse('https://cdn.mp3quran.net/audio/test.mp3'),
    );
    expect(
      trustedMp3QuranCdnUri('https://example.com/audio/test.mp3'),
      isNull,
    );
    expect(
      trustedMp3QuranCdnUri('http://cdn.mp3quran.net/audio/test.mp3'),
      isNull,
    );
  });

  test('online recitation falls back to valid medium quality URL', () {
    expect(
      mp3QuranAudioUri({
        'original': {'url': 'not a valid trusted URL'},
        'mp3_64': {'url': 'https://cdn.mp3quran.net/audio/test.mp3'},
      }),
      Uri.parse('https://cdn.mp3quran.net/audio/test.mp3'),
    );
  });

  test('online recitation prefers original quality when trusted', () {
    expect(
      mp3QuranAudioUri({
        'original': {'url': 'https://cdn.mp3quran.net/audio/original.mp3'},
        'mp3_64': {'url': 'https://cdn.mp3quran.net/audio/medium.mp3'},
      }),
      Uri.parse('https://cdn.mp3quran.net/audio/original.mp3'),
    );
  });

  test('online recitation rejects untrusted hosts and insecure URLs', () {
    expect(
      mp3QuranAudioUri({
        'original': {'url': 'http://cdn.mp3quran.net/audio/original.mp3'},
        'mp3_64': {'url': 'https://example.com/audio/medium.mp3'},
      }),
      isNull,
    );
  });
}

class MemorySections extends LocalStore {
  final values = <String, String>{};
  @override
  Future<String?> readSection(String name) async => values[name];
  @override
  Future<void> writeSection(String name, String json) async {
    values[name] = json;
  }

}
