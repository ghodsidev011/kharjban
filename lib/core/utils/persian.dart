import 'package:flutter/services.dart';

/// ابزارهای عدد، مبلغ و متن فارسی.
class Fa {
  Fa._();

  static const String _thousands = '٬';

  /// تبدیل هر عدد یا رشته به رقم‌های فارسی.
  static String digits(Object value) {
    final s = value.toString();
    final buffer = StringBuffer();
    for (final rune in s.runes) {
      if (rune >= 48 && rune <= 57) {
        buffer.writeCharCode(0x06F0 + rune - 48);
      } else {
        buffer.writeCharCode(rune);
      }
    }
    return buffer.toString();
  }

  /// تبدیل رقم‌های فارسی/عربی به لاتین.
  static String toLatinDigits(String value) {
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

  /// جداکردن سه‌رقمی با ممیز هزارگان فارسی. خروجی با رقم فارسی.
  static String number(int value) {
    final negative = value < 0;
    final raw = value.abs().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < raw.length; i++) {
      if (i > 0 && (raw.length - i) % 3 == 0) buffer.write(_thousands);
      buffer.write(raw[i]);
    }
    final out = digits(buffer.toString());
    return negative ? '−$out' : out;
  }

  static String toman(int value, {bool unit = true}) =>
      '${number(value)}${unit ? ' تومان' : ''}';

  /// مقدار عددی (مثلاً گرم طلا یا تعداد دلار) با حداکثر سه رقم اعشار و ارقام فارسی.
  static String quantity(double value) {
    final rounded = (value * 1000).round() / 1000;
    if (rounded == rounded.roundToDouble()) return number(rounded.round());
    final text = rounded.toStringAsFixed(3).replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
    final parts = text.split('.');
    return '${number(int.parse(parts[0]))}٫${digits(parts[1])}';
  }

  /// تجزیهٔ عدد اعشاری با ارقام فارسی/لاتین (مثلاً «۲٫۵» → 2.5). نامعتبر → null.
  static double? parseQuantity(String input) {
    var text = toLatinDigits(input).trim().replaceAll('٫', '.').replaceAll('٬', '').replaceAll(',', '').replaceAll(' ', '');
    if (text.isEmpty) return null;
    final value = double.tryParse(text);
    if (value == null || value.isNaN || value.isInfinite) return null;
    return value;
  }

  /// مبلغ فشرده برای نمودارها: ۱٫۲ میلیون، ۸۵۰ هزار.
  static String compact(num value) {
    final abs = value.abs();
    final sign = value < 0 ? '−' : '';
    if (abs >= 1000000000) {
      return '$sign${_oneDecimal(abs / 1000000000)} میلیارد';
    }
    if (abs >= 1000000) {
      return '$sign${_oneDecimal(abs / 1000000)} میلیون';
    }
    if (abs >= 1000) {
      return '$sign${digits((abs / 1000).round())} هزار';
    }
    return '$sign${digits(abs.round())}';
  }

  static String _oneDecimal(num v) {
    final rounded = (v * 10).round() / 10;
    final s = rounded == rounded.roundToDouble()
        ? rounded.round().toString()
        : rounded.toStringAsFixed(1);
    return digits(s.replaceAll('.', '٫'));
  }

  static String percent(num value) {
    final rounded = value.round();
    return '${digits(rounded)}٪';
  }

  /// مبلغ واردشده توسط کاربر را به عدد صحیح تبدیل می‌کند. در صورت نامعتبر بودن null.
  static int? parseAmount(String input) {
    final cleaned = toLatinDigits(input)
        .replaceAll('٬', '')
        .replaceAll(',', '')
        .replaceAll('،', '')
        .replaceAll(' ', '')
        .replaceAll('تومان', '')
        .trim();
    if (cleaned.isEmpty) return null;
    if (!RegExp(r'^-?\d+$').hasMatch(cleaned)) return null;
    return int.tryParse(cleaned);
  }

  /// یکسان‌سازی حروف عربی/فارسی و فاصله‌ها برای جستجو.
  static String normalizeText(String input) {
    return toLatinDigits(input)
        .replaceAll('ي', 'ی')
        .replaceAll('ك', 'ک')
        .replaceAll('ۀ', 'ه')
        .replaceAll('ة', 'ه')
        .replaceAll('\u200c', ' ')
        .replaceAll(RegExp(r'[\u064B-\u065F\u0670]'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim()
        .toLowerCase();
  }

  /// برچسب‌ها را از رشتهٔ جداشده با ویرگول استخراج می‌کند.
  static List<String> parseTags(String input) {
    final result = <String>[];
    for (final raw in input.split(RegExp(r'[,،\n]'))) {
      final t = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
      if (t.isNotEmpty && !result.contains(t)) result.add(t);
    }
    return result;
  }
}

/// فرمت‌کنندهٔ ورودی مبلغ: رقم‌های فارسی را می‌پذیرد و با ممیز سه‌رقمی نمایش می‌دهد.
class AmountInputFormatter extends TextInputFormatter {
  const AmountInputFormatter({this.maxDigits = 12});

  final int maxDigits;

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final latin = Fa.toLatinDigits(newValue.text);
    var digitsOnly = latin.replaceAll(RegExp(r'[^0-9]'), '');
    while (digitsOnly.length > 1 && digitsOnly.startsWith('0')) {
      digitsOnly = digitsOnly.substring(1);
    }
    if (digitsOnly.length > maxDigits) digitsOnly = digitsOnly.substring(0, maxDigits);
    if (digitsOnly.isEmpty) {
      return const TextEditingValue(text: '', selection: TextSelection.collapsed(offset: 0));
    }
    final formatted = _group(digitsOnly);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }

  static String _group(String digits) {
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }
}
