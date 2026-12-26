import 'package:flutter_test/flutter_test.dart';
import 'package:adhkari/quran_audio.dart';

void main() {
  group('playlistResumeIndex', () {
    test('finds the requested occurrence of a surah in a playlist', () {
      const sources = [2, 3, 2, 4, 2, 5];
      expect(playlistResumeIndex(sources, 2, 0), 0);
      expect(playlistResumeIndex(sources, 2, 1), 2);
      expect(playlistResumeIndex(sources, 2, 2), 4);
      expect(playlistResumeIndex(sources, 4, 0), 3);
    });

    test('returns null for missing surahs and invalid offsets', () {
      const sources = [1, 2, 3];
      expect(playlistResumeIndex(sources, 4, 0), isNull);
      expect(playlistResumeIndex(sources, 2, 1), isNull);
      expect(playlistResumeIndex(sources, 2, -1), isNull);
      expect(playlistResumeIndex(const [], 1, 0), isNull);
    });
  });

  group('mp3QuranAudioUri', () {
    test('prefers a valid original MP3Quran CDN URL', () {
      final uri = mp3QuranAudioUri({
        'original': {'url': 'https://cdn.mp3quran.net/reciter/surah.mp3'},
        'mp3_64': {'url': 'https://cdn.mp3quran.net/backup/surah.mp3'},
      });
      expect(uri?.path, '/reciter/surah.mp3');
    });

    test('falls back to the medium stream when original is invalid', () {
      final uri = mp3QuranAudioUri({
        'original': {'url': 'http://cdn.mp3quran.net/reciter/surah.mp3'},
        'mp3_64': {'url': 'https://cdn.mp3quran.net/backup/surah.mp3'},
      });
      expect(uri?.path, '/backup/surah.mp3');
    });

    test('rejects non-HTTPS and untrusted hosts', () {
      expect(mp3QuranAudioUri({
        'original': {'url': 'https://example.com/surah.mp3'},
        'mp3_64': {'url': 'http://cdn.mp3quran.net/surah.mp3'},
      }), isNull);
    });

    test('rejects credentials, unexpected ports, fragments and empty paths', () {
      for (final url in [
        'https://user@cdn.mp3quran.net/surah.mp3',
        'https://cdn.mp3quran.net:8443/surah.mp3',
        'https://cdn.mp3quran.net/surah.mp3#fragment',
        'https://cdn.mp3quran.net',
      ]) {
        expect(
          mp3QuranAudioUri({'original': {'url': url}}),
          isNull,
          reason: 'Unexpectedly accepted $url',
        );
      }
    });
  });
}
