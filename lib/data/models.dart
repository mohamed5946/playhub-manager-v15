/// نماذج البيانات — طبقة Data حسب معمارية القسم 14.2
library;

import '../core/constants.dart';

class AppUser {
  final int id;
  final String username;
  final String displayName;
  final String passwordHash;
  final String passwordSalt;
  final String role;
  final bool mustChangePassword;
  final bool isActive;
  final int failedAttempts;
  final DateTime? lockedUntil;

  const AppUser({
    required this.id,
    required this.username,
    required this.displayName,
    required this.passwordHash,
    required this.passwordSalt,
    required this.role,
    required this.mustChangePassword,
    required this.isActive,
    this.failedAttempts = 0,
    this.lockedUntil,
  });

  factory AppUser.fromRow(Map<String, Object?> r) => AppUser(
        id: r['id'] as int,
        username: r['username'] as String,
        displayName: r['display_name'] as String,
        passwordHash: r['password_hash'] as String,
        passwordSalt: r['password_salt'] as String,
        role: r['role'] as String,
        mustChangePassword: (r['must_change_password'] as int) == 1,
        isActive: (r['is_active'] as int) == 1,
        failedAttempts: (r['failed_attempts'] as int?) ?? 0,
        lockedUntil: r['locked_until'] != null
            ? DateTime.tryParse(r['locked_until'] as String)
            : null,
      );
}

class Partition {
  final int id;
  final String name;
  final String deviceType;
  final String? deviceModel;
  final int? hourlyRatePiasters;
  final bool isVip;
  final String status;
  final String? notes;
  final bool isArchived;

  const Partition({
    required this.id,
    required this.name,
    required this.deviceType,
    this.deviceModel,
    this.hourlyRatePiasters,
    required this.isVip,
    required this.status,
    this.notes,
    required this.isArchived,
  });

  factory Partition.fromRow(Map<String, Object?> r) => Partition(
        id: r['id'] as int,
        name: r['name'] as String,
        deviceType: r['device_type'] as String,
        deviceModel: r['device_model'] as String?,
        hourlyRatePiasters: r['hourly_rate_piasters'] as int?,
        isVip: (r['is_vip'] as int) == 1,
        status: r['status'] as String,
        notes: r['notes'] as String?,
        isArchived: (r['is_archived'] as int) == 1,
      );
}

class Product {
  final int id;
  final String name;
  final String category;
  final int pricePiasters;
  final bool isActive;

  const Product({
    required this.id,
    required this.name,
    required this.category,
    required this.pricePiasters,
    required this.isActive,
  });

  factory Product.fromRow(Map<String, Object?> r) => Product(
        id: r['id'] as int,
        name: r['name'] as String,
        category: r['category'] as String,
        pricePiasters: r['price_piasters'] as int,
        isActive: (r['is_active'] as int) == 1,
      );
}

class GameSession {
  final int id;
  final int partitionId;
  final int employeeId;
  final String sessionType;
  final int playersCount;
  final int hourlyRatePiasters; // Price Snapshot — لا يتغير أبدًا
  final int? plannedMinutes;
  final DateTime startTime;
  final int pausedSeconds;
  final DateTime? pauseStart;
  final DateTime? endTime;
  final String status;

  const GameSession({
    required this.id,
    required this.partitionId,
    required this.employeeId,
    required this.sessionType,
    required this.playersCount,
    required this.hourlyRatePiasters,
    this.plannedMinutes,
    required this.startTime,
    required this.pausedSeconds,
    this.pauseStart,
    this.endTime,
    required this.status,
  });

  factory GameSession.fromRow(Map<String, Object?> r) => GameSession(
        id: r['id'] as int,
        partitionId: r['partition_id'] as int,
        employeeId: r['employee_id'] as int,
        sessionType: r['session_type'] as String,
        playersCount: r['players_count'] as int,
        hourlyRatePiasters: r['hourly_rate_piasters'] as int,
        plannedMinutes: r['planned_minutes'] as int?,
        startTime: DateTime.parse(r['start_time'] as String),
        pausedSeconds: r['paused_seconds'] as int,
        pauseStart: r['pause_start'] != null
            ? DateTime.parse(r['pause_start'] as String)
            : null,
        endTime: r['end_time'] != null
            ? DateTime.parse(r['end_time'] as String)
            : null,
        status: r['status'] as String,
      );

  /// المدة الفعلية المحتسبة من الأوقات المسجلة (لا تعتمد على عدّاد شاشة)
  int elapsedSecondsAt(DateTime now) {
    final end = endTime ?? now;
    var total = end.difference(startTime).inSeconds - pausedSeconds;
    if (pauseStart != null && endTime == null) {
      total -= now.difference(pauseStart!).inSeconds;
    }
    return total < 0 ? 0 : total;
  }

  int get plannedSeconds => (plannedMinutes ?? 0) * 60;

  /// هل انتهى وقت الجلسة محددة المدة وهي ما زالت مفتوحة بانتظار الدفع؟
  /// (الحساب يتوقف عند المدة المخططة، لكن الجلسة لا تُقفل لوحدها)
  bool isFixedExpiredAt(DateTime now) {
    if (sessionType != SessionTypes.fixedDuration || plannedMinutes == null) {
      return false;
    }
    if (status != SessionStatus.active && status != SessionStatus.paused) {
      return false;
    }
    return elapsedSecondsAt(now) >= plannedSeconds;
  }
}

class OrderItem {
  final int id;
  final int sessionId;
  final int productId;
  final String productNameSnapshot;
  final int unitPricePiastersSnapshot;
  final int quantity;
  final int lineTotalPiasters;
  final String addedBy;
  final DateTime addedAt;
  final bool isRemoved;

  const OrderItem({
    required this.id,
    required this.sessionId,
    required this.productId,
    required this.productNameSnapshot,
    required this.unitPricePiastersSnapshot,
    required this.quantity,
    required this.lineTotalPiasters,
    required this.addedBy,
    required this.addedAt,
    required this.isRemoved,
  });

  factory OrderItem.fromRow(Map<String, Object?> r) => OrderItem(
        id: r['id'] as int,
        sessionId: r['session_id'] as int,
        productId: r['product_id'] as int,
        productNameSnapshot: r['product_name_snapshot'] as String,
        unitPricePiastersSnapshot: r['unit_price_piasters_snapshot'] as int,
        quantity: r['quantity'] as int,
        lineTotalPiasters: r['line_total_piasters'] as int,
        addedBy: r['added_by'] as String,
        addedAt: DateTime.parse(r['added_at'] as String),
        isRemoved: (r['is_removed'] as int) == 1,
      );
}

class Invoice {
  final int id;
  final int sessionId;
  final int employeeId;
  final int? shiftId;
  final String partitionName;
  final int playAmountPiasters;
  final int productsAmountPiasters;
  final int discountPiasters;
  final String? discountReason;
  final int totalPiasters;
  final String paymentMethod;
  final int cashPartPiasters;
  final int electronicPartPiasters;
  final int billableMinutes;
  final DateTime createdAt;

  const Invoice({
    required this.id,
    required this.sessionId,
    required this.employeeId,
    this.shiftId,
    required this.partitionName,
    required this.playAmountPiasters,
    required this.productsAmountPiasters,
    required this.discountPiasters,
    this.discountReason,
    required this.totalPiasters,
    required this.paymentMethod,
    required this.cashPartPiasters,
    required this.electronicPartPiasters,
    required this.billableMinutes,
    required this.createdAt,
  });

  factory Invoice.fromRow(Map<String, Object?> r) => Invoice(
        id: r['id'] as int,
        sessionId: r['session_id'] as int,
        employeeId: r['employee_id'] as int,
        shiftId: r['shift_id'] as int?,
        partitionName: r['partition_name'] as String,
        playAmountPiasters: r['play_amount_piasters'] as int,
        productsAmountPiasters: r['products_amount_piasters'] as int,
        discountPiasters: r['discount_piasters'] as int,
        discountReason: r['discount_reason'] as String?,
        totalPiasters: r['total_piasters'] as int,
        paymentMethod: r['payment_method'] as String,
        cashPartPiasters: r['cash_part_piasters'] as int,
        electronicPartPiasters: r['electronic_part_piasters'] as int,
        billableMinutes: r['billable_minutes'] as int,
        createdAt: DateTime.parse(r['created_at'] as String),
      );
}

class Shift {
  final int id;
  final int employeeId;
  final DateTime openedAt;
  final int openingBalancePiasters;
  final DateTime? closedAt;
  final int expectedBalancePiasters;
  final int? actualBalancePiasters;
  final int? differencePiasters;
  final String status;

  const Shift({
    required this.id,
    required this.employeeId,
    required this.openedAt,
    required this.openingBalancePiasters,
    this.closedAt,
    required this.expectedBalancePiasters,
    this.actualBalancePiasters,
    this.differencePiasters,
    required this.status,
  });

  factory Shift.fromRow(Map<String, Object?> r) => Shift(
        id: r['id'] as int,
        employeeId: r['employee_id'] as int,
        openedAt: DateTime.parse(r['opened_at'] as String),
        openingBalancePiasters: r['opening_balance_piasters'] as int,
        closedAt: r['closed_at'] != null
            ? DateTime.parse(r['closed_at'] as String)
            : null,
        expectedBalancePiasters: r['expected_balance_piasters'] as int,
        actualBalancePiasters: r['actual_balance_piasters'] as int?,
        differencePiasters: r['difference_piasters'] as int?,
        status: r['status'] as String,
      );
}

class AuditEntry {
  final int id;
  final String actorName;
  final String actorRole;
  final String action;
  final String entity;
  final String? entityId;
  final String? details;
  final DateTime createdAt;

  const AuditEntry({
    required this.id,
    required this.actorName,
    required this.actorRole,
    required this.action,
    required this.entity,
    this.entityId,
    this.details,
    required this.createdAt,
  });

  factory AuditEntry.fromRow(Map<String, Object?> r) => AuditEntry(
        id: r['id'] as int,
        actorName: r['actor_name'] as String,
        actorRole: r['actor_role'] as String,
        action: r['action'] as String,
        entity: r['entity'] as String,
        entityId: r['entity_id'] as String?,
        details: r['details'] as String?,
        createdAt: DateTime.parse(r['created_at'] as String),
      );
}


class DiagnosticEntry {
  final int id;
  final String level;
  final String source;
  final String message;
  final DateTime createdAt;
  const DiagnosticEntry({
    required this.id,
    required this.level,
    required this.source,
    required this.message,
    required this.createdAt,
  });

  factory DiagnosticEntry.fromRow(Map<String, Object?> r) => DiagnosticEntry(
        id: r['id'] as int,
        level: r['level'] as String,
        source: r['source'] as String,
        message: r['message'] as String,
        createdAt: DateTime.parse(r['created_at'] as String),
      );
}
