/// A small, versioned list of favorite Quran surah numbers.
class QuranFavorites {
  final Set<int> surahs;

  const QuranFavorites(this.surahs);

  bool contains(int surah) => surahs.contains(surah);

  QuranFavorites toggle(int surah) {
    if (surah < 1 || surah > 114) {
      throw RangeError.range(surah, 1, 114, 'surah');
    }
    final next = Set<int>.from(surahs);
    if (!next.add(surah)) next.remove(surah);
    return QuranFavorites(next);
  }

  Map<String, dynamic> toJson() => {
        'version': 1,
        'surahs': surahs.toList()..sort(),
      };

  factory QuranFavorites.fromJson(Map<String, dynamic> json) {
    final raw = json['surahs'];
    if (json['version'] != 1 || raw is! List ||
        raw.any((value) => value is! int || value < 1 || value > 114)) {
      throw const FormatException('Invalid Quran favorites');
    }
    final values = raw.cast<int>();
    if (values.toSet().length != values.length) {
      throw const FormatException('Duplicate Quran favorite');
    }
    return QuranFavorites(values.toSet());
  }
}
