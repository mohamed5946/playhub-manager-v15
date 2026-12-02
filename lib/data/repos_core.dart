/// مستودعات الإعدادات والمستخدمين وسجل التدقيق — طبقة Data
library;

import 'package:sqflite/sqflite.dart';

import '../core/constants.dart';
import '../core/security.dart';
import 'database.dart';
import 'models.dart';

class SettingsRepo {
  final Database db;
  SettingsRepo(this.db);

  Future<String?> get(String key) async {
    final rows =
        await db.query('settings', where: 'key = ?', whereArgs: [key]);
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  Future<void> set(String key, String value) async {
    await db.insert('settings', {'key': key, 'value': value},
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<int> getInt(String key, int fallback) async {
    final v = await get(key);
    return v == null ? fallback : (int.tryParse(v) ?? fallback);
  }

  Future<bool> get isAdminConfigured async =>
      (await get(SettingKeys.adminHash)) != null;

  Future<bool> get isSetupDone async =>
      (await get(SettingKeys.setupDone)) == '1';

  Future<void> setAdminPassword(String password) async {
    final salt = generateSalt();
    await set(SettingKeys.adminSalt, salt);
    await set(SettingKeys.adminHash, await hashPassword(password, salt));
  }

  Future<bool> verifyAdminPassword(String password) async {
    final hash = await get(SettingKeys.adminHash);
    final salt = await get(SettingKeys.adminSalt);
    if (hash == null || salt == null) return false;
    final ok = await verifyPassword(password, salt, hash);
    if (ok && isLegacyHash(hash)) {
      // ترقية شفافة من PBKDF2 إلى Argon2id
      await set(SettingKeys.adminHash, await hashPassword(password, salt));
      await Diag.log('info', 'security', 'ترقية تشفير باسورد الأدمن (إعدادات) إلى Argon2id');
    }
    return ok;
  }

  /// سعر ساعة الـ Partition الفعلي: سعره الخاص أو VIP أو الأساسي
  Future<int> effectiveHourlyRate(Partition p) async {
    if (p.hourlyRatePiasters != null) return p.hourlyRatePiasters!;
    if (p.isVip) {
      final vip = await getInt(SettingKeys.vipHourly, 0);
      if (vip > 0) return vip;
    }
    return getInt(SettingKeys.baseHourly, 5000); // 50 ج.م افتراضي
  }
}

class UsersRepo {
  final Database db;
  UsersRepo(this.db);

  Future<AppUser?> findByUsername(String username) async {
    final rows = await db.query('users',
        where: 'username = ? AND is_active = 1', whereArgs: [username]);
    if (rows.isEmpty) return null;
    return AppUser.fromRow(rows.first);
  }

  Future<AppUser?> byId(int id) async {
    final rows = await db.query('users', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    return AppUser.fromRow(rows.first);
  }

  Future<List<AppUser>> all() async {
    final rows = await db.query('users', orderBy: 'id');
    return rows.map(AppUser.fromRow).toList();
  }

  Future<int> create({
    required String username,
    required String displayName,
    required String role,
    required String defaultPassword,
    bool mustChangePassword = true,
  }) async {
    final salt = generateSalt();
    final hash = await hashPassword(defaultPassword, salt);
    return db.insert('users', {
      'username': username.trim(),
      'display_name': displayName.trim(),
      'password_hash': hash,
      'password_salt': salt,
      'role': role,
      'must_change_password': mustChangePassword ? 1 : 0,
      'is_active': 1,
      'created_at': nowIso(),
    });
  }

  /// صف الأدمن في جدول users — يُنشأ وقت الإعداد الأول بنفس باسورد الأدمن
  Future<int> createAdminRow(
      {required String hash, required String salt}) async {
    return db.insert('users', {
      'username': 'admin',
      'display_name': 'الأدمن',
      'password_hash': hash,
      'password_salt': salt,
      'role': Roles.admin,
      'must_change_password': 0,
      'is_active': 1,
      'created_at': nowIso(),
    });
  }

  Future<void> changePassword(int userId, String newPassword) async {
    final salt = generateSalt();
    final hash = await hashPassword(newPassword, salt);
    await db.update(
      'users',
      {
        'password_hash': hash,
        'password_salt': salt,
        'must_change_password': 0,
        'failed_attempts': 0,
        'locked_until': null,
      },
      where: 'id = ?',
      whereArgs: [userId],
    );
  }

  /// إعادة تعيين باسورد افتراضي — تفعيل التغيير الإجباري من جديد
  Future<void> resetPassword(int userId, String newDefaultPassword) async {
    final salt = generateSalt();
    final hash = await hashPassword(newDefaultPassword, salt);
    await db.update(
      'users',
      {
        'password_hash': hash,
        'password_salt': salt,
        'must_change_password': 1,
        'failed_attempts': 0,
        'locked_until': null,
      },
      where: 'id = ?',
      whereArgs: [userId],
    );
  }

  /// إعادة تشفير بعد دخول ناجح (ترقية PBKDF2 → Argon2id) دون تغيير أي شيء آخر
  Future<void> rehash(int userId, String password) async {
    final salt = generateSalt();
    final hash = await hashPassword(password, salt);
    await db.update('users', {'password_hash': hash, 'password_salt': salt},
        where: 'id = ?', whereArgs: [userId]);
  }

  Future<void> recordFailure(AppUser u) async {
    final attempts = u.failedAttempts + 1;
    if (attempts >= maxFailedAttempts) {
      await db.update(
          'users',
          {
            'failed_attempts': 0,
            'locked_until': DateTime.now().add(lockDuration).toIso8601String(),
          },
          where: 'id = ?',
          whereArgs: [u.id]);
    } else {
      await db.update('users', {'failed_attempts': attempts},
          where: 'id = ?', whereArgs: [u.id]);
    }
  }

  Future<void> clearFailures(int userId) async {
    await db.update('users', {'failed_attempts': 0, 'locked_until': null},
        where: 'id = ?', whereArgs: [userId]);
  }

  Future<void> setActive(int userId, bool active) async {
    await db.update('users', {'is_active': active ? 1 : 0},
        where: 'id = ?', whereArgs: [userId]);
  }

  Future<void> updateRole(int userId, String role) async {
    await db.update('users', {'role': role},
        where: 'id = ?', whereArgs: [userId]);
  }
}

class AuditRepo {
  final Database db;
  AuditRepo(this.db);

  Future<void> log({
    required String actorName,
    required String actorRole,
    required String action,
    required String entity,
    String? entityId,
    String? details,
  }) async {
    await db.insert('audit_log', {
      'actor_name': actorName,
      'actor_role': actorRole,
      'action': action,
      'entity': entity,
      'entity_id': entityId,
      'details': details,
      'created_at': nowIso(),
    });
  }

  Future<List<AuditEntry>> recent({int limit = 300}) async {
    final rows =
        await db.query('audit_log', orderBy: 'id DESC', limit: limit);
    return rows.map(AuditEntry.fromRow).toList();
  }
}

/// سجل تشخيص داخلي — لا يُطبع فيه أي كلمات مرور أو بيانات حساسة
class DiagnosticsRepo {
  final Database db;
  DiagnosticsRepo(this.db);

  Future<void> log(String level, String source, String message) =>
      Diag.log(level, source, message);

  Future<List<DiagnosticEntry>> recent({int limit = 300}) async {
    final rows =
        await db.query('diagnostics_log', orderBy: 'id DESC', limit: limit);
    return rows.map(DiagnosticEntry.fromRow).toList();
  }

  Future<void> clear() async {
    await db.delete('diagnostics_log');
  }
}
