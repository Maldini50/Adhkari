/// A validated, device-local bookmark for continuing Quran audio playback.
class QuranResumePoint {
  final String reciterId;
  final int surah;
  final int positionMilliseconds;

  const QuranResumePoint({
    required this.reciterId,
    required this.surah,
    required this.positionMilliseconds,
  });

  /// Keeps a bookmark seek inside the current recording when its duration
  /// differs from the duration of the file that was originally played.
  int positionForDuration(int? durationMilliseconds) {
    if (durationMilliseconds == null) return positionMilliseconds;
    if (durationMilliseconds <= 0) return 0;
    return positionMilliseconds.clamp(0, durationMilliseconds - 1).toInt();
  }

  Map<String, dynamic> toJson() => {
        'version': 1,
        'reciterId': reciterId,
        'surah': surah,
        'positionMilliseconds': positionMilliseconds,
      };

  factory QuranResumePoint.fromJson(Map<String, dynamic> json) {
    if (json['version'] != 1 ||
        json['reciterId'] is! String ||
        (json['reciterId'] as String).trim().isEmpty ||
        json['surah'] is! int ||
        (json['surah'] as int) < 1 ||
        (json['surah'] as int) > 114 ||
        json['positionMilliseconds'] is! int ||
        (json['positionMilliseconds'] as int) < 0) {
      throw const FormatException('Invalid Quran resume point');
    }
    return QuranResumePoint(
      reciterId: json['reciterId'] as String,
      surah: json['surah'] as int,
      positionMilliseconds: json['positionMilliseconds'] as int,
    );
  }
}
