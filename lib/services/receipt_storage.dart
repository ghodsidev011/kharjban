import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// محل نگهداری عکس رسیدها در حافظهٔ داخلی برنامه.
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

  static Future<File?> fileFor(String? name) async {
    if (name == null || name.isEmpty) return null;
    final dir = await directory();
    final file = File(p.join(dir.path, p.basename(name)));
    return file.existsSync() ? file : null;
  }

  static Future<String> delete(String name) async {
    final file = await fileFor(name);
    if (file != null) await file.delete();
    return name;
  }
}
