import 'package:flutter_test/flutter_test.dart';
import 'package:playhub_manager/core/security.dart';

void main() {
  test('Argon2id: hash, verify, wrong password', () async {
    final salt = generateSalt();
    final h = await hashPassword('correct-horse', salt);
    expect(h.startsWith('a2\$'), isTrue);
    expect(isLegacyHash(h), isFalse);
    expect(await verifyPassword('correct-horse', salt, h), isTrue);
    expect(await verifyPassword('wrong-horse', salt, h), isFalse);
  });

  test('legacy PBKDF2 hashes still verify and are flagged for rehash', () async {
    final salt = generateSalt();
    final legacy = legacyPbkdf2('old-pass-1', salt);
    expect(isLegacyHash(legacy), isTrue);
    expect(await verifyPassword('old-pass-1', salt, legacy), isTrue);
    expect(await verifyPassword('nope', salt, legacy), isFalse);
  });

  test('policy constants', () {
    expect(minPasswordLength, 8);
    expect(maxFailedAttempts, 5);
    expect(lockDuration, const Duration(minutes: 15));
  });
}
