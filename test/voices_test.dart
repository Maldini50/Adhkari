import 'package:flutter_test/flutter_test.dart';
import 'package:adhkari/voices.dart';

void main() {
  test('accepts Ogg container signatures only for OGG recordings', () {
    expect(hasAudioSignature('ogg', [0x4f, 0x67, 0x67, 0x53]), isTrue);
    expect(hasAudioSignature('ogg', [0x3c, 0x68, 0x74, 0x6d]), isFalse);
    expect(hasAudioSignature('ogg', [0x4f, 0x67]), isFalse);
  });

  test('accepts ID3 and MPEG frame headers for MP3 recordings', () {
    expect(hasAudioSignature('mp3', [0x49, 0x44, 0x33, 0x04]), isTrue);
    expect(hasAudioSignature('mp3', [0xff, 0xfb, 0x90, 0x64]), isTrue);
    expect(hasAudioSignature('mp3', [0x3c, 0x68, 0x74, 0x6d]), isFalse);
  });
}
