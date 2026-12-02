/// مستودعات التشغيل: الـ Partitions والمنتجات والجلسات والفواتير والخزنة
library;

import 'package:sqflite/sqflite.dart';

import '../core/constants.dart';
import 'database.dart';
import 'models.dart';

class PartitionsRepo {
  final Database db;
  PartitionsRepo(this.db);

  /// الوحدات غير المؤرشفة — مرجع النظام الوحيد لعدد الأجهزة (القسم 5.4)
  Future<List<Partition>> active() async {
    final rows = await db.query('partitions',
        where: 'is_archived = 0', orderBy: 'id');
    return rows.map(Partition.fromRow).toList();
  }

  Future<Partition?> byId(int id) async {
    final rows = await db.query('partitions', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    return Partition.fromRow(rows.first);
  }

  Future<int> count() async {
    final r = await db
        .rawQuery('SELECT COUNT(*) AS c FROM partitions WHERE is_archived = 0');
    return (r.first['c'] as int?) ?? 0;
  }

  /// إنشاء العدد الابتدائي دفعة واحدة عند أول إعداد
  Future<void> createInitialBatch(int count) async {
    final batch = db.batch();
    for (var i = 1; i <= count; i++) {
      batch.insert('partitions', {
        'name': 'Partition $i',
        'device_type': 'PS4',
        'status': PartitionStatus.available,
        'created_at': nowIso(),
      });
    }
    await batch.commit(noResult: true);
  }

  Future<int> create({
    required String name,
    required String deviceType,
    String? deviceModel,
    int? hourlyRatePiasters,
    required bool isVip,
    required String status,
    String? notes,
  }) async {
    return db.insert('partitions', {
      'name': name.trim(),
      'device_type': deviceType,
      'device_model': deviceModel,
      'hourly_rate_piasters': hourlyRatePiasters,
      'is_vip': isVip ? 1 : 0,
      'status': status,
      'notes': notes,
      'created_at': nowIso(),
    });
  }

  Future<void> update(Partition p) async {
    await db.update(
      'partitions',
      {
        'name': p.name,
        'device_type': p.deviceType,
        'device_model': p.deviceModel,
        'hourly_rate_piasters': p.hourlyRatePiasters,
        'is_vip': p.isVip ? 1 : 0,
        'status': p.status,
        'notes': p.notes,
      },
      where: 'id = ?',
      whereArgs: [p.id],
    );
  }

  /// الحذف النهائي مسموح فقط لوحدة بلا أي سجل — غير ذلك تُؤرشف (القسم 5.4)
  Future<String> deleteOrArchive(int id) async {
    final used = await db.rawQuery(
      '''SELECT
           (SELECT COUNT(*) FROM sessions WHERE partition_id = ?) +
           (SELECT COUNT(*) FROM invoices i JOIN sessions s ON s.id = i.session_id WHERE s.partition_id = ?)
         AS c''',
      [id, id],
    );
    final count = (used.first['c'] as int?) ?? 0;
    if (count > 0) {
      await db.update('partitions', {'is_archived': 1, 'status': PartitionStatus.disabled},
          where: 'id = ?', whereArgs: [id]);
      return 'archived';
    }
    await db.delete('partitions', where: 'id = ?', whereArgs: [id]);
    return 'deleted';
  }
}

class ProductsRepo {
  final Database db;
  ProductsRepo(this.db);

  /// كل المنتجات للأدمن
  Future<List<Product>> all() async {
    final rows = await db.query('products', orderBy: 'category, name');
    return rows.map(Product.fromRow).toList();
  }

  /// المنيو المتاح للبيع — النشطة فقط (P-4)
  Future<List<Product>> activeMenu() async {
    final rows = await db.query('products',
        where: 'is_active = 1', orderBy: 'category, name');
    return rows.map(Product.fromRow).toList();
  }

  Future<int> create(
      {required String name,
      required String category,
      required int pricePiasters}) async {
    final now = nowIso();
    return db.insert('products', {
      'name': name.trim(),
      'category': category,
      'price_piasters': pricePiasters,
      'is_active': 1,
      'created_at': now,
      'updated_at': now,
    });
  }

  Future<void> update(
      {required int id,
      required String name,
      required String category,
      required int pricePiasters}) async {
    await db.update(
      'products',
      {
        'name': name.trim(),
        'category': category,
        'price_piasters': pricePiasters,
        'updated_at': nowIso(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// الإيقاف بدل الحذف النهائي — يحافظ على السجل المالي (القسم 6.2)
  Future<void> setActive(int id, bool active) async {
    await db.update('products',
        {'is_active': active ? 1 : 0, 'updated_at': nowIso()},
        where: 'id = ?', whereArgs: [id]);
  }
}

class SessionsRepo {
  final Database db;
  SessionsRepo(this.db);

  Future<GameSession?> activeForPartition(int partitionId) async {
    final rows = await db.query('sessions',
        where: 'partition_id = ? AND status IN (?, ?)',
        whereArgs: [partitionId, SessionStatus.active, SessionStatus.paused]);
    if (rows.isEmpty) return null;
    return GameSession.fromRow(rows.first);
  }

  /// كل الجلسات النشطة/الموقوفة — للاستعادة بعد إعادة التشغيل
  Future<List<GameSession>> allActive() async {
    final rows = await db.query('sessions',
        where: 'status IN (?, ?)',
        whereArgs: [SessionStatus.active, SessionStatus.paused]);
    return rows.map(GameSession.fromRow).toList();
  }

  Future<GameSession?> byId(int id) async {
    final rows = await db.query('sessions', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    return GameSession.fromRow(rows.first);
  }

  Future<int> start({
    required int partitionId,
    required int employeeId,
    required String sessionType,
    required int playersCount,
    required int hourlyRatePiasters,
    int? plannedMinutes,
  }) async {
    return db.insert('sessions', {
      'partition_id': partitionId,
      'employee_id': employeeId,
      'session_type': sessionType,
      'players_count': playersCount,
      'hourly_rate_piasters': hourlyRatePiasters,
      'planned_minutes': plannedMinutes,
      'start_time': nowIso(),
      'status': SessionStatus.active,
      'created_at': nowIso(),
    });
  }

  Future<void> pause(int sessionId) async {
    await db.update(
      'sessions',
      {'status': SessionStatus.paused, 'pause_start': nowIso()},
      where: 'id = ? AND status = ?',
      whereArgs: [sessionId, SessionStatus.active],
    );
  }

  Future<void> resume(int sessionId) async {
    final s = await byId(sessionId);
    if (s == null || s.pauseStart == null) return;
    final extra = DateTime.now().difference(s.pauseStart!).inSeconds;
    await db.update(
      'sessions',
      {
        'status': SessionStatus.active,
        'pause_start': null,
        'paused_seconds': s.pausedSeconds + extra,
      },
      where: 'id = ?',
      whereArgs: [sessionId],
    );
  }

  /// إنهاء الجلسة — يقفل بنودها نهائيًا (القسم 7.4.2)
  Future<void> end(int sessionId) async {
    final s = await byId(sessionId);
    if (s == null) return;
    var paused = s.pausedSeconds;
    if (s.pauseStart != null) {
      paused += DateTime.now().difference(s.pauseStart!).inSeconds;
    }
    await db.update(
      'sessions',
      {
        'status': SessionStatus.completed,
        'end_time': nowIso(),
        'pause_start': null,
        'paused_seconds': paused,
      },
      where: 'id = ?',
      whereArgs: [sessionId],
    );
  }
}

class OrderItemsRepo {
  final Database db;
  OrderItemsRepo(this.db);

  Future<List<OrderItem>> forSession(int sessionId,
      {bool includeRemoved = false}) async {
    final rows = await db.query('order_items',
        where: includeRemoved
            ? 'session_id = ?'
            : 'session_id = ? AND is_removed = 0',
        whereArgs: [sessionId],
        orderBy: 'id');
    return rows.map(OrderItem.fromRow).toList();
  }

  Future<int> sumForSession(int sessionId) async {
    final r = await db.rawQuery(
      'SELECT COALESCE(SUM(line_total_piasters), 0) AS s FROM order_items WHERE session_id = ? AND is_removed = 0',
      [sessionId],
    );
    return (r.first['s'] as int?) ?? 0;
  }

  /// العملية الفرعية 3.1 — إضافة بند بسعر المنتج وقت الإضافة (Snapshot)
  Future<int> add({
    required int sessionId,
    required Product product,
    required int quantity,
    required String addedBy,
  }) async {
    return db.insert('order_items', {
      'session_id': sessionId,
      'product_id': product.id,
      'product_name_snapshot': product.name,
      'unit_price_piasters_snapshot': product.pricePiasters,
      'quantity': quantity,
      'line_total_piasters': product.pricePiasters * quantity,
      'added_by': addedBy,
      'added_at': nowIso(),
    });
  }

  Future<void> remove(int itemId, {String? reason}) async {
    await db.update(
      'order_items',
      {'is_removed': 1, 'removed_reason': reason, 'removed_at': nowIso()},
      where: 'id = ?',
      whereArgs: [itemId],
    );
  }
}

class InvoicesRepo {
  final Database db;
  InvoicesRepo(this.db);

  Future<int> create(Invoice inv) async {
    return db.insert('invoices', {
      'session_id': inv.sessionId,
      'employee_id': inv.employeeId,
      'shift_id': inv.shiftId,
      'partition_name': inv.partitionName,
      'play_amount_piasters': inv.playAmountPiasters,
      'products_amount_piasters': inv.productsAmountPiasters,
      'discount_piasters': inv.discountPiasters,
      'discount_reason': inv.discountReason,
      'total_piasters': inv.totalPiasters,
      'payment_method': inv.paymentMethod,
      'cash_part_piasters': inv.cashPartPiasters,
      'electronic_part_piasters': inv.electronicPartPiasters,
      'billable_minutes': inv.billableMinutes,
      'created_at': nowIso(),
    });
  }

  Future<Invoice?> byId(int id) async {
    final rows = await db.query('invoices', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    return Invoice.fromRow(rows.first);
  }

  Future<List<Invoice>> inPeriod(DateTime from, DateTime to) async {
    final rows = await db.query('invoices',
        where: 'created_at >= ? AND created_at < ?',
        whereArgs: [from.toIso8601String(), to.toIso8601String()],
        orderBy: 'id DESC');
    return rows.map(Invoice.fromRow).toList();
  }
}

class CashboxRepo {
  final Database db;
  CashboxRepo(this.db);

  Future<Shift?> openShift() async {
    final rows = await db
        .query('shifts', where: 'status = ?', whereArgs: ['open']);
    if (rows.isEmpty) return null;
    return Shift.fromRow(rows.first);
  }

  Future<int> open(int employeeId, int openingBalancePiasters) async {
    return db.insert('shifts', {
      'employee_id': employeeId,
      'opened_at': nowIso(),
      'opening_balance_piasters': openingBalancePiasters,
      'expected_balance_piasters': openingBalancePiasters,
      'status': 'open',
    });
  }

  Future<void> addMovement({
    required int shiftId,
    required int employeeId,
    required String type,
    required int amountPiasters,
    String? note,
  }) async {
    await db.transaction((txn) async {
      await txn.insert('cash_movements', {
        'shift_id': shiftId,
        'employee_id': employeeId,
        'type': type,
        'amount_piasters': amountPiasters,
        'note': note,
        'created_at': nowIso(),
      });
      final shift = await txn.query('shifts',
          where: 'id = ?', whereArgs: [shiftId]);
      var expected =
          (shift.first['expected_balance_piasters'] as int?) ?? 0;
      if (type == CashMovementTypes.deposit) {
        expected += amountPiasters;
      } else {
        expected -= amountPiasters;
      }
      await txn.update('shifts', {'expected_balance_piasters': expected},
          where: 'id = ?', whereArgs: [shiftId]);
    });
  }

  /// إضافة مقبوضات فاتورة نقدية (أو الجزء النقدي من مختلط) للوردية المفتوحة
  Future<void> registerInvoiceCash(int? shiftId, int cashPiasters) async {
    if (shiftId == null || cashPiasters <= 0) return;
    await db.rawUpdate(
      'UPDATE shifts SET expected_balance_piasters = expected_balance_piasters + ? WHERE id = ? AND status = ?',
      [cashPiasters, shiftId, 'open'],
    );
  }

  Future<void> close(int shiftId, int actualBalancePiasters) async {
    final rows =
        await db.query('shifts', where: 'id = ?', whereArgs: [shiftId]);
    if (rows.isEmpty) return;
    final expected = (rows.first['expected_balance_piasters'] as int?) ?? 0;
    await db.update(
      'shifts',
      {
        'closed_at': nowIso(),
        'actual_balance_piasters': actualBalancePiasters,
        'difference_piasters': actualBalancePiasters - expected,
        'status': 'closed',
      },
      where: 'id = ?',
      whereArgs: [shiftId],
    );
  }

  Future<List<Shift>> history({int limit = 50}) async {
    final rows = await db.query('shifts', orderBy: 'id DESC', limit: limit);
    return rows.map(Shift.fromRow).toList();
  }

  Future<List<Map<String, Object?>>> movementsForShift(int shiftId) async {
    return db.query('cash_movements',
        where: 'shift_id = ?', whereArgs: [shiftId], orderBy: 'id DESC');
  }
}
