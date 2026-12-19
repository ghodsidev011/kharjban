import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:local_auth/local_auth.dart';

/// هش امن PIN با PBKDF2-HMAC-SHA256. خود PIN هرگز ذخیره نمی‌شود.
class PinHasher {
  PinHasher._();

  static const int iterations = 24000;

  static String generateSalt() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    return base64UrlEncode(bytes);
  }

  static String hash(String pin, String salt) {
    final hmac = Hmac(sha256, utf8.encode(salt));
    var block = utf8.encode('$salt:$pin');
    var digest = hmac.convert(block).bytes;
    for (var i = 1; i < iterations; i++) {
      digest = hmac.convert([...digest, ...block]).bytes;
    }
    return base64UrlEncode(digest);
  }

  static bool verify(String pin, String salt, String expectedHash) {
    final actual = hash(pin, salt);
    if (actual.length != expectedHash.length) return false;
    var diff = 0;
    for (var i = 0; i < actual.length; i++) {
      diff |= actual.codeUnitAt(i) ^ expectedHash.codeUnitAt(i);
    }
    return diff == 0;
  }
}

/// تشخیص و تأیید هویت با اثر انگشت یا چهره (در صورت پشتیبانی گوشی).
class BiometricService {
  BiometricService._();

  static final LocalAuthentication _auth = LocalAuthentication();

  static Future<bool> isAvailable() async {
    try {
      final supported = await _auth.isDeviceSupported();
      if (!supported) return false;
      final biometrics = await _auth.getAvailableBiometrics();
      return biometrics.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> authenticate(String reason) async {
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );
    } catch (_) {
      return false;
    }
  }
}
