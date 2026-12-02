/// ثوابت النظام — الأدوار والحالات والفئات الثابتة حسب SRS
library;

class Roles {
  static const admin = 'admin';
  static const manager = 'manager';
  static const cashier = 'cashier';

  static String label(String role) => switch (role) {
        admin => 'أدمن',
        manager => 'مدير',
        cashier => 'كاشير',
        _ => role,
      };
}

class PartitionStatus {
  static const available = 'available';
  static const maintenance = 'maintenance';
  static const disabled = 'disabled';
}

/// حالة العرض للجهاز = حالته التعريفية + وجود جلسة نشطة
enum StationVisualState { available, running, paused, maintenance, disabled }

class SessionStatus {
  static const active = 'active';
  static const paused = 'paused';
  static const completed = 'completed';
  static const cancelled = 'cancelled';
}

class SessionTypes {
  static const payAsYouPlay = 'payg';
  static const fixedDuration = 'fixed';
  static const open = 'open';

  static String label(String t) => switch (t) {
        payAsYouPlay => 'حسب اللعب',
        fixedDuration => 'مدة محددة',
        open => 'مفتوحة',
        _ => t,
      };
}

/// الفئات الأربع الثابتة للمنتجات (القسم 6.1)
class Categories {
  static const hot = 'hot';
  static const cold = 'cold';
  static const food = 'food';
  static const snack = 'snack';

  static const all = [hot, cold, food, snack];

  static String label(String c) => switch (c) {
        hot => 'مشروبات ساخنة',
        cold => 'مشروبات ساقعة',
        food => 'مأكولات',
        snack => 'سناكس',
        _ => c,
      };
}

class PaymentMethods {
  static const cash = 'cash';
  static const electronic = 'electronic';
  static const mixed = 'mixed';

  static String label(String m) => switch (m) {
        cash => 'نقدي',
        electronic => 'إلكتروني',
        mixed => 'مختلط',
        _ => m,
      };
}

class CashMovementTypes {
  static const deposit = 'deposit';
  static const withdraw = 'withdraw';
  static const expense = 'expense';

  static String label(String t) => switch (t) {
        deposit => 'إيداع',
        withdraw => 'سحب',
        expense => 'مصروف',
        _ => t,
      };
}

/// مفاتيح الإعدادات في جدول settings
class SettingKeys {
  static const adminHash = 'admin_password_hash';
  static const adminSalt = 'admin_password_salt';
  static const setupDone = 'setup_done';
  static const baseHourly = 'base_hourly_piasters';
  static const vipHourly = 'vip_hourly_piasters';
  static const groupMode = 'group_mode'; // 'fixed' | 'percent'
  static const groupExtraPiasters = 'group_extra_piasters';
  static const groupExtraPercent = 'group_extra_percent';
  static const rounding = 'rounding'; // 'minute' | '5' | '15'
  static const minSessionMinutes = 'min_session_minutes';
  static const minCharge = 'min_charge_piasters';
  static const autoLockMinutes = 'auto_lock_minutes';
  static const shopName = 'shop_name';
  static const backupPath = 'backup_path';
  static const backupKeepCount = 'backup_keep_count';
  static const lastBackupAt = 'last_backup_at';
}
