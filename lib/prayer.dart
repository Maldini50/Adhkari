import 'package:adhan/adhan.dart';
import 'package:timezone/timezone.dart' as tz;

class City {
  final String ar, en, zone;
  final double lat, lon;
  const City(this.ar, this.en, this.lat, this.lon, this.zone);
}

const cities = [
  City('القاهرة', 'Cairo', 30.0444, 31.2357, 'Africa/Cairo'),
  City('الإسكندرية', 'Alexandria', 31.2001, 29.9187, 'Africa/Cairo'),
  City('الجيزة', 'Giza', 30.0131, 31.2089, 'Africa/Cairo'),
  City('طنطا', 'Tanta', 30.7865, 31.0004, 'Africa/Cairo'),
  City('المنصورة', 'Mansoura', 31.0409, 31.3785, 'Africa/Cairo'),
  City('بورسعيد', 'Port Said', 31.2653, 32.3019, 'Africa/Cairo'),
  City('الإسماعيلية', 'Ismailia', 30.5965, 32.2715, 'Africa/Cairo'),
  City('السويس', 'Suez', 29.9668, 32.5498, 'Africa/Cairo'),
  City('الفيوم', 'Faiyum', 29.3084, 30.8428, 'Africa/Cairo'),
  City('المنيا', 'Minya', 28.1099, 30.7503, 'Africa/Cairo'),
  City('سوهاج', 'Sohag', 26.5569, 31.6948, 'Africa/Cairo'),
  City('أسوان', 'Aswan', 24.0889, 32.8998, 'Africa/Cairo'),
  City('الغردقة', 'Hurghada', 27.2579, 33.8116, 'Africa/Cairo'),
  City('شرم الشيخ', 'Sharm El Sheikh', 27.9158, 34.3299, 'Africa/Cairo'),
  City('الأقصر', 'Luxor', 25.6872, 32.6396, 'Africa/Cairo'),
  City('مكة', 'Makkah', 21.4225, 39.8262, 'Asia/Riyadh'),
  City('الرياض', 'Riyadh', 24.7136, 46.6753, 'Asia/Riyadh'),
  City('دبي', 'Dubai', 25.2048, 55.2708, 'Asia/Dubai'),
  City('إسطنبول', 'Istanbul', 41.0082, 28.9784, 'Europe/Istanbul'),
  City('لندن', 'London', 51.5074, -0.1278, 'Europe/London'),
  City('نيويورك', 'New York', 40.7128, -74.0060, 'America/New_York'),
];

List<int> searchCityIndices(String query) {
  final q = query.trim().toLowerCase();
  return [
    for (int i = 0; i < cities.length; i++)
      if (cities[i].ar.toLowerCase().contains(q) ||
          cities[i].en.toLowerCase().contains(q))
        i,
  ];
}

enum Salat { fajr, dhuhr, asr, maghrib, isha }

const salatAr = ['الفجر', 'الظهر', 'العصر', 'المغرب', 'العشاء'];
const salatEn = ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'];

String calculationMethodName(CalculationMethod method, bool ar) =>
    (switch (method) {
      CalculationMethod.egyptian => [
          'الهيئة المصرية العامة للمساحة',
          'Egyptian General Authority of Survey'
        ],
      CalculationMethod.muslim_world_league => [
          'رابطة العالم الإسلامي',
          'Muslim World League'
        ],
      CalculationMethod.karachi => [
          'جامعة العلوم الإسلامية بكراتشي',
          'University of Karachi'
        ],
      CalculationMethod.umm_al_qura => ['جامعة أم القرى', 'Umm al-Qura'],
      CalculationMethod.dubai => ['دبي', 'Dubai'],
      CalculationMethod.moon_sighting_committee => [
          'لجنة رؤية الهلال',
          'Moon Sighting Committee'
        ],
      CalculationMethod.north_america => ['أمريكا الشمالية', 'North America'],
      CalculationMethod.kuwait => ['الكويت', 'Kuwait'],
      CalculationMethod.qatar => ['قطر', 'Qatar'],
      CalculationMethod.singapore => ['سنغافورة', 'Singapore'],
      CalculationMethod.turkey => ['تركيا', 'Turkey'],
      CalculationMethod.tehran => ['طهران', 'Tehran'],
      CalculationMethod.other => ['أخرى', 'Other'],
    })[ar ? 0 : 1];

class PrayerEngine {
  Map<Salat, tz.TZDateTime> calculate(
    DateTime day,
    City city,
    CalculationMethod method,
    Madhab madhab,
    Map<Salat, int> offsets,
  ) {
    final location = tz.getLocation(city.zone);
    final noon = tz.TZDateTime(location, day.year, day.month, day.day, 12);
    final params = method.getParameters()..madhab = madhab;
    final times = PrayerTimes(
      Coordinates(city.lat, city.lon),
      DateComponents(day.year, day.month, day.day),
      params,
      utcOffset: noon.timeZoneOffset,
    );
    final values = [
      times.fajr,
      times.dhuhr,
      times.asr,
      times.maghrib,
      times.isha,
    ];
    // adhan returns wall-clock times with the supplied offset applied.
    return {
      for (final p in Salat.values)
        p: tz.TZDateTime(
          location,
          values[p.index].year,
          values[p.index].month,
          values[p.index].day,
          values[p.index].hour,
          values[p.index].minute,
        ).add(Duration(minutes: offsets[p] ?? 0)),
    };
  }
}
