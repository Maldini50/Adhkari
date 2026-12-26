import 'package:flutter_test/flutter_test.dart';
import 'package:adhkari/quran_playlists.dart';
import 'package:adhkari/store.dart';

class MemoryPlaylistStore extends LocalStore {
  final data = <String, String>{};
  @override
  Future<String?> readSection(String name) async => data[name];
  @override
  Future<void> writeSection(String name, String json) async {
    data[name] = json;
  }
}

void main() {
  group('QuranPlaylistResumePoint', () {
    test('round trips playlist, reciter, repeated surah offset and position', () {
      const point = QuranPlaylistResumePoint(
        playlistId: 'night',
        reciterId: 'reader-1',
        surah: 18,
        surahOffset: 1,
        positionMilliseconds: 125000,
      );
      expect(
        QuranPlaylistResumePoint.fromJson(point.toJson()).toJson(),
        point.toJson(),
      );
    });

    test('rejects malformed playlist resume bookmarks', () {
      expect(
        () => QuranPlaylistResumePoint.fromJson({
          'version': 2,
          'playlistId': 'night',
          'reciterId': 'reader-1',
          'surah': 18,
          'surahOffset': 0,
          'positionMilliseconds': 125000,
        }),
        throwsFormatException,
      );
      expect(
        () => QuranPlaylistResumePoint.fromJson({
          'version': 1,
          'playlistId': '',
          'reciterId': 'reader-1',
          'surah': 18,
          'surahOffset': -1,
          'positionMilliseconds': -1,
        }),
        throwsFormatException,
      );
    });
  });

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

    test('local library persists and restores ordered playlists', () async {
      final store = MemoryPlaylistStore();
      const original = [
        QuranPlaylist(id: 'morning', name: 'Morning', surahs: [1, 36, 55]),
        QuranPlaylist(id: 'night', name: 'Night', surahs: [18, 67]),
      ];
      final library = QuranPlaylistLibrary(store);
      await library.save(original);
      final restored = await QuranPlaylistLibrary(store).load();
      expect(restored.map((p) => p.toJson()).toList(),
          original.map((p) => p.toJson()).toList());
    });

    test('rejects corrupt library and duplicate playlist IDs', () async {
      final store = MemoryPlaylistStore();
      store.data['quranPlaylists'] = '{"version":2,"items":[]}';
      expect(() => QuranPlaylistLibrary(store).load(), throwsFormatException);
      expect(
        () => QuranPlaylistLibrary(store).save(const [
          QuranPlaylist(id: 'same', name: 'One', surahs: [1]),
          QuranPlaylist(id: 'same', name: 'Two', surahs: [2]),
        ]),
        throwsFormatException,
      );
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
