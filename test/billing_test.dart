import 'package:flutter_test/flutter_test.dart';
import 'package:playhub_manager/data/models.dart';
import 'package:playhub_manager/services/billing.dart';
import 'package:playhub_manager/state/providers.dart';

void main() {
  const pricing = PricingConfig(
      baseHourly: 6000, vipHourly: 0, groupMode: 'fixed', groupExtraPiasters: 0,
      groupExtraPercent: 0, rounding: 'minute', minSessionMinutes: 0, minChargePiasters: 0);
  GameSession mk(String type) => GameSession(
      id: 1, partitionId: 1, employeeId: 1, sessionType: type, playersCount: 1,
      hourlyRatePiasters: 6000, plannedMinutes: 60,
      startTime: DateTime(2026, 1, 1, 10), pausedSeconds: 0, status: 'active');

  test('fixed session stops billing at planned time, stays open', () {
    final b = computeBill(session: mk('fixed'), pricing: pricing,
        productsPiasters: 0, now: DateTime(2026, 1, 1, 13));
    expect(b.elapsedSeconds, 3600);
    expect(b.billableMinutes, 60);
    expect(b.playPiasters, 6000);
  });
  test('payg keeps counting', () {
    final b = computeBill(session: mk('payg'), pricing: pricing,
        productsPiasters: 0, now: DateTime(2026, 1, 1, 12));
    expect(b.billableMinutes, 120);
  });

  GameSession mkFixed({required DateTime start, String status = 'active'}) =>
      GameSession(
          id: 1, partitionId: 1, employeeId: 1, sessionType: 'fixed',
          playersCount: 1, hourlyRatePiasters: 6000, plannedMinutes: 60,
          startTime: start, pausedSeconds: 0, status: status);

  test('isFixedExpiredAt: fixed session past planned time is expired', () {
    final s = mkFixed(start: DateTime(2026, 1, 1, 10));
    expect(s.isFixedExpiredAt(DateTime(2026, 1, 1, 11)), isTrue);
    expect(s.isFixedExpiredAt(DateTime(2026, 1, 1, 10, 59)), isFalse);
  });
  test('isFixedExpiredAt: payg never expires', () {
    expect(mk('payg').isFixedExpiredAt(DateTime(2026, 1, 1, 13)), isFalse);
  });
  test('isFixedExpiredAt: completed fixed session is not expired', () {
    final s = mkFixed(start: DateTime(2026, 1, 1, 10), status: 'completed');
    expect(s.isFixedExpiredAt(DateTime(2026, 1, 1, 13)), isFalse);
  });
  test('isFixedExpiredAt: paused fixed session past planned time is expired',
      () {
    final s = mkFixed(start: DateTime(2026, 1, 1, 10), status: 'paused');
    expect(s.isFixedExpiredAt(DateTime(2026, 1, 1, 12)), isTrue);
  });
}
