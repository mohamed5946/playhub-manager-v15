/// تشفير كلمات المرور باتجاه واحد — Argon2id (RFC 9106) — القسم 4 و 5
///
/// الصيغة الجديدة: `a2$<base64>` والملح في عمود منفصل.
/// الصيغة القديمة (PBKDF2-HMAC-SHA256 بدون بادئة) ما زالت تُقبل عند التحقق
/// ثم يُعاد تشفيرها إلى Argon2id تلقائيًا عند أول دخول ناجح.
library;

import 'dart:convert';
import 'dart:isolate';
import 'dart:math';

import 'package:crypto/crypto.dart' as crypto;
import 'package:cryptography/cryptography.dart';

const int minPasswordLength = 8;
const int maxFailedAttempts = 5;
const Duration lockDuration = Duration(minutes: 15);

const String _argonPrefix = 'a2\$';
const int _saltBytes = 16;
const int _legacyIterations = 20000;

// معاملات Argon2id: ذاكرة 19 MiB وتكرارين وخيط واحد (حد OWASP الأدنى الموصى به
// للتنفيذ بلغة Dart الصرفة حتى لا يتجمد الدخول). ارفع القيم هنا لو الجهاز قوي.
const int _argonMemoryKb = 19456;
const int _argonIterations = 2;
const int _argonParallelism = 1;
const int _argonHashLength = 32;

String generateSalt() {
  final rnd = Random.secure();
  final bytes = List<int>.generate(_saltBytes, (_) => rnd.nextInt(256));
  return base64Encode(bytes);
}

Future<String> _argon2idHash(String password, String salt) async {
  final algo = Argon2id(
    parallelism: _argonParallelism,
    memory: _argonMemoryKb,
    iterations: _argonIterations,
    hashLength: _argonHashLength,
  );
  final key = await algo.deriveKeyFromPassword(
    password: password,
    nonce: base64Decode(salt),
  );
  return base64Encode(await key.extractBytes());
}

/// Argon2id — يعمل في Isolate منفصل حتى لا تتجمد الواجهة أثناء الحساب
Future<String> hashPassword(String password, String salt) async {
  final h = await Isolate.run(() => _argon2idHash(password, salt));
  return '$_argonPrefix$h';
}

/// PBKDF2-HMAC-SHA256 القديم — للتحقق من الحسابات القديمة فقط
String legacyPbkdf2(String password, String salt) {
  final saltBytes = base64Decode(salt);
  final block = List<int>.from(saltBytes)..addAll([0, 0, 0, 1]);
  final mac = crypto.Hmac(crypto.sha256, utf8.encode(password));
  var u = mac.convert(block).bytes;
  final result = List<int>.from(u);
  for (var i = 1; i < _legacyIterations; i++) {
    u = mac.convert(u).bytes;
    for (var j = 0; j < result.length; j++) {
      result[j] ^= u[j];
    }
  }
  return base64Encode(result);
}

bool isLegacyHash(String hash) => !hash.startsWith(_argonPrefix);

bool _constantTimeEquals(String a, String b) {
  if (a.length != b.length) return false;
  var diff = 0;
  for (var i = 0; i < a.length; i++) {
    diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
  }
  return diff == 0;
}

Future<bool> verifyPassword(
    String password, String salt, String expectedHash) async {
  if (isLegacyHash(expectedHash)) {
    return _constantTimeEquals(legacyPbkdf2(password, salt), expectedHash);
  }
  final actual = await hashPassword(password, salt);
  return _constantTimeEquals(actual, expectedHash);
}
