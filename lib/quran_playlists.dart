import 'dart:convert';

import 'store.dart';

/// Versioned, validated data model for user-created multi-surah playlists.
/// The chapter list is copied and exposed as unmodifiable so callers cannot
/// mutate a saved playlist without going through its explicit operations.
class QuranPlaylist {
  final String id;
  final String name;
  final List<int> surahs;

  QuranPlaylist({
    required String id,
    required String name,
    required List<int> surahs,
  })  : id = id.trim(),
        name = name.trim(),
        surahs = List<int>.unmodifiable(surahs) {
    if (this.id.isEmpty || this.name.isEmpty) {
      throw const FormatException('Playlist ID and name must not be empty');
    }
    for (final surah in this.surahs) {
      _validateSurah(surah);
    }
    if (this.surahs.toSet().length != this.surahs.length) {
      throw const FormatException('A playlist cannot contain duplicate surahs');
    }
  }

  QuranPlaylist add(int surah) {
    _validateSurah(surah);
    if (surahs.contains(surah)) return this;
    return QuranPlaylist(id: id, name: name, surahs: [...surahs, surah]);
  }

  QuranPlaylist remove(int surah) => QuranPlaylist(
      id: id, name: name, surahs: surahs.where((value) => value != surah).toList());

  QuranPlaylist reorder(int oldIndex, int newIndex) {
    if (oldIndex < 0 ||
        oldIndex >= surahs.length ||
        newIndex < 0 ||
        newIndex >= surahs.length) {
      throw RangeError('Playlist reorder index is out of range');
    }
    final next = [...surahs];
    final item = next.removeAt(oldIndex);
    next.insert(newIndex, item);
    return QuranPlaylist(id: id, name: name, surahs: next);
  }

  Map<String, dynamic> toJson() => {
        'version': 1,
        'id': id,
        'name': name,
        'surahs': surahs,
      };

  factory QuranPlaylist.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final name = json['name'];
    final raw = json['surahs'];
    if (json['version'] != 1 ||
        id is! String ||
        id.trim().isEmpty ||
        name is! String ||
        name.trim().isEmpty ||
        raw is! List ||
        raw.any((value) => value is! int || value < 1 || value > 114) ||
        raw.toSet().length != raw.length) {
      throw const FormatException('Invalid Quran playlist');
    }
    return QuranPlaylist(
      id: id,
      name: name,
      surahs: raw.cast<int>(),
    );
  }
}

void _validateSurah(int surah) {
  if (surah < 1 || surah > 114) {
    throw RangeError.range(surah, 1, 114, 'surah');
  }
}

/// Local persistence for named playlists. Data stays in the app's SQLite sections.
class QuranPlaylistLibrary {
  final LocalStore store;
  QuranPlaylistLibrary(this.store);

  Future<List<QuranPlaylist>> load() async {
    final raw = await store.readSection('quranPlaylists');
    if (raw == null) return [];
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic> ||
        decoded['version'] != 1 ||
        decoded['items'] is! List) {
      throw const FormatException('Invalid Quran playlist library');
    }
    final items = (decoded['items'] as List)
        .map((item) => QuranPlaylist.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
    if (items.map((item) => item.id).toSet().length != items.length) {
      throw const FormatException('Duplicate playlist ID');
    }
    return List<QuranPlaylist>.unmodifiable(items);
  }

  Future<void> save(List<QuranPlaylist> playlists) async {
    final ids = playlists.map((item) => item.id).toSet();
    if (ids.length != playlists.length) {
      throw const FormatException('Duplicate playlist ID');
    }
    await store.writeSection('quranPlaylists', jsonEncode({
      'version': 1,
      'items': playlists.map((item) => item.toJson()).toList(),
    }));
  }
}

/// A validated bookmark for resuming a named multi-surah audio playlist.
class QuranPlaylistResumePoint {
  final String playlistId;
  final String reciterId;
  final int surah;
  final int surahOffset;
  final int positionMilliseconds;

  const QuranPlaylistResumePoint({
    required this.playlistId,
    required this.reciterId,
    required this.surah,
    required this.surahOffset,
    required this.positionMilliseconds,
  });

  Map<String, dynamic> toJson() => {
        'version': 1,
        'playlistId': playlistId,
        'reciterId': reciterId,
        'surah': surah,
        'surahOffset': surahOffset,
        'positionMilliseconds': positionMilliseconds,
      };

  factory QuranPlaylistResumePoint.fromJson(Map<String, dynamic> json) {
    if (json['version'] != 1 ||
        json['playlistId'] is! String ||
        (json['playlistId'] as String).trim().isEmpty ||
        json['reciterId'] is! String ||
        (json['reciterId'] as String).trim().isEmpty ||
        json['surah'] is! int ||
        (json['surah'] as int) < 1 ||
        (json['surah'] as int) > 114 ||
        json['surahOffset'] is! int ||
        (json['surahOffset'] as int) < 0 ||
        json['positionMilliseconds'] is! int ||
        (json['positionMilliseconds'] as int) < 0) {
      throw const FormatException('Invalid Quran playlist resume point');
    }
    return QuranPlaylistResumePoint(
      playlistId: json['playlistId'] as String,
      reciterId: json['reciterId'] as String,
      surah: json['surah'] as int,
      surahOffset: json['surahOffset'] as int,
      positionMilliseconds: json['positionMilliseconds'] as int,
    );
  }
}
