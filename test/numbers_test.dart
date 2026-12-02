import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:playhub_manager/core/money.dart';
import 'package:playhub_manager/core/numbers.dart';
import 'package:playhub_manager/core/time_utils.dart';

/// قاعدة دائمة: كل الأرقام في التطبيق غربية (0-9)، أبدًا مشرقية (٠-٩).
void main() {
  test('toWesternDigits converts Eastern + extended Arabic-Indic digits', () {
    expect(toWesternDigits('١٢٣.٤٥'), '123.45');
    expect(toWesternDigits('۰۱۲۳'), '0123');
    expect(toWesternDigits('السعر ١٢٠ ج.م'), 'السعر 120 ج.م');
    expect(toWesternDigits('abc 123'), 'abc 123');
    expect(toWesternDigits(''), '');
  });

  test('prices render Western digits only', () {
    for (final v in [0, 50, 6000, 6050, 12345, 999999]) {
      final s = formatPiasters(v);
      expect(s.contains(RegExp(r'[٠-٩۰-۹]')), isFalse, reason: s);
      expect(s, contains(RegExp(r'[0-9]')));
    }
    expect(formatPiasters(6000), '60 ج.م');
    expect(formatPiasters(6050), '60.50 ج.م');
    expect(formatPiastersPlain(6000), '60');
  });

  test('timers render Western digits only', () {
    expect(formatDuration(3661), '01:01:01');
    expect(formatDuration(0), '00:00:00');
    expect(formatDuration(86399), '23:59:59');
    expect(formatDuration(599), '00:09:59');
  });

  test("DateFormat for ar prints Western digits after the startup call",
      () async {
    // بيانات اللغة العربية غير مهيأة في بيئة الاختبار (في التطبيق الحقيقي
    // تهيئها flutter_localizations) — نهيئها هنا أولًا.
    await initializeDateFormatting('ar', null);
    DateFormat.useNativeDigitsByDefaultFor('ar', false);
    final s = DateFormat('yyyy-MM-dd', 'ar').format(DateTime(2026, 12, 2));
    expect(s, '2026-12-02');
    final stamp =
        DateFormat('yyyyMMdd_HHmmss', 'ar').format(DateTime(2026, 12, 2, 3, 4, 5));
    expect(stamp, '20261202_030405');
  });
}
