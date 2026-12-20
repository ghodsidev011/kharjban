import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// عکس رسیدها فقط روی گوشی کاربر ذخیره می‌شوند و هرگز به سرور فرستاده نمی‌شوند.
class ReceiptStorage {
  ReceiptStorage._();

  static Directory? _override;

  /// برای تست‌ها: مسیر دلخواه تعیین می‌کند.
  static void overrideDirectory(Directory? dir) => _override = dir;

  static Future<Directory> directory() async {
    if (_override != null) {
      if (!_override!.existsSync()) _override!.createSync(recursive: true);
      return _override!;
    }
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, 'receipts'));
    if (!dir.existsSync()) await dir.create(recursive: true);
    return dir;
  }

  /// فایل رسید را از حافظهٔ گوشی برمی‌گرداند؛ اگر نبود null.
  static Future<File?> fileFor(String? name) async {
    if (name == null || name.isEmpty) return null;
    final base = p.basename(name);
    final dir = await directory();
    final file = File(p.join(dir.path, base));
    return file.existsSync() ? file : null;
  }

  /// کپی عکس انتخاب‌شده در حافظهٔ خود گوشی. هیچ چیزی به سرور فرستاده نمی‌شود.
  static Future<void> storePicked(String sourcePath, String name) async {
    final base = p.basename(name);
    final dir = await directory();
    final target = File(p.join(dir.path, base));
    await File(sourcePath).copy(target.path);
  }

  static Future<String> delete(String name) async {
    final base = p.basename(name);
    final dir = await directory();
    final file = File(p.join(dir.path, base));
    if (file.existsSync()) {
      try {
        await file.delete();
      } catch (_) {}
    }
    return name;
  }

  /// خواندن بایت‌های رسید از حافظهٔ گوشی برای فایل پشتیبان.
  static Future<Uint8List?> bytesFor(String name) async {
    try {
      final file = await fileFor(name);
      if (file == null) return null;
      return await file.readAsBytes();
    } catch (_) {
      return null;
    }
  }

  /// ذخیرهٔ رسید بازیابی‌شده فقط در حافظهٔ گوشی.
  static Future<void> storeBytes(String name, List<int> bytes) async {
    final base = p.basename(name);
    if (base.isEmpty) return;
    final dir = await directory();
    final file = File(p.join(dir.path, base));
    await file.writeAsBytes(bytes, flush: true);
  }
}
