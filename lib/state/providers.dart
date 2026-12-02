/// مزودات Riverpod — طبقة Application/State (القسم 14.2)
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import '../core/constants.dart';
import '../core/security.dart';
import '../data/backup_repo.dart';
import '../data/database.dart';
import '../data/models.dart';
import '../data/repos_core.dart';
import '../data/repos_ops.dart';

final databaseProvider = FutureProvider<Database>((ref) async {
  final db = await openAppDatabase();
  ref.onDispose(() => db.close());
  return db;
});

final settingsRepoProvider = Provider<SettingsRepo>((ref) {
  return SettingsRepo(ref.watch(databaseProvider).requireValue);
});

final usersRepoProvider = Provider<UsersRepo>((ref) {
  return UsersRepo(ref.watch(databaseProvider).requireValue);
});

final auditRepoProvider = Provider<AuditRepo>((ref) {
  return AuditRepo(ref.watch(databaseProvider).requireValue);
});

final diagnosticsRepoProvider = Provider<DiagnosticsRepo>((ref) {
  return DiagnosticsRepo(ref.watch(databaseProvider).requireValue);
});

final partitionsRepoProvider = Provider<PartitionsRepo>((ref) {
  return PartitionsRepo(ref.watch(databaseProvider).requireValue);
});

final productsRepoProvider = Provider<ProductsRepo>((ref) {
  return ProductsRepo(ref.watch(databaseProvider).requireValue);
});

final sessionsRepoProvider = Provider<SessionsRepo>((ref) {
  return SessionsRepo(ref.watch(databaseProvider).requireValue);
});

final orderItemsRepoProvider = Provider<OrderItemsRepo>((ref) {
  return OrderItemsRepo(ref.watch(databaseProvider).requireValue);
});

final invoicesRepoProvider = Provider<InvoicesRepo>((ref) {
  return InvoicesRepo(ref.watch(databaseProvider).requireValue);
});

final cashboxRepoProvider = Provider<CashboxRepo>((ref) {
  return CashboxRepo(ref.watch(databaseProvider).requireValue);
});

final backupRepoProvider = Provider<BackupRepo>((ref) {
  return BackupRepo(ref.watch(databaseProvider).requireValue,
      ref.watch(settingsRepoProvider));
});

/// حالة المصادقة الحالية
class AuthState {
  final AppUser? user;
  final bool needsPasswordChange;
  const AuthState({this.user, this.needsPasswordChange = false});

  bool get isLoggedIn => user != null && !needsPasswordChange;
}

class AuthNotifier extends Notifier<AuthState> {
  @override
  AuthState build() => const AuthState();

  /// يرجع null عند النجاح، أو رسالة خطأ عند الفشل
  Future<String?> login(String username, String password) async {
    final users = ref.read(usersRepoProvider);
    final audit = ref.read(auditRepoProvider);
    final name = username.trim();

    // ترقية الحسابات القديمة: لو الأدمن اتعمل setup بالنسخة القديمة فكلمة سره في
    // settings فقط ولا يوجد له صف في users، فننشئ الصف من نفس الهاش.
    if (name == 'admin') await _ensureAdminRow();

    final u = await users.findByUsername(name);
    if (u == null) {
      await Diag.log('warn', 'auth', 'محاولة دخول باسم مستخدم غير موجود');
      return 'بيانات غير صحيحة';
    }
    final now = DateTime.now();
    if (u.lockedUntil != null && u.lockedUntil!.isAfter(now)) {
      final mins = (u.lockedUntil!.difference(now).inSeconds / 60).ceil();
      return 'الحساب مقفول بسبب محاولات خاطئة كثيرة. حاول بعد $mins دقيقة';
    }
    final ok = await verifyPassword(password, u.passwordSalt, u.passwordHash);
    if (!ok) {
      await users.recordFailure(u);
      final locked = u.failedAttempts + 1 >= maxFailedAttempts;
      await audit.log(
          actorName: u.displayName,
          actorRole: u.role,
          action: locked ? 'login_locked' : 'login_failed',
          entity: 'user',
          entityId: '${u.id}');
      await Diag.log(locked ? 'error' : 'warn', 'auth',
          locked
              ? 'قفل الحساب ${u.username} لمدة ${lockDuration.inMinutes} دقيقة بعد $maxFailedAttempts محاولات'
              : 'فشل دخول الحساب ${u.username} (محاولة ${u.failedAttempts + 1})');
      return locked
          ? 'تم قفل الحساب ${lockDuration.inMinutes} دقيقة بعد $maxFailedAttempts محاولات خاطئة'
          : 'بيانات غير صحيحة';
    }
    await users.clearFailures(u.id);
    if (isLegacyHash(u.passwordHash)) {
      await users.rehash(u.id, password);
      await Diag.log('info', 'security',
          'ترقية تشفير كلمة مرور ${u.username} إلى Argon2id');
    }
    if (u.mustChangePassword) {
      state = AuthState(user: u, needsPasswordChange: true);
      return null;
    }
    state = AuthState(user: u);
    await audit.log(
        actorName: u.displayName,
        actorRole: u.role,
        action: 'login',
        entity: 'user',
        entityId: '${u.id}');
    return null;
  }

  Future<void> _ensureAdminRow() async {
    final users = ref.read(usersRepoProvider);
    final settings = ref.read(settingsRepoProvider);
    final existing = await users.findByUsername('admin');
    if (existing != null) return;
    final all = await users.all();
    if (all.any((x) => x.username == 'admin')) return; // معطّل، لا نكرره
    final hash = await settings.get(SettingKeys.adminHash);
    final salt = await settings.get(SettingKeys.adminSalt);
    if (hash == null || salt == null) return;
    await users.createAdminRow(hash: hash, salt: salt);
    await Diag.log('info', 'migration', 'إنشاء صف الأدمن في users من إعدادات قديمة');
  }

  Future<String?> completePasswordChange(String p1, String p2) async {
    final u = state.user;
    if (u == null) return 'لا يوجد حساب نشط';
    if (p1.length < minPasswordLength) {
      return 'كلمة المرور قصيرة ($minPasswordLength أحرف على الأقل)';
    }
    if (p1 != p2) return 'كلمتا المرور غير متطابقتين';
    await ref.read(usersRepoProvider).changePassword(u.id, p1);
    final refreshed = await ref.read(usersRepoProvider).byId(u.id);
    state = AuthState(user: refreshed ?? u);
    await ref.read(auditRepoProvider).log(
        actorName: u.displayName,
        actorRole: u.role,
        action: 'password_change',
        entity: 'user',
        entityId: '${u.id}');
    return null;
  }

  void logout() {
    state = const AuthState();
  }
}

final authProvider = NotifierProvider<AuthNotifier, AuthState>(AuthNotifier.new);

/// نبضة كل ثانية للعدّادات الحية — لا تعيد رسم غير ما يشاهدها
final clockProvider = StreamProvider<DateTime>((ref) {
  return Stream.periodic(const Duration(seconds: 1), (_) => DateTime.now());
});

/// إعدادات التسعير الحالية
class PricingConfig {
  final int baseHourly;
  final int vipHourly;
  final String groupMode;
  final int groupExtraPiasters;
  final int groupExtraPercent;
  final String rounding;
  final int minSessionMinutes;
  final int minChargePiasters;
  const PricingConfig({
    required this.baseHourly,
    required this.vipHourly,
    required this.groupMode,
    required this.groupExtraPiasters,
    required this.groupExtraPercent,
    required this.rounding,
    required this.minSessionMinutes,
    required this.minChargePiasters,
  });
}

final pricingProvider = FutureProvider<PricingConfig>((ref) async {
  final s = ref.watch(settingsRepoProvider);
  return PricingConfig(
    baseHourly: await s.getInt('base_hourly_piasters', 5000),
    vipHourly: await s.getInt('vip_hourly_piasters', 0),
    groupMode: (await s.get('group_mode')) ?? 'fixed',
    groupExtraPiasters: await s.getInt('group_extra_piasters', 0),
    groupExtraPercent: await s.getInt('group_extra_percent', 0),
    rounding: (await s.get('rounding')) ?? 'minute',
    minSessionMinutes: await s.getInt('min_session_minutes', 0),
    minChargePiasters: await s.getInt('min_charge_piasters', 0),
  );
});

/// الـ Partitions النشطة — تُبطل يدويًا بعد أي تعديل من الإعدادات
final partitionsProvider = FutureProvider<List<Partition>>((ref) async {
  return ref.watch(partitionsRepoProvider).active();
});

/// الجلسة النشطة لكل Partition
final activeSessionsProvider = FutureProvider<Map<int, GameSession>>((ref) async {
  final sessions = await ref.watch(sessionsRepoProvider).allActive();
  return {for (final s in sessions) s.partitionId: s};
});

/// المنيو المتاح — النشط فقط، يُبطل بعد تعديلات الأدمن
final menuProvider = FutureProvider<List<Product>>((ref) async {
  return ref.watch(productsRepoProvider).activeMenu();
});

/// الوردية المفتوحة
final openShiftProvider = FutureProvider<Shift?>((ref) async {
  return ref.watch(cashboxRepoProvider).openShift();
});
