import 'dart:io';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

class Voice {
  final String id, name, extension, source, license;
  const Voice(this.id, this.name, this.extension,
      {this.source = '', this.license = ''});
  Map<String, String> toJson() => {
        'id': id,
        'name': name,
        'extension': extension,
        'source': source,
        'license': license,
      };
  factory Voice.fromJson(Map<String, dynamic> j) => Voice(
        j['id'],
        j['name'],
        j['extension'],
        source: j['source'] ?? '',
        license: j['license'] ?? '',
      );
}

bool hasAudioSignature(String extension, List<int> header) {
  final ext = extension.toLowerCase();
  if (ext == 'ogg') {
    return header.length >= 4 &&
        header[0] == 0x4f && header[1] == 0x67 &&
        header[2] == 0x67 && header[3] == 0x53; // OggS
  }
  if (ext == 'mp3') {
    if (header.length >= 3 &&
        header[0] == 0x49 && header[1] == 0x44 && header[2] == 0x33) {
      return true; // ID3
    }
    return header.length >= 2 && header[0] == 0xff &&
        (header[1] & 0xe0) == 0xe0; // MPEG audio frame sync
  }
  return false;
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

  Future<Voice> downloadCommonsStarter(String name, String fileName) async {
    if (!Platform.isAndroid) {
      throw UnsupportedError('Bundled starter sounds are Android-only');
    }
    const recordings = {
      'Adhan.ogg': {
        'author': 'Aishatu98',
        'license': 'CC0 1.0',
        'extension': 'ogg',
      },
      'Beautiful_adhan.ogg': {
        'author': 'Adam-synagda',
        'license': 'CC0 1.0',
        'extension': 'ogg',
      },
      'Azan.ogg': {
        'author': 'Andrewler',
        'license': 'CC BY-SA 4.0',
        'extension': 'ogg',
      },
      'The_Adhan_-_Muslim_Call_to_Prayer_-_Aaqib_Azeez.mp3': {
        'author': 'Atcovi / Aaqib Azeez',
        'license': 'CC0 1.0',
        'extension': 'mp3',
      },
    };
    final metadata = recordings[fileName];
    if (metadata == null) {
      throw const FormatException('Unknown licensed recording');
    }
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    final voice = Voice(
      id,
      name,
      metadata['extension']!,
      source: 'Wikimedia Commons · ${metadata['author']}',
      license: metadata['license']!,
    );
    final uri = Uri.parse(
        'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent(fileName)}');
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
    File? part;
    try {
      var current = uri;
      HttpClientResponse? response;
      for (int i = 0; i < 5; i++) {
        if (current.scheme != 'https' || current.host.isEmpty) {
          throw const FormatException('Invalid audio URL');
        }
        final request = await client.getUrl(current);
        request.followRedirects = false;
        response = await request.close().timeout(const Duration(seconds: 40));
        if (!response.isRedirect) break;
        final next = response.headers.value(HttpHeaders.locationHeader);
        await response.drain<void>();
        if (next == null) throw const FormatException('Invalid redirect');
        current = current.resolve(next);
      }
      if (response == null || response.statusCode != HttpStatus.ok) {
        throw const HttpException('Audio download failed');
      }
      final mime = response.headers.contentType?.mimeType ?? '';
      if (!mime.startsWith('audio/') && mime != 'application/octet-stream') {
        throw const FormatException('Expected audio file');
      }
      final target = File(await filePath(voice));
      part = File('${target.path}.part');
      final sink = part.openWrite();
      int size = 0;
      try {
        await for (final chunk in response.timeout(const Duration(seconds: 40))) {
          size += chunk.length;
          if (size > 8 * 1024 * 1024) {
            throw const FormatException('Audio file too large');
          }
          sink.add(chunk);
        }
      } finally {
        await sink.close();
      }
      if (size == 0) throw const FormatException('Empty audio file');
      final header = await part.openRead(0, 4).fold<List<int>>(
          <int>[], (bytes, chunk) => bytes..addAll(chunk));
      if (!hasAudioSignature(metadata['extension']!, header)) {
        throw const FormatException('Downloaded file is not a valid audio recording');
      }
      await part.rename(target.path);
      part = null;
      await channel.invokeMethod<void>('grant', voice.id);
      return voice;
    } finally {
      client.close(force: true);
      if (part != null && await part.exists()) await part.delete();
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
