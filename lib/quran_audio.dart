import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'quran.dart';
import 'store.dart';

class Reciter {
  final String id, name, source, license;
  final Map<String, String> urls, files;
  Reciter(this.id, this.name, this.source, this.license, this.urls, this.files);
  factory Reciter.fromJson(Map<String, dynamic> j) => Reciter(
      j['id'],
      j['name'],
      j['source'],
      j['license'],
      Map<String, String>.from(j['urls'] ?? {}),
      Map<String, String>.from(j['files'] ?? {}));
  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'source': source,
        'license': license,
        'urls': urls,
        'files': files
      };
}

class AudioCatalog {
  final LocalStore store;
  final List<Reciter> reciters = [];
  String? active;
  AudioCatalog(this.store);
  Future<void> load() async {
    final raw = await store.readSection('recitations');
    if (raw == null) return;
    final j = jsonDecode(raw) as Map<String, dynamic>;
    active = j['active'];
    reciters.addAll((j['reciters'] as List).map((v) => Reciter.fromJson(v)));
  }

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
        if (url == null || Uri.parse(url).scheme != 'https') return false;
        await player.setUrl(url);
      }
      await player.setLoopMode(looping ? LoopMode.one : LoopMode.off);
      unawaited(player.play().catchError((Object _) {}));
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> playSurah(Reciter reciter, int surah, int verseCount) async {
    try {
      final catalog = AudioCatalog(store);
      await catalog.load();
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
