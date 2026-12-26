import 'package:flutter_test/flutter_test.dart';
import 'package:adhkari/quran_favorites.dart';

void main() {
  group('QuranFavorites', () {
    test('toggles a surah without mutating the original collection', () {
      const empty = QuranFavorites({});
      final added = empty.toggle(2);
      expect(added.contains(2), isTrue);
      expect(empty.surahs, isEmpty);
      expect(added.toggle(2).surahs, isEmpty);
    });

    test('round trips a sorted versioned list', () {
      final favorites = QuranFavorites({114, 1, 18});
      final decoded = QuranFavorites.fromJson(favorites.toJson());
      expect(decoded.surahs, {1, 18, 114});
    });

    test('rejects invalid versions, numbers and duplicates', () {
      expect(() => QuranFavorites.fromJson({'version': 2, 'surahs': [1]}),
          throwsFormatException);
      expect(() => QuranFavorites.fromJson({'version': 1, 'surahs': [0]}),
          throwsFormatException);
      expect(() => QuranFavorites.fromJson({'version': 1, 'surahs': [1, 1]}),
          throwsFormatException);
    });
  });
}
