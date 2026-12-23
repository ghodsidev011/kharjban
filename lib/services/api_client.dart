import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// خطای سرور یا شبکه با پیام فارسی آمادهٔ نمایش.
class ApiException implements Exception {
  const ApiException(this.message, {this.status, this.retryAfter});

  final String message;
  final int? status;
  final int? retryAfter;

  bool get isUnauthorized => status == 401;

  @override
  String toString() => message;
}

class OtpRequestResult {
  const OtpRequestResult({
    required this.phone,
    required this.resendIn,
    required this.expiresIn,
    required this.smsConfigured,
    this.testMode = false,
    this.devCode,
  });

  final String phone;
  final int resendIn;
  final int expiresIn;
  final bool smsConfigured;
  final bool testMode;
  final String? devCode;
}

class UserInfo {
  const UserInfo({
    required this.id,
    required this.phone,
    this.name = '',
    this.createdAt,
    this.isNew = false,
  });

  final int id;
  final String phone;
  final String name;
  final String? createdAt;
  final bool isNew;

  factory UserInfo.fromMap(Map<String, dynamic> m) => UserInfo(
        id: (m['id'] as num?)?.toInt() ?? 0,
        phone: (m['phone'] ?? '').toString(),
        name: (m['name'] ?? '').toString(),
        createdAt: m['created_at']?.toString(),
        isNew: m['is_new'] == true,
      );
}

class BackupInfo {
  const BackupInfo({
    required this.id,
    required this.createdAt,
    required this.size,
    required this.transactions,
  });

  final int id;
  final String createdAt;
  final int size;
  final int transactions;

  factory BackupInfo.fromMap(Map<String, dynamic> m) => BackupInfo(
        id: (m['id'] as num?)?.toInt() ?? 0,
        createdAt: (m['created_at'] ?? '').toString(),
        size: (m['size'] as num?)?.toInt() ?? 0,
        transactions: (m['transactions'] as num?)?.toInt() ?? 0,
      );
}

/// محل نگهداری توکن نشست. توکن فقط یک شناسهٔ ورود است، نه دادهٔ مالی.
abstract class TokenStore {
  Future<String?> read();
  Future<void> write(String token);
  Future<void> clear();
}

class SecureTokenStore implements TokenStore {
  SecureTokenStore([FlutterSecureStorage? storage]) : _storage = storage ?? const FlutterSecureStorage();

  static const _key = 'kharjban_session_token';
  final FlutterSecureStorage _storage;

  @override
  Future<String?> read() async {
    try {
      return await _storage.read(key: _key);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(String token) async {
    try {
      await _storage.write(key: _key, value: token);
    } catch (_) {
      // اگر ذخیرهٔ امن ممکن نبود، کاربر باید در هر بار باز کردن وارد شود.
    }
  }

  @override
  Future<void> clear() async {
    try {
      await _storage.delete(key: _key);
    } catch (_) {}
  }
}

class MemoryTokenStore implements TokenStore {
  MemoryTokenStore([this._token]);
  String? _token;

  @override
  Future<String?> read() async => _token;

  @override
  Future<void> write(String token) async => _token = token;

  @override
  Future<void> clear() async => _token = null;
}

/// قرارداد سرور آنلاین خرج‌بان. برای تست‌ها یک پیاده‌سازی درون‌حافظه‌ای هست.
abstract class ApiBackend {
  Future<OtpRequestResult> requestOtp(String phone);
  Future<UserInfo> verifyOtp(String phone, String code);
  Future<UserInfo?> me();
  Future<UserInfo> updateName(String name);
  Future<void> logout();
  Future<void> clearSession();

  Future<Map<String, dynamic>> fetchData();

  /// نسخهٔ کامل داده‌ها را روی سرور جایگزین می‌کند و زمان به‌روزرسانی تازه را برمی‌گرداند.
  /// [baseUpdatedAt] آخرین زمان به‌روزرسانی‌ای است که این گوشی دیده؛ اگر سرور چیز تازه‌تری داشته باشد، خطای ۴۰۹ برمی‌گردد.
  Future<String?> pushData(Map<String, dynamic> collections, Map<String, String> settings, {String? baseUpdatedAt});

  Future<BackupInfo> createBackup();
  Future<List<BackupInfo>> listBackups();
  Future<Map<String, dynamic>> getBackupJson(int id);
  Future<int> restoreBackup(int id);
  Future<int> restoreBackupJson(Map<String, dynamic> backup);
}

/// کلاینت HTTP سرور ابری خرج‌بان.
class ApiClient implements ApiBackend {
  ApiClient({String? baseUrl, TokenStore? tokenStore})
      : baseUrl = (baseUrl ?? defaultBaseUrl).replaceAll(RegExp(r'/+$'), ''),
        _tokens = tokenStore ?? SecureTokenStore();

  /// آدرس سرور در زمان ساخت APK از `--dart-define=API_BASE_URL=...` خوانده می‌شود.
  static const String defaultBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://kharjban-cloud-95swt9.freebuff.site',
  );

  final String baseUrl;
  final TokenStore _tokens;

  /// یک اتصال مشترک برای همهٔ درخواست‌ها تا هر بار دست‌دادن امن (TLS) تکرار نشود.
  late final HttpClient _http = HttpClient()
    ..connectionTimeout = const Duration(seconds: 12)
    ..idleTimeout = const Duration(seconds: 45);

  Uri _uri(String path, [Map<String, String>? query]) {
    final uri = Uri.parse('$baseUrl$path');
    return query == null || query.isEmpty ? uri : uri.replace(queryParameters: query);
  }

  Future<_RawResponse> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    List<int>? bytes,
    String? contentType,
    bool auth = true,
    Map<String, String>? query,
    Duration timeout = const Duration(seconds: 30),
  }) async {
    // خواندن (GET) بی‌خطر است و در صورت خطای موقت شبکه یک بار دیگر تلاش می‌شود.
    final attempts = method == 'GET' ? 2 : 1;
    for (var attempt = 1; ; attempt++) {
      try {
        return await _sendOnce(method, path, body: body, bytes: bytes, contentType: contentType, auth: auth, query: query, timeout: timeout);
      } on ApiException catch (e) {
        final transient = e.status == null || e.status! >= 500;
        if (attempt >= attempts || !transient) rethrow;
        await Future<void>.delayed(Duration(milliseconds: 500 * attempt));
      }
    }
  }

  Future<_RawResponse> _sendOnce(
    String method,
    String path, {
    Map<String, dynamic>? body,
    List<int>? bytes,
    String? contentType,
    bool auth = true,
    Map<String, String>? query,
    Duration timeout = const Duration(seconds: 30),
  }) async {
    try {
      final request = await _http.openUrl(method, _uri(path, query)).timeout(const Duration(seconds: 12));
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      if (auth) {
        final token = await _tokens.read();
        if (token != null && token.isNotEmpty) {
          request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
        }
      }
      if (bytes != null) {
        request.headers.set(HttpHeaders.contentTypeHeader, contentType ?? 'application/octet-stream');
        request.contentLength = bytes.length;
        request.add(bytes);
      } else if (body != null) {
        final data = utf8.encode(jsonEncode(body));
        request.headers.set(HttpHeaders.contentTypeHeader, 'application/json; charset=utf-8');
        request.contentLength = data.length;
        request.add(data);
      }
      final response = await request.close().timeout(timeout);
      final builder = BytesBuilder(copy: false);
      await for (final chunk in response.timeout(timeout)) {
        builder.add(chunk);
      }
      return _RawResponse(response.statusCode, builder.takeBytes(), response.headers);
    } on SocketException {
      throw const ApiException('ارتباط با سرور برقرار نشد. اتصال اینترنت خود را بررسی کنید.');
    } on HandshakeException {
      throw const ApiException('ارتباط امن با سرور برقرار نشد. دوباره تلاش کنید.');
    } on TimeoutException {
      throw const ApiException('سرور دیر پاسخ داد. دوباره تلاش کنید.');
    } on ApiException {
      rethrow;
    } catch (_) {
      throw const ApiException('ارتباط با سرور برقرار نشد. دوباره تلاش کنید.');
    }
  }

  Map<String, dynamic> _json(_RawResponse res) {
    Map<String, dynamic>? decoded;
    try {
      final text = utf8.decode(res.bytes);
      if (text.isNotEmpty) {
        final value = jsonDecode(text);
        if (value is Map) decoded = Map<String, dynamic>.from(value);
      }
    } catch (_) {
      decoded = null;
    }
    if (res.status < 200 || res.status >= 300) {
      final message = (decoded?['error'] ?? '').toString().trim();
      final retry = decoded?['retry_after'];
      throw ApiException(
        message.isNotEmpty ? message : 'خطای سرور (کد ${res.status}). دوباره تلاش کنید.',
        status: res.status,
        retryAfter: retry is num ? retry.toInt() : null,
      );
    }
    if (decoded == null) {
      throw const ApiException('پاسخ سرور معتبر نبود. دوباره تلاش کنید.');
    }
    return decoded;
  }

  // -------------------------------------------------------------------------
  // ورود
  // -------------------------------------------------------------------------

  @override
  Future<OtpRequestResult> requestOtp(String phone) async {
    final res = _json(await _send('POST', '/api/auth/request-otp', body: {'phone': phone}, auth: false));
    return OtpRequestResult(
      phone: (res['phone'] ?? phone).toString(),
      resendIn: (res['resend_in'] as num?)?.toInt() ?? 60,
      expiresIn: (res['expires_in'] as num?)?.toInt() ?? 120,
      smsConfigured: res['sms_configured'] == true,
      testMode: res['test_mode'] == true,
      devCode: res['dev_code']?.toString(),
    );
  }

  @override
  Future<UserInfo> verifyOtp(String phone, String code) async {
    final res = _json(await _send('POST', '/api/auth/verify-otp', body: {'phone': phone, 'code': code}, auth: false));
    final token = (res['token'] ?? '').toString();
    if (token.isEmpty) throw const ApiException('پاسخ سرور کامل نبود. دوباره تلاش کنید.');
    await _tokens.write(token);
    return UserInfo.fromMap(Map<String, dynamic>.from(res['user'] as Map? ?? const {}));
  }

  @override
  Future<UserInfo?> me() async {
    try {
      final res = _json(await _send('GET', '/api/me'));
      return UserInfo.fromMap(Map<String, dynamic>.from(res['user'] as Map? ?? const {}));
    } on ApiException catch (e) {
      if (e.isUnauthorized) {
        await _tokens.clear();
        return null;
      }
      rethrow;
    }
  }

  @override
  Future<UserInfo> updateName(String name) async {
    final res = _json(await _send('POST', '/api/me/name', body: {'name': name}));
    return UserInfo.fromMap(Map<String, dynamic>.from(res['user'] as Map? ?? const {}));
  }

  @override
  Future<void> logout() async {
    try {
      await _send('POST', '/api/auth/logout', body: const {});
    } on ApiException {
      // خروج محلی در هر حال انجام می‌شود.
    } finally {
      await _tokens.clear();
    }
  }

  @override
  Future<void> clearSession() => _tokens.clear();

  // -------------------------------------------------------------------------
  // داده‌ها
  // -------------------------------------------------------------------------

  @override
  Future<Map<String, dynamic>> fetchData() async {
    return _json(await _send('GET', '/api/data'));
  }

  @override
  Future<String?> pushData(Map<String, dynamic> collections, Map<String, String> settings, {String? baseUpdatedAt}) async {
    final res = _json(await _send(
      'PUT',
      '/api/data',
      body: {'collections': collections, 'settings': settings, 'base_updated_at': baseUpdatedAt},
    ));
    final updated = res['updated_at'];
    return updated is String && updated.isNotEmpty ? updated : null;
  }

  // -------------------------------------------------------------------------
  // پشتیبان آنلاین
  // -------------------------------------------------------------------------

  @override
  Future<BackupInfo> createBackup() async {
    final res = _json(await _send('POST', '/api/backup', body: const {}));
    return BackupInfo.fromMap(Map<String, dynamic>.from(res['backup'] as Map? ?? const {}));
  }

  @override
  Future<List<BackupInfo>> listBackups() async {
    final res = _json(await _send('GET', '/api/backups'));
    final list = (res['backups'] as List?) ?? const [];
    return list.map((e) => BackupInfo.fromMap(Map<String, dynamic>.from(e as Map))).toList();
  }

  @override
  Future<Map<String, dynamic>> getBackupJson(int id) async {
    final res = _json(await _send('GET', '/api/backups/$id'));
    return res;
  }

  @override
  Future<int> restoreBackup(int id) async {
    final res = _json(await _send('POST', '/api/backups/$id/restore', body: const {}));
    return (res['transactions'] as num?)?.toInt() ?? 0;
  }

  @override
  Future<int> restoreBackupJson(Map<String, dynamic> backup) async {
    final res = _json(await _send('POST', '/api/backup/restore', body: backup));
    return (res['transactions'] as num?)?.toInt() ?? 0;
  }
}

class _RawResponse {
  const _RawResponse(this.status, this.bytes, this.headers);
  final int status;
  final Uint8List bytes;
  final HttpHeaders headers;
}
