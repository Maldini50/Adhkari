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


  test('persists the per-ayah source index and reads older bookmarks as zero', () {
    final point = QuranResumePoint(
      reciterId: 'test-reciter',
      surah: 2,
      positionMilliseconds: 42000,
      sourceIndex: 7,
    );
    final restored = QuranResumePoint.fromJson(point.toJson());
    expect(restored.sourceIndex, 7);

    final older = QuranResumePoint.fromJson({
      'version': 1,
      'reciterId': 'test-reciter',
      'surah': 2,
      'positionMilliseconds': 42000,
    });
    expect(older.sourceIndex, 0);
  });

  test('rejects negative or malformed per-ayah source indexes', () {
    final base = {
      'version': 1,
      'reciterId': 'test-reciter',
      'surah': 2,
      'positionMilliseconds': 42000,
    };
    expect(
      () => QuranResumePoint.fromJson({...base, 'sourceIndex': -1}),
      throwsFormatException,
    );
    expect(
      () => QuranResumePoint.fromJson({...base, 'sourceIndex': '2'}),
      throwsFormatException,
    );
  });

}
