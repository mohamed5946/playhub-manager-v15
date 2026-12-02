/// قاعدة بيانات SQLite المحلية — القسم 13: ملف واحد على الجهاز، معاملات ومفاتيح خارجية
library;

import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const int dbVersion = 2;

/// تسجيل تشخيصي ثابت: متاح لأي طبقة (بما فيها معالج الأخطاء) بعد فتح القاعدة.
/// لا تُكتب فيه كلمات مرور ولا بيانات حساسة.
class Diag {
  static Database? _db;
  static void attach(Database db) => _db = db;

  static Future<void> log(String level, String source, String message) async {
    final db = _db;
    if (db == null || !db.isOpen) return;
    try {
      await db.insert('diagnostics_log', {
        'level': level,
        'source': source,
        'message': message,
        'created_at': nowIso(),
      });
    } catch (_) {}
  }
}

Future<Database> openAppDatabase() async {
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }
  final dir = await getApplicationDocumentsDirectory();
  final dbPath = p.join(dir.path, 'PlayHubManager', 'playhub.db');
  await Directory(p.dirname(dbPath)).create(recursive: true);
  final db = await openDatabase(
    dbPath,
    version: dbVersion,
    onConfigure: (db) async {
      await db.execute('PRAGMA foreign_keys = ON');
    },
    onCreate: createSchema,
    onUpgrade: upgradeSchema,
  );
  Diag.attach(db);
  await Diag.log('info', 'db', 'فتح قاعدة البيانات (الإصدار $dbVersion)');
  return db;
}

/// ترحيلات القاعدة: سلسلة خطوات، كل خطوة تنقل من إصدار إلى الذي يليه
Future<void> upgradeSchema(Database db, int oldVersion, int newVersion) async {
  Future<void> note(String m) async {
    await db.insert('diagnostics_log', {
      'level': 'info',
      'source': 'migration',
      'message': m,
      'created_at': nowIso(),
    });
  }

  if (oldVersion < 2) {
    // v1 → v2: أعمدة قفل المحاولات الخاطئة
    await db.execute(
        'ALTER TABLE users ADD COLUMN failed_attempts INTEGER NOT NULL DEFAULT 0');
    await db.execute('ALTER TABLE users ADD COLUMN locked_until TEXT');
    await note('ترحيل القاعدة v1 → v2: أعمدة failed_attempts و locked_until');
  }
}

/// مسار ملف القاعدة — يُستخدم في النسخ الاحتياطي
Future<String> databaseFilePath() async {
  final dir = await getApplicationDocumentsDirectory();
  return p.join(dir.path, 'PlayHubManager', 'playhub.db');
}

Future<void> createSchema(Database db, int version) async {
  final batch = db.batch();

  // D1 — المستخدمون وكلمات المرور
  batch.execute('''
    CREATE TABLE users (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      username TEXT NOT NULL UNIQUE,
      display_name TEXT NOT NULL,
      password_hash TEXT NOT NULL,
      password_salt TEXT NOT NULL,
      role TEXT NOT NULL DEFAULT 'cashier',
      must_change_password INTEGER NOT NULL DEFAULT 1,
      is_active INTEGER NOT NULL DEFAULT 1,
      failed_attempts INTEGER NOT NULL DEFAULT 0,
      locked_until TEXT,
      created_at TEXT NOT NULL
    )
  ''');

  // D2 — تعريفات الـ Partitions / الأجهزة (الكتابة حكر على إعدادات الأدمن)
  batch.execute('''
    CREATE TABLE partitions (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT NOT NULL,
      device_type TEXT NOT NULL DEFAULT 'PS4',
      device_model TEXT,
      hourly_rate_piasters INTEGER,
      is_vip INTEGER NOT NULL DEFAULT 0,
      status TEXT NOT NULL DEFAULT 'available',
      notes TEXT,
      is_archived INTEGER NOT NULL DEFAULT 0,
      created_at TEXT NOT NULL
    )
  ''');

  // D6 — المنتجات (الكتابة حكر على إعدادات الأدمن)
  batch.execute('''
    CREATE TABLE products (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT NOT NULL,
      category TEXT NOT NULL,
      price_piasters INTEGER NOT NULL,
      is_active INTEGER NOT NULL DEFAULT 1,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )
  ''');

  // D3 — الجلسات (تُحفظ بالأوقات الفعلية للاستعادة بعد انقطاع الكهرباء)
  batch.execute('''
    CREATE TABLE sessions (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      partition_id INTEGER NOT NULL REFERENCES partitions(id),
      employee_id INTEGER NOT NULL REFERENCES users(id),
      session_type TEXT NOT NULL,
      players_count INTEGER NOT NULL DEFAULT 1,
      hourly_rate_piasters INTEGER NOT NULL,
      planned_minutes INTEGER,
      start_time TEXT NOT NULL,
      paused_seconds INTEGER NOT NULL DEFAULT 0,
      pause_start TEXT,
      end_time TEXT,
      status TEXT NOT NULL DEFAULT 'active',
      created_at TEXT NOT NULL
    )
  ''');

  // D7 — بنود الطلبات (الكتابة حكر على العملية الفرعية 3.1)
  batch.execute('''
    CREATE TABLE order_items (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      session_id INTEGER NOT NULL REFERENCES sessions(id),
      product_id INTEGER NOT NULL REFERENCES products(id),
      product_name_snapshot TEXT NOT NULL,
      unit_price_piasters_snapshot INTEGER NOT NULL,
      quantity INTEGER NOT NULL DEFAULT 1,
      line_total_piasters INTEGER NOT NULL,
      added_by TEXT NOT NULL,
      added_at TEXT NOT NULL,
      is_removed INTEGER NOT NULL DEFAULT 0,
      removed_reason TEXT,
      removed_at TEXT
    )
  ''');

  // D3 — الفواتير (لا تُحذف أبدًا)
  batch.execute('''
    CREATE TABLE invoices (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      session_id INTEGER NOT NULL REFERENCES sessions(id),
      employee_id INTEGER NOT NULL REFERENCES users(id),
      shift_id INTEGER,
      partition_name TEXT NOT NULL,
      play_amount_piasters INTEGER NOT NULL,
      products_amount_piasters INTEGER NOT NULL,
      discount_piasters INTEGER NOT NULL DEFAULT 0,
      discount_reason TEXT,
      total_piasters INTEGER NOT NULL,
      payment_method TEXT NOT NULL,
      cash_part_piasters INTEGER NOT NULL DEFAULT 0,
      electronic_part_piasters INTEGER NOT NULL DEFAULT 0,
      billable_minutes INTEGER NOT NULL,
      created_at TEXT NOT NULL
    )
  ''');

  // D4 — الورديات والخزنة
  batch.execute('''
    CREATE TABLE shifts (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      employee_id INTEGER NOT NULL REFERENCES users(id),
      opened_at TEXT NOT NULL,
      opening_balance_piasters INTEGER NOT NULL,
      closed_at TEXT,
      expected_balance_piasters INTEGER NOT NULL DEFAULT 0,
      actual_balance_piasters INTEGER,
      difference_piasters INTEGER,
      status TEXT NOT NULL DEFAULT 'open'
    )
  ''');

  batch.execute('''
    CREATE TABLE cash_movements (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      shift_id INTEGER NOT NULL REFERENCES shifts(id),
      employee_id INTEGER NOT NULL REFERENCES users(id),
      type TEXT NOT NULL,
      amount_piasters INTEGER NOT NULL,
      note TEXT,
      created_at TEXT NOT NULL
    )
  ''');

  // D5 — سجل التدقيق
  batch.execute('''
    CREATE TABLE audit_log (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      actor_name TEXT NOT NULL,
      actor_role TEXT NOT NULL,
      action TEXT NOT NULL,
      entity TEXT NOT NULL,
      entity_id TEXT,
      details TEXT,
      created_at TEXT NOT NULL
    )
  ''');

  // مفاتيح الإعدادات
  batch.execute('''
    CREATE TABLE settings (
      key TEXT PRIMARY KEY,
      value TEXT
    )
  ''');

  // سجل التشخيص الداخلي (القسم 14.2) — بلا كلمات مرور ولا بيانات حساسة
  batch.execute('''
    CREATE TABLE diagnostics_log (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      level TEXT NOT NULL,
      source TEXT NOT NULL,
      message TEXT NOT NULL,
      created_at TEXT NOT NULL
    )
  ''');

  batch.execute('CREATE INDEX idx_sessions_partition ON sessions(partition_id, status)');
  batch.execute('CREATE INDEX idx_order_items_session ON order_items(session_id)');
  batch.execute('CREATE INDEX idx_invoices_created ON invoices(created_at)');
  batch.execute('CREATE INDEX idx_audit_created ON audit_log(created_at)');

  await batch.commit(noResult: true);
}

String nowIso() => DateTime.now().toIso8601String();
