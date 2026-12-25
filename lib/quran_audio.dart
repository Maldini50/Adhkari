import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'quran.dart';
import 'online_reciters.dart';
import 'store.dart';

class Reciter {
  final String id, name, source, license;
  final Map<String, String> urls, files, surahUrls, surahLicenses;
  Reciter(this.id, this.name, this.source, this.license, this.urls, this.files,
      [this.surahUrls = const {}, this.surahLicenses = const {}]);
  factory Reciter.fromJson(Map<String, dynamic> j) => Reciter(
      j['id'],
      j['name'],
      j['source'],
      j['license'],
      Map<String, String>.from(j['urls'] ?? {}),
      Map<String, String>.from(j['files'] ?? {}),
      Map<String, String>.from(j['surahUrls'] ?? {}),
      Map<String, String>.from(j['surahLicenses'] ?? {}));
  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'source': source,
        'license': license,
        'urls': urls,
        'files': files,
        'surahUrls': surahUrls,
        'surahLicenses': surahLicenses
      };
}

class AudioCatalog {
  final LocalStore store;
  final List<Reciter> reciters = [];
  String? active;
  AudioCatalog(this.store);
  Future<void> load() async {
    final raw = await store.readSection('recitations');
    if (raw == null) {
      reciters.add(_starterReciter());
      active = '900001';
      await save();
      return;
    }
    final j = jsonDecode(raw) as Map<String, dynamic>;
    active = j['active'];
    reciters.addAll((j['reciters'] as List).map((v) => Reciter.fromJson(v)));
    if (!reciters.any((r) => r.id == '900001')) {
      reciters.insert(0, _starterReciter());
      active ??= '900001';
      await save();
    }
  }

  Reciter _starterReciter() => Reciter(
        '900001',
        'عاقب عزيز · تلاوات مرَتَّلة',
        'Wikimedia Commons',
        'CC0 1.0 / CC BY-SA 4.0 · per surah',
        {},
        {},
        {
          '1': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 1, Al-Fatiha (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '8': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 8, Al-Anfal (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '10': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 10, Yunus (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '11': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 11, Hud (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '12': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 12, Yusuf (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '13': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 13, Ar-Ra'd (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '14': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 14, Ibrahim (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '15': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 15, Al-Hijr (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '16': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 16, An-Nahl (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '17': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 17, Al-Isra (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '18': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 18, Al-Kahf (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '19': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 19, Maryam (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '20': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 20, Ta-Ha (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '21': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 21, Al-Anbiya (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '22': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 22, Al-Hajj (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '23': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 23, Al-Muʼminun (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '24': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 24, An-Nur (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '25': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 25, Al-Furqan (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '26': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 26, Ash-Shu'ara (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '27': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 27, An-Naml (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '28': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 28, Al-Qasas (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '29': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 29, Al-Ankabut (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '30': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 30, Ar-Rum (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '31': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 31, Luqman (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '32': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 32, As-Sajdah (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '33': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 33, Al-Ahzab (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '34': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 34, Saba (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '35': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 35, Fatir (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '36': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 36, Ya-Sin (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '37': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 37, As-Saaffat (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '38': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 38, Sad (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '39': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 39, Az-Zumar (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '40': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 40, Ghafir (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '41': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 41, Fussilat (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '42': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 42, Ash-Shura (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '43': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 43, Az-Zukhruf (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '44': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 44, Ad-Dukhan (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '45': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 45, Al-Jathiya (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '46': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 46, Al-Ahqaf (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '47': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 47, Muhammad (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '48': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 48, Al-Fath (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '49': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 49, Al-Hujurat (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '50': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 50, Qaf (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '51': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 51, Adh-Dhariyat (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '52': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 52, At-Tur (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '53': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 53, An-Najm (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '54': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 54, Al-Qamar (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '55': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 55, Ar-Rahman (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '56': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 56, Al-Waqi'a (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '57': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 57, Al-Hadid (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '58': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 58, Al-Mujadila (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '59': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 59, Al-Hashr (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '60': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 60, Al-Mumtahanah (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '61': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 61, As-Saff (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '62': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 62, Al-Jumu'ah (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '63': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 63, Al-Munafiqun (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '64': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 64, At-Taghabun (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '65': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 65, At-Talaq (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '66': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 66, At-Tahrim (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '67': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 67, Al-Mulk (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '68': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 68, Al-Qalam (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '69': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 69, Al-Haqqa (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '70': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 70, Al-Maarij (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '73': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 73, Al-Muzzammil (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '74': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 74, Al-Muddaththir (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '75': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 75, Al-Qiyama (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '76': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 76, Al-Insan (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '77': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 77, Al-Mursalat (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '78': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 78, An-Naba (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '79': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 79, An-Nazi'at (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '80': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 80, Abasa (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '81': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 81, At-Takwir (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '82': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 82, Al-Infitar (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '83': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 83, Al-Mutaffifin (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '84': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 84, Al-Inshiqaq (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '85': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 85, Al-Burooj (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '86': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 86, At-Tariq (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '87': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 87, Al-Ala (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '88': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 88, Al-Ghashiyah (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '89': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 89. Al-Fajr (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '90': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 90, Al-Balad (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '91': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 91, Ash-Shams (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '92': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 92, Al-Layl (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '93': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 93, Ad-Dhuha (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '94': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 94, Ash-Sharh (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '95': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 95, At-Tin (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '96': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 96, Al-Alaq (Murattal) v2 - Recitation of the Holy Qur'an.mp3")}',
          '97': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 97, Al-Qadr (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '98': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 98, Al-Bayyina (Murattal) v2- Recitation of the Holy Qur'an.mp3")}',
          '99': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 99, Al-Zalzalah (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '100': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 100, Al-Adiyat (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '101': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 101, Al-Qaria (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '102': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 102, At-Takathur (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '103': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 103, Al-Asr (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '104': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 104, Al-Humazah (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '105': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 105, Al-Fil (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '106': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 106, Quraysh (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '107': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 107, Al-Ma'un (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '108': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 108, Al-Kawthar (Mujawwad) - Recitation of the Holy Qur'an.mp3")}',
          '109': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 109, Al-Kafirun (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '110': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 110, An-Nasr (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '111': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 111, Al-Masad (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '112': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 112, Al-Ikhlas (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '113': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 113, Al-Falaq (Murattal) - Recitation of the Holy Qur'an.mp3")}',
          '114': 'https://commons.wikimedia.org/wiki/Special:Redirect/file/${Uri.encodeComponent("Chapter 114, Al-Nas (Murattal) - Recitation of the Holy Qur'an.mp3")}',
        },
        {
          for (final n in ['52', '63', '64', '70', '75', '76', '78', '79',
            '80', '81', '82', '85', '93', '95', '96', '97', '98', '99',
            '100', '101', '102', '108', '112'])
            n: 'CC BY-SA 4.0',
        },
      );

  Future<void> save() => store.writeSection(
      'recitations',
      jsonEncode({
        'active': active,
        'reciters': reciters.map((r) => r.toJson()).toList()
      }));
  Reciter? get current => reciters.where((r) => r.id == active).firstOrNull;
  Future<Directory> directory(String id) async {
    if (!RegExp(r'^\d+$').hasMatch(id)) throw const FormatException();
    final root = await getApplicationSupportDirectory();
    final dir = Directory(path.join(root.path, 'quran_audio', id));
    await dir.create(recursive: true);
    return dir;
  }

  bool validKey(String key, QuranCorpus c) {
    final m = RegExp(r'^(\d{1,3}):(\d{1,3})$').firstMatch(key);
    if (m == null) return false;
    final s = int.parse(m.group(1)!);
    final a = int.parse(m.group(2)!);
    return s >= 1 && s <= 114 && a >= 1 && a <= c.surahs[s - 1].count;
  }

  Future<void> importManifest(QuranCorpus c) async {
    final pick = await FilePicker.platform
        .pickFiles(type: FileType.custom, allowedExtensions: ['json']);
    if (pick?.files.single.path == null) return;
    final f = File(pick!.files.single.path!);
    if (await f.length() > 4 * 1024 * 1024) throw const FormatException();
    final j = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
    final name = (j['name'] as String? ?? '').trim(),
        source = (j['source'] as String? ?? '').trim(),
        license = (j['license'] as String? ?? '').trim();
    if (name.isEmpty || source.isEmpty || license.isEmpty) {
      throw const FormatException();
    }
    final urls = Map<String, String>.from(j['verses'] as Map);
    if (urls.isEmpty ||
        urls.entries.any((e) =>
            !validKey(e.key, c) ||
            Uri.tryParse(e.value)?.scheme != 'https' ||
            Uri.tryParse(e.value)?.host.isEmpty != false)) {
      throw const FormatException();
    }
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    reciters.add(Reciter(id, name, source, license, urls, {}));
    active = id;
    await save();
  }

  Future<void> importFiles(QuranCorpus c, String name) async {
    final pick = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['mp3', 'm4a', 'wav'],
        allowMultiple: true);
    if (pick == null) return;
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    final dir = await directory(id);
    final files = <String, String>{};
    for (final f in pick.files) {
      if (f.path == null) continue;
      final m = RegExp(r'^(\d{3})(\d{3})\.(mp3|m4a|wav)$', caseSensitive: false)
          .firstMatch(f.name);
      if (m == null) continue;
      final key = '${int.parse(m.group(1)!)}:${int.parse(m.group(2)!)}';
      if (!validKey(key, c)) continue;
      final dest = '${key.replaceAll(':', '_')}.${m.group(3)!.toLowerCase()}';
      await File(f.path!).copy(path.join(dir.path, dest));
      files[key] = dest;
    }
    if (files.isEmpty) throw const FormatException();
    reciters
        .add(Reciter(id, name, 'User provided', 'User provided', {}, files));
    active = id;
    await save();
  }

  Future<String?> localSurah(Reciter r, int surah) async {
    final file = r.files['surah:$surah'];
    if (file == null || path.basename(file) != file) return null;
    final p = path.join((await directory(r.id)).path, file);
    return await File(p).exists() ? p : null;
  }

  Future<void> downloadSurah(Reciter r, int surah) async {
    final url = r.surahUrls['$surah'];
    if (url == null) throw const FormatException('No surah URL');
    if (await localSurah(r, surah) != null) return;
    var uri = Uri.parse(url);
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
    File? part;
    try {
      HttpClientResponse? response;
      for (int i = 0; i < 5; i++) {
        if (uri.scheme != 'https' || uri.host.isEmpty) throw const FormatException();
        final request = await client.getUrl(uri);
        request.followRedirects = false;
        response = await request.close().timeout(const Duration(seconds: 45));
        if (!response.isRedirect) break;
        final next = response.headers.value(HttpHeaders.locationHeader);
        await response.drain<void>();
        if (next == null) throw const FormatException('Invalid redirect');
        uri = uri.resolve(next);
      }
      if (response == null || response.statusCode != 200) throw const HttpException('Download failed');
      final mime = response.headers.contentType?.mimeType ?? '';
      if (!mime.startsWith('audio/') && mime != 'application/octet-stream') throw const FormatException('Expected audio');
      final name = 'surah_${surah.toString().padLeft(3, '0')}.mp3';
      final target = File(path.join((await directory(r.id)).path, name));
      part = File('${target.path}.part');
      final sink = part.openWrite();
      int size = 0;
      try {
        await for (final chunk in response.timeout(const Duration(seconds: 45))) {
          size += chunk.length;
          if (size > 100 * 1024 * 1024) throw const FormatException('File too large');
          sink.add(chunk);
        }
      } finally { await sink.close(); }
      if (size == 0) throw const FormatException('Empty audio');
      await part.rename(target.path);
      part = null;
      r.files['surah:$surah'] = name;
      await save();
    } finally {
      client.close(force: true);
      if (part != null && await part.exists()) await part.delete();
    }
  }

  Future<String?> local(Reciter r, String key) async {
    final file = r.files[key];
    if (file == null || path.basename(file) != file) return null;
    final p = path.join((await directory(r.id)).path, file);
    return await File(p).exists() ? p : null;
  }

  Future<void> download(Reciter r, String key) async {
    if (await local(r, key) != null) return;
    final url = r.urls[key];
    if (url == null) throw const FormatException('No URL');
    var uri = Uri.parse(url);
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    File? part;
    try {
      HttpClientResponse? response;
      for (int i = 0; i < 4; i++) {
        if (uri.scheme != 'https' || uri.host.isEmpty) {
          throw const FormatException();
        }
        final req = await client.getUrl(uri);
        req.followRedirects = false;
        response = await req.close().timeout(const Duration(seconds: 40));
        if (response.isRedirect) {
          final next = response.headers.value(HttpHeaders.locationHeader);
          await response.drain<void>();
          if (next == null) throw const FormatException();
          uri = uri.resolve(next);
          continue;
        }
        break;
      }
      if (response == null || response.statusCode != 200) {
        throw const HttpException('Download failed');
      }
      final contentType = response.headers.contentType?.mimeType ?? '';
      if (!contentType.startsWith('audio/') &&
          contentType != 'application/octet-stream') {
        throw const FormatException('Expected audio');
      }
      final file = '${key.replaceAll(':', '_')}.mp3';
      final dest = File(path.join((await directory(r.id)).path, file));
      part = File('${dest.path}.part');
      final sink = part.openWrite();
      int size = 0;
      try {
        await for (final chunk
            in response.timeout(const Duration(seconds: 40))) {
          size += chunk.length;
          if (size > 25 * 1024 * 1024) {
            throw const FormatException('File too large');
          }
          sink.add(chunk);
        }
      } finally {
        await sink.close();
      }
      if (size == 0) throw const FormatException();
      await part.rename(dest.path);
      part = null;
      r.files[key] = file;
      await save();
    } finally {
      client.close(force: true);
      if (part != null && await part.exists()) await part.delete();
    }
  }

  Future<void> remove(Reciter r) async {
    reciters.remove(r);
    if (active == r.id) active = reciters.firstOrNull?.id;
    await save();
    final dir = await directory(r.id);
    await dir.delete(recursive: true);
  }
}

class QuranAudioPlayer {
  final LocalStore store;
  final player = AudioPlayer();
  bool looping = false;
  QuranAudioPlayer(this.store);
  Future<bool> play(Ayah a) async {
    try {
      final cat = AudioCatalog(store);
      await cat.load();
      final r = cat.current;
      if (r == null) return false;
      final file = await cat.local(r, a.key);
      if (file != null) {
        await player.setFilePath(file);
      } else {
        final url = r.urls[a.key];
        if (url != null && Uri.tryParse(url)?.scheme == 'https') {
          await player.setUrl(url);
        } else {
          return await _playOnlineAyah(a);
        }
      }
      await player.setLoopMode(looping ? LoopMode.one : LoopMode.off);
      unawaited(player.play().catchError((Object _) {}));
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Plays the selected online recitation's single-ayah clip.
  /// The recitation code is persisted by the reciter catalogue so the
  /// mushaf and the audio library always use the same selected recitation.
  Future<bool> _playOnlineAyah(Ayah ayah) async {
    final saved = await store.readSection('onlineRecitation');
    final code = saved == null ? null : (jsonDecode(saved) as String).trim();
    if (code == null ||
        !RegExp(r'^[a-z0-9-]+/r[0-9]+
    try {
      final catalog = AudioCatalog(store);
      await catalog.load();
      final localFile = await catalog.localSurah(reciter, surah);
      if (localFile != null) {
        await player.setFilePath(localFile);
        await player.setLoopMode(looping ? LoopMode.one : LoopMode.off);
        unawaited(player.play().catchError((Object _) {}));
        return true;
      }
      final fullSurahUrl = reciter.surahUrls['$surah'];
      if (fullSurahUrl != null) {
        final uri = Uri.tryParse(fullSurahUrl);
        if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return false;
        await player.setUrl(fullSurahUrl);
        await player.setLoopMode(looping ? LoopMode.one : LoopMode.off);
        unawaited(player.play().catchError((Object _) {}));
        return true;
      }
      final sources = <AudioSource>[];
      for (int verse = 1; verse <= verseCount; verse++) {
        final key = '$surah:$verse';
        final file = await catalog.local(reciter, key);
        if (file != null) {
          sources.add(AudioSource.file(file));
          continue;
        }
        final url = reciter.urls[key];
        if (url == null) continue;
        final uri = Uri.tryParse(url);
        if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) continue;
        sources.add(AudioSource.uri(uri));
      }
      if (sources.isEmpty) return false;
      await player.setAudioSources(sources);
      await player.setLoopMode(looping ? LoopMode.one : LoopMode.off);
      unawaited(player.play().catchError((Object _) {}));
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> playRemote(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      throw const FormatException('Invalid audio URL');
    }
    await player.setAudioSource(AudioSource.uri(uri));
    await player.setLoopMode(looping ? LoopMode.one : LoopMode.off);
    unawaited(player.play().catchError((Object _) {}));
  }

  Future<void> repeat() async {
    looping = !looping;
    await player.setLoopMode(looping ? LoopMode.one : LoopMode.off);
  }

  Future<void> stop() async {
    looping = false;
    await player.stop();
  }

  void dispose() {
    player.dispose();
  }
}

class QuranAudioPage extends StatefulWidget {
  final bool ar;
  final LocalStore store;
  final QuranCorpus corpus;
  const QuranAudioPage(
      {super.key, required this.ar, required this.store, required this.corpus});
  @override
  State<QuranAudioPage> createState() => _QuranAudioPageState();
}

class _QuranAudioPageState extends State<QuranAudioPage> {
  late final AudioCatalog cat = AudioCatalog(widget.store);
  late final Future<void> loaded = cat.load();
  late final QuranAudioPlayer audio = QuranAudioPlayer(widget.store);
  final search = TextEditingController();
  String filter = '';
  int selectedSurah = 1;
  String tr(String a, String e) => widget.ar ? a : e;
  @override
  void dispose() {
    search.dispose();
    audio.dispose();
    super.dispose();
  }
  void msg(String s) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));
    }
  }

  Future<void> add(bool manifest) async {
    final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: Text(tr('حقوق التسجيل', 'Recording rights')),
                content: Text(tr(
                    'أؤكد أن لدي حق استخدام هذه التسجيلات وروابطها.',
                    'I confirm I have permission to use these recordings and links.')),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: Text(tr('إلغاء', 'Cancel'))),
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: Text(tr('متابعة', 'Continue')))
                ]));
    if (confirm != true || !mounted) return;
    try {
      if (manifest) {
        await cat.importManifest(widget.corpus);
      } else {
        final ctl = TextEditingController();
        final name = await showDialog<String>(
            context: context,
            builder: (ctx) => AlertDialog(
                    title: Text(tr('اسم القارئ', 'Reciter name')),
                    content: TextField(controller: ctl),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(ctx, ctl.text.trim()),
                          child: Text(tr('اختيار الملفات', 'Choose files')))
                    ]));
        ctl.dispose();
        if (name == null || name.isEmpty) return;
        await cat.importFiles(widget.corpus, name);
      }
      if (mounted) setState(() {});
    } catch (_) {
      msg(tr('تعذر الاستيراد. تحقق من صيغة الملفات والمراجع.',
          'Import failed. Check file format and references.'));
    }
  }

  Future<void> downloadSurah(Reciter reciter) async {
    if (reciter.urls.isEmpty) {
      msg(tr('هذا القارئ لا يحتوي على روابط تنزيل.', 'This reciter has no downloadable links.'));
      return;
    }
    int selected = 1;
    int completed = 0;
    int missing = 0;
    bool running = false;
    bool finished = false;
    bool cancelRequested = false;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, update) {
          final surah = widget.corpus.surahs[selected - 1];
          final already = List.generate(surah.count, (i) => '${selected}:${i + 1}')
              .where((key) => reciter.files.containsKey(key)).length;
          return AlertDialog(
            title: Text(tr('تنزيل سورة للاستماع دون إنترنت', 'Download a surah for offline listening')),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButton<int>(
                  isExpanded: true,
                  value: selected,
                  items: [
                    for (final item in widget.corpus.surahs)
                      DropdownMenuItem(
                        value: item.number,
                        child: Text('${item.number}. ${widget.ar ? item.name : item.english}'),
                      ),
                  ],
                  onChanged: running || finished ? null : (v) => update(() => selected = v ?? 1),
                ),
                Text(tr('المحفوظ بالفعل: ', 'Already saved: ') + '$already / ${surah.count}'),
                if (running || finished) ...[
                  const SizedBox(height: 12),
                  LinearProgressIndicator(value: surah.count == 0 ? 0 : completed / surah.count),
                  const SizedBox(height: 8),
                  Text('$completed / ${surah.count}' + (missing > 0 ? ' · ' + tr('روابط ناقصة: ', 'Missing links: ') + '$missing' : '')),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: running
                    ? () => update(() => cancelRequested = true)
                    : () => Navigator.pop(dialogContext),
                child: Text(running
                    ? tr('إيقاف التنزيل', 'Stop download')
                    : finished
                        ? tr('إغلاق', 'Close')
                        : tr('إلغاء', 'Cancel')),
              ),
              FilledButton(
                onPressed: running || finished ? null : () async {
                  update(() { running = true; completed = 0; missing = 0; cancelRequested = false; });
                  for (int verse = 1; verse <= surah.count && !cancelRequested; verse++) {
                    final key = '$selected:$verse';
                    if (reciter.files.containsKey(key)) {
                      completed++;
                    } else if (!reciter.urls.containsKey(key)) {
                      missing++;
                      completed++;
                    } else {
                      try {
                        await cat.download(reciter, key);
                      } catch (_) {
                        missing++;
                      }
                      completed++;
                    }
                    update(() {});
                  }
                  update(() { running = false; finished = true; });
                  if (mounted) setState(() {});
                },
                child: Text(tr('تنزيل', 'Download')),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> clearOffline(Reciter reciter) async {
    for (final key in [...reciter.urls.keys, ...reciter.surahUrls.keys.map((k) => 'surah:$k')]) {
      final file = reciter.files.remove(key);
      if (file == null || path.basename(file) != file) continue;
      final target = File(path.join((await cat.directory(reciter.id)).path, file));
      if (await target.exists()) await target.delete();
    }
    await cat.save();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: Text(tr('مكتبة التلاوات', 'Recitation library'))),
      body: FutureBuilder<void>(
          future: loaded,
          builder: (_, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            final visible = cat.reciters.where((r) =>
                r.name.toLowerCase().contains(filter.toLowerCase()) ||
                r.source.toLowerCase().contains(filter.toLowerCase())).toList();
            return ListView(padding: const EdgeInsets.all(16), children: [
              Text(tr(
                  'أضف ملفات مسموحًا بها باسم 001001.mp3 لكل آية، أو استورد ملف روابط JSON موثقًا.',
                  'Add authorized per-verse files named 001001.mp3, or import a documented JSON link manifest.')),
              const SizedBox(height: 12),
              Text(tr('تشغيل سورة كاملة', 'Play a complete surah'),
                  style: Theme.of(context).textTheme.titleMedium),
              DropdownButton<int>(
                isExpanded: true,
                value: selectedSurah,
                items: [
                  for (final item in widget.corpus.surahs)
                    DropdownMenuItem(
                      value: item.number,
                      child: Text('${item.number}. ${widget.ar ? item.name : item.english}'),
                    ),
                ],
                onChanged: (v) => setState(() => selectedSurah = v ?? 1),
              ),
              if (cat.current != null)
                Wrap(spacing: 8, children: [
                  FilledButton.icon(
                    onPressed: () async {
                      final chapter = widget.corpus.surahs[selectedSurah - 1];
                      final ok = await audio.playSurah(
                          cat.current!, selectedSurah, chapter.count);
                      if (!ok) msg(tr('لا توجد آيات صوتية متاحة لهذه السورة. أضف روابط أو ملفات مرخصة أولًا.',
                          'No audio verses are available for this surah. Add authorized links or files first.'));
                    },
                    icon: const Icon(Icons.play_arrow),
                    label: Text(tr('تشغيل السورة', 'Play surah')),
                  ),
                  OutlinedButton.icon(
                    onPressed: audio.stop,
                    icon: const Icon(Icons.stop),
                    label: Text(tr('إيقاف', 'Stop')),
                  ),
                ]),
              OnlineRecitersCard(
                ar: widget.ar,
                surahNumber: selectedSurah,
                onPlay: audio.playRemote,
                onRecitationSelected: (code) =>
                    widget.store.writeSection('onlineRecitation', jsonEncode(code)),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: search,
                decoration: InputDecoration(
                  labelText: tr('ابحث عن قارئ', 'Search reciters'),
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: filter.isEmpty ? null : IconButton(
                    onPressed: () {
                      search.clear();
                      setState(() => filter = '');
                    },
                    icon: const Icon(Icons.clear),
                  ),
                ),
                onChanged: (v) => setState(() => filter = v.trim()),
              ),
              OutlinedButton(
                  onPressed: () => add(false),
                  child: Text(tr('إضافة ملفات قارئ', 'Add reciter files'))),
              OutlinedButton(
                  onPressed: () => add(true),
                  child:
                      Text(tr('استيراد روابط قارئ', 'Import reciter links'))),
              if (cat.current != null && cat.current!.surahUrls.isNotEmpty) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(tr('مكتبة جاهزة · 105 سورة بتراخيص مفتوحة', 'Starter library · 105 surahs (CC0 / CC BY-SA 4.0)'), style: Theme.of(context).textTheme.titleSmall),
                        const SizedBox(height: 4),
                        Text(tr('بصوت عاقب عزيز. الترخيص يختلف حسب السورة: CC0 أو CC BY-SA 4.0. تسجيلات CC BY-SA تُعرض دون تعديل مع نسبها لصاحبها ورابط الترخيص. البث يحتاج إنترنت والتنزيل اختياري. السور 2–7 و9 و71–72 غير متاحة في المجموعة الحالية.', 'Recited by Aaqib Azeez. License varies by surah: CC0 or CC BY-SA 4.0. CC BY-SA recordings are provided unmodified with attribution and a license link. Streaming needs internet; downloads are optional. Surahs 2–7, 9, 71 and 72 are not in this starter set.'), style: Theme.of(context).textTheme.bodySmall),
                        Text('${tr("ترخيص السورة المحددة: ", "Selected surah license: ")}${cat.current!.surahLicenses["$selectedSurah"] ?? "CC0 1.0"}', style: Theme.of(context).textTheme.bodySmall),
                        Text('Attribution: Aaqib Azeez / Atcovi · CC BY-SA 4.0: https://creativecommons.org/licenses/by-sa/4.0/', style: Theme.of(context).textTheme.bodySmall),
                        TextButton(
                          onPressed: cat.current!.surahUrls.containsKey('$selectedSurah')
                              ? () async {
                                  try {
                                    await cat.downloadSurah(cat.current!, selectedSurah);
                                    if (mounted) { setState(() {}); msg(tr('تم حفظ السورة على الجهاز.', 'Surah saved on this device.')); }
                                  } catch (_) { msg(tr('تعذر تنزيل السورة. تحقق من اتصال الإنترنت.', 'Could not download the surah. Check your connection.')); }
                                }
                              : null,
                          child: Text(tr('تنزيل السورة المحددة دون إنترنت', 'Download selected surah for offline use')),
                        ),
                        Text(tr('ملفات محفوظة: ', 'Saved files: ') + cat.current!.files.length.toString()),
                        TextButton.icon(
                          onPressed: cat.current!.files.keys.any((k) => k.startsWith('surah:')) ? () async { await clearOffline(cat.current!); } : null,
                          icon: const Icon(Icons.delete_sweep_outlined),
                          label: Text(tr('مسح تنزيلات السور', 'Clear surah downloads')),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              if (cat.current != null && cat.current!.urls.isNotEmpty) ...[
                OutlinedButton.icon(
                  onPressed: () => downloadSurah(cat.current!),
                  icon: const Icon(Icons.download_for_offline_outlined),
                  label: Text(tr('تنزيل سورة للقارئ المحدد', 'Download a surah for selected reciter')),
                ),
                Text(
                  tr('المحفوظ دون إنترنت: ', 'Saved offline: ') +
                      cat.current!.files.length.toString(),
                  textAlign: TextAlign.center,
                ),
                TextButton.icon(
                  onPressed: cat.current!.files.isEmpty
                      ? null
                      : () async => clearOffline(cat.current!),
                  icon: const Icon(Icons.delete_sweep_outlined),
                  label: Text(tr('مسح التنزيلات فقط', 'Clear downloads only')),
                ),
              ],
              if (visible.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(tr('لا يوجد قراء مطابقون. أضف قارئًا من الملفات أو الروابط المصرح بها.',
                      'No matching reciters. Add a reciter from authorized files or links.')),
                ),
              for (final r in visible)
                RadioListTile<String>(
                    value: r.id,
                    groupValue: cat.active,
                    title: Text(r.name),
                    subtitle: Text('${r.source} · ${r.license}'),
                    onChanged: (v) async {
                      cat.active = v;
                      await cat.save();
                      if (mounted) setState(() {});
                    },
                    secondary: IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () async {
                          final yes = await showDialog<bool>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                      title: Text(tr('حذف القارئ وملفاته؟',
                                          'Delete reciter and files?')),
                                      actions: [
                                        TextButton(
                                            onPressed: () =>
                                                Navigator.pop(ctx, false),
                                            child: Text(tr('إلغاء', 'Cancel'))),
                                        TextButton(
                                            onPressed: () =>
                                                Navigator.pop(ctx, true),
                                            child: Text(tr('حذف', 'Delete')))
                                      ]));
                          if (yes == true) {
                            await cat.remove(r);
                            if (mounted) setState(() {});
                          }
                        })),
            ]);
          }));
}
).hasMatch(code)) {
      return false;
    }
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final uri = Uri.https(
        'api.mp3quran.net',
        '/v4/recitations/$code/surahs/${ayah.surah}/clip',
        {'ayah': ayah.aya.toString()},
      );
      for (var attempt = 0; attempt < 4; attempt++) {
        final request = await client.getUrl(uri);
        request.followRedirects = false;
        final response =
            await request.close().timeout(const Duration(seconds: 25));
        if (response.statusCode == HttpStatus.found) {
          final location = response.headers.value(HttpHeaders.locationHeader);
          await response.drain<void>();
          if (location == null) return false;
          final audioUri = uri.resolve(location);
          if (audioUri.scheme != 'https' ||
              (audioUri.host != 'cdn.mp3quran.net' &&
                  audioUri.host != 'api.mp3quran.net')) {
            return false;
          }
          await player.setUrl(audioUri.toString());
          await player.setLoopMode(looping ? LoopMode.one : LoopMode.off);
          unawaited(player.play().catchError((Object _) {}));
          return true;
        }
        if (response.statusCode == HttpStatus.accepted && attempt < 3) {
          final seconds = int.tryParse(
                  response.headers.value(HttpHeaders.retryAfterHeader) ?? '') ??
              2;
          await response.drain<void>();
          await Future<void>.delayed(
              Duration(seconds: seconds.clamp(1, 10).toInt()));
          continue;
        }
        await response.drain<void>();
        return false;
      }
      return false;
    } catch (_) {
      return false;
    } finally {
      client.close(force: true);
    }
  }

  Future<bool> playSurah(Reciter reciter, int surah, int verseCount) async {
    try {
      final catalog = AudioCatalog(store);
      await catalog.load();
      final localFile = await catalog.localSurah(reciter, surah);
      if (localFile != null) {
        await player.setFilePath(localFile);
        await player.setLoopMode(looping ? LoopMode.one : LoopMode.off);
        unawaited(player.play().catchError((Object _) {}));
        return true;
      }
      final fullSurahUrl = reciter.surahUrls['$surah'];
      if (fullSurahUrl != null) {
        final uri = Uri.tryParse(fullSurahUrl);
        if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return false;
        await player.setUrl(fullSurahUrl);
        await player.setLoopMode(looping ? LoopMode.one : LoopMode.off);
        unawaited(player.play().catchError((Object _) {}));
        return true;
      }
      final sources = <AudioSource>[];
      for (int verse = 1; verse <= verseCount; verse++) {
        final key = '$surah:$verse';
        final file = await catalog.local(reciter, key);
        if (file != null) {
          sources.add(AudioSource.file(file));
          continue;
        }
        final url = reciter.urls[key];
        if (url == null) continue;
        final uri = Uri.tryParse(url);
        if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) continue;
        sources.add(AudioSource.uri(uri));
      }
      if (sources.isEmpty) return false;
      await player.setAudioSources(sources);
      await player.setLoopMode(looping ? LoopMode.one : LoopMode.off);
      unawaited(player.play().catchError((Object _) {}));
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> playRemote(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      throw const FormatException('Invalid audio URL');
    }
    await player.setAudioSource(AudioSource.uri(uri));
    await player.setLoopMode(looping ? LoopMode.one : LoopMode.off);
    unawaited(player.play().catchError((Object _) {}));
  }

  Future<void> repeat() async {
    looping = !looping;
    await player.setLoopMode(looping ? LoopMode.one : LoopMode.off);
  }

  Future<void> stop() async {
    looping = false;
    await player.stop();
  }

  void dispose() {
    player.dispose();
  }
}

class QuranAudioPage extends StatefulWidget {
  final bool ar;
  final LocalStore store;
  final QuranCorpus corpus;
  const QuranAudioPage(
      {super.key, required this.ar, required this.store, required this.corpus});
  @override
  State<QuranAudioPage> createState() => _QuranAudioPageState();
}

class _QuranAudioPageState extends State<QuranAudioPage> {
  late final AudioCatalog cat = AudioCatalog(widget.store);
  late final Future<void> loaded = cat.load();
  late final QuranAudioPlayer audio = QuranAudioPlayer(widget.store);
  final search = TextEditingController();
  String filter = '';
  int selectedSurah = 1;
  String tr(String a, String e) => widget.ar ? a : e;
  @override
  void dispose() {
    search.dispose();
    audio.dispose();
    super.dispose();
  }
  void msg(String s) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));
    }
  }

  Future<void> add(bool manifest) async {
    final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: Text(tr('حقوق التسجيل', 'Recording rights')),
                content: Text(tr(
                    'أؤكد أن لدي حق استخدام هذه التسجيلات وروابطها.',
                    'I confirm I have permission to use these recordings and links.')),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: Text(tr('إلغاء', 'Cancel'))),
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: Text(tr('متابعة', 'Continue')))
                ]));
    if (confirm != true || !mounted) return;
    try {
      if (manifest) {
        await cat.importManifest(widget.corpus);
      } else {
        final ctl = TextEditingController();
        final name = await showDialog<String>(
            context: context,
            builder: (ctx) => AlertDialog(
                    title: Text(tr('اسم القارئ', 'Reciter name')),
                    content: TextField(controller: ctl),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(ctx, ctl.text.trim()),
                          child: Text(tr('اختيار الملفات', 'Choose files')))
                    ]));
        ctl.dispose();
        if (name == null || name.isEmpty) return;
        await cat.importFiles(widget.corpus, name);
      }
      if (mounted) setState(() {});
    } catch (_) {
      msg(tr('تعذر الاستيراد. تحقق من صيغة الملفات والمراجع.',
          'Import failed. Check file format and references.'));
    }
  }

  Future<void> downloadSurah(Reciter reciter) async {
    if (reciter.urls.isEmpty) {
      msg(tr('هذا القارئ لا يحتوي على روابط تنزيل.', 'This reciter has no downloadable links.'));
      return;
    }
    int selected = 1;
    int completed = 0;
    int missing = 0;
    bool running = false;
    bool finished = false;
    bool cancelRequested = false;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, update) {
          final surah = widget.corpus.surahs[selected - 1];
          final already = List.generate(surah.count, (i) => '${selected}:${i + 1}')
              .where((key) => reciter.files.containsKey(key)).length;
          return AlertDialog(
            title: Text(tr('تنزيل سورة للاستماع دون إنترنت', 'Download a surah for offline listening')),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButton<int>(
                  isExpanded: true,
                  value: selected,
                  items: [
                    for (final item in widget.corpus.surahs)
                      DropdownMenuItem(
                        value: item.number,
                        child: Text('${item.number}. ${widget.ar ? item.name : item.english}'),
                      ),
                  ],
                  onChanged: running || finished ? null : (v) => update(() => selected = v ?? 1),
                ),
                Text(tr('المحفوظ بالفعل: ', 'Already saved: ') + '$already / ${surah.count}'),
                if (running || finished) ...[
                  const SizedBox(height: 12),
                  LinearProgressIndicator(value: surah.count == 0 ? 0 : completed / surah.count),
                  const SizedBox(height: 8),
                  Text('$completed / ${surah.count}' + (missing > 0 ? ' · ' + tr('روابط ناقصة: ', 'Missing links: ') + '$missing' : '')),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: running
                    ? () => update(() => cancelRequested = true)
                    : () => Navigator.pop(dialogContext),
                child: Text(running
                    ? tr('إيقاف التنزيل', 'Stop download')
                    : finished
                        ? tr('إغلاق', 'Close')
                        : tr('إلغاء', 'Cancel')),
              ),
              FilledButton(
                onPressed: running || finished ? null : () async {
                  update(() { running = true; completed = 0; missing = 0; cancelRequested = false; });
                  for (int verse = 1; verse <= surah.count && !cancelRequested; verse++) {
                    final key = '$selected:$verse';
                    if (reciter.files.containsKey(key)) {
                      completed++;
                    } else if (!reciter.urls.containsKey(key)) {
                      missing++;
                      completed++;
                    } else {
                      try {
                        await cat.download(reciter, key);
                      } catch (_) {
                        missing++;
                      }
                      completed++;
                    }
                    update(() {});
                  }
                  update(() { running = false; finished = true; });
                  if (mounted) setState(() {});
                },
                child: Text(tr('تنزيل', 'Download')),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> clearOffline(Reciter reciter) async {
    for (final key in [...reciter.urls.keys, ...reciter.surahUrls.keys.map((k) => 'surah:$k')]) {
      final file = reciter.files.remove(key);
      if (file == null || path.basename(file) != file) continue;
      final target = File(path.join((await cat.directory(reciter.id)).path, file));
      if (await target.exists()) await target.delete();
    }
    await cat.save();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: Text(tr('مكتبة التلاوات', 'Recitation library'))),
      body: FutureBuilder<void>(
          future: loaded,
          builder: (_, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            final visible = cat.reciters.where((r) =>
                r.name.toLowerCase().contains(filter.toLowerCase()) ||
                r.source.toLowerCase().contains(filter.toLowerCase())).toList();
            return ListView(padding: const EdgeInsets.all(16), children: [
              Text(tr(
                  'أضف ملفات مسموحًا بها باسم 001001.mp3 لكل آية، أو استورد ملف روابط JSON موثقًا.',
                  'Add authorized per-verse files named 001001.mp3, or import a documented JSON link manifest.')),
              const SizedBox(height: 12),
              Text(tr('تشغيل سورة كاملة', 'Play a complete surah'),
                  style: Theme.of(context).textTheme.titleMedium),
              DropdownButton<int>(
                isExpanded: true,
                value: selectedSurah,
                items: [
                  for (final item in widget.corpus.surahs)
                    DropdownMenuItem(
                      value: item.number,
                      child: Text('${item.number}. ${widget.ar ? item.name : item.english}'),
                    ),
                ],
                onChanged: (v) => setState(() => selectedSurah = v ?? 1),
              ),
              if (cat.current != null)
                Wrap(spacing: 8, children: [
                  FilledButton.icon(
                    onPressed: () async {
                      final chapter = widget.corpus.surahs[selectedSurah - 1];
                      final ok = await audio.playSurah(
                          cat.current!, selectedSurah, chapter.count);
                      if (!ok) msg(tr('لا توجد آيات صوتية متاحة لهذه السورة. أضف روابط أو ملفات مرخصة أولًا.',
                          'No audio verses are available for this surah. Add authorized links or files first.'));
                    },
                    icon: const Icon(Icons.play_arrow),
                    label: Text(tr('تشغيل السورة', 'Play surah')),
                  ),
                  OutlinedButton.icon(
                    onPressed: audio.stop,
                    icon: const Icon(Icons.stop),
                    label: Text(tr('إيقاف', 'Stop')),
                  ),
                ]),
              OnlineRecitersCard(
                ar: widget.ar,
                surahNumber: selectedSurah,
                onPlay: audio.playRemote,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: search,
                decoration: InputDecoration(
                  labelText: tr('ابحث عن قارئ', 'Search reciters'),
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: filter.isEmpty ? null : IconButton(
                    onPressed: () {
                      search.clear();
                      setState(() => filter = '');
                    },
                    icon: const Icon(Icons.clear),
                  ),
                ),
                onChanged: (v) => setState(() => filter = v.trim()),
              ),
              OutlinedButton(
                  onPressed: () => add(false),
                  child: Text(tr('إضافة ملفات قارئ', 'Add reciter files'))),
              OutlinedButton(
                  onPressed: () => add(true),
                  child:
                      Text(tr('استيراد روابط قارئ', 'Import reciter links'))),
              if (cat.current != null && cat.current!.surahUrls.isNotEmpty) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(tr('مكتبة جاهزة · 105 سورة بتراخيص مفتوحة', 'Starter library · 105 surahs (CC0 / CC BY-SA 4.0)'), style: Theme.of(context).textTheme.titleSmall),
                        const SizedBox(height: 4),
                        Text(tr('بصوت عاقب عزيز. الترخيص يختلف حسب السورة: CC0 أو CC BY-SA 4.0. تسجيلات CC BY-SA تُعرض دون تعديل مع نسبها لصاحبها ورابط الترخيص. البث يحتاج إنترنت والتنزيل اختياري. السور 2–7 و9 و71–72 غير متاحة في المجموعة الحالية.', 'Recited by Aaqib Azeez. License varies by surah: CC0 or CC BY-SA 4.0. CC BY-SA recordings are provided unmodified with attribution and a license link. Streaming needs internet; downloads are optional. Surahs 2–7, 9, 71 and 72 are not in this starter set.'), style: Theme.of(context).textTheme.bodySmall),
                        Text('${tr("ترخيص السورة المحددة: ", "Selected surah license: ")}${cat.current!.surahLicenses["$selectedSurah"] ?? "CC0 1.0"}', style: Theme.of(context).textTheme.bodySmall),
                        Text('Attribution: Aaqib Azeez / Atcovi · CC BY-SA 4.0: https://creativecommons.org/licenses/by-sa/4.0/', style: Theme.of(context).textTheme.bodySmall),
                        TextButton(
                          onPressed: cat.current!.surahUrls.containsKey('$selectedSurah')
                              ? () async {
                                  try {
                                    await cat.downloadSurah(cat.current!, selectedSurah);
                                    if (mounted) { setState(() {}); msg(tr('تم حفظ السورة على الجهاز.', 'Surah saved on this device.')); }
                                  } catch (_) { msg(tr('تعذر تنزيل السورة. تحقق من اتصال الإنترنت.', 'Could not download the surah. Check your connection.')); }
                                }
                              : null,
                          child: Text(tr('تنزيل السورة المحددة دون إنترنت', 'Download selected surah for offline use')),
                        ),
                        Text(tr('ملفات محفوظة: ', 'Saved files: ') + cat.current!.files.length.toString()),
                        TextButton.icon(
                          onPressed: cat.current!.files.keys.any((k) => k.startsWith('surah:')) ? () async { await clearOffline(cat.current!); } : null,
                          icon: const Icon(Icons.delete_sweep_outlined),
                          label: Text(tr('مسح تنزيلات السور', 'Clear surah downloads')),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              if (cat.current != null && cat.current!.urls.isNotEmpty) ...[
                OutlinedButton.icon(
                  onPressed: () => downloadSurah(cat.current!),
                  icon: const Icon(Icons.download_for_offline_outlined),
                  label: Text(tr('تنزيل سورة للقارئ المحدد', 'Download a surah for selected reciter')),
                ),
                Text(
                  tr('المحفوظ دون إنترنت: ', 'Saved offline: ') +
                      cat.current!.files.length.toString(),
                  textAlign: TextAlign.center,
                ),
                TextButton.icon(
                  onPressed: cat.current!.files.isEmpty
                      ? null
                      : () async => clearOffline(cat.current!),
                  icon: const Icon(Icons.delete_sweep_outlined),
                  label: Text(tr('مسح التنزيلات فقط', 'Clear downloads only')),
                ),
              ],
              if (visible.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(tr('لا يوجد قراء مطابقون. أضف قارئًا من الملفات أو الروابط المصرح بها.',
                      'No matching reciters. Add a reciter from authorized files or links.')),
                ),
              for (final r in visible)
                RadioListTile<String>(
                    value: r.id,
                    groupValue: cat.active,
                    title: Text(r.name),
                    subtitle: Text('${r.source} · ${r.license}'),
                    onChanged: (v) async {
                      cat.active = v;
                      await cat.save();
                      if (mounted) setState(() {});
                    },
                    secondary: IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () async {
                          final yes = await showDialog<bool>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                      title: Text(tr('حذف القارئ وملفاته؟',
                                          'Delete reciter and files?')),
                                      actions: [
                                        TextButton(
                                            onPressed: () =>
                                                Navigator.pop(ctx, false),
                                            child: Text(tr('إلغاء', 'Cancel'))),
                                        TextButton(
                                            onPressed: () =>
                                                Navigator.pop(ctx, true),
                                            child: Text(tr('حذف', 'Delete')))
                                      ]));
                          if (yes == true) {
                            await cat.remove(r);
                            if (mounted) setState(() {});
                          }
                        })),
            ]);
          }));
}
