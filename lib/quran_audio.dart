import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'quran.dart';
import 'quran_resume.dart';
import 'quran_favorites.dart';
import 'quran_playlists.dart';
import 'online_reciters.dart';
import 'store.dart';

class Reciter {
  final String id, name, source, license;
  final Map<String, String> urls, files, surahUrls, surahLicenses;
  Reciter(this.id, this.name, this.source, this.license, this.urls, this.files,
      [this.surahUrls = const {}, this.surahLicenses = const {}]);
  factory Reciter.fromJson(Map<String, dynamic> j) {
    String requiredText(String key) {
      final value = j[key];
      if (value is! String || value.trim().isEmpty) {
        throw FormatException('Invalid reciter field: $key');
      }
      return value.trim();
    }

    Map<String, String> stringMap(String key) {
      final value = j[key];
      if (value == null) return const {};
      if (value is! Map) throw FormatException('Invalid reciter map: $key');
      final result = <String, String>{};
      for (final entry in value.entries) {
        if (entry.key is! String ||
            entry.value is! String ||
            (entry.key as String).trim().isEmpty ||
            (entry.value as String).trim().isEmpty) {
          continue;
        }
        result[(entry.key as String).trim()] =
            (entry.value as String).trim();
      }
      return result;
    }

    return Reciter(
      requiredText('id'),
      requiredText('name'),
      requiredText('source'),
      requiredText('license'),
      stringMap('urls'),
      stringMap('files'),
      stringMap('surahUrls'),
      stringMap('surahLicenses'),
    );
  }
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
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic> || decoded['reciters'] is! List) {
        throw const FormatException('Invalid recitation catalog');
      }
      final savedActive = decoded['active'];
      active = savedActive is String ? savedActive : null;
      for (final value in decoded['reciters'] as List) {
        if (value is! Map) continue;
        try {
          final reciter =
              Reciter.fromJson(Map<String, dynamic>.from(value));
          if (!reciters.any((item) => item.id == reciter.id)) {
            reciters.add(reciter);
          }
        } on FormatException {
          // Ignore one damaged entry without losing the remaining catalog.
        } on TypeError {
          // Ignore entries with incompatible field types.
        }
      }
    } catch (_) {
      // Recover a damaged catalog with the built-in, known-safe entry.
      reciters.clear();
      active = null;
    }
    if (!reciters.any((r) => r.id == '900001')) {
      reciters.insert(0, _starterReciter());
    }
    if (!reciters.any((r) => r.id == active)) {
      active = '900001';
    }
    await save();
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

/// Selects a trusted MP3Quran CDN URL, falling back to medium quality
/// when the original-quality entry is missing or malformed.
Uri? mp3QuranAudioUri(Map files) {
  Uri? valid(dynamic value) {
    if (value is! String || value.trim().isEmpty) return null;
    final uri = Uri.tryParse(value.trim());
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host != 'cdn.mp3quran.net') {
      return null;
    }
    return uri;
  }

  final original = files['original'];
  final medium = files['mp3_64'];
  return valid(original is Map ? original['url'] : null) ??
      valid(medium is Map ? medium['url'] : null);
}

int? playlistResumeIndex(List<int> sourceSurahs, int surah, int offset) {
  if (offset < 0) return null;
  var seen = 0;
  for (var index = 0; index < sourceSurahs.length; index++) {
    if (sourceSurahs[index] != surah) continue;
    if (seen == offset) return index;
    seen++;
  }
  return null;
}

class QuranAudioPlayer {
  static QuranAudioPlayer? _shared;
  static QuranAudioPlayer shared(LocalStore store) =>
      _shared ??= QuranAudioPlayer(store);

  final LocalStore store;
  final player = AudioPlayer();
  bool looping = false;
  List<int> lastPlaylistIncompleteSurahs = const [];
  String? _resumeReciterId;
  int? _resumeSurah;
  DateTime _lastResumeWrite = DateTime.fromMillisecondsSinceEpoch(0);
  Future<void> _resumeWriteQueue = Future<void>.value();
  Future<bool> Function()? _retryPlayback;
  bool _retryingPlayback = false;
  Duration _lastKnownPosition = Duration.zero;
  int _lastKnownPlaylistIndex = 0;
  List<int> _playlistSourceSurahs = const [];
  int? _lastKnownPlaylistSurah;
  int _lastKnownPlaylistSurahOffset = 0;
  late final StreamSubscription<Duration> _resumePositionSubscription;
  late final StreamSubscription<bool> _resumePlayingSubscription;
  late final StreamSubscription<int?> _playlistIndexSubscription;

  QuranAudioPlayer(this.store) {
    // Keep resume tracking with the shared player, not the page. Audio keeps
    // playing after the Quran screen is closed, so page-owned listeners lose
    // the ability to save the final position.
    _resumePositionSubscription = player.positionStream.listen((position) {
      if (position > Duration.zero) _lastKnownPosition = position;
      if (position <= Duration.zero) return;
      final now = DateTime.now();
      if (now.difference(_lastResumeWrite) < const Duration(seconds: 5)) return;
      _lastResumeWrite = now;
      unawaited(_persistResumePoint());
    });
    _resumePlayingSubscription = player.playingStream.listen((playing) {
      if (!playing) unawaited(_persistResumePoint());
    });
    _playlistIndexSubscription = player.currentIndexStream.listen((index) {
      if (index == null || index < 0) return;
      _lastKnownPlaylistIndex = index;
      if (index >= _playlistSourceSurahs.length) return;
      final surah = _playlistSourceSurahs[index];
      _lastKnownPlaylistSurah = surah;
      _lastKnownPlaylistSurahOffset = 0;
      for (var i = 0; i < index; i++) {
        if (_playlistSourceSurahs[i] == surah) {
          _lastKnownPlaylistSurahOffset++;
        }
      }
    });
  }

  void _setResumeContext(Reciter reciter, int surah) {
    _resumeReciterId = reciter.id;
    _resumeSurah = surah;
  }

  void _clearResumeContext() {
    _resumeReciterId = null;
    _resumeSurah = null;
  }

  /// just_audio's play() future completes when playback ends or is paused.
  /// Awaiting it here would keep the UI action pending for the whole recitation.
  /// Source preparation remains awaited; playback itself is deliberately detached.
  void _startPlayback() {
    // Playback errors are surfaced by AudioPlayer.errorStream in the controls.
    unawaited(player.play().catchError((Object _) {}));
  }

  /// Rebuild the last selected source after a transient network/audio failure.
  /// The retry uses the current position for surahs so an interruption does
  /// not force the listener back to the beginning.
  Future<bool> retryLastPlayback() async {
    final retry = _retryPlayback;
    if (retry == null || _retryingPlayback) return false;
    _retryingPlayback = true;
    try {
      return await retry();
    } catch (_) {
      return false;
    } finally {
      _retryingPlayback = false;
    }
  }

  Future<void> _persistResumePoint() {
    final reciterId = _resumeReciterId;
    final surah = _resumeSurah;
    if (reciterId == null ||
        surah == null ||
        player.processingState == ProcessingState.idle) {
      return Future<void>.value();
    }
    // A completed recording should resume from its beginning next time,
    // not from its final millisecond where playback immediately ends again.
    final position = player.processingState == ProcessingState.completed
        ? Duration.zero
        : player.position;
    final point = QuranResumePoint(
      reciterId: reciterId,
      surah: surah,
      positionMilliseconds: position.inMilliseconds,
    );
    final encoded = jsonEncode(point.toJson());

    // Serialize writes so a slow older checkpoint cannot overwrite a newer
    // pause/stop bookmark after it finishes later.
    _resumeWriteQueue = _resumeWriteQueue.then((_) async {
      try {
        await store.writeSection('quranResume', encoded);
      } catch (_) {
        // Playback must continue even if local resume metadata cannot be saved.
      }
    });
    return _resumeWriteQueue;
  }

  Future<bool> play(Ayah a) async {
    _retryPlayback = () => play(a);
    // A single-ayah tap must not overwrite a previous surah bookmark.
    _clearResumeContext();
    try {
      final savedOnlineRecitation = await store.readSection('onlineRecitation');
      if (savedOnlineRecitation != null &&
          savedOnlineRecitation.isNotEmpty) {
        final onlinePlayed = await _playOnlineAyah(a);
        if (onlinePlayed) return true;
      }
      final cat = AudioCatalog(store);
      await cat.load();
      final r = cat.current;
      if (r == null) return await _playOnlineAyah(a);
      final file = await cat.local(r, a.key);
      if (file != null) {
        await player.setAudioSource(AudioSource.file(file, tag: MediaItem(id: a.key, album: 'القرآن الكريم', title: 'آية ${a.aya} من سورة ${a.surah}')));
      } else {
        final url = r.urls[a.key];
        if (url != null && Uri.tryParse(url)?.scheme == 'https') {
          await player.setAudioSource(AudioSource.uri(Uri.parse(url), tag: MediaItem(id: a.key, album: 'القرآن الكريم', title: 'آية ${a.aya} من سورة ${a.surah}')));
        } else {
          return await _playOnlineAyah(a);
        }
      }
      await player.setLoopMode(looping ? LoopMode.one : LoopMode.off);
      _startPlayback();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Play the selected MP3Quran recitation for the selected surah.
  /// MP3Quran v4 exposes the complete surah URL at /surahs/{number};
  /// the previous /clip request was not a documented playback endpoint.
  Future<bool> _playOnlineAyah(Ayah ayah) async {
    _clearResumeContext();
    String? code;
    try {
      final saved = await store.readSection('onlineRecitation');
      if (saved != null && saved.isNotEmpty) {
        final decoded = jsonDecode(saved);
        if (decoded is String) code = decoded.trim();
      }
    } catch (_) {
      return false;
    }
    if (code == null ||
        !RegExp(r'^[a-z0-9-]+/r[0-9]+$').hasMatch(code)) {
      return false;
    }

    final pathCode = code.split('/').map(Uri.encodeComponent).join('/');
    final uri = Uri.https(
      'api.mp3quran.net',
      '/v4/recitations/$pathCode/surahs/${ayah.surah}',
    );
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client.getUrl(uri);
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final response =
          await request.close().timeout(const Duration(seconds: 25));
      if (response.statusCode != HttpStatus.ok) {
        await response.drain<void>();
        return false;
      }
      final bodyBytes = <int>[];
      await for (final chunk in response.timeout(const Duration(seconds: 25))) {
        if (bodyBytes.length + chunk.length > 4 * 1024 * 1024) {
          throw const FormatException('Recitation response is too large');
        }
        bodyBytes.addAll(chunk);
      }
      final decoded = jsonDecode(utf8.decode(bodyBytes));
      if (decoded is! Map<String, dynamic>) return false;
      final data = decoded['data'];
      if (data is! Map) return false;
      final files = data['files'];
      if (files is! Map) return false;

      final audioUri = mp3QuranAudioUri(files);
      if (audioUri == null) return false;
      await player.setAudioSource(AudioSource.uri(audioUri, tag: MediaItem(id: 'surah-${ayah.surah}', album: 'القرآن الكريم', title: 'سورة ${ayah.surah}')));
      await player.setLoopMode(looping ? LoopMode.one : LoopMode.off);
      _startPlayback();
      return true;
    } catch (_) {
      return false;
    } finally {
      client.close(force: true);
    }
  }

  Future<bool> playSurah(
    Reciter reciter,
    int surah,
    int verseCount, {
    Duration initialPosition = Duration.zero,
  }) async {
    _lastKnownPosition = initialPosition;
    _retryPlayback = () => playSurah(
          reciter,
          surah,
          verseCount,
          initialPosition: _lastKnownPosition,
        );
    try {
      final catalog = AudioCatalog(store);
      await catalog.load();
      final localFile = await catalog.localSurah(reciter, surah);
      if (localFile != null) {
        await player.setAudioSource(
          AudioSource.file(
            localFile,
            tag: MediaItem(
              id: 'surah-$surah',
              album: 'القرآن الكريم',
              title: 'سورة $surah',
            ),
          ),
          initialPosition: initialPosition,
        );
        await player.setLoopMode(looping ? LoopMode.one : LoopMode.off);
        _setResumeContext(reciter, surah);
        _startPlayback();
        return true;
      }

      final fullSurahUrl = reciter.surahUrls['$surah'];
      final fullSurahUri =
          fullSurahUrl == null ? null : Uri.tryParse(fullSurahUrl);
      if (fullSurahUri != null &&
          fullSurahUri.scheme == 'https' &&
          fullSurahUri.host.isNotEmpty) {
        await player.setAudioSource(
          AudioSource.uri(
            fullSurahUri,
            tag: MediaItem(
              id: 'surah-$surah',
              album: 'القرآن الكريم',
              title: 'سورة $surah',
            ),
          ),
          initialPosition: initialPosition,
        );
        await player.setLoopMode(looping ? LoopMode.one : LoopMode.off);
        _setResumeContext(reciter, surah);
        _startPlayback();
        return true;
      }
      // A malformed full-surah URL should not block valid per-ayah sources
      // or locally downloaded verse files in the same reciter catalog.

      final sources = <AudioSource>[];
      for (int verse = 1; verse <= verseCount; verse++) {
        final key = '$surah:$verse';
        final file = await catalog.local(reciter, key);
        if (file != null) {
          sources.add(
            AudioSource.file(
              file,
              tag: MediaItem(
                id: key,
                album: 'القرآن الكريم',
                title: 'آية $key',
              ),
            ),
          );
          continue;
        }
        final url = reciter.urls[key];
        if (url == null) continue;
        final uri = Uri.tryParse(url);
        if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
          continue;
        }
        sources.add(
          AudioSource.uri(
            uri,
            tag: MediaItem(
              id: key,
              album: 'القرآن الكريم',
              title: 'آية $key',
            ),
          ),
        );
      }
      if (sources.isEmpty) return false;
      await player.setAudioSources(
        sources,
        initialPosition: initialPosition,
      );
      await player.setLoopMode(looping ? LoopMode.one : LoopMode.off);
      _setResumeContext(reciter, surah);
      _startPlayback();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Queue every available full-surah recording in playlist order.
  /// Missing chapters are skipped, but an entirely empty queue is rejected.
  Future<bool> playPlaylist(
    Reciter reciter,
    QuranPlaylist playlist,
    QuranCorpus corpus, {
    int initialIndex = 0,
    Duration initialPosition = Duration.zero,
    int? resumeSurah,
    int resumeSurahOffset = 0,
  }) async {
    _lastKnownPlaylistIndex = initialIndex;
    _lastKnownPosition = initialPosition;
    _retryPlayback = () => playPlaylist(
          reciter,
          playlist,
          corpus,
          initialIndex: _lastKnownPlaylistIndex,
          initialPosition: _lastKnownPosition,
          resumeSurah: _lastKnownPlaylistSurah,
          resumeSurahOffset: _lastKnownPlaylistSurahOffset,
        );
    try {
      // A multi-surah queue needs per-item tracking; don't overwrite a single
      // chapter bookmark with a position belonging to a different chapter.
      _clearResumeContext();
      final catalog = AudioCatalog(store);
      await catalog.load();
      final sources = <AudioSource>[];
      final sourceSurahs = <int>[];
      void addSource(int surah, AudioSource source) {
        sources.add(source);
        sourceSurahs.add(surah);
      }
      final incomplete = <int>[];
      for (final surah in playlist.surahs) {
        if (surah < 1 || surah > corpus.surahs.length) continue;
        final localFull = await catalog.localSurah(reciter, surah);
        if (localFull != null) {
          addSource(surah, AudioSource.file(localFull, tag: MediaItem(id: 'surah-$surah', album: 'القرآن الكريم', title: 'سورة ${corpus.surahs[surah - 1].name}')));
          continue;
        }
        final fullUrl = reciter.surahUrls['$surah'];
        if (fullUrl != null) {
          final uri = Uri.tryParse(fullUrl);
          if (uri != null && uri.scheme == 'https' && uri.host.isNotEmpty) {
            addSource(surah, AudioSource.uri(uri, tag: MediaItem(id: 'surah-$surah', album: 'القرآن الكريم', title: 'سورة ${corpus.surahs[surah - 1].name}')));
            continue;
          }
        }
        final chapter = corpus.surahs[surah - 1];
        final sourceCountBeforeSurah = sources.length;
        for (int verse = 1; verse <= chapter.count; verse++) {
          final key = '$surah:$verse';
          final localVerse = await catalog.local(reciter, key);
          if (localVerse != null) {
            addSource(surah, AudioSource.file(localVerse, tag: MediaItem(id: key, album: 'القرآن الكريم', title: 'آية $key')));
            continue;
          }
          final verseUrl = reciter.urls[key];
          final uri = verseUrl == null ? null : Uri.tryParse(verseUrl);
          if (uri != null && uri.scheme == 'https' && uri.host.isNotEmpty) {
            addSource(surah, AudioSource.uri(uri, tag: MediaItem(id: key, album: 'القرآن الكريم', title: 'آية $key')));
          }
        }
        if (sources.length - sourceCountBeforeSurah < chapter.count) {
          incomplete.add(surah);
        }
      }
      lastPlaylistIncompleteSurahs = List.unmodifiable(incomplete);
      if (sources.isEmpty) return false;
      // The rebuilt queue may omit unavailable recordings, so keep the
      // requested index within the actual source list before seeking.
      final requestedResumeIndex = resumeSurah == null
          ? null
          : playlistResumeIndex(sourceSurahs, resumeSurah, resumeSurahOffset);
      final safeInitialIndex = (requestedResumeIndex ?? initialIndex)
          .clamp(0, sources.length - 1)
          .toInt();
      _playlistSourceSurahs = List.unmodifiable(sourceSurahs);
      _lastKnownPlaylistIndex = safeInitialIndex;
      _lastKnownPlaylistSurah = sourceSurahs[safeInitialIndex];
      _lastKnownPlaylistSurahOffset = sourceSurahs
          .take(safeInitialIndex)
          .where((number) => number == _lastKnownPlaylistSurah)
          .length;
      await player.setAudioSources(
        sources,
        initialIndex: safeInitialIndex,
        initialPosition: initialPosition,
      );
      await player.setLoopMode(LoopMode.off);
      looping = false;
      _startPlayback();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> playRemote(String url, {Duration initialPosition = Duration.zero}) async {
    _lastKnownPosition = initialPosition;
    _retryPlayback = () async {
      try {
        await playRemote(url, initialPosition: _lastKnownPosition);
        return true;
      } catch (_) {
        return false;
      }
    };
    _clearResumeContext();
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      throw const FormatException('Invalid audio URL');
    }
    await player.setAudioSource(AudioSource.uri(uri, tag: MediaItem(id: 'quran-recitation', album: 'القرآن الكريم', title: 'تلاوة قرآنية')), initialPosition: initialPosition);
    await player.setLoopMode(looping ? LoopMode.one : LoopMode.off);
    _startPlayback();
  }

  Future<void> repeat() async {
    looping = !looping;
    await player.setLoopMode(looping ? LoopMode.one : LoopMode.off);
  }

  Future<void> stop() async {
    _retryPlayback = null;
    _lastKnownPosition = Duration.zero;
    await _persistResumePoint();
    looping = false;
    await player.stop();
    _clearResumeContext();
  }

  void dispose() {
    // Capture the final position before disposing the player; the periodic
    // five-second checkpoint may otherwise leave the bookmark slightly stale.
    unawaited(_persistResumePoint());
    _resumePositionSubscription.cancel();
    _resumePlayingSubscription.cancel();
    _playlistIndexSubscription.cancel();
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
  QuranFavorites _favorites = const QuranFavorites({});
  List<QuranPlaylist> _playlists = [];
  bool _showFavoritesOnly = false;
  String? _savedOnlineRecitation;

  @override
  void initState() {
    super.initState();
    _loadSavedOnlineRecitation();
  }

  Future<void> _loadSavedOnlineRecitation() async {
    try {
      final raw = await widget.store.readSection('onlineRecitation');
      String? saved;
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is String && decoded.trim().isNotEmpty) {
          saved = decoded.trim();
        }
      }

      // Default to a known Hafs recitation on first launch.
      saved ??= 'mahmoud-husary/r1';
      final parts = saved.split('/');
      final valid = parts.length == 2 &&
          parts[0].isNotEmpty &&
          parts[1].startsWith('r') &&
          int.tryParse(parts[1].substring(1)) != null;
      if (!valid) saved = 'mahmoud-husary/r1';

      await widget.store.writeSection('onlineRecitation', jsonEncode(saved));
      if (mounted) setState(() => _savedOnlineRecitation = saved);
    } catch (_) {
      // Keep the page usable if the preference store is temporarily unavailable.
    }
  }

  Future<void> _resumeLastRecitation() async {
    try {
      // The resume button can be tapped before the catalog FutureBuilder has
      // finished loading. Wait for it before resolving the saved reciter.
      await loaded;
      if (!mounted) return;
      final raw = await widget.store.readSection('quranResume');
      if (raw == null) {
        msg(tr('لا يوجد موضع تلاوة محفوظ بعد.', 'No saved recitation position yet.'));
        return;
      }
      final point = QuranResumePoint.fromJson(
          jsonDecode(raw) as Map<String, dynamic>);
      final reciter = cat.reciters.cast<Reciter?>().firstWhere(
          (r) => r?.id == point.reciterId,
          orElse: () => null);
      if (reciter == null || point.surah > widget.corpus.surahs.length) {
        msg(tr('القارئ أو السورة المحفوظة لم تعد متاحة.', 'The saved reciter or surah is no longer available.'));
        return;
      }
      final chapter = widget.corpus.surahs[point.surah - 1];
      final ok = await audio.playSurah(
        reciter,
        point.surah,
        chapter.count,
        // The old player's duration may belong to another surah. Let
        // just_audio apply the saved offset to the newly prepared source.
        initialPosition: Duration(
          milliseconds: point.positionMilliseconds,
        ),
      );
      if (!ok) {
        msg(tr('تعذر استكمال التلاوة. تحقق من الملفات أو الإنترنت.', 'Could not resume. Check audio files or your connection.'));
        return;
      }
      if (mounted) setState(() => selectedSurah = point.surah);
      msg(tr('تم استكمال التلاوة من آخر موضع محفوظ.', 'Resumed from the last saved position.'));
    } catch (_) {
      msg(tr('بيانات موضع التلاوة غير صالحة.', 'Saved recitation position is invalid.'));
    }
  }
  late final Future<void> loaded = _loadLibrary();

  Future<void> _loadLibrary() async {
    await cat.load();
    try {
      _playlists = await QuranPlaylistLibrary(widget.store).load();
    } catch (_) {
      _playlists = [];
    }
    final raw = await widget.store.readSection('quranFavorites');
    if (raw != null) {
      try {
        _favorites = QuranFavorites.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {
        _favorites = const QuranFavorites({});
      }
    }
  }

  Future<void> _createPlaylist() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('قائمة تشغيل جديدة', 'New playlist')),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 40,
          decoration: InputDecoration(labelText: tr('اسم القائمة', 'Playlist name')),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('إلغاء', 'Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: Text(tr('إنشاء', 'Create'))),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.trim().isEmpty || !mounted) return;
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    final playlist = QuranPlaylist(id: id, name: name.trim(), surahs: [selectedSurah]);
    final next = [..._playlists, playlist];
    try {
      await QuranPlaylistLibrary(widget.store).save(next);
      if (mounted) setState(() => _playlists = next);
      msg(tr('تم إنشاء القائمة وإضافة السورة المحددة.', 'Playlist created with the selected surah.'));
    } catch (_) {
      msg(tr('تعذر حفظ قائمة التشغيل.', 'Could not save the playlist.'));
    }
  }

  Future<void> _addSelectedToPlaylist(QuranPlaylist playlist) async {
    final updated = playlist.add(selectedSurah);
    final next = _playlists.map((item) => item.id == playlist.id ? updated : item).toList();
    try {
      await QuranPlaylistLibrary(widget.store).save(next);
      if (mounted) setState(() => _playlists = next);
      msg(tr('تم تحديث قائمة التشغيل.', 'Playlist updated.'));
    } catch (_) {
      msg(tr('تعذر تحديث قائمة التشغيل.', 'Could not update playlist.'));
    }
  }

  Future<void> _reorderPlaylist(QuranPlaylist playlist) async {
    final draft = [...playlist.surahs];
    final changed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) => AlertDialog(
          title: Text(tr('ترتيب سور القائمة', 'Reorder playlist surahs')),
          content: SizedBox(
            width: double.maxFinite,
            height: 320,
            child: draft.isEmpty
                ? Center(child: Text(tr('القائمة فارغة.', 'Playlist is empty.')))
                : ReorderableListView.builder(
                    shrinkWrap: true,
                    itemCount: draft.length,
                    onReorder: (oldIndex, newIndex) {
                      refresh(() {
                        if (newIndex > oldIndex) newIndex--;
                        final item = draft.removeAt(oldIndex);
                        draft.insert(newIndex, item);
                      });
                    },
                    itemBuilder: (context, index) => ListTile(
                      key: ValueKey('playlist-${playlist.id}-${draft[index]}'),
                      leading: const Icon(Icons.drag_handle),
                      title: Text('${draft[index]}. ${widget.ar ? widget.corpus.surahs[draft[index] - 1].name : widget.corpus.surahs[draft[index] - 1].english}'),
                      trailing: IconButton(
                        tooltip: tr('إزالة السورة من القائمة', 'Remove surah from playlist'),
                        onPressed: () => refresh(() => draft.removeAt(index)),
                        icon: const Icon(Icons.remove_circle_outline),
                      ),
                    ),
                  ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('إلغاء', 'Cancel'))),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('حفظ الترتيب', 'Save order'))),
          ],
        ),
      ),
    );
    if (changed != true) return;
    final updated = QuranPlaylist(id: playlist.id, name: playlist.name, surahs: draft);
    final next = _playlists.map((item) => item.id == playlist.id ? updated : item).toList();
    try {
      await QuranPlaylistLibrary(widget.store).save(next);
      if (mounted) setState(() => _playlists = next);
    } catch (_) {
      msg(tr('تعذر حفظ ترتيب القائمة.', 'Could not save playlist order.'));
    }
  }

  Future<void> _deletePlaylist(QuranPlaylist playlist) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('حذف قائمة التشغيل؟', 'Delete playlist?')),
        content: Text(playlist.name),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('إلغاء', 'Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('حذف', 'Delete'))),
        ],
      ),
    );
    if (confirm != true) return;
    final next = _playlists.where((item) => item.id != playlist.id).toList();
    try {
      await QuranPlaylistLibrary(widget.store).save(next);
      if (mounted) setState(() => _playlists = next);
    } catch (_) {
      msg(tr('تعذر حذف القائمة.', 'Could not delete playlist.'));
    }
  }

  Future<void> _toggleSurahFavorite() async {
    final next = _favorites.toggle(selectedSurah);
    try {
      await widget.store.writeSection('quranFavorites', jsonEncode(next.toJson()));
      if (mounted) setState(() {
        _favorites = next;
        if (_showFavoritesOnly && !next.contains(selectedSurah)) {
          _showFavoritesOnly = false;
        }
      });
    } catch (_) {
      msg(tr('تعذر حفظ المفضلة على الجهاز.', 'Could not save favorites on this device.'));
    }
  }
  late final QuranAudioPlayer audio = QuranAudioPlayer.shared(widget.store);
  final search = TextEditingController();
  String filter = '';
  int selectedSurah = 1;
  double playbackSpeed = 1.0;
  String tr(String a, String e) => widget.ar ? a : e;

  Future<void> changeSpeed(double speed) async {
    playbackSpeed = speed;
    await audio.player.setSpeed(speed);
    if (mounted) setState(() {});
  }

  String _time(Duration value) {
    final minutes = value.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = value.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '${value.inHours > 0 ? '${value.inHours}:' : ''}$minutes:$seconds';
  }

  Widget _playbackControls() => Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr('التحكم في التلاوة', 'Recitation controls'),
                style: Theme.of(context).textTheme.titleMedium),
            StreamBuilder<PlayerException>(
              stream: audio.player.errorStream,
              builder: (context, snapshot) {
                final error = snapshot.data;
                if (error == null) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr('تعذر تشغيل التلاوة: ${error.message}',
                            'Playback failed: ${error.message}'),
                        style: TextStyle(color: Theme.of(context).colorScheme.error),
                      ),
                      TextButton.icon(
                        onPressed: () async {
                          final ok = await audio.retryLastPlayback();
                          if (!mounted) return;
                          if (!ok) {
                            msg(tr('لم تنجح إعادة المحاولة. تحقق من الإنترنت أو جرّب تسجيلًا آخر.',
                                'Retry failed. Check your connection or try another recording.'));
                          }
                        },
                        icon: const Icon(Icons.refresh),
                        label: Text(tr('إعادة تشغيل التلاوة', 'Retry playback')),
                      ),
                    ],
                  ),
                );
              },
            ),
            StreamBuilder<Duration?>(
              stream: audio.player.durationStream,
              builder: (context, durationSnapshot) {
                final duration = durationSnapshot.data ?? Duration.zero;
                return StreamBuilder<Duration>(
                  stream: audio.player.positionStream,
                  builder: (context, positionSnapshot) {
                    final position = positionSnapshot.data ?? Duration.zero;
                    final max = duration.inMilliseconds > 0 ? duration.inMilliseconds.toDouble() : 1.0;
                    final value = position.inMilliseconds.toDouble().clamp(0.0, max).toDouble();
                    return Column(children: [
                      Slider(
                        min: 0,
                        max: max,
                        value: value,
                        onChanged: duration == Duration.zero
                            ? null
                            : (v) => audio.player.seek(Duration(milliseconds: v.round())),
                      ),
                      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                        Text(_time(position), style: Theme.of(context).textTheme.bodySmall),
                        Text(_time(duration), style: Theme.of(context).textTheme.bodySmall),
                      ]),
                    ]);
                  },
                );
              },
            ),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              StreamBuilder<PlayerState>(
                stream: audio.player.playerStateStream,
                builder: (context, snapshot) {
                  final state = snapshot.data;
                  final busy = state?.processingState == ProcessingState.loading ||
                      state?.processingState == ProcessingState.buffering;
                  return IconButton(
                    tooltip: tr('تشغيل أو إيقاف مؤقت', 'Play or pause'),
                    onPressed: busy ? null : () async {
                      if (audio.player.playing) {
                        await audio.player.pause();
                      } else if (audio.player.processingState == ProcessingState.ready) {
                        audio._startPlayback();
                      }
                    },
                    icon: Icon(state?.playing == true ? Icons.pause_circle_filled : Icons.play_circle_fill, size: 34),
                  );
                },
              ),
              Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(
                  tooltip: tr('تكرار المقطع', 'Repeat track'),
                  onPressed: () async {
                    await audio.repeat();
                    if (mounted) setState(() {});
                  },
                  icon: Icon(Icons.repeat_one, color: audio.looping ? Theme.of(context).colorScheme.primary : null),
                ),
                Text(tr('السرعة', 'Speed')),
                const SizedBox(width: 6),
                DropdownButton<double>(
                  value: playbackSpeed,
                  items: [0.75, 1.0, 1.25, 1.5, 2.0]
                      .map((v) => DropdownMenuItem(value: v, child: Text('${v}x')))
                      .toList(),
                  onChanged: (v) { if (v != null) changeSpeed(v); },
                ),
              ]),
              IconButton(
                tooltip: tr('إيقاف', 'Stop'),
                onPressed: () async { await audio.stop(); if (mounted) setState(() {}); },
                icon: const Icon(Icons.stop_circle_outlined),
              ),
            ]),
          ]),
        ),
      );
  @override
  void dispose() {
    search.dispose();
    // Keep the shared player alive when the Quran screen is closed; the
    // foreground media service owns playback while the UI is not visible.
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
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: OutlinedButton.icon(
                  onPressed: _resumeLastRecitation,
                  icon: const Icon(Icons.history),
                  label: Text(tr('استكمال آخر تلاوة', 'Resume last recitation')),
                ),
              ),
              const SizedBox(height: 12),
              Text(tr('تشغيل سورة كاملة', 'Play a complete surah'),
                  style: Theme.of(context).textTheme.titleMedium),
              Row(children: [
                Expanded(
                  child: DropdownButton<int>(
                    isExpanded: true,
                    value: selectedSurah,
                    items: [
                      for (final item in widget.corpus.surahs.where((item) =>
                          !_showFavoritesOnly || _favorites.contains(item.number)))
                        DropdownMenuItem(
                          value: item.number,
                          child: Text('${item.number}. ${widget.ar ? item.name : item.english}'),
                        ),
                    ],
                    onChanged: (v) => setState(() => selectedSurah = v ?? 1),
                  ),
                ),
                IconButton(
                  tooltip: tr('إضافة أو إزالة من المفضلة', 'Add or remove favorite'),
                  onPressed: _toggleSurahFavorite,
                  icon: Icon(_favorites.contains(selectedSurah)
                      ? Icons.star
                      : Icons.star_border),
                ),
                IconButton(
                  tooltip: tr('عرض السور المفضلة فقط', 'Show favorite surahs only'),
                  onPressed: () {
                    if (!_showFavoritesOnly && _favorites.surahs.isEmpty) {
                      msg(tr('لم تضف أي سورة للمفضلة بعد.', 'You have not added any favorite surahs yet.'));
                      return;
                    }
                    setState(() {
                      _showFavoritesOnly = !_showFavoritesOnly;
                      if (_showFavoritesOnly && !_favorites.contains(selectedSurah)) {
                        selectedSurah = _favorites.surahs.first;
                      }
                    });
                  },
                  icon: Icon(_showFavoritesOnly ? Icons.filter_alt : Icons.filter_alt_outlined,
                      color: _showFavoritesOnly ? Theme.of(context).colorScheme.primary : null),
                ),
              ]),
              if (_showFavoritesOnly)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    onPressed: () => setState(() => _showFavoritesOnly = false),
                    child: Text(tr('عرض كل السور', 'Show all surahs')),
                  ),
                ),
              if (cat.current != null)
                Wrap(spacing: 8, children: [
                  FilledButton.icon(
                    onPressed: () async {
                      final chapter = widget.corpus.surahs[selectedSurah - 1];
                      final ok = await audio.playSurah(
                          cat.current!, selectedSurah, chapter.count);
                      if (!ok) {
                        msg(tr('لا توجد آيات صوتية متاحة لهذه السورة. أضف روابط أو ملفات مرخصة أولًا.',
                            'No audio verses are available for this surah. Add authorized links or files first.'));
                      }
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
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(child: Text(tr('قوائم تشغيل القرآن', 'Quran playlists'),
                            style: Theme.of(context).textTheme.titleMedium)),
                          IconButton(
                            tooltip: tr('إنشاء قائمة', 'Create playlist'),
                            onPressed: _createPlaylist,
                            icon: const Icon(Icons.playlist_add),
                          ),
                        ],
                      ),
                      Text(tr('أنشئ قوائمك وأضف إليها السورة المختارة.', 'Create personal playlists and add the selected surah.'),
                        style: Theme.of(context).textTheme.bodySmall),
                      if (_playlists.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(tr('لا توجد قوائم بعد.', 'No playlists yet.')),
                        ),
                      for (final playlist in _playlists)
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: IconButton(
                            tooltip: tr('تشغيل القائمة', 'Play playlist'),
                            onPressed: cat.current == null ? null : () async {
                              final ok = await audio.playPlaylist(cat.current!, playlist, widget.corpus);
                              if (!ok) {
                                msg(tr('لا توجد تسجيلات متاحة في هذه القائمة لهذا القارئ.', 'No available recordings in this playlist for this reciter.'));
                              } else if (audio.lastPlaylistIncompleteSurahs.isNotEmpty) {
                                final names = audio.lastPlaylistIncompleteSurahs
                                    .where((number) => number >= 1 && number <= widget.corpus.surahs.length)
                                    .map((number) => widget.corpus.surahs[number - 1].name)
                                    .join('، ');
                                msg(tr('بدأ التشغيل، لكن التسجيلات ناقصة أو غير متاحة للسور: $names', 'Playback started, but recordings are missing or incomplete for: $names'));
                              }
                            },
                            icon: const Icon(Icons.play_circle_outline),
                          ),
                          title: Text(playlist.name),
                          subtitle: Text(tr('السور: ', 'Surahs: ') + playlist.surahs.join('، ')),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: tr('إضافة السورة المختارة', 'Add selected surah'),
                                onPressed: () => _addSelectedToPlaylist(playlist),
                                icon: const Icon(Icons.add_circle_outline),
                              ),
                              IconButton(
                                tooltip: tr('ترتيب السور', 'Reorder surahs'),
                                onPressed: () => _reorderPlaylist(playlist),
                                icon: const Icon(Icons.reorder),
                              ),
                              IconButton(
                                tooltip: tr('حذف القائمة', 'Delete playlist'),
                                onPressed: () => _deletePlaylist(playlist),
                                icon: const Icon(Icons.delete_outline),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              OnlineRecitersCard(
                ar: widget.ar,
                surahNumber: selectedSurah,
                initialRecitationCode: _savedOnlineRecitation,
                onPlay: (url) {
                  return audio.playRemote(url);
                },
                onRecitationSelected: (code) =>
                    widget.store.writeSection('onlineRecitation', jsonEncode(code)),
              ),
              const SizedBox(height: 8),
              _playbackControls(),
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
).hasMatch(saved)) {
        saved = 'mahmoud-husary/r1';
      }
      await widget.store.writeSection('onlineRecitation', jsonEncode(saved));
      if (mounted) setState(() => _savedOnlineRecitation = saved);
    } catch (_) {
      // Keep the page usable if the preference store is temporarily unavailable.
    }
  }

  Future<void> _resumeLastRecitation() async {
    try {
      // The resume button can be tapped before the catalog FutureBuilder has
      // finished loading. Wait for it before resolving the saved reciter.
      await loaded;
      if (!mounted) return;
      final raw = await widget.store.readSection('quranResume');
      if (raw == null) {
        msg(tr('لا يوجد موضع تلاوة محفوظ بعد.', 'No saved recitation position yet.'));
        return;
      }
      final point = QuranResumePoint.fromJson(
          jsonDecode(raw) as Map<String, dynamic>);
      final reciter = cat.reciters.cast<Reciter?>().firstWhere(
          (r) => r?.id == point.reciterId,
          orElse: () => null);
      if (reciter == null || point.surah > widget.corpus.surahs.length) {
        msg(tr('القارئ أو السورة المحفوظة لم تعد متاحة.', 'The saved reciter or surah is no longer available.'));
        return;
      }
      final chapter = widget.corpus.surahs[point.surah - 1];
      final ok = await audio.playSurah(
        reciter,
        point.surah,
        chapter.count,
        // The old player's duration may belong to another surah. Let
        // just_audio apply the saved offset to the newly prepared source.
        initialPosition: Duration(
          milliseconds: point.positionMilliseconds,
        ),
      );
      if (!ok) {
        msg(tr('تعذر استكمال التلاوة. تحقق من الملفات أو الإنترنت.', 'Could not resume. Check audio files or your connection.'));
        return;
      }
      if (mounted) setState(() => selectedSurah = point.surah);
      msg(tr('تم استكمال التلاوة من آخر موضع محفوظ.', 'Resumed from the last saved position.'));
    } catch (_) {
      msg(tr('بيانات موضع التلاوة غير صالحة.', 'Saved recitation position is invalid.'));
    }
  }
  late final Future<void> loaded = _loadLibrary();

  Future<void> _loadLibrary() async {
    await cat.load();
    try {
      _playlists = await QuranPlaylistLibrary(widget.store).load();
    } catch (_) {
      _playlists = [];
    }
    final raw = await widget.store.readSection('quranFavorites');
    if (raw != null) {
      try {
        _favorites = QuranFavorites.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {
        _favorites = const QuranFavorites({});
      }
    }
  }

  Future<void> _createPlaylist() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('قائمة تشغيل جديدة', 'New playlist')),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 40,
          decoration: InputDecoration(labelText: tr('اسم القائمة', 'Playlist name')),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('إلغاء', 'Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: Text(tr('إنشاء', 'Create'))),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.trim().isEmpty || !mounted) return;
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    final playlist = QuranPlaylist(id: id, name: name.trim(), surahs: [selectedSurah]);
    final next = [..._playlists, playlist];
    try {
      await QuranPlaylistLibrary(widget.store).save(next);
      if (mounted) setState(() => _playlists = next);
      msg(tr('تم إنشاء القائمة وإضافة السورة المحددة.', 'Playlist created with the selected surah.'));
    } catch (_) {
      msg(tr('تعذر حفظ قائمة التشغيل.', 'Could not save the playlist.'));
    }
  }

  Future<void> _addSelectedToPlaylist(QuranPlaylist playlist) async {
    final updated = playlist.add(selectedSurah);
    final next = _playlists.map((item) => item.id == playlist.id ? updated : item).toList();
    try {
      await QuranPlaylistLibrary(widget.store).save(next);
      if (mounted) setState(() => _playlists = next);
      msg(tr('تم تحديث قائمة التشغيل.', 'Playlist updated.'));
    } catch (_) {
      msg(tr('تعذر تحديث قائمة التشغيل.', 'Could not update playlist.'));
    }
  }

  Future<void> _reorderPlaylist(QuranPlaylist playlist) async {
    final draft = [...playlist.surahs];
    final changed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) => AlertDialog(
          title: Text(tr('ترتيب سور القائمة', 'Reorder playlist surahs')),
          content: SizedBox(
            width: double.maxFinite,
            height: 320,
            child: draft.isEmpty
                ? Center(child: Text(tr('القائمة فارغة.', 'Playlist is empty.')))
                : ReorderableListView.builder(
                    shrinkWrap: true,
                    itemCount: draft.length,
                    onReorder: (oldIndex, newIndex) {
                      refresh(() {
                        if (newIndex > oldIndex) newIndex--;
                        final item = draft.removeAt(oldIndex);
                        draft.insert(newIndex, item);
                      });
                    },
                    itemBuilder: (context, index) => ListTile(
                      key: ValueKey('playlist-${playlist.id}-${draft[index]}'),
                      leading: const Icon(Icons.drag_handle),
                      title: Text('${draft[index]}. ${widget.ar ? widget.corpus.surahs[draft[index] - 1].name : widget.corpus.surahs[draft[index] - 1].english}'),
                      trailing: IconButton(
                        tooltip: tr('إزالة السورة من القائمة', 'Remove surah from playlist'),
                        onPressed: () => refresh(() => draft.removeAt(index)),
                        icon: const Icon(Icons.remove_circle_outline),
                      ),
                    ),
                  ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('إلغاء', 'Cancel'))),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('حفظ الترتيب', 'Save order'))),
          ],
        ),
      ),
    );
    if (changed != true) return;
    final updated = QuranPlaylist(id: playlist.id, name: playlist.name, surahs: draft);
    final next = _playlists.map((item) => item.id == playlist.id ? updated : item).toList();
    try {
      await QuranPlaylistLibrary(widget.store).save(next);
      if (mounted) setState(() => _playlists = next);
    } catch (_) {
      msg(tr('تعذر حفظ ترتيب القائمة.', 'Could not save playlist order.'));
    }
  }

  Future<void> _deletePlaylist(QuranPlaylist playlist) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('حذف قائمة التشغيل؟', 'Delete playlist?')),
        content: Text(playlist.name),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('إلغاء', 'Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('حذف', 'Delete'))),
        ],
      ),
    );
    if (confirm != true) return;
    final next = _playlists.where((item) => item.id != playlist.id).toList();
    try {
      await QuranPlaylistLibrary(widget.store).save(next);
      if (mounted) setState(() => _playlists = next);
    } catch (_) {
      msg(tr('تعذر حذف القائمة.', 'Could not delete playlist.'));
    }
  }

  Future<void> _toggleSurahFavorite() async {
    final next = _favorites.toggle(selectedSurah);
    try {
      await widget.store.writeSection('quranFavorites', jsonEncode(next.toJson()));
      if (mounted) setState(() {
        _favorites = next;
        if (_showFavoritesOnly && !next.contains(selectedSurah)) {
          _showFavoritesOnly = false;
        }
      });
    } catch (_) {
      msg(tr('تعذر حفظ المفضلة على الجهاز.', 'Could not save favorites on this device.'));
    }
  }
  late final QuranAudioPlayer audio = QuranAudioPlayer.shared(widget.store);
  final search = TextEditingController();
  String filter = '';
  int selectedSurah = 1;
  double playbackSpeed = 1.0;
  String tr(String a, String e) => widget.ar ? a : e;

  Future<void> changeSpeed(double speed) async {
    playbackSpeed = speed;
    await audio.player.setSpeed(speed);
    if (mounted) setState(() {});
  }

  String _time(Duration value) {
    final minutes = value.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = value.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '${value.inHours > 0 ? '${value.inHours}:' : ''}$minutes:$seconds';
  }

  Widget _playbackControls() => Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr('التحكم في التلاوة', 'Recitation controls'),
                style: Theme.of(context).textTheme.titleMedium),
            StreamBuilder<PlayerException>(
              stream: audio.player.errorStream,
              builder: (context, snapshot) {
                final error = snapshot.data;
                if (error == null) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr('تعذر تشغيل التلاوة: ${error.message}',
                            'Playback failed: ${error.message}'),
                        style: TextStyle(color: Theme.of(context).colorScheme.error),
                      ),
                      TextButton.icon(
                        onPressed: () async {
                          final ok = await audio.retryLastPlayback();
                          if (!mounted) return;
                          if (!ok) {
                            msg(tr('لم تنجح إعادة المحاولة. تحقق من الإنترنت أو جرّب تسجيلًا آخر.',
                                'Retry failed. Check your connection or try another recording.'));
                          }
                        },
                        icon: const Icon(Icons.refresh),
                        label: Text(tr('إعادة تشغيل التلاوة', 'Retry playback')),
                      ),
                    ],
                  ),
                );
              },
            ),
            StreamBuilder<Duration?>(
              stream: audio.player.durationStream,
              builder: (context, durationSnapshot) {
                final duration = durationSnapshot.data ?? Duration.zero;
                return StreamBuilder<Duration>(
                  stream: audio.player.positionStream,
                  builder: (context, positionSnapshot) {
                    final position = positionSnapshot.data ?? Duration.zero;
                    final max = duration.inMilliseconds > 0 ? duration.inMilliseconds.toDouble() : 1.0;
                    final value = position.inMilliseconds.toDouble().clamp(0.0, max).toDouble();
                    return Column(children: [
                      Slider(
                        min: 0,
                        max: max,
                        value: value,
                        onChanged: duration == Duration.zero
                            ? null
                            : (v) => audio.player.seek(Duration(milliseconds: v.round())),
                      ),
                      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                        Text(_time(position), style: Theme.of(context).textTheme.bodySmall),
                        Text(_time(duration), style: Theme.of(context).textTheme.bodySmall),
                      ]),
                    ]);
                  },
                );
              },
            ),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              StreamBuilder<PlayerState>(
                stream: audio.player.playerStateStream,
                builder: (context, snapshot) {
                  final state = snapshot.data;
                  final busy = state?.processingState == ProcessingState.loading ||
                      state?.processingState == ProcessingState.buffering;
                  return IconButton(
                    tooltip: tr('تشغيل أو إيقاف مؤقت', 'Play or pause'),
                    onPressed: busy ? null : () async {
                      if (audio.player.playing) {
                        await audio.player.pause();
                      } else if (audio.player.processingState == ProcessingState.ready) {
                        audio._startPlayback();
                      }
                    },
                    icon: Icon(state?.playing == true ? Icons.pause_circle_filled : Icons.play_circle_fill, size: 34),
                  );
                },
              ),
              Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(
                  tooltip: tr('تكرار المقطع', 'Repeat track'),
                  onPressed: () async {
                    await audio.repeat();
                    if (mounted) setState(() {});
                  },
                  icon: Icon(Icons.repeat_one, color: audio.looping ? Theme.of(context).colorScheme.primary : null),
                ),
                Text(tr('السرعة', 'Speed')),
                const SizedBox(width: 6),
                DropdownButton<double>(
                  value: playbackSpeed,
                  items: [0.75, 1.0, 1.25, 1.5, 2.0]
                      .map((v) => DropdownMenuItem(value: v, child: Text('${v}x')))
                      .toList(),
                  onChanged: (v) { if (v != null) changeSpeed(v); },
                ),
              ]),
              IconButton(
                tooltip: tr('إيقاف', 'Stop'),
                onPressed: () async { await audio.stop(); if (mounted) setState(() {}); },
                icon: const Icon(Icons.stop_circle_outlined),
              ),
            ]),
          ]),
        ),
      );
  @override
  void dispose() {
    search.dispose();
    // Keep the shared player alive when the Quran screen is closed; the
    // foreground media service owns playback while the UI is not visible.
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
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: OutlinedButton.icon(
                  onPressed: _resumeLastRecitation,
                  icon: const Icon(Icons.history),
                  label: Text(tr('استكمال آخر تلاوة', 'Resume last recitation')),
                ),
              ),
              const SizedBox(height: 12),
              Text(tr('تشغيل سورة كاملة', 'Play a complete surah'),
                  style: Theme.of(context).textTheme.titleMedium),
              Row(children: [
                Expanded(
                  child: DropdownButton<int>(
                    isExpanded: true,
                    value: selectedSurah,
                    items: [
                      for (final item in widget.corpus.surahs.where((item) =>
                          !_showFavoritesOnly || _favorites.contains(item.number)))
                        DropdownMenuItem(
                          value: item.number,
                          child: Text('${item.number}. ${widget.ar ? item.name : item.english}'),
                        ),
                    ],
                    onChanged: (v) => setState(() => selectedSurah = v ?? 1),
                  ),
                ),
                IconButton(
                  tooltip: tr('إضافة أو إزالة من المفضلة', 'Add or remove favorite'),
                  onPressed: _toggleSurahFavorite,
                  icon: Icon(_favorites.contains(selectedSurah)
                      ? Icons.star
                      : Icons.star_border),
                ),
                IconButton(
                  tooltip: tr('عرض السور المفضلة فقط', 'Show favorite surahs only'),
                  onPressed: () {
                    if (!_showFavoritesOnly && _favorites.surahs.isEmpty) {
                      msg(tr('لم تضف أي سورة للمفضلة بعد.', 'You have not added any favorite surahs yet.'));
                      return;
                    }
                    setState(() {
                      _showFavoritesOnly = !_showFavoritesOnly;
                      if (_showFavoritesOnly && !_favorites.contains(selectedSurah)) {
                        selectedSurah = _favorites.surahs.first;
                      }
                    });
                  },
                  icon: Icon(_showFavoritesOnly ? Icons.filter_alt : Icons.filter_alt_outlined,
                      color: _showFavoritesOnly ? Theme.of(context).colorScheme.primary : null),
                ),
              ]),
              if (_showFavoritesOnly)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    onPressed: () => setState(() => _showFavoritesOnly = false),
                    child: Text(tr('عرض كل السور', 'Show all surahs')),
                  ),
                ),
              if (cat.current != null)
                Wrap(spacing: 8, children: [
                  FilledButton.icon(
                    onPressed: () async {
                      final chapter = widget.corpus.surahs[selectedSurah - 1];
                      final ok = await audio.playSurah(
                          cat.current!, selectedSurah, chapter.count);
                      if (!ok) {
                        msg(tr('لا توجد آيات صوتية متاحة لهذه السورة. أضف روابط أو ملفات مرخصة أولًا.',
                            'No audio verses are available for this surah. Add authorized links or files first.'));
                      }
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
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(child: Text(tr('قوائم تشغيل القرآن', 'Quran playlists'),
                            style: Theme.of(context).textTheme.titleMedium)),
                          IconButton(
                            tooltip: tr('إنشاء قائمة', 'Create playlist'),
                            onPressed: _createPlaylist,
                            icon: const Icon(Icons.playlist_add),
                          ),
                        ],
                      ),
                      Text(tr('أنشئ قوائمك وأضف إليها السورة المختارة.', 'Create personal playlists and add the selected surah.'),
                        style: Theme.of(context).textTheme.bodySmall),
                      if (_playlists.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(tr('لا توجد قوائم بعد.', 'No playlists yet.')),
                        ),
                      for (final playlist in _playlists)
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: IconButton(
                            tooltip: tr('تشغيل القائمة', 'Play playlist'),
                            onPressed: cat.current == null ? null : () async {
                              final ok = await audio.playPlaylist(cat.current!, playlist, widget.corpus);
                              if (!ok) {
                                msg(tr('لا توجد تسجيلات متاحة في هذه القائمة لهذا القارئ.', 'No available recordings in this playlist for this reciter.'));
                              } else if (audio.lastPlaylistIncompleteSurahs.isNotEmpty) {
                                final names = audio.lastPlaylistIncompleteSurahs
                                    .where((number) => number >= 1 && number <= widget.corpus.surahs.length)
                                    .map((number) => widget.corpus.surahs[number - 1].name)
                                    .join('، ');
                                msg(tr('بدأ التشغيل، لكن التسجيلات ناقصة أو غير متاحة للسور: $names', 'Playback started, but recordings are missing or incomplete for: $names'));
                              }
                            },
                            icon: const Icon(Icons.play_circle_outline),
                          ),
                          title: Text(playlist.name),
                          subtitle: Text(tr('السور: ', 'Surahs: ') + playlist.surahs.join('، ')),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: tr('إضافة السورة المختارة', 'Add selected surah'),
                                onPressed: () => _addSelectedToPlaylist(playlist),
                                icon: const Icon(Icons.add_circle_outline),
                              ),
                              IconButton(
                                tooltip: tr('ترتيب السور', 'Reorder surahs'),
                                onPressed: () => _reorderPlaylist(playlist),
                                icon: const Icon(Icons.reorder),
                              ),
                              IconButton(
                                tooltip: tr('حذف القائمة', 'Delete playlist'),
                                onPressed: () => _deletePlaylist(playlist),
                                icon: const Icon(Icons.delete_outline),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              OnlineRecitersCard(
                ar: widget.ar,
                surahNumber: selectedSurah,
                initialRecitationCode: _savedOnlineRecitation,
                onPlay: (url) {
                  return audio.playRemote(url);
                },
                onRecitationSelected: (code) =>
                    widget.store.writeSection('onlineRecitation', jsonEncode(code)),
              ),
              const SizedBox(height: 8),
              _playbackControls(),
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
