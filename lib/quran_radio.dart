import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

class QuranRadioPage extends StatefulWidget {
  final bool ar;
  const QuranRadioPage({super.key, required this.ar});

  @override
  State<QuranRadioPage> createState() => _QuranRadioPageState();
}

class _QuranRadioPageState extends State<QuranRadioPage> {
  final AudioPlayer player = AudioPlayer();
  final HttpClient client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  late Future<List<_RadioStation>> stations;

  @override
  void initState() {
    super.initState();
    stations = loadStations();
  }
  _RadioStation? selected;
  String? error;
  bool loading = false;

  String tr(String a, String e) => widget.ar ? a : e;

  Future<List<_RadioStation>> loadStations() async {
    final request = await client.getUrl(Uri.parse('https://api.mp3quran.net/v4/radios'));
    request.headers.set(HttpHeaders.acceptHeader, 'application/json');
    final response = await request.close().timeout(const Duration(seconds: 20));
    final body = await response.transform(utf8.decoder).join();
    if (response.statusCode != 200) {
      throw HttpException('Radio catalogue returned HTTP ${response.statusCode}');
    }
    final decoded = jsonDecode(body);
    final raw = decoded is Map<String, dynamic> ? decoded['data'] : null;
    if (raw is! List) throw const FormatException('Unexpected radio catalogue format');
    return raw.whereType<Map<String, dynamic>>().map(_RadioStation.fromJson)
        .where((station) => station.url.startsWith('https://') || station.url.startsWith('http://'))
        .toList(growable: false);
  }

  Future<void> play(_RadioStation station) async {
    setState(() {
      selected = station;
      loading = true;
      error = null;
    });
    try {
      await player.setUrl(station.url).timeout(const Duration(seconds: 35));
      await player.play();
    } catch (e) {
      if (mounted) setState(() => error = tr('تعذر تشغيل المحطة. جرّب محطة أخرى أو تحقق من الإنترنت.', 'Could not play this station. Try another station or check your connection.'));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> toggle() async {
    if (player.playing) {
      await player.pause();
    } else if (player.processingState == ProcessingState.ready) {
      await player.play();
    } else if (selected != null) {
      await play(selected!);
    }
  }

  @override
  void dispose() {
    player.dispose();
    client.close(force: true);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<_RadioStation>>(
    future: stations,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Center(child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.wifi_off, size: 42),
            const SizedBox(height: 12),
            Text(tr('تعذر تحميل إذاعات القرآن', 'Could not load Quran radio stations')),
            const SizedBox(height: 8),
            TextButton(onPressed: () => setState(() => stations = loadStations()), child: Text(tr('إعادة المحاولة', 'Retry'))),
          ]),
        ));
      }
      if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
      final list = snapshot.data!;
      if (list.isEmpty) return Center(child: Text(tr('لا توجد محطات متاحة حاليًا.', 'No stations are currently available.')));
      return Column(children: [
        Expanded(child: ListView.separated(
          padding: const EdgeInsets.all(12),
          itemCount: list.length,
          separatorBuilder: (_, __) => const Divider(height: 1),
          itemBuilder: (context, index) {
            final station = list[index];
            final active = selected?.id == station.id;
            return ListTile(
              leading: CircleAvatar(child: Icon(active ? Icons.graphic_eq : Icons.radio)),
              title: Text(station.name),
              subtitle: Text(station.subtitle),
              trailing: active && loading
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                  : Icon(active && player.playing ? Icons.pause_circle : Icons.play_circle_outline),
              onTap: () => active ? toggle() : play(station),
            );
          },
        )),
        if (selected != null) SafeArea(
          top: false,
          child: Material(
            elevation: 8,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                if (error != null) Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                Row(children: [
                  const Icon(Icons.radio, size: 28),
                  const SizedBox(width: 12),
                  Expanded(child: Text(selected!.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600))),
                  IconButton(
                    tooltip: tr('إيقاف', 'Stop'),
                    onPressed: () async { await player.stop(); if (mounted) setState(() {}); },
                    icon: const Icon(Icons.stop_circle_outlined),
                  ),
                  StreamBuilder<PlayerState>(
                    stream: player.playerStateStream,
                    builder: (context, snapshot) {
                      final state = snapshot.data;
                      final busy = state?.processingState == ProcessingState.loading || state?.processingState == ProcessingState.buffering || loading;
                      return IconButton(
                        iconSize: 34,
                        onPressed: busy ? null : toggle,
                        icon: busy ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2)) : Icon(state?.playing == true ? Icons.pause_circle_filled : Icons.play_circle_fill),
                      );
                    },
                  ),
                ]),
              ]),
            ),
          ),
        ),
      ]);
    },
  );
}

class _RadioStation {
  final String id;
  final String name;
  final String subtitle;
  final String url;

  const _RadioStation({required this.id, required this.name, required this.subtitle, required this.url});

  factory _RadioStation.fromJson(Map<String, dynamic> json) {
    final id = json['id']?.toString() ?? json['code']?.toString() ?? json['name']?.toString() ?? '';
    final name = json['name']?.toString() ?? json['title']?.toString() ?? 'Quran Radio';
    final subtitle = json['reciter']?.toString() ?? json['description']?.toString() ?? '';
    final url = json['stream_url']?.toString() ?? json['url']?.toString() ?? '';
    return _RadioStation(id: id, name: name, subtitle: subtitle, url: url);
  }
}
