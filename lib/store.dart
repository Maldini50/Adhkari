import 'dart:convert';

import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';
import 'package:adhan/adhan.dart';
import 'package:timezone/timezone.dart' as tz;

import 'prayer.dart';
import 'voices.dart';

class Settings {
  int cityIndex = 0;
  City? customCity;
  String language = 'ar', theme = 'system';
  CalculationMethod method = CalculationMethod.egyptian;
  Madhab madhab = Madhab.shafi;
  double textScale = 1;
  int advance = 10;
  int hijriAdjustment = 0, imsakMinutes = 10, suhurMinutes = 45;
  bool suhurAlert = false;
  Map<String, int> azkarReminders = {};
  List<Voice> voices = [];
  Map<Salat, String?> selectedVoices = {};
  Map<Salat, int> offsets = {};
  Map<Salat, bool> alerts = {for (final p in Salat.values) p: false};
  Map<Salat, bool> reminders = {for (final p in Salat.values) p: false};
  City get city => customCity ?? cities[cityIndex];
  Map<String, dynamic> toJson() => {
        'city': cityIndex,
        'custom': customCity == null
            ? null
            : {
                'ar': city.ar,
                'en': city.en,
                'lat': city.lat,
                'lon': city.lon,
                'zone': city.zone,
              },
        'language': language,
        'theme': theme,
        'method': method.name,
        'madhab': madhab.name,
        'scale': textScale,
        'advance': advance,
        'hijriAdjustment': hijriAdjustment,
        'imsakMinutes': imsakMinutes,
        'suhurMinutes': suhurMinutes,
        'suhurAlert': suhurAlert,
        'azkarReminders': azkarReminders,
        'voices': voices.map((v) => v.toJson()).toList(),
        'selectedVoices': {
          for (final e in selectedVoices.entries) e.key.name: e.value
        },
        'offsets': {for (final e in offsets.entries) e.key.name: e.value},
        'alerts': {for (final e in alerts.entries) e.key.name: e.value},
        'reminders': {for (final e in reminders.entries) e.key.name: e.value},
      };
  void load(Map<String, dynamic> j) {
    cityIndex = (j['city'] as int? ?? 0).clamp(0, cities.length - 1);
    // Clear a previously selected custom city when the restored settings use a built-in city.
    customCity = null;
    final c = j['custom'];
    if (c != null) {
      if (c is! Map ||
          c['ar'] is! String ||
          (c['ar'] as String).trim().isEmpty ||
          c['en'] is! String ||
          (c['en'] as String).trim().isEmpty ||
          c['lat'] is! num ||
          c['lon'] is! num ||
          c['zone'] is! String ||
          (c['zone'] as String).trim().isEmpty) {
        throw const FormatException('Invalid custom city in settings');
      }
      final lat = (c['lat'] as num).toDouble();
      final lon = (c['lon'] as num).toDouble();
      if (!lat.isFinite || lat < -90 || lat > 90 ||
          !lon.isFinite || lon < -180 || lon > 180) {
        throw const FormatException('Custom city coordinates are out of range');
      }
      final zone = (c['zone'] as String).trim();
      try {
        tz.getLocation(zone);
      } on Exception {
        throw const FormatException('Unknown custom city time zone');
      }
      customCity = City(
        (c['ar'] as String).trim(),
        (c['en'] as String).trim(),
        lat,
        lon,
        zone,
      );
    }
    language = j['language'] ?? 'ar';
    theme = j['theme'] ?? 'system';
    method = CalculationMethod.values.firstWhere(
      (v) => v.name == j['method'],
      orElse: () => CalculationMethod.egyptian,
    );
    madhab = j['madhab'] == 'hanafi' ? Madhab.hanafi : Madhab.shafi;
    textScale = (j['scale'] as num? ?? 1).toDouble();
    advance = j['advance'] ?? 10;
    hijriAdjustment = (j['hijriAdjustment'] as int? ?? 0).clamp(-2, 2);
    imsakMinutes = (j['imsakMinutes'] as int? ?? 10).clamp(0, 30);
    suhurMinutes = (j['suhurMinutes'] as int? ?? 45).clamp(5, 180);
    suhurAlert = j['suhurAlert'] ?? false;
    azkarReminders = Map<String, int>.from(j['azkarReminders'] ?? {});
    voices = (j['voices'] as List? ?? [])
        .map((v) => Voice.fromJson(Map<String, dynamic>.from(v as Map)))
        .toList();
    for (final p in Salat.values) {
      selectedVoices[p] = j['selectedVoices']?[p.name] as String?;
      offsets[p] = j['offsets']?[p.name] ?? 0;
      alerts[p] = j['alerts']?[p.name] ?? false;
      reminders[p] = j['reminders']?[p.name] ?? false;
    }
  }
}

class LocalStore {
  late final Database db;
  Future<void> open() async {
    db = await openDatabase(
      path.join(await getDatabasesPath(), 'adhkari.db'),
      version: 2,
      onCreate: (db, _) async {
        await db.execute(
            'CREATE TABLE settings (id INTEGER PRIMARY KEY, json TEXT NOT NULL)');
        await db.execute(
            'CREATE TABLE sections (name TEXT PRIMARY KEY, json TEXT NOT NULL)');
      },
      onUpgrade: (db, old, next) async {
        if (old < 2) {
          await db.execute(
              'CREATE TABLE sections (name TEXT PRIMARY KEY, json TEXT NOT NULL)');
        }
      },
    );
  }

  Future<String?> readSection(String name) async {
    final rows =
        await db.query('sections', where: 'name = ?', whereArgs: [name]);
    return rows.isEmpty ? null : rows.first['json'] as String;
  }

  Future<void> writeSection(String name, String json) async {
    await db.insert('sections', {'name': name, 'json': json},
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<Settings> read() async {
    final s = Settings();
    final rows = await db.query('settings', where: 'id = ?', whereArgs: [1]);
    if (rows.isNotEmpty) {
      s.load(jsonDecode(rows.first['json'] as String) as Map<String, dynamic>);
    }
    return s;
  }

  /// Returns a portable JSON backup containing settings and every local section.
  /// The file is intentionally user-owned and is not uploaded anywhere.
  Future<String> exportBackup() async {
    final settingsRows =
        await db.query('settings', where: 'id = ?', whereArgs: [1]);
    final sectionsRows = await db.query('sections', orderBy: 'name');
    final settings = settingsRows.isEmpty
        ? Settings().toJson()
        : jsonDecode(settingsRows.first['json'] as String);
    return const JsonEncoder.withIndent('  ').convert({
      'format': 'adhkari-backup',
      'version': 1,
      'createdAt': DateTime.now().toUtc().toIso8601String(),
      'settings': settings,
      'sections': {
        for (final row in sectionsRows)
          row['name'] as String: row['json'] as String,
      },
    });
  }

  /// Validates the complete backup before changing the database, then replaces
  /// settings and local sections atomically in one SQLite transaction.
  Future<void> importBackup(String contents) async {
    final decoded = jsonDecode(contents);
    if (decoded is! Map<String, dynamic> ||
        decoded['format'] != 'adhkari-backup' ||
        decoded['version'] != 1 ||
        decoded['settings'] is! Map ||
        decoded['sections'] is! Map) {
      throw const FormatException('Unsupported or invalid Adhkari backup');
    }

    final settingsJson = Map<String, dynamic>.from(decoded['settings'] as Map);
    // Parse settings before touching existing data.
    Settings().load(settingsJson);
    final sections = <String, String>{};
    for (final entry in (decoded['sections'] as Map).entries) {
      if (entry.key is! String || (entry.key as String).isEmpty ||
          entry.value is! String) {
        throw const FormatException('Invalid backup section');
      }
      final value = entry.value as String;
      // Each stored section is JSON; reject malformed payloads before import.
      jsonDecode(value);
      sections[entry.key as String] = value;
    }

    await db.transaction((txn) async {
      await txn.delete('settings');
      await txn.insert('settings', {'id': 1, 'json': jsonEncode(settingsJson)});
      await txn.delete('sections');
      for (final entry in sections.entries) {
        await txn.insert('sections', {'name': entry.key, 'json': entry.value});
      }
    });
  }

  Future<void> save(Settings s) => db
      .insert(
          'settings',
          {
            'id': 1,
            'json': jsonEncode(s.toJson()),
          },
          conflictAlgorithm: ConflictAlgorithm.replace)
      .then((_) {});
}
