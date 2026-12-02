/// حساب فاتورة الجلسة الحية والنهائية — القسم 7.3
library;

import '../core/constants.dart';
import '../core/time_utils.dart';
import '../data/models.dart';
import '../state/providers.dart';

class SessionBill {
  final int elapsedSeconds;
  final int billableMinutes;
  final int playPiasters;
  final int productsPiasters;
  const SessionBill({
    required this.elapsedSeconds,
    required this.billableMinutes,
    required this.playPiasters,
    required this.productsPiasters,
  });

  int get totalPiasters => playPiasters + productsPiasters;
}

/// يحسب الفاتورة عند لحظة [now] من الأوقات المسجلة (Timestamps)
SessionBill computeBill({
  required GameSession session,
  required PricingConfig pricing,
  required int productsPiasters,
  required DateTime now,
}) {
  var elapsed = session.elapsedSecondsAt(now);
  // الجلسة الثابتة: الحساب والعدّاد يقفان عند انتهاء المدة المحددة، لكن الجلسة
  // تبقى مفتوحة حتى يضغط الموظف "إنهاء ودفع" فلا تضيع الفلوس بلا فاتورة.
  final planned = session.plannedMinutes;
  final isFixed = session.sessionType == SessionTypes.fixedDuration &&
      planned != null &&
      planned > 0;
  if (isFixed && elapsed > planned * 60) elapsed = planned * 60;
  var minutes =
      billableMinutes(elapsed, pricing.rounding, pricing.minSessionMinutes);
  if (isFixed) {
    final cap = planned > pricing.minSessionMinutes
        ? planned
        : pricing.minSessionMinutes;
    if (minutes > cap) minutes = cap;
  }
  var play = playAmountPiasters(minutes, session.hourlyRatePiasters);
  if (elapsed == 0 && pricing.minSessionMinutes == 0) {
    play = 0;
  }
  if (play < pricing.minChargePiasters) play = pricing.minChargePiasters;
  return SessionBill(
    elapsedSeconds: elapsed,
    billableMinutes: minutes,
    playPiasters: play,
    productsPiasters: productsPiasters,
  );
}
