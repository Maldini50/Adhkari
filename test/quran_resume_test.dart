import 'package:flutter_test/flutter_test.dart';
import 'package:adhkari/quran_resume.dart';

void main() {
  test('resume point round trips reciter, surah and position', () {
    const point = QuranResumePoint(
      reciterId: 'reader-1',
      surah: 18,
      positionMilliseconds: 125000,
    );
    expect(QuranResumePoint.fromJson(point.toJson()).toJson(), point.toJson());
  });

  test('resume point rejects unsupported versions and invalid values', () {
    expect(
      () => QuranResumePoint.fromJson({
        'version': 2,
        'reciterId': 'reader-1',
        'surah': 18,
        'positionMilliseconds': 125000,
      }),
      throwsFormatException,
    );
    expect(
      () => QuranResumePoint.fromJson({
        'version': 1,
        'reciterId': '',
        'surah': 18,
        'positionMilliseconds': 125000,
      }),
      throwsFormatException,
    );
    expect(
      () => QuranResumePoint.fromJson({
        'version': 1,
        'reciterId': 'reader-1',
        'surah': 115,
        'positionMilliseconds': -1,
      }),
      throwsFormatException,
    );
  });

  test('clamps saved seek position to the current audio duration', () {
    const point = QuranResumePoint(
      reciterId: 'reader-1',
      surah: 18,
      positionMilliseconds: 125000,
    );

    expect(point.positionForDuration(null), 125000);
    expect(point.positionForDuration(90000), 89999);
    expect(point.positionForDuration(0), 0);
  });

}
