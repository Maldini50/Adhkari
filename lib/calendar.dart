// Tabular civil Hijri calendar. Observed dates may differ by a day.
class HijriDate {
  final int year, month, day;
  const HijriDate(this.year, this.month, this.day);
  static const epoch = 1948440;

  static int gregorianJdn(DateTime date) {
    final a = (14 - date.month) ~/ 12;
    final y = date.year + 4800 - a;
    final m = date.month + 12 * a - 3;
    return date.day +
        (153 * m + 2) ~/ 5 +
        365 * y +
        y ~/ 4 -
        y ~/ 100 +
        y ~/ 400 -
        32045;
  }

  static int monthLength(int y, int m) =>
      m == 12 ? ((11 * y + 14) % 30 < 11 ? 30 : 29) : (m.isOdd ? 30 : 29);

  static int startOfYear(int y) => epoch + 354 * (y - 1) + (3 + 11 * y) ~/ 30;

  static HijriDate fromGregorian(DateTime date, {int adjustment = 0}) {
    final jdn =
        gregorianJdn(DateTime(date.year, date.month, date.day + adjustment));
    if (jdn < epoch) throw ArgumentError('Date precedes the Hijri epoch');
    var y = (30 * (jdn - epoch) + 10646) ~/ 10631;
    while (startOfYear(y + 1) <= jdn) {
      y++;
    }
    while (startOfYear(y) > jdn) {
      y--;
    }
    var remainder = jdn - startOfYear(y);
    var m = 1;
    while (m < 12 && remainder >= monthLength(y, m)) {
      remainder -= monthLength(y, m);
      m++;
    }
    return HijriDate(y, m, remainder + 1);
  }
}

const hijriMonthsAr = [
  'محرم',
  'صفر',
  'ربيع الأول',
  'ربيع الآخر',
  'جمادى الأولى',
  'جمادى الآخرة',
  'رجب',
  'شعبان',
  'رمضان',
  'شوال',
  'ذو القعدة',
  'ذو الحجة'
];
const hijriMonthsEn = [
  'Muharram',
  'Safar',
  'Rabi I',
  'Rabi II',
  'Jumada I',
  'Jumada II',
  'Rajab',
  'Shaban',
  'Ramadan',
  'Shawwal',
  'Dhu al-Qidah',
  'Dhu al-Hijjah'
];

class ZakatEstimate {
  final double wealth, deductions, goldPrice;
  final bool lunarYear;
  const ZakatEstimate(
      this.wealth, this.deductions, this.goldPrice, this.lunarYear);
  double get net => (wealth - deductions).clamp(0, double.infinity).toDouble();
  double get threshold => 85 * goldPrice;
  bool get due => lunarYear && goldPrice > 0 && net >= threshold;
  double get amount => due ? net * 0.025 : 0;
}
