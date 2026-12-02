import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playhub_manager/core/constants.dart';
import 'package:playhub_manager/core/security.dart';
import 'package:playhub_manager/data/database.dart';
import 'package:playhub_manager/state/providers.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<ProviderContainer> _container(Database db) async {
  final c = ProviderContainer(overrides: [
    databaseProvider.overrideWith((ref) async => db),
  ]);
  await c.read(databaseProvider.future);
  return c;
}

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  Future<Database> fresh() => databaseFactory.openDatabase(inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: dbVersion, onCreate: createSchema, singleInstance: false));

  test('setup creates admin users row; admin can log in', () async {
    final db = await fresh();
    Diag.attach(db);
    final c = await _container(db);
    final settings = c.read(settingsRepoProvider);
    await settings.setAdminPassword('adminpass1');
    final users = c.read(usersRepoProvider);
    await users.createAdminRow(
        hash: (await settings.get(SettingKeys.adminHash))!,
        salt: (await settings.get(SettingKeys.adminSalt))!);
    expect(await c.read(authProvider.notifier).login('admin', 'adminpass1'), isNull);
    expect(c.read(authProvider).isLoggedIn, isTrue);
    expect(c.read(authProvider).user!.role, Roles.admin);
  });

  test('legacy DB (settings hash only, PBKDF2) self-heals and rehashes', () async {
    final db = await fresh();
    Diag.attach(db);
    final c = await _container(db);
    final settings = c.read(settingsRepoProvider);
    final salt = generateSalt();
    await settings.set(SettingKeys.adminSalt, salt);
    await settings.set(SettingKeys.adminHash, legacyPbkdf2('legacy-pass', salt));
    expect(await c.read(usersRepoProvider).all(), isEmpty);
    expect(await c.read(authProvider.notifier).login('admin', 'legacy-pass'), isNull);
    final u = (await c.read(usersRepoProvider).all()).single;
    expect(u.username, 'admin');
    expect(isLegacyHash(u.passwordHash), isFalse); // رُقّي إلى Argon2id
    expect(await settings.verifyAdminPassword('legacy-pass'), isTrue);
  });

  test('5 wrong attempts lock the account; correct password then refused', () async {
    final db = await fresh();
    Diag.attach(db);
    final c = await _container(db);
    await c.read(usersRepoProvider).create(
        username: 'sam', displayName: 'Sam', role: Roles.cashier,
        defaultPassword: 'goodpass1', mustChangePassword: false);
    final auth = c.read(authProvider.notifier);
    for (var i = 0; i < 5; i++) {
      expect(await auth.login('sam', 'bad'), isNotNull);
    }
    final msg = await auth.login('sam', 'goodpass1');
    expect(msg, contains('مقفول'));
    expect(c.read(authProvider).isLoggedIn, isFalse);
    final rows = await db.query('diagnostics_log');
    expect(rows.any((r) => (r['message'] as String).contains('قفل')), isTrue);
  });

  test('v1 database upgrades to v2 without losing data', () async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 1, singleInstance: false, onCreate: (d, v) async {
      await d.execute('''CREATE TABLE users (id INTEGER PRIMARY KEY AUTOINCREMENT,
        username TEXT NOT NULL UNIQUE, display_name TEXT NOT NULL, password_hash TEXT NOT NULL,
        password_salt TEXT NOT NULL, role TEXT NOT NULL DEFAULT 'cashier',
        must_change_password INTEGER NOT NULL DEFAULT 1, is_active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL)''');
      await d.execute('''CREATE TABLE diagnostics_log (id INTEGER PRIMARY KEY AUTOINCREMENT,
        level TEXT NOT NULL, source TEXT NOT NULL, message TEXT NOT NULL, created_at TEXT NOT NULL)''');
      await d.insert('users', {'username': 'old', 'display_name': 'Old', 'password_hash': 'h',
        'password_salt': 's', 'created_at': nowIso()});
    }));
    await upgradeSchema(db, 1, 2);
    final r = await db.query('users');
    expect(r.single['username'], 'old');
    expect(r.single['failed_attempts'], 0);
    expect(r.single.containsKey('locked_until'), isTrue);
    expect((await db.query('diagnostics_log')).single['source'], 'migration');
  });
}
