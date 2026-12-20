import 'dart:convert';
import 'dart:io';

import 'package:csv/csv.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/utils/jalali.dart';
import '../core/utils/validators.dart';
import '../data/finance_repository.dart';
import 'receipt_storage.dart';

/// پشتیبان‌گیری و بازیابی: JSON کامل (داده‌های سرور + عکس رسیدهای همین گوشی) و خروجی CSV.
class BackupService {
  BackupService(this.repository);

  final FinanceRepository repository;
  static const int maxBackupBytes = 50 * 1024 * 1024;

  /// ساخت فایل JSON از داده‌های کاربر روی سرور (به‌همراه عکس رسیدهای ذخیره‌شده روی همین گوشی).
  Future<File> createJsonBackup() async {
    final data = await repository.exportData();
    final receipts = <String, String>{};
    final names = <String>{};
    for (final row in (data['transactions'] as List)) {
      final name = (row as Map)['receipt_file'];
      if (name is String && name.isNotEmpty) names.add(p.basename(name));
    }
    for (final name in names) {
      final bytes = await ReceiptStorage.bytesFor(name);
      if (bytes != null) receipts[name] = base64Encode(bytes);
    }
    data['receipts'] = receipts;

    final temp = await getTemporaryDirectory();
    final now = DateTime.now();
    final stamp = '${now.year}${_two(now.month)}${_two(now.day)}-${_two(now.hour)}${_two(now.minute)}';
    final file = File(p.join(temp.path, 'kharjban-backup-$stamp.json'));
    await file.writeAsString(const JsonEncoder.withIndent('  ').convert(data), flush: true);
    return file;
  }

  Future<File> createCsvExport() async {
    final data = await repository.loadAll();
    final accountNames = {for (final a in data.accounts) a.id: a.name};
    final categoryNames = {for (final c in data.categories) c.id: c.name};
    final rows = <List<dynamic>>[
      [
        'شناسه',
        'نوع',
        'مبلغ (تومان)',
        'تاریخ شمسی',
        'تاریخ میلادی',
        'حساب مبدأ',
        'حساب مقصد',
        'دسته‌بندی',
        'برچسب‌ها',
        'یادداشت',
      ],
    ];
    for (final t in data.txns) {
      rows.add([
        t.id ?? '',
        t.typeLabel,
        t.amount,
        faDateNumeric(t.date),
        isoFromDate(t.date),
        accountNames[t.accountId] ?? '',
        t.toAccountId == null ? '' : (accountNames[t.toAccountId] ?? ''),
        t.categoryId == null ? '' : (categoryNames[t.categoryId] ?? ''),
        t.tags.join('، '),
        t.note ?? '',
      ]);
    }
    final csv = const CsvEncoder(addBom: true, lineDelimiter: '\r\n').convert(rows);
    final temp = await getTemporaryDirectory();
    final now = DateTime.now();
    final stamp = '${now.year}${_two(now.month)}${_two(now.day)}-${_two(now.hour)}${_two(now.minute)}';
    final file = File(p.join(temp.path, 'kharjban-transactions-$stamp.csv'));
    await file.writeAsString(csv, flush: true);
    return file;
  }

  Future<void> shareFile(File file, {required String text}) async {
    await SharePlus.instance.share(ShareParams(files: [XFile(file.path)], text: text, subject: 'خرج‌بان'));
  }

  /// انتخاب فایل پشتیبان توسط کاربر و بازیابی آن روی سرور. در صورت انصراف null برمی‌گرداند.
  Future<int?> pickAndRestore() async {
    final picked = await FilePicker.pickFile(
      dialogTitle: 'انتخاب فایل پشتیبان خرج‌بان',
      type: FileType.custom,
      allowedExtensions: const ['json'],
    );
    if (picked == null) return null;

    final bytes = await picked.readAsBytes();
    if (bytes.length > maxBackupBytes) {
      throw const AppException('حجم فایل پشتیبان بیش از حد مجاز (۵۰ مگابایت) است.');
    }
    dynamic decoded;
    try {
      decoded = jsonDecode(utf8.decode(bytes));
    } catch (_) {
      throw const AppException('فایل انتخاب‌شده یک JSON معتبر نیست.');
    }
    if (decoded is! Map) {
      throw const AppException('ساختار فایل پشتیبان نامعتبر است.');
    }
    final data = Map<String, dynamic>.from(decoded);
    FinanceRepository.validateBackup(data);

    final count = await repository.restoreFromJson(data);

    // بازیابی عکس‌های رسید (در صورت وجود) فقط در حافظهٔ همین گوشی؛ چیزی به سرور فرستاده نمی‌شود.
    final receipts = data['receipts'];
    if (receipts is Map) {
      for (final entry in receipts.entries) {
        final name = p.basename(entry.key.toString());
        if (name.isEmpty) continue;
        try {
          final receiptBytes = base64Decode(entry.value.toString());
          await ReceiptStorage.storeBytes(name, receiptBytes);
        } catch (_) {
          // یک رسید خراب نباید کل بازیابی را متوقف کند.
        }
      }
    }
    await repository.refresh();
    return count;
  }

  static String _two(int v) => v.toString().padLeft(2, '0');
}
