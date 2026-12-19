/// خطای قابل نمایش به کاربر (اعتبارسنجی یا قانون کسب‌وکار).
class AppException implements Exception {
  const AppException(this.message);
  final String message;

  @override
  String toString() => message;
}

class Validators {
  Validators._();

  static String? required(String? value, {String field = 'این فیلد'}) {
    if (value == null || value.trim().isEmpty) return '$field را وارد کنید.';
    return null;
  }

  static String? maxLength(String? value, int max, {String field = 'متن'}) {
    if (value != null && value.trim().length > max) {
      return '$field نباید بیشتر از $max نویسه باشد.';
    }
    return null;
  }

  static String? positiveAmount(int? value) {
    if (value == null) return 'مبلغ را وارد کنید.';
    if (value <= 0) return 'مبلغ باید بیشتر از صفر باشد.';
    if (value > 999999999999) return 'مبلغ واردشده بیش از حد بزرگ است.';
    return null;
  }

  static String? pin(String? value) {
    final v = value ?? '';
    if (!RegExp(r'^\d{4,6}$').hasMatch(v)) return 'رمز باید ۴ تا ۶ رقم باشد.';
    return null;
  }
}
