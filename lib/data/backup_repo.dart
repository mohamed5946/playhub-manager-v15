/// النسخ الاحتياطي والاستعادة — القسم 13
library;

import 'dart:io';

import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../core/constants.dart';
import 'database.dart';
import 'repos_core.dart';

class BackupResult {
  final bool ok;
  final String message;
  final String? filePath;
  const BackupResult(this.ok, this.message, {this.filePath});
}

class BackupRepo {
  final Database db;
  final SettingsRepo settings;
  BackupRepo(this.db, this.settings);

  Future<BackupResult> backupNow() async {
    final r = await _backupNow();
    await Diag.log(r.ok ? 'info' : 'error', 'backup', r.message);
    return r;
  }

  Future<BackupResult> _backupNow() async {
    try {
      var dir = await settings.get(SettingKeys.backupPath);
      if (dir == null || dir.isEmpty) {
        final dbPath = await databaseFilePath();
        dir = p.join(p.dirname(dbPath), 'backups');
      }
      await Directory(dir).create(recursive: true);
      final stamp = DateFormat('yyyyMMdd_HHmmss', 'en').format(DateTime.now());
      final target = p.join(dir, 'playhub_backup_$stamp.db');
      final source = await databaseFilePath();

      // إغلاق الاتصال لحظيًا غير مطلوب مع نسخ الملف؛ SQLite WAL آمن للنسخ بعد checkpoint
      await db.execute('PRAGMA wal_checkpoint(FULL)');
      await File(source).copy(target);

      // التحقق من سلامة النسخة
      final check = await openDatabase(target, readOnly: true);
      final integrity =
          await check.rawQuery('PRAGMA integrity_check');
      await check.close();
      final ok = integrity.first.values.first == 'ok';
      if (!ok) {
        await File(target).delete();
        return const BackupResult(false, 'فشل التحقق من سلامة النسخة الاحتياطية');
      }

      await settings.set(SettingKeys.lastBackupAt, DateTime.now().toIso8601String());
      await _pruneOldBackups(dir);
      return BackupResult(true, 'تم إنشاء النسخة الاحتياطية والتحقق منها',
          filePath: target);
    } catch (e) {
      return BackupResult(false, 'فشل النسخ الاحتياطي: $e');
    }
  }

  Future<void> _pruneOldBackups(String dir) async {
    final keep = await settings.getInt(SettingKeys.backupKeepCount, 10);
    final files = await Directory(dir)
        .list()
        .where((f) => f.path.endsWith('.db'))
        .toList();
    files.sort((a, b) => b.path.compareTo(a.path)); // الأحدث أولًا
    for (var i = keep; i < files.length; i++) {
      try {
        await files[i].delete();
      } catch (_) {}
    }
  }

  /// استعادة كاملة من نسخة سابقة — تستبدل ملف القاعدة الحالي
  Future<BackupResult> restoreFrom(String backupFile) async {
    try {
      // التحقق أولًا
      final check = await openDatabase(backupFile, readOnly: true);
      final integrity = await check.rawQuery('PRAGMA integrity_check');
      await check.close();
      if (integrity.first.values.first != 'ok') {
        return const BackupResult(false, 'ملف النسخة غير سليم — تعذرت الاستعادة');
      }
      final target = await databaseFilePath();
      await db.close();
      final safety = '$target.before_restore';
      await File(target).copy(safety); // نسخة أمان قبل الاستبدال
      await File(backupFile).copy(target);
      await Diag.log('info', 'backup', 'تمت استعادة نسخة احتياطية');
      return const BackupResult(true,
          'تمت الاستعادة. أعد تشغيل البرنامج لتعمل بالبيانات المستعادة.');
    } catch (e) {
      return BackupResult(false, 'فشلت الاستعادة: $e');
    }
  }

  /// نسخ تلقائي يومي — يُستدعى عند تشغيل البرنامج
  Future<void> autoBackupIfDue() async {
    final last = await settings.get(SettingKeys.lastBackupAt);
    if (last != null) {
      final lastDt = DateTime.tryParse(last);
      if (lastDt != null &&
          DateTime.now().difference(lastDt).inHours < 20) {
        return;
      }
    }
    await backupNow();
  }
}
