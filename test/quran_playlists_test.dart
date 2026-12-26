import 'package:flutter_test/flutter_test.dart';
import 'package:adhkari/quran_playlists.dart';

void main() {
  group('QuranPlaylist', () {
    test('adds without duplicates and removes a surah', () {
      const p = QuranPlaylist(id: 'daily', name: 'Daily', surahs: [1, 2]);
      expect(p.add(2).surahs, [1, 2]);
      expect(p.add(3).surahs, [1, 2, 3]);
      expect(p.remove(1).surahs, [2]);
      expect(p.surahs, [1, 2]);
    });

    test('reorders while preserving playlist identity', () {
      const p = QuranPlaylist(id: 'night', name: 'Night', surahs: [1, 18, 36]);
      final moved = p.reorder(0, 2);
      expect(moved.surahs, [18, 36, 1]);
      expect(moved.id, 'night');
    });

    test('round trips versioned data and trims the name', () {
      final p = QuranPlaylist.fromJson({'version': 1, 'id': 'x', 'name': '  Evening  ', 'surahs': [36, 55]});
      expect(p.name, 'Evening');
      expect(QuranPlaylist.fromJson(p.toJson()).surahs, [36, 55]);
    });

    test('rejects invalid IDs, names, surahs and duplicate surahs', () {
      for (final data in [
        {'version': 1, 'id': '', 'name': 'x', 'surahs': [1]},
        {'version': 1, 'id': 'x', 'name': ' ', 'surahs': [1]},
        {'version': 1, 'id': 'x', 'name': 'x', 'surahs': [115]},
        {'version': 1, 'id': 'x', 'name': 'x', 'surahs': [1, 1]},
      ]) {
        expect(() => QuranPlaylist.fromJson(data), throwsFormatException);
      }
    });

    test('rejects invalid reorder indexes and surah numbers', () {
      const p = QuranPlaylist(id: 'x', name: 'x', surahs: [1]);
      expect(() => p.reorder(0, 3), throwsRangeError);
      expect(() => p.add(0), throwsRangeError);
    });
  });
}
