import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
/// MP3Quran audio must be served by its documented HTTPS CDN host.
Uri? trustedMp3QuranCdnUri(dynamic value) {
  if (value is! String || value.trim().isEmpty) return null;
  final uri = Uri.tryParse(value.trim());
  if (uri == null ||
      uri.scheme != 'https' ||
      uri.host != 'cdn.mp3quran.net') {
    return null;
  }
  return uri;
}


/// Online reciter directory powered by the public MP3Quran read-only API.
/// Audio remains hosted by the provider; this app streams it and does not
/// redistribute or package third-party recordings.
class OnlineRecitersCard extends StatefulWidget {
  final bool ar;
  final int surahNumber;
  final Future<void> Function(String url) onPlay;
  final Future<void> Function(String code)? onRecitationSelected;
  final String? initialRecitationCode;

  const OnlineRecitersCard({
    super.key,
    required this.ar,
    required this.surahNumber,
    required this.onPlay,
    this.onRecitationSelected,
    this.initialRecitationCode,
  });

  @override
  State<OnlineRecitersCard> createState() => _OnlineRecitersCardState();
}

class _OnlineRecitersCardState extends State<OnlineRecitersCard> {
  final TextEditingController search = TextEditingController();
  List<Map<String, dynamic>> reciters = [];
  List<Map<String, dynamic>> recitations = [];
  String? selectedReciter;
  String? selectedRecitation;
  String? selectedReciterName;
  bool searching = false;
  bool loadingRecitations = false;
  bool playing = false;
  String? error;
  int _searchRequest = 0;
  int _reciterRequest = 0;
  int _playRequest = 0;
  String? _restoredCode;

  @override
  void initState() {
    super.initState();
    _restoreSavedSelection();
  }

  Future<void> _restoreSavedSelection() async {
    final saved = widget.initialRecitationCode?.trim();
    if (saved == null || saved.isEmpty || saved == _restoredCode) return;
    _restoredCode = saved;
    final parts = saved.split('/');
    if (parts.length < 2 || parts.first.isEmpty) return;
    await chooseReciter(
      <String, dynamic>{'code': parts.first, 'name': tr('القارئ المحفوظ', 'Saved reciter')},
      preferredRecitationCode: saved,
    );
  }

  String tr(String ar, String en) => widget.ar ? ar : en;

  @override
  void didUpdateWidget(covariant OnlineRecitersCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialRecitationCode != widget.initialRecitationCode) {
      _restoreSavedSelection();
    }
    if (oldWidget.surahNumber != widget.surahNumber) {
      _playRequest++;
      if (playing) setState(() => playing = false);
    }
  }

  @override
  void dispose() {
    _searchRequest++;
    _reciterRequest++;
    _playRequest++;
    search.dispose();
    super.dispose();
  }

  Future<Map<String, dynamic>> _getJson(String url) async {
    final uri = Uri.parse(url);
    if (uri.scheme != 'https' || uri.host != 'api.mp3quran.net') {
      throw const FormatException('Untrusted API URL');
    }
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client.getUrl(uri);
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final response =
          await request.close().timeout(const Duration(seconds: 25));
      if (response.statusCode != HttpStatus.ok) {
        await response.drain<void>();
        throw HttpException('MP3Quran API returned ${response.statusCode}');
      }
      // The catalogue is remote input. Bound its size so a malformed or
      // unexpectedly large response cannot consume unbounded memory on
      // low-RAM Android devices.
      final bytes = await response
          .fold<List<int>>(<int>[], (buffer, chunk) {
            if (buffer.length + chunk.length > 4 * 1024 * 1024) {
              throw const FormatException('MP3Quran response is too large');
            }
            buffer.addAll(chunk);
            return buffer;
          })
          .timeout(const Duration(seconds: 25));
      final body = utf8.decode(bytes);
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Invalid API response');
      }
      return decoded;
    } finally {
      client.close(force: true);
    }
  }

  Future<void> findReciters([String? term]) async {
    final query = (term ?? search.text).trim();
    if (query.isEmpty) {
      setState(() => error = tr('اكتب اسم القارئ أولًا.', 'Enter a reciter name first.'));
      return;
    }
    final requestId = ++_searchRequest;
    _reciterRequest++;
    _playRequest++;
    setState(() {
      searching = true;
      loadingRecitations = false;
      playing = false;
      error = null;
      reciters = [];
      recitations = [];
      selectedReciter = null;
      selectedRecitation = null;
      selectedReciterName = null;
    });
    try {
      final data = await _getJson(
          'https://api.mp3quran.net/v4/reciters?q=${Uri.encodeQueryComponent(query)}&all=true');
      final rows = data['data'];
      if (rows is! List) throw const FormatException('Missing reciters list');
      final results = rows
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .where((e) =>
              e['code'] is String &&
              (e['code'] as String).trim().isNotEmpty &&
              e['name'] is String &&
              (e['name'] as String).trim().isNotEmpty)
          .take(300)
          .toList();
      if (!mounted || requestId != _searchRequest) return;
      setState(() {
        reciters = results;
        if (results.isEmpty) {
          error = tr('ملقيناش قارئ بالاسم ده. جرّب كتابة الاسم بطريقة تانية.',
              'No reciter found. Try another spelling.');
        }
      });
    } catch (_) {
      if (mounted && requestId == _searchRequest) {
        setState(() => error = tr(
            'تعذر الاتصال بمكتبة القراء. راجع الإنترنت وحاول تاني.',
            'Could not reach the reciter catalogue. Check your connection and retry.'));
      }
    } finally {
      if (mounted && requestId == _searchRequest) {
        setState(() => searching = false);
      }
    }
  }

  Future<void> chooseReciter(Map<String, dynamic> reciter, {String? preferredRecitationCode}) async {
    final code = reciter['code'] as String;
    final requestId = ++_reciterRequest;
    _playRequest++;
    setState(() {
      selectedReciter = code;
      selectedReciterName = reciter['name'] as String?;
      selectedRecitation = null;
      recitations = [];
      playing = false;
      loadingRecitations = true;
      error = null;
    });
    try {
      final data = await _getJson(
          'https://api.mp3quran.net/v4/recitations?reciter=${Uri.encodeQueryComponent(code)}&all=true');
      final rows = data['data'];
      if (rows is! List) throw const FormatException('Missing recitations list');
      final results = rows
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .where((e) =>
              e['code'] is String && (e['code'] as String).trim().isNotEmpty)
          .take(100)
          .toList();
      if (!mounted || requestId != _reciterRequest) return;
      final preferredExists = preferredRecitationCode != null &&
          results.any((item) => item['code'] == preferredRecitationCode);
      final firstCode = preferredExists
          ? preferredRecitationCode
          : (results.isNotEmpty ? results.first['code'] as String : null);
      setState(() {
        recitations = results;
        selectedRecitation = firstCode;
        if (results.isEmpty) {
          error = tr('لا توجد روايات متاحة للقارئ ده حاليًا.',
              'No recitations are listed for this reciter.');
        }
      });
      await widget.onRecitationSelected?.call(firstCode ?? '');
    } catch (_) {
      if (mounted && requestId == _reciterRequest) {
        setState(() => error = tr('تعذر تحميل الروايات المتاحة.',
            'Could not load this reciter’s available recitations.'));
      }
    } finally {
      if (mounted && requestId == _reciterRequest) {
        setState(() => loadingRecitations = false);
      }
    }
  }

  Future<void> playSelected() async {
    final code = selectedRecitation;
    if (code == null || playing) return;
    final requestId = ++_playRequest;
    setState(() {
      playing = true;
      error = null;
    });
    try {
      if (!RegExp(r'^[a-z0-9-]+/r[0-9]+
      final payload = data['data'];
      if (payload is! Map) throw const FormatException('Missing surah audio');
      final files = payload['files'];
      if (files is! Map) throw const FormatException('Missing audio files');
      final original = files['original'];
      final medium = files['mp3_64'];
      final originalUrl = original is Map ? original['url'] : null;
      final mediumUrl = medium is Map ? medium['url'] : null;
      // Prefer the highest-quality stream, but fall back to the medium
      // stream if the original URL is absent or not on the trusted CDN.
      final audioUri = trustedMp3QuranCdnUri(originalUrl) ??
          trustedMp3QuranCdnUri(mediumUrl);
      if (audioUri == null) {
        throw const FormatException('No valid HTTPS audio URL');
      }
      if (!mounted || requestId != _playRequest) return;
      await widget.onPlay(audioUri.toString());
    } catch (_) {
      if (mounted && requestId == _playRequest) {
        setState(() => error = tr(
            'التسجيل ده مش متاح للسورة دي أو حصل خطأ في التشغيل. جرّب قارئ أو رواية تانية.',
            'This surah is unavailable for this recitation, or playback failed. Try another reciter or recitation.'));
      }
    } finally {
      if (mounted && requestId == _playRequest) {
        setState(() => playing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              tr('مكتبة القراء أونلاين', 'Online reciter catalogue'),
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              tr(
                'ابحث عن المنشاوي، الحصري، البنا، ياسر الدوسري، حسن صالح، ماهر المعيقلي، أحمد العجمي وغيرهم. التشغيل مباشر من MP3Quran ويحتاج إنترنت.',
                'Search for Al-Minshawi, Al-Hussary, Al-Banna, Yasser Al-Dosari, Hassan Saleh, Maher Al-Muaiqly, Ahmed Al-Ajmi and more. Streams from MP3Quran and requires internet.',
              ),
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            TextField(
              controller: search,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => findReciters(),
              decoration: InputDecoration(
                labelText: tr('اسم القارئ', 'Reciter name'),
                hintText: tr('مثال: محمد صديق المنشاوي', 'e.g. Mahmoud Al-Hussary'),
                suffixIcon: IconButton(
                  tooltip: tr('بحث', 'Search'),
                  onPressed: searching ? null : () => findReciters(),
                  icon: const Icon(Icons.search),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final name in [
                  'محمد صديق المنشاوي',
                  'محمود خليل الحصري',
                  'محمود علي البنا',
                  'ياسر الدوسري',
                  'حسن صالح',
                  'ماهر المعيقلي',
                  'أحمد العجمي',
                  'مشاري العفاسي',
                  'عبدالباسط عبدالصمد',
                ])
                  ActionChip(
                    label: Text(name),
                    onPressed: searching
                        ? null
                        : () {
                            search.text = name;
                            findReciters(name);
                          },
                  ),
              ],
            ),
            if (searching || loadingRecitations)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: LinearProgressIndicator(),
              ),
            if (reciters.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(tr('نتائج البحث', 'Search results'),
                  style: theme.textTheme.titleSmall),
              for (final reciter in reciters.take(20))
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(reciter['name'] as String),
                  subtitle: Text((reciter['name_latin'] ?? reciter['code']).toString()),
                  trailing: selectedReciter == reciter['code']
                      ? const Icon(Icons.check_circle, color: Colors.green)
                      : const Icon(Icons.chevron_right),
                  onTap: () => chooseReciter(reciter),
                ),
            ],
            if (recitations.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(tr('اختار الرواية / نوع التلاوة', 'Choose recitation / style'),
                  style: theme.textTheme.titleSmall),
              DropdownButton<String>(
                isExpanded: true,
                value: selectedRecitation,
                items: [
                  for (final item in recitations)
                    DropdownMenuItem<String>(
                      value: item['code'] as String,
                      child: Text((item['name'] ?? item['code']).toString()),
                    ),
                ],
                onChanged: (value) async {
                  _playRequest++;
                  setState(() {
                    selectedRecitation = value;
                    playing = false;
                    error = null;
                  });
                  if (value != null) {
                    await widget.onRecitationSelected?.call(value);
                  }
                },
              ),
              FilledButton.icon(
                onPressed: playing ? null : playSelected,
                icon: const Icon(Icons.play_arrow),
                label: Text(playing
                    ? tr('جاري تجهيز الصوت…', 'Loading audio…')
                    : tr('تشغيل السورة المختارة', 'Play selected surah')),
              ),
            ],
            if (error != null) ...[
              const SizedBox(height: 8),
              Text(error!, style: TextStyle(color: theme.colorScheme.error)),
            ],
            const SizedBox(height: 6),
            Text(
              tr(
                'ملاحظة: واجهة MP3Quran مجانية للقراءة البرمجية، لكن ذلك لا يعني أن كل التسجيلات بلا حقوق. التطبيق يبثها من المصدر ولا يضمّنها أو يعيد توزيعها.',
                'Note: the MP3Quran API is free to query, but that does not make every recording copyright-free. This app streams from the source and does not bundle or redistribute recordings.',
              ),
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
).hasMatch(code) ||
          widget.surahNumber < 1 ||
          widget.surahNumber > 114) {
        throw const FormatException('Invalid recitation selection');
      }
      final pathCode = code.split('/').map(Uri.encodeComponent).join('/');
      final data = await _getJson(
          'https://api.mp3quran.net/v4/recitations/$pathCode/surahs/${widget.surahNumber}');
      final payload = data['data'];
      if (payload is! Map) throw const FormatException('Missing surah audio');
      final files = payload['files'];
      if (files is! Map) throw const FormatException('Missing audio files');
      final original = files['original'];
      final medium = files['mp3_64'];
      final originalUrl = original is Map ? original['url'] : null;
      final mediumUrl = medium is Map ? medium['url'] : null;
      Uri? trustedAudioUri;
      // Prefer the highest-quality stream, but fall back when its URL is
      // present yet malformed (not merely when the field is missing).
      for (final candidate in [originalUrl, mediumUrl]) {
        if (candidate is! String || candidate.trim().isEmpty) continue;
        final parsed = Uri.tryParse(candidate.trim());
        if (parsed != null &&
            parsed.scheme == 'https' &&
            parsed.host.isNotEmpty) {
          trustedAudioUri = parsed;
          break;
        }
      }
      final audioUri = trustedAudioUri;
      if (audioUri == null) {
        throw const FormatException('No valid HTTPS audio URL');
      }
      if (!mounted || requestId != _playRequest) return;
      await widget.onPlay(audioUri.toString());
    } catch (_) {
      if (mounted && requestId == _playRequest) {
        setState(() => error = tr(
            'التسجيل ده مش متاح للسورة دي أو حصل خطأ في التشغيل. جرّب قارئ أو رواية تانية.',
            'This surah is unavailable for this recitation, or playback failed. Try another reciter or recitation.'));
      }
    } finally {
      if (mounted && requestId == _playRequest) {
        setState(() => playing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              tr('مكتبة القراء أونلاين', 'Online reciter catalogue'),
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              tr(
                'ابحث عن المنشاوي، الحصري، البنا، ياسر الدوسري، حسن صالح، ماهر المعيقلي، أحمد العجمي وغيرهم. التشغيل مباشر من MP3Quran ويحتاج إنترنت.',
                'Search for Al-Minshawi, Al-Hussary, Al-Banna, Yasser Al-Dosari, Hassan Saleh, Maher Al-Muaiqly, Ahmed Al-Ajmi and more. Streams from MP3Quran and requires internet.',
              ),
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            TextField(
              controller: search,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => findReciters(),
              decoration: InputDecoration(
                labelText: tr('اسم القارئ', 'Reciter name'),
                hintText: tr('مثال: محمد صديق المنشاوي', 'e.g. Mahmoud Al-Hussary'),
                suffixIcon: IconButton(
                  tooltip: tr('بحث', 'Search'),
                  onPressed: searching ? null : () => findReciters(),
                  icon: const Icon(Icons.search),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final name in [
                  'محمد صديق المنشاوي',
                  'محمود خليل الحصري',
                  'محمود علي البنا',
                  'ياسر الدوسري',
                  'حسن صالح',
                  'ماهر المعيقلي',
                  'أحمد العجمي',
                  'مشاري العفاسي',
                  'عبدالباسط عبدالصمد',
                ])
                  ActionChip(
                    label: Text(name),
                    onPressed: searching
                        ? null
                        : () {
                            search.text = name;
                            findReciters(name);
                          },
                  ),
              ],
            ),
            if (searching || loadingRecitations)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: LinearProgressIndicator(),
              ),
            if (reciters.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(tr('نتائج البحث', 'Search results'),
                  style: theme.textTheme.titleSmall),
              for (final reciter in reciters.take(20))
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(reciter['name'] as String),
                  subtitle: Text((reciter['name_latin'] ?? reciter['code']).toString()),
                  trailing: selectedReciter == reciter['code']
                      ? const Icon(Icons.check_circle, color: Colors.green)
                      : const Icon(Icons.chevron_right),
                  onTap: () => chooseReciter(reciter),
                ),
            ],
            if (recitations.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(tr('اختار الرواية / نوع التلاوة', 'Choose recitation / style'),
                  style: theme.textTheme.titleSmall),
              DropdownButton<String>(
                isExpanded: true,
                value: selectedRecitation,
                items: [
                  for (final item in recitations)
                    DropdownMenuItem<String>(
                      value: item['code'] as String,
                      child: Text((item['name'] ?? item['code']).toString()),
                    ),
                ],
                onChanged: (value) async {
                  _playRequest++;
                  setState(() {
                    selectedRecitation = value;
                    playing = false;
                    error = null;
                  });
                  if (value != null) {
                    await widget.onRecitationSelected?.call(value);
                  }
                },
              ),
              FilledButton.icon(
                onPressed: playing ? null : playSelected,
                icon: const Icon(Icons.play_arrow),
                label: Text(playing
                    ? tr('جاري تجهيز الصوت…', 'Loading audio…')
                    : tr('تشغيل السورة المختارة', 'Play selected surah')),
              ),
            ],
            if (error != null) ...[
              const SizedBox(height: 8),
              Text(error!, style: TextStyle(color: theme.colorScheme.error)),
            ],
            const SizedBox(height: 6),
            Text(
              tr(
                'ملاحظة: واجهة MP3Quran مجانية للقراءة البرمجية، لكن ذلك لا يعني أن كل التسجيلات بلا حقوق. التطبيق يبثها من المصدر ولا يضمّنها أو يعيد توزيعها.',
                'Note: the MP3Quran API is free to query, but that does not make every recording copyright-free. This app streams from the source and does not bundle or redistribute recordings.',
              ),
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
