import 'package:flutter_test/flutter_test.dart';
import 'package:hesabdar/core/utils/jalali.dart';
import 'package:hesabdar/core/utils/persian.dart';
import 'package:hesabdar/core/utils/validators.dart';
import 'package:hesabdar/services/lock_service.dart';

void main() {
  group('تبدیل تاریخ شمسی', () {
    test('نوروزها و تاریخ‌های شناخته‌شده درست تبدیل می‌شوند', () {
      expect(JalaliDate.fromDateTime(DateTime(2024, 3, 20)), const JalaliDate(1403, 1, 1));
      expect(JalaliDate.fromDateTime(DateTime(2025, 3, 21)), const JalaliDate(1404, 1, 1));
      expect(JalaliDate.fromDateTime(DateTime(2026, 3, 21)), const JalaliDate(1405, 1, 1));
      expect(JalaliDate.fromDateTime(DateTime(2024, 3, 19)), const JalaliDate(1402, 12, 29));
      // ۳۰ اسفند ۱۴۰۳ (سال کبیسه) برابر ۲۰ مارس ۲۰۲۵ است.
      expect(JalaliDate.fromDateTime(DateTime(2025, 3, 20)), const JalaliDate(1403, 12, 30));
    });

    test('رفت‌وبرگشت میلادی ↔ شمسی برای ۳۰۰۰ روز پیاپی', () {
      var date = DateTime(2020, 1, 1);
      for (var i = 0; i < 3000; i++) {
        final j = JalaliDate.fromDateTime(date);
        expect(j.isValid, isTrue, reason: 'تاریخ $date نامعتبر شد: $j');
        expect(j.toDateTime(), dateOnly(date), reason: 'برگشت تاریخ $date');
        date = date.add(const Duration(days: 1));
      }
    });

    test('سال‌های کبیسه و طول ماه‌ها', () {
      expect(JalaliDate.isLeapYear(1403), isTrue);
      expect(JalaliDate.isLeapYear(1404), isFalse);
      expect(JalaliDate.isLeapYear(1408), isTrue);
      expect(const JalaliDate(1403, 12, 1).daysInMonth, 30);
      expect(const JalaliDate(1404, 12, 1).daysInMonth, 29);
      expect(const JalaliDate(1405, 6, 1).daysInMonth, 31);
      expect(const JalaliDate(1405, 9, 1).daysInMonth, 30);
      expect(const JalaliDate(1405, 13, 1).isValid, isFalse);
      expect(const JalaliDate(1405, 7, 31).isValid, isFalse);
    });

    test('افزودن ماه و روز', () {
      expect(const JalaliDate(1403, 6, 31).addMonths(1), const JalaliDate(1403, 7, 30));
      expect(const JalaliDate(1403, 12, 30).addMonths(1), const JalaliDate(1404, 1, 30));
      expect(const JalaliDate(1405, 1, 31).addMonths(-1), const JalaliDate(1404, 12, 29));
      expect(const JalaliDate(1405, 12, 29).addMonths(1), const JalaliDate(1406, 1, 29));
      expect(const JalaliDate(1403, 12, 30).addDays(1), const JalaliDate(1404, 1, 1));
      expect(const JalaliDate(1405, 1, 1).addDays(-1), const JalaliDate(1404, 12, 29));
      expect(const JalaliDate(1405, 9, 1).monthsUntil(const JalaliDate(1406, 1, 1)), 4);
    });

    test('قالب‌بندی فارسی تاریخ', () {
      final nowruz = DateTime(2025, 3, 21);
      expect(faDate(nowruz), '۱ فروردین ۱۴۰۴');
      expect(faDate(nowruz, year: false), '۱ فروردین');
      expect(faDateNumeric(nowruz), '۱۴۰۴/۰۱/۰۱');
      expect(faDateNumeric(DateTime(2026, 12, 1), year: false), '۰۹/۱۰');
      expect(faMonthYear(1405, 9), 'آذر ۱۴۰۵');
      expect(relativeDateLabel(DateTime(2025, 3, 21), now: DateTime(2025, 3, 21, 18)), 'امروز');
      expect(relativeDateLabel(DateTime(2025, 3, 20), now: DateTime(2025, 3, 21)), 'دیروز');
      expect(relativeDateLabel(DateTime(2025, 3, 22), now: DateTime(2025, 3, 21)), 'فردا');
      expect(relativeDateLabel(DateTime(2025, 3, 10), now: DateTime(2025, 3, 21)), '۲۰ اسفند ۱۴۰۳');
    });
  });

  group('اعداد و متن فارسی', () {
    test('تبدیل رقم و جداکنندهٔ هزارگان', () {
      expect(Fa.digits('1405-9'), '۱۴۰۵-۹');
      expect(Fa.toLatinDigits('۱۲۳۴۵۶۷۸۹۰'), '1234567890');
      expect(Fa.toLatinDigits('٠١٢٣٤٥٦٧٨٩'), '0123456789');
      expect(Fa.number(0), '۰');
      expect(Fa.number(1250000), '۱٬۲۵۰٬۰۰۰');
      expect(Fa.number(-1500), '−۱٬۵۰۰');
      expect(Fa.toman(50000), '۵۰٬۰۰۰ تومان');
      expect(Fa.toman(50000, unit: false), '۵۰٬۰۰۰');
      expect(Fa.percent(93.6), '۹۴٪');
    });

    test('مبلغ فشرده', () {
      expect(Fa.compact(850), '۸۵۰');
      expect(Fa.compact(850000), '۸۵۰ هزار');
      expect(Fa.compact(2500000), '۲٫۵ میلیون');
      expect(Fa.compact(1200000000), '۱٫۲ میلیارد');
      expect(Fa.compact(-5000000), '−۵ میلیون');
    });

    test('تجزیهٔ مبلغ ورودی', () {
      expect(Fa.parseAmount('۱٬۲۵۰٬۰۰۰'), 1250000);
      expect(Fa.parseAmount('85,000 تومان'), 85000);
      expect(Fa.parseAmount(' 12 500 '), 12500);
      expect(Fa.parseAmount(''), isNull);
      expect(Fa.parseAmount('سلام'), isNull);
      expect(Fa.parseAmount('12.5'), isNull);
    });

    test('یکسان‌سازی متن و برچسب‌ها', () {
      expect(Fa.normalizeText('  كتابِ  علي  '), 'کتاب علی');
      // نیم‌فاصله به فاصله تبدیل می‌شود تا جستجو ساده‌تر باشد.
      expect(Fa.normalizeText('حساب‌دار'), 'حساب دار');
      expect(Fa.parseTags('خرید، خانه, خرید,  سفر '), ['خرید', 'خانه', 'سفر']);
      expect(Fa.parseTags(''), isEmpty);
    });

    test('فرمت‌کنندهٔ ورودی مبلغ', () {
      const formatter = AmountInputFormatter();
      TextEditingValue format(String text) =>
          formatter.formatEditUpdate(TextEditingValue.empty, TextEditingValue(text: text));

      expect(format('۱۲۳۴۵۶۷').text, '1,234,567');
      expect(format('000123').text, '123');
      expect(format('12a3').text, '123');
      expect(format('').text, '');
      expect(format('1234567890123').text, '123,456,789,012');
      final v = format('50000');
      expect(v.selection.baseOffset, v.text.length);
    });
  });

  group('اعتبارسنجی و امنیت', () {
    test('قوانین اعتبارسنجی', () {
      expect(Validators.required(''), isNotNull);
      expect(Validators.required('  '), isNotNull);
      expect(Validators.required('نقد'), isNull);
      expect(Validators.maxLength('abcdef', 5), isNotNull);
      expect(Validators.maxLength('abc', 5), isNull);
      expect(Validators.positiveAmount(null), isNotNull);
      expect(Validators.positiveAmount(0), isNotNull);
      expect(Validators.positiveAmount(1000), isNull);
      expect(Validators.positiveAmount(9999999999999), isNotNull);
      expect(Validators.pin('123'), isNotNull);
      expect(Validators.pin('12345a'), isNotNull);
      expect(Validators.pin('1234'), isNull);
      expect(Validators.pin('123456'), isNull);
      expect(Validators.pin('1234567'), isNotNull);
    });

    test('هش PIN با PBKDF2-HMAC-SHA256', () {
      final salt1 = PinHasher.generateSalt();
      final salt2 = PinHasher.generateSalt();
      expect(salt1, isNot(salt2));
      expect(salt1.length, greaterThanOrEqualTo(20));

      final hash1 = PinHasher.hash('1234', salt1);
      expect(hash1, isNot(contains('1234')));
      expect(PinHasher.hash('1234', salt1), hash1);
      expect(PinHasher.hash('1234', salt2), isNot(hash1));
      expect(PinHasher.verify('1234', salt1, hash1), isTrue);
      expect(PinHasher.verify('4321', salt1, hash1), isFalse);
      expect(PinHasher.verify('1234', salt2, hash1), isFalse);
    });
  });
}
