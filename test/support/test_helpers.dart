import 'dart:io';

import 'package:flutter/services.dart';
import 'package:hesabdar/data/app_database.dart';
import 'package:hesabdar/data/finance_repository.dart';
import 'package:hesabdar/state/app_state.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// محیط آزمایشی: پایگاه دادهٔ درون‌حافظه‌ای SQLite با موتور FFI.
class TestEnv {
  TestEnv._(this.db, this.repository, this.state);

  final AppDatabase db;
  final FinanceRepository repository;
  final AppState state;

  static Future<TestEnv> create() async {
    sqfliteFfiInit();
    // نسخهٔ بدون ایزوله در تست‌های ویجت داخل FakeAsync بدون معطلی اجرا می‌شود.
    final db = AppDatabase(factory: databaseFactoryFfiNoIsolate, path: inMemoryDatabasePath);
    final repository = FinanceRepository(db);
    final state = AppState(repository: repository, notificationsEnabled: false);
    await state.init();
    return TestEnv._(db, repository, state);
  }

  Future<void> dispose() => db.close();
}

Future<void>? _fontsLoading;

/// بارگذاری فونت وزیرمتن و فونت آیکون‌های Material برای تست‌های ویجت و اسکرین‌شات.
Future<void> loadAppFonts() => _fontsLoading ??= _loadFonts();

Future<void> _loadFonts() async {
  final text = FontLoader('Vazirmatn');
  for (final weight in const ['Light', 'Regular', 'Medium', 'SemiBold', 'Bold']) {
    text.addFont(rootBundle.load('assets/fonts/Vazirmatn-$weight.ttf'));
  }
  await text.load();

  final iconFile = _findMaterialIconsFont();
  if (iconFile != null) {
    final icons = FontLoader('MaterialIcons');
    final bytes = iconFile.readAsBytesSync();
    icons.addFont(Future<ByteData>.value(ByteData.sublistView(Uint8List.fromList(bytes))));
    await icons.load();
  }
}

File? _findMaterialIconsFont() {
  const relative = 'bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
  final candidates = <String>[];
  final envRoot = Platform.environment['FLUTTER_ROOT'];
  if (envRoot != null && envRoot.isNotEmpty) candidates.add('$envRoot/$relative');

  for (final start in [Platform.resolvedExecutable, Platform.script.toFilePath()]) {
    var dir = File(start).parent;
    for (var i = 0; i < 8; i++) {
      candidates.add('${dir.path}/$relative');
      if (dir.parent.path == dir.path) break;
      dir = dir.parent;
    }
  }
  candidates.add('/tmp/hesabdar-tools/flutter/$relative');
  for (final path in candidates) {
    final file = File(path);
    if (file.existsSync()) return file;
  }
  return null;
}
