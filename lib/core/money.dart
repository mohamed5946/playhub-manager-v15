/// أدوات المبالغ — كل المبالغ تُخزّن بالقرش (piasters) كعدد صحيح
library;

import 'numbers.dart';

/// تحويل قرش → نص «123.45 ج.م»
String formatPiasters(int piasters) {
  final pounds = piasters / 100.0;
  final s = pounds.toStringAsFixed(2);
  // إخفاء الكسر إذا كان صفرًا: 120 ج.م بدل 120.00 ج.م
  final trimmed = s.endsWith('.00') ? s.substring(0, s.length - 3) : s;
  return toWesternDigits('$trimmed ج.م');
}

/// تحويل قرش → نص رقمي فقط بدون عملة
String formatPiastersPlain(int piasters) {
  final pounds = piasters / 100.0;
  final s = pounds.toStringAsFixed(2);
  return toWesternDigits(s.endsWith('.00') ? s.substring(0, s.length - 3) : s);
}

/// تحويل نص إدخال (بالجنيه) → قرش. يقبل «12.5» أو «12». يرجع null لو غير صالح.
int? parsePoundsToPiasters(String input) {
  final cleaned = input.trim().replaceAll(',', '.');
  if (cleaned.isEmpty) return null;
  final v = double.tryParse(cleaned);
  if (v == null || v < 0) return null;
  return (v * 100).round();
}
