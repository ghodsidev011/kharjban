/// تبدیل تاریخ میلادی و شمسی (الگوریتم جلالی) و قالب‌بندی فارسی.
library;

class JalaliDate {
  const JalaliDate(this.year, this.month, this.day);

  final int year;
  final int month;
  final int day;

  static const List<String> monthNames = [
    'فروردین',
    'اردیبهشت',
    'خرداد',
    'تیر',
    'مرداد',
    'شهریور',
    'مهر',
    'آبان',
    'آذر',
    'دی',
    'بهمن',
    'اسفند',
  ];

  static const List<String> monthShortNames = [
    'فرو',
    'ارد',
    'خرد',
    'تیر',
    'مرد',
    'شهر',
    'مهر',
    'آبا',
    'آذر',
    'دی',
    'بهم',
    'اسف',
  ];

  factory JalaliDate.fromDateTime(DateTime date) {
    final j = _d2j(_g2d(date.year, date.month, date.day));
    return JalaliDate(j.$1, j.$2, j.$3);
  }

  factory JalaliDate.today() => JalaliDate.fromDateTime(DateTime.now());

  DateTime toDateTime({int hour = 0, int minute = 0}) {
    final g = _d2g(_j2d(year, month, day));
    return DateTime(g.$1, g.$2, g.$3, hour, minute);
  }

  bool get isValid => month >= 1 && month <= 12 && day >= 1 && day <= daysInMonth;

  int get daysInMonth {
    if (month <= 6) return 31;
    if (month <= 11) return 30;
    return isLeapYear(year) ? 30 : 29;
  }

  static bool isLeapYear(int jy) => _jalCal(jy).$1 == 0;

  JalaliDate addMonths(int delta) {
    final total = year * 12 + (month - 1) + delta;
    final ny = total ~/ 12;
    final nm = total % 12 + 1;
    final nd = day > _daysInJalaliMonth(ny, nm) ? _daysInJalaliMonth(ny, nm) : day;
    return JalaliDate(ny, nm, nd);
  }

  JalaliDate addDays(int delta) =>
      JalaliDate.fromDateTime(toDateTime().add(Duration(days: delta)));

  String get monthName => monthNames[month - 1];
  String get monthShortName => monthShortNames[month - 1];

  /// فاصلهٔ این ماه تا ماه [other] بر حسب ماه (مثبت یعنی بعدتر).
  int monthsUntil(JalaliDate other) =>
      (other.year * 12 + other.month) - (year * 12 + month);

  @override
  String toString() => '$year-$month-$day';

  @override
  bool operator ==(Object other) =>
      other is JalaliDate && other.year == year && other.month == month && other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);
}

int _daysInJalaliMonth(int jy, int jm) {
  if (jm <= 6) return 31;
  if (jm <= 11) return 30;
  return JalaliDate.isLeapYear(jy) ? 30 : 29;
}

int _div(int a, int b) => (a / b).truncate();
int _mod(int a, int b) => a - _div(a, b) * b;

const List<int> _breaks = [
  -61, 9, 38, 199, 426, 686, 756, 818, 1111, 1181, 1210, //
  1635, 2060, 2097, 2192, 2262, 2324, 2394, 2456, 3178,
];

/// خروجی: (leap, gy, march)
(int, int, int) _jalCal(int jy) {
  final gy = jy + 621;
  var leapJ = -14;
  var jp = _breaks[0];
  var jump = 0;
  if (jy < jp || jy >= _breaks.last) {
    throw ArgumentError('سال شمسی نامعتبر: $jy');
  }
  for (var i = 1; i < _breaks.length; i++) {
    final jm = _breaks[i];
    jump = jm - jp;
    if (jy < jm) break;
    leapJ = leapJ + _div(jump, 33) * 8 + _div(_mod(jump, 33), 4);
    jp = jm;
  }
  final n = jy - jp;
  leapJ = leapJ + _div(n, 33) * 8 + _div(_mod(n, 33) + 3, 4);
  if (_mod(jump, 33) == 4 && jump - n == 4) leapJ += 1;
  final leapG = _div(gy, 4) - _div((_div(gy, 100) + 1) * 3, 4) - 150;
  final march = 20 + leapJ - leapG;
  var leap = _mod(_mod(n + 1, 33) - 1, 4);
  if (leap == -1) leap = 4;
  return (leap, gy, march);
}

int _g2d(int gy, int gm, int gd) {
  var d = _div((gy + _div(gm - 8, 6) + 100100) * 1461, 4) +
      _div(153 * _mod(gm + 9, 12) + 2, 5) +
      gd -
      34840408;
  d = d - _div(_div(gy + 100100 + _div(gm - 8, 6), 100) * 3, 4) + 752;
  return d;
}

(int, int, int) _d2g(int jdn) {
  var j = 4 * jdn + 139361631;
  j = j + _div(_div(4 * jdn + 183187720, 146097) * 3, 4) * 4 - 3908;
  final i = _div(_mod(j, 1461), 4) * 5 + 308;
  final gd = _div(_mod(i, 153), 5) + 1;
  final gm = _mod(_div(i, 153), 12) + 1;
  final gy = _div(j, 1461) - 100100 + _div(8 - gm, 6);
  return (gy, gm, gd);
}

int _j2d(int jy, int jm, int jd) {
  final r = _jalCal(jy);
  return _g2d(r.$2, 3, r.$3) + (jm - 1) * 31 - _div(jm, 7) * (jm - 7) + jd - 1;
}

(int, int, int) _d2j(int jdn) {
  final gy = _d2g(jdn).$1;
  var jy = gy - 621;
  final r = _jalCal(jy);
  final jdn1f = _g2d(gy, 3, r.$3);
  var k = jdn - jdn1f;
  if (k >= 0) {
    if (k <= 185) {
      return (jy, 1 + _div(k, 31), _mod(k, 31) + 1);
    }
    k -= 186;
  } else {
    jy -= 1;
    k += 179;
    if (r.$1 == 1) k += 1;
  }
  return (jy, 7 + _div(k, 30), _mod(k, 30) + 1);
}

// ---------------------------------------------------------------------------
// کمک‌تابع‌های تاریخ
// ---------------------------------------------------------------------------

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

String isoFromDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime dateFromIso(String? s) {
  if (s == null || s.isEmpty) return dateOnly(DateTime.now());
  final parts = s.split('-');
  if (parts.length < 3) return dateOnly(DateTime.now());
  return DateTime(int.parse(parts[0]), int.parse(parts[1]), int.parse(parts[2]));
}

DateTime? tryDateFromIso(String? s) {
  if (s == null || s.isEmpty) return null;
  try {
    return dateFromIso(s);
  } catch (_) {
    return null;
  }
}

const List<String> _weekdayNames = [
  'دوشنبه',
  'سه‌شنبه',
  'چهارشنبه',
  'پنجشنبه',
  'جمعه',
  'شنبه',
  'یکشنبه',
];

/// نام روز هفته؛ [short] نسخهٔ کوتاه یک‌حرفی برای سرستون تقویم.
String weekdayName(DateTime d, {bool short = false}) {
  final name = _weekdayNames[d.weekday - 1];
  if (!short) return name;
  switch (d.weekday) {
    case DateTime.saturday:
      return 'ش';
    case DateTime.sunday:
      return 'ی';
    case DateTime.monday:
      return 'د';
    case DateTime.tuesday:
      return 'س';
    case DateTime.wednesday:
      return 'چ';
    case DateTime.thursday:
      return 'پ';
    default:
      return 'ج';
  }
}

final List<String> _faDigits = '۰۱۲۳۴۵۶۷۸۹'.split('');

String faDigits(String value) {
  final buffer = StringBuffer();
  for (final rune in value.runes) {
    if (rune >= 48 && rune <= 57) {
      buffer.write(_faDigits[rune - 48]);
    } else {
      buffer.writeCharCode(rune);
    }
  }
  return buffer.toString();
}

String normalizeDigits(String value) {
  final buffer = StringBuffer();
  for (final rune in value.runes) {
    if (rune >= 0x06F0 && rune <= 0x06F9) {
      buffer.writeCharCode(0x30 + rune - 0x06F0);
    } else if (rune >= 0x0660 && rune <= 0x0669) {
      buffer.writeCharCode(0x30 + rune - 0x0660);
    } else {
      buffer.writeCharCode(rune);
    }
  }
  return buffer.toString();
}

String _two(int v) => faDigits(v.toString().padLeft(2, '0'));

/// مثال: ۲۸ آذر ۱۴۰۵
String faDate(DateTime d, {bool year = true, bool weekday = false}) {
  final j = JalaliDate.fromDateTime(d);
  final base = '${faDigits(j.day.toString())} ${j.monthName}${year ? ' ${faDigits(j.year.toString())}' : ''}';
  return weekday ? '${weekdayName(d)}، $base' : base;
}

/// مثال: ۱۴۰۵/۰۹/۲۸
String faDateNumeric(DateTime d, {bool year = true}) {
  final j = JalaliDate.fromDateTime(d);
  if (!year) return '${_two(j.month)}/${_two(j.day)}';
  return '${faDigits(j.year.toString())}/${_two(j.month)}/${_two(j.day)}';
}

/// مثال: آذر ۱۴۰۵
String faMonthYear(int jy, int jm) => '${JalaliDate.monthNames[jm - 1]} ${faDigits(jy.toString())}';

/// برچسب نسبی تاریخ: امروز، دیروز، یا تاریخ شمسی.
String relativeDateLabel(DateTime d, {DateTime? now}) {
  final today = dateOnly(now ?? DateTime.now());
  final target = dateOnly(d);
  final diff = today.difference(target).inDays;
  if (diff == 0) return 'امروز';
  if (diff == 1) return 'دیروز';
  if (diff == -1) return 'فردا';
  return faDate(target, weekday: false);
}
