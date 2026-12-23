import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:kharjban/data/finance_repository.dart';
import 'package:kharjban/services/api_client.dart';
import 'package:kharjban/state/app_state.dart';

/// سرور آزمایشی درون‌حافظه‌ای با همان قرارداد API آنلاین.
class MemoryBackend implements ApiBackend {
  MemoryBackend() {
    _data = {
      for (final t in FinanceRepository.dataTables) t: <Map<String, dynamic>>[],
      'settings': <String, dynamic>{},
    };
  }

  /// گوشی دوم: همان داده‌هایی که روی سرور ذخیره شده است را می‌خواند.
  MemoryBackend.fromRaw(Map<String, dynamic> raw) {
    _data = _clone(raw);
  }

  late Map<String, dynamic> _data;
  bool loggedIn = true;
  UserInfo? user = const UserInfo(id: 1, phone: '09120000000', name: 'کاربر');
  String testCode = '123456';
  String? lastOtpPhone;
  bool failPush = false;
  int pushCount = 0;
  int _version = 0;
  String? _updatedAt;
  int conflictCount = 0;
  final List<Map<String, dynamic>> _backups = [];

  Map<String, dynamic> _clone(Map<String, dynamic> m) =>
      Map<String, dynamic>.from(jsonDecode(jsonEncode(m)) as Map);

  Map<String, dynamic> get rawData => _data;

  @override
  Future<OtpRequestResult> requestOtp(String phone) async {
    lastOtpPhone = phone;
    return OtpRequestResult(
      phone: phone,
      resendIn: 60,
      expiresIn: 120,
      smsConfigured: false,
      testMode: true,
      devCode: testCode,
    );
  }

  @override
  Future<UserInfo> verifyOtp(String phone, String code) async {
    if (code != testCode) {
      throw const ApiException('کد اشتباه است.', status: 400);
    }
    loggedIn = true;
    user = UserInfo(id: 1, phone: phone);
    return user!;
  }

  @override
  Future<UserInfo?> me() async => loggedIn ? user : null;

  @override
  Future<UserInfo> updateName(String name) async {
    final clean = name.trim();
    final current = user;
    user = UserInfo(id: current?.id ?? 1, phone: current?.phone ?? '', name: clean.isEmpty ? 'کاربر' : clean);
    return user!;
  }

  @override
  Future<void> logout() async {
    loggedIn = false;
  }

  @override
  Future<void> clearSession() async {
    loggedIn = false;
  }

  @override
  Future<Map<String, dynamic>> fetchData() async {
    return {..._clone(_data), 'updated_at': _updatedAt};
  }

  @override
  Future<String?> pushData(Map<String, dynamic> collections, Map<String, String> settings, {String? baseUpdatedAt}) async {
    if (failPush) {
      throw const ApiException('ارتباط با سرور برقرار نشد.');
    }
    if (baseUpdatedAt != _updatedAt) {
      conflictCount++;
      throw const ApiException('داده‌ها روی دستگاه دیگری تغییر کرده‌اند. صفحه تازه شد؛ دوباره تلاش کنید.', status: 409);
    }
    pushCount++;
    _data = {
      for (final t in FinanceRepository.dataTables) t: collections[t] ?? <Map<String, dynamic>>[],
      'settings': settings,
    };
    _data = _clone(_data);
    _version++;
    _updatedAt = '2026-12-23T00:00:00.${_version.toString().padLeft(3, '0')}Z';
    return _updatedAt;
  }

  @override
  Future<BackupInfo> createBackup() async {
    final backup = <String, dynamic>{
      'format': FinanceRepository.backupFormat,
      'schema_version': FinanceRepository.schemaVersion,
      'exported_at': DateTime.now().toIso8601String(),
      ..._clone(_data),
    };
    final jsonText = jsonEncode(backup);
    final id = _backups.length + 1;
    _backups.add({
      'id': id,
      'created_at': DateTime.now().toIso8601String(),
      'size': jsonText.length,
      'transactions': (_data['transactions'] as List).length,
      'data': jsonText,
    });
    return BackupInfo.fromMap(Map<String, dynamic>.from(_backups.last)..remove('data'));
  }

  @override
  Future<List<BackupInfo>> listBackups() async => [
        for (final b in _backups.reversed) BackupInfo.fromMap(Map<String, dynamic>.from(b)..remove('data')),
      ];

  @override
  Future<Map<String, dynamic>> getBackupJson(int id) async {
    final row = _backups.firstWhere((b) => b['id'] == id);
    return Map<String, dynamic>.from(jsonDecode(row['data'] as String) as Map);
  }

  @override
  Future<int> restoreBackup(int id) async {
    final backup = await getBackupJson(id);
    return restoreBackupJson(backup);
  }

  @override
  Future<int> restoreBackupJson(Map<String, dynamic> backup) async {
    if (backup['format'] != FinanceRepository.backupFormat) {
      throw const ApiException('این فایل، پشتیبان معتبر خرج‌بان نیست.', status: 400);
    }
    pushCount++;
    _data = {
      for (final t in FinanceRepository.dataTables) t: backup[t] ?? <Map<String, dynamic>>[],
      'settings': backup['settings'] ?? <String, dynamic>{},
    };
    _data = _clone(_data);
    return (_data['transactions'] as List).length;
  }
}

/// محیط آزمایشی: سرور درون‌حافظه‌ای، بدون هیچ پایگاه دادهٔ محلی.
class TestEnv {
  TestEnv._(this.backend, this.repository, this.state);

  final MemoryBackend backend;
  final FinanceRepository repository;
  final AppState state;

  static Future<TestEnv> create({bool loggedIn = true}) async {
    final backend = MemoryBackend()..loggedIn = loggedIn;
    final repository = FinanceRepository(backend);
    final state = AppState(repository: repository, notificationsEnabled: false);
    await state.init();
    return TestEnv._(backend, repository, state);
  }

  Future<void> dispose() async {}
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
