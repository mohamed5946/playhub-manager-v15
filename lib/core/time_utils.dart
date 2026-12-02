/// حساب مدة الجلسة وسياسات التقريب — القسم 7.3
library;

import 'numbers.dart';

/// دقائق قابلة للفوترة من مدة فعلية بالثواني حسب سياسة التقريب
/// rounding: 'minute' | '5' | '15'
int billableMinutes(int elapsedSeconds, String rounding, int minMinutes) {
  var minutes = (elapsedSeconds + 59) ~/ 60; // تقريب لأعلى دقيقة
  final step = rounding == '15' ? 15 : (rounding == '5' ? 5 : 1);
  if (step > 1) {
    minutes = ((minutes + step - 1) ~/ step) * step;
  }
  if (minutes < minMinutes) minutes = minMinutes;
  return minutes;
}

/// مبلغ اللعب بالقرش = الدقائق ÷ 60 × سعر الساعة (تقريب لأقرب قرش)
int playAmountPiasters(int minutes, int hourlyPiasters) {
  return (minutes * hourlyPiasters + 30) ~/ 60;
}

/// سعر الساعة المطبق على جلسة جماعية:
/// mode 'fixed': base + extra × (لاعبون - 1)
/// mode 'percent': base + base×percent/100 × (لاعبون - 1)
int hourlyForPlayers(int baseHourly, int players, String mode,
    int extraPiasters, int extraPercent) {
  if (players <= 1) return baseHourly;
  final extra = players - 1;
  if (mode == 'percent') {
    return baseHourly + ((baseHourly * extraPercent + 50) ~/ 100) * extra;
  }
  return baseHourly + extraPiasters * extra;
}

String formatDuration(int totalSeconds) {
  final h = totalSeconds ~/ 3600;
  final m = (totalSeconds % 3600) ~/ 60;
  final s = totalSeconds % 60;
  String two(int v) => v.toString().padLeft(2, '0');
  return toWesternDigits('${two(h)}:${two(m)}:${two(s)}');
}
