import 'dart:io';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

class Voice {
  final String id, name, extension;
  const Voice(this.id, this.name, this.extension);
  Map<String, String> toJson() =>
      {'id': id, 'name': name, 'extension': extension};
  factory Voice.fromJson(Map<String, dynamic> j) =>
      Voice(j['id'], j['name'], j['extension']);
}

class VoiceLibrary {
  final AudioPlayer player = AudioPlayer();
  static const channel = MethodChannel('adhkari/voices');
  Future<Directory> directory() async {
    final base = Platform.isIOS
        ? await getLibraryDirectory()
        : await getApplicationSupportDirectory();
    final dir =
        Directory(path.join(base.path, Platform.isIOS ? 'Sounds' : 'adhan'));
    await dir.create(recursive: true);
    return dir;
  }

  Future<String> filePath(Voice v) async {
    final dir = await directory();
    return path.join(dir.path,
        Platform.isIOS ? 'adhan_${v.id}.wav' : '${v.id}.${v.extension}');
  }

  Future<Voice?> importVoice(String name) async {
    final picked = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions:
            Platform.isIOS ? ['wav'] : ['wav', 'mp3', 'm4a', 'ogg']);
    final source = picked?.files.single.path;
    if (source == null) return null;
    final ext = path.extension(source).toLowerCase().replaceFirst('.', '');
    final file = File(source);
    if (await file.length() > 40 * 1024 * 1024) {
      throw const FormatException('File too large');
    }
    if (Platform.isIOS) await validateIosSound(file);
    final voice =
        Voice(DateTime.now().microsecondsSinceEpoch.toString(), name, ext);
    await file.copy(await filePath(voice));
    if (Platform.isAndroid) await channel.invokeMethod<void>('grant', voice.id);
    return voice;
  }

  Future<void> validateIosSound(File file) async {
    final bytes = await file.readAsBytes();
    if (bytes.length < 44 ||
        String.fromCharCodes(bytes.sublist(0, 4)) != 'RIFF' ||
        String.fromCharCodes(bytes.sublist(8, 12)) != 'WAVE') {
      throw const FormatException('Expected PCM WAV');
    }
    final b = ByteData.sublistView(bytes);
    int pos = 12, rate = 0, format = 0, data = 0;
    while (pos + 8 <= bytes.length) {
      final tag = String.fromCharCodes(bytes.sublist(pos, pos + 4));
      final size = b.getUint32(pos + 4, Endian.little);
      if (pos + 8 + size > bytes.length) {
        throw const FormatException('Invalid WAV');
      }
      if (tag == 'fmt ' && size >= 16) {
        format = b.getUint16(pos + 8, Endian.little);
        rate = b.getUint32(pos + 16, Endian.little);
      }
      if (tag == 'data') data = size;
      pos += 8 + size + (size % 2);
    }
    if ((format != 1 && format != 3) ||
        rate == 0 ||
        data == 0 ||
        data / rate >= 30) {
      throw const FormatException('Use PCM WAV shorter than 30 seconds');
    }
  }

  Future<void> preview(Voice v) async {
    await player.setFilePath(await filePath(v));
    await player.play();
  }

  Future<void> stop() => player.stop();
  Future<void> remove(Voice v) async {
    await stop();
    final f = File(await filePath(v));
    if (await f.exists()) await f.delete();
  }

  Future<void> prepare() async {
    if (!Platform.isAndroid) return;
    final dir = await directory();
    await channel.invokeMethod<void>('grantAll', dir.path);
  }

  void dispose() {
    player.dispose();
  }
}
