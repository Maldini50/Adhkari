/// Versioned, validated data model for user-created multi-surah playlists.
class QuranPlaylist {
  final String id;
  final String name;
  final List<int> surahs;

  const QuranPlaylist({required this.id, required this.name, required this.surahs});

  QuranPlaylist add(int surah) {
    _validateSurah(surah);
    if (surahs.contains(surah)) return this;
    return QuranPlaylist(id: id, name: name, surahs: [...surahs, surah]);
  }

  QuranPlaylist remove(int surah) => QuranPlaylist(
      id: id, name: name, surahs: surahs.where((value) => value != surah).toList());

  QuranPlaylist reorder(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= surahs.length || newIndex < 0 || newIndex >= surahs.length) {
      throw RangeError('Playlist reorder index is out of range');
    }
    final next = [...surahs];
    final item = next.removeAt(oldIndex);
    next.insert(newIndex, item);
    return QuranPlaylist(id: id, name: name, surahs: next);
  }

  Map<String, dynamic> toJson() => {
    'version': 1, 'id': id, 'name': name, 'surahs': surahs,
  };

  factory QuranPlaylist.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final name = json['name'];
    final raw = json['surahs'];
    if (json['version'] != 1 || id is! String || id.trim().isEmpty ||
        name is! String || name.trim().isEmpty || raw is! List ||
        raw.any((value) => value is! int || value < 1 || value > 114) ||
        raw.toSet().length != raw.length) {
      throw const FormatException('Invalid Quran playlist');
    }
    return QuranPlaylist(id: id, name: name.trim(), surahs: raw.cast<int>());
  }
}

void _validateSurah(int surah) {
  if (surah < 1 || surah > 114) throw RangeError.range(surah, 1, 114, 'surah');
}
