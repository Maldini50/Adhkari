import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'store.dart';

List<Map<String, dynamic>> filterMosquesByName(
    List<Map<String, dynamic>> mosques, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return List<Map<String, dynamic>>.from(mosques);
  return mosques.where((mosque) {
    final name = (mosque['name'] as String? ?? '').toLowerCase();
    return name.contains(q);
  }).toList();
}

double distanceKm(double lat1, double lon1, double lat2, double lon2) {
  double rad(double v) => v * math.pi / 180;
  final a = math.pow(math.sin(rad(lat2 - lat1) / 2), 2) +
      math.cos(rad(lat1)) *
          math.cos(rad(lat2)) *
          math.pow(math.sin(rad(lon2 - lon1) / 2), 2);
  return 6371 * 2 * math.asin(math.sqrt(a.clamp(0, 1)));
}

class MapArea {
  final String id;
  final List<double> bounds;
  final List<Map<String, dynamic>> mosques;
  final List<List<List<double>>> roads;
  MapArea.fromJson(Map<String, dynamic> j)
      : id = j['id'],
        bounds =
            (j['bounds'] as List).map((v) => (v as num).toDouble()).toList(),
        mosques = (j['mosques'] as List)
            .map((v) => Map<String, dynamic>.from(v))
            .toList(),
        roads = (j['roads'] as List)
            .map((line) => (line as List)
                .map((p) =>
                    (p as List).map((v) => (v as num).toDouble()).toList())
                .toList())
            .toList();
  bool contains(double lat, double lon) =>
      lon >= bounds[0] &&
      lon <= bounds[2] &&
      lat >= bounds[1] &&
      lat <= bounds[3];
  Offset project(List<dynamic> p, Size size) => Offset(
      ((p[0] as num).toDouble() - bounds[0]) /
          (bounds[2] - bounds[0]) *
          size.width,
      (bounds[3] - (p[1] as num).toDouble()) /
          (bounds[3] - bounds[1]) *
          size.height);
}

class MosqueMap extends StatefulWidget {
  final Settings settings;
  final LocalStore store;
  final bool ar;
  const MosqueMap(
      {super.key,
      required this.settings,
      required this.store,
      required this.ar});
  @override
  State<MosqueMap> createState() => _MosqueMapState();
}

class _MosqueMapState extends State<MosqueMap> {
  late Future<List<MapArea>> areas = load();
  int? selected;
  String? areaId;
  String mosqueQuery = '';
  String tr(String a, String e) => widget.ar ? a : e;
  Future<List<MapArea>> load() async {
    final data =
        jsonDecode(await rootBundle.loadString('assets/tools/maps.json'))
            as List;
    final result = data.map((v) => MapArea.fromJson(v)).toList();
    final imported = await widget.store.readSection('mosqueMap');
    if (imported != null) {
      result
          .add(MapArea.fromJson(jsonDecode(imported) as Map<String, dynamic>));
    }
    return result;
  }

  Future<void> importMap() async {
    try {
      final picked = await FilePicker.platform.pickFiles(
          type: FileType.custom,
          allowedExtensions: ['json', 'geojson'],
          withData: true);
      if (picked == null) return;
      final bytes = picked.files.single.bytes;
      if (bytes == null || bytes.length > 20 * 1024 * 1024) {
        throw const FormatException();
      }
      final data = parseMosqueGeoJson(jsonDecode(utf8.decode(bytes)));
      await widget.store.writeSection('mosqueMap', jsonEncode(data));
      if (mounted) {
        setState(() {
          areaId = 'imported';
          selected = null;
          areas = load();
        });
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(tr('تعذر قراءة الملف. اختر GeoJSON لنقاط المساجد.',
                'Could not read the file. Choose a mosque Point GeoJSON file.'))));
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            title: Text(tr('المساجد القريبة', 'Nearby mosques')),
            actions: [
              IconButton(
                  tooltip: tr('استيراد خريطة محلية', 'Import local map'),
                  onPressed: importMap,
                  icon: const Icon(Icons.file_open_outlined)),
            ]),
        body: FutureBuilder<List<MapArea>>(
            future: areas,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                    child: Text(tr('تعذر تحميل الخريطة', 'Map unavailable')));
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final all = snapshot.data!;
              final city = widget.settings.city;
              final sorted = [...all]..sort((a, b) {
                  double d(MapArea v) => distanceKm(
                      city.lat,
                      city.lon,
                      (v.bounds[1] + v.bounds[3]) / 2,
                      (v.bounds[0] + v.bounds[2]) / 2);
                  return d(a).compareTo(d(b));
                });
              final area =
                  all.where((v) => v.id == areaId).firstOrNull ?? sorted.first;
              final inArea = area.contains(city.lat, city.lon);
              double distance(Map<String, dynamic> m) {
                final p = m['point'] as List;
                return distanceKm(city.lat, city.lon, (p[1] as num).toDouble(),
                    (p[0] as num).toDouble());
              }

              final mosques = filterMosquesByName(area.mosques, mosqueQuery)
                ..sort((a, b) => distance(a).compareTo(distance(b)));
              return ListView(padding: const EdgeInsets.all(16), children: [
                Text(tr('اختر نطاق الخريطة', 'Choose a map area')),
                DropdownButton<String>(
                    isExpanded: true,
                    value: area.id,
                    items: [
                      for (final a in all)
                        DropdownMenuItem(
                            value: a.id,
                            child: Text(areaLabel(a.id, widget.ar)))
                    ],
                    onChanged: (v) => setState(() {
                          areaId = v;
                          selected = null;
                        })),
                Text(inArea
                    ? tr('المسافات من الموقع المختار بخط مستقيم.',
                        'Straight-line distances from the selected location.')
                    : tr(
                        'موقعك خارج هذا النطاق. المسافات تخص المساجد الظاهرة فقط.',
                        'Your location is outside this area. Distances cover displayed mosques only.')),
                const SizedBox(height: 8),
                TextField(
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: tr('ابحث باسم المسجد', 'Search mosque name'),
                    border: const OutlineInputBorder(),
                    suffixIcon: mosqueQuery.isEmpty
                        ? null
                        : IconButton(
                            tooltip: tr('مسح البحث', 'Clear search'),
                            onPressed: () => setState(() {
                              mosqueQuery = '';
                              selected = null;
                            }),
                            icon: const Icon(Icons.clear)),
                  ),
                  onChanged: (value) => setState(() {
                    mosqueQuery = value;
                    selected = null;
                  }),
                ),
                const SizedBox(height: 6),
                Text('${mosques.length} ${tr('مسجد في النطاق المحدد', 'mosques in selected area')}'),
                const SizedBox(height: 12),
                AspectRatio(
                    aspectRatio: 1,
                    child: ClipRect(
                        child: InteractiveViewer(
                      minScale: 1,
                      maxScale: 5,
                      child: CustomPaint(
                          painter: AreaPainter(area, mosques, selected),
                          child: const SizedBox.expand()),
                    ))),
                Text(
                    area.id == 'imported'
                        ? tr('ملف محلي من المستخدم', 'User-provided local file')
                        : '© OpenStreetMap contributors · ODbL',
                    style: Theme.of(context).textTheme.bodySmall),
                Text(tr(
                    'تغطية محدودة محفوظة محليًا. اضغط مسجدًا في القائمة لتمييزه.',
                    'Limited offline coverage. Select a mosque in the list to highlight it.')),
                if (mosques.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(tr('مفيش مسجد بالاسم ده في بيانات النطاق الحالي.',
                        'No mosque matches this name in the current area data.')),
                  ),
                for (int i = 0; i < mosques.length; i++)
                  ListTile(
                      selected: selected == i,
                      leading: const Icon(Icons.place_outlined),
                      title: Text((mosques[i]['name'] as String).isEmpty
                          ? tr('مسجد دون اسم في المصدر',
                              'Unnamed mosque in source')
                          : mosques[i]['name']),
                      subtitle: Text(distance(mosques[i]).toStringAsFixed(2) +
                          tr(' كم', ' km')),
                      onTap: () => setState(() => selected = i)),
              ]);
            }),
      );
}

String areaLabel(String id, bool ar) {
  const labels = {
    'cairo': ['القاهرة', 'Cairo'],
    'alex': ['الإسكندرية', 'Alexandria'],
    'giza': ['الجيزة', 'Giza'],
    'luxor': ['الأقصر', 'Luxor'],
    'makkah': ['مكة', 'Makkah'],
    'riyadh': ['الرياض', 'Riyadh'],
    'dubai': ['دبي', 'Dubai'],
    'istanbul': ['إسطنبول', 'Istanbul'],
    'london': ['لندن', 'London'],
    'newyork': ['نيويورك', 'New York'],
    'imported': ['الملف المستورد', 'Imported file'],
  };
  return (labels[id] ?? [id, id])[ar ? 0 : 1];
}

// Accept a regional GeoJSON FeatureCollection of mosque Points.
Map<String, dynamic> parseMosqueGeoJson(dynamic input) {
  if (input is! Map ||
      input['type'] != 'FeatureCollection' ||
      input['features'] is! List) {
    throw const FormatException();
  }
  final mosques = <Map<String, dynamic>>[];
  double west = 180, east = -180, south = 90, north = -90;
  for (final feature in input['features'] as List) {
    if (feature is! Map || feature['geometry'] is! Map) continue;
    final geometry = feature['geometry'] as Map;
    if (geometry['type'] != 'Point' || geometry['coordinates'] is! List) {
      continue;
    }
    final coords = geometry['coordinates'] as List;
    if (coords.length < 2 || coords[0] is! num || coords[1] is! num) continue;
    final lon = (coords[0] as num).toDouble(),
        lat = (coords[1] as num).toDouble();
    if (!lon.isFinite || !lat.isFinite || lon.abs() > 180 || lat.abs() > 90) {
      continue;
    }
    final props =
        feature['properties'] is Map ? feature['properties'] as Map : {};
    if (props['type'] != 'mosque' &&
        props['building'] != 'mosque' &&
        props['place_of_worship'] != 'mosque' &&
        !(props['amenity'] == 'place_of_worship' &&
            props['religion'] == 'muslim')) {
      continue;
    }
    mosques.add({
      'name': props['name'] is String ? props['name'] : '',
      'point': [lon, lat]
    });
    west = math.min(west, lon);
    east = math.max(east, lon);
    south = math.min(south, lat);
    north = math.max(north, lat);
    if (mosques.length >= 20000) throw const FormatException();
  }
  if (mosques.isEmpty) throw const FormatException();
  const pad = 0.002;
  return {
    'id': 'imported',
    'bounds': [
      math.max(-180.0, west - pad),
      math.max(-90.0, south - pad),
      math.min(180.0, east + pad),
      math.min(90.0, north + pad)
    ],
    'mosques': mosques,
    'roads': []
  };
}

class AreaPainter extends CustomPainter {
  final MapArea area;
  final List<Map<String, dynamic>> mosques;
  final int? selected;
  AreaPainter(this.area, this.mosques, this.selected);
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
        Offset.zero & size, Paint()..color = const Color(0xffe8eee5));
    final road = Paint()
      ..color = const Color(0xffb6c4b6)
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;
    for (final line in area.roads) {
      if (line.isEmpty) continue;
      final p = Path()
        ..moveTo(area.project(line.first, size).dx,
            area.project(line.first, size).dy);
      for (final point in line.skip(1)) {
        final o = area.project(point, size);
        p.lineTo(o.dx, o.dy);
      }
      canvas.drawPath(p, road);
    }
    for (int i = 0; i < mosques.length; i++) {
      canvas.drawCircle(
          area.project(mosques[i]['point'] as List, size),
          selected == i ? 8 : 4,
          Paint()
            ..color = selected == i
                ? const Color(0xffb18024)
                : const Color(0xff146349));
    }
  }

  @override
  bool shouldRepaint(covariant AreaPainter old) =>
      old.area != area || old.selected != selected;
}
