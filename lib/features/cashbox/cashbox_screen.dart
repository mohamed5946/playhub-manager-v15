/// الخزنة والورديات (القسم 9)
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../core/money.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../../widgets/dialogs.dart';

class CashboxScreen extends ConsumerStatefulWidget {
  const CashboxScreen({super.key});

  @override
  ConsumerState<CashboxScreen> createState() => _CashboxScreenState();
}

class _CashboxScreenState extends ConsumerState<CashboxScreen> {
  List<Map<String, Object?>> _moves = [];
  List<Shift> _history = [];

  Future<void> _load() async {
    final repo = ref.read(cashboxRepoProvider);
    final shift = await repo.openShift();
    final moves = shift == null ? <Map<String, Object?>>[] : await repo.movementsForShift(shift.id);
    final hist = await repo.history();
    if (mounted) {
      setState(() {
        _moves = moves;
        _history = hist;
      });
    }
  }

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  Future<void> _log(String action, String details) async {
    final u = ref.read(authProvider).user!;
    await ref.read(auditRepoProvider).log(
        actorName: u.displayName,
        actorRole: u.role,
        action: action,
        entity: 'shift',
        details: details);
  }

  Future<void> _open() async {
    final amt = await askMoney(context, 'فتح وردية', label: 'رصيد افتتاحي (ج.م)');
    if (amt == null) return;
    final u = ref.read(authProvider).user!;
    await ref.read(cashboxRepoProvider).open(u.id, amt);
    await _log('shift_open', formatPiasters(amt));
    ref.invalidate(openShiftProvider);
    await _load();
  }

  Future<void> _movement(Shift shift, String type) async {
    final amt = await askMoney(context, CashMovementTypes.label(type), allowZero: false);
    if (amt == null || !mounted) return;
    final note = await askText(context, 'ملاحظة / سبب', label: 'السبب');
    if (note == null || !mounted) return;
    if (note.isEmpty) {
      showBlocked(context, 'السبب مطلوب لكل حركة خزنة');
      return;
    }
    if (type != CashMovementTypes.deposit && amt > shift.expectedBalancePiasters) {
      showBlocked(context, 'المبلغ أكبر من الرصيد المتوقع في الخزنة');
      return;
    }
    final u = ref.read(authProvider).user!;
    await ref.read(cashboxRepoProvider).addMovement(
        shiftId: shift.id, employeeId: u.id, type: type, amountPiasters: amt, note: note);
    await _log('cash_$type', '${formatPiasters(amt)} - $note');
    ref.invalidate(openShiftProvider);
    await _load();
  }

  Future<void> _close(Shift shift) async {
    final active = await ref.read(sessionsRepoProvider).allActive();
    if (active.isNotEmpty) {
      if (mounted) {
        showBlocked(context, 'لا يمكن إغلاق الوردية وهناك ${active.length} جلسة نشطة. أنهِها أولًا');
      }
      return;
    }
    if (!mounted) return;
    final amt = await askMoney(context, 'إغلاق الوردية', label: 'الرصيد الفعلي في الدرج (ج.م)');
    if (amt == null) return;
    await ref.read(cashboxRepoProvider).close(shift.id, amt);
    final diff = amt - shift.expectedBalancePiasters;
    await _log('shift_close', 'diff=${formatPiasters(diff)}');
    ref.invalidate(openShiftProvider);
    if (mounted) {
      showAppSnack(context,
          diff == 0 ? 'تم إغلاق الوردية، الرصيد مطابق' : 'تم الإغلاق. الفرق: ${formatPiasters(diff)}',
          error: diff != 0);
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final shift = ref.watch(openShiftProvider).valueOrNull;
    return StaggeredList(children: [
      const SectionTitle('الخزنة'),
      if (shift == null)
        Raised3D(
          padding: const EdgeInsets.all(28),
          child: Row(children: [
            const Icon(Icons.lock_outline_rounded, size: 38, color: AppColors.accent),
            const SizedBox(width: 16),
            const Expanded(child: Text('لا توجد وردية مفتوحة. افتح وردية لبدء استقبال المدفوعات.')),
            FilledButton(onPressed: _open, child: const Text('فتح وردية')),
          ]),
        )
      else ...[
        Row(children: [
          Expanded(child: _stat('الرصيد المتوقع', formatPiasters(shift.expectedBalancePiasters), AppColors.accent)),
          const SizedBox(width: 18),
          Expanded(child: _stat('الرصيد الافتتاحي', formatPiasters(shift.openingBalancePiasters), AppColors.running)),
        ]),
        const SizedBox(height: 18),
        Wrap(spacing: 12, children: [
          FilledButton.tonal(onPressed: () => _movement(shift, CashMovementTypes.deposit), child: const Text('إيداع')),
          FilledButton.tonal(onPressed: () => _movement(shift, CashMovementTypes.withdraw), child: const Text('سحب')),
          FilledButton.tonal(onPressed: () => _movement(shift, CashMovementTypes.expense), child: const Text('مصروف')),
          FilledButton(onPressed: () => _close(shift), child: const Text('إغلاق الوردية')),
        ]),
        const SizedBox(height: 18),
        const SectionTitle('حركات الوردية'),
        for (final m in _moves)
          Raised3D(
            radius: 20,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            child: Row(children: [
              Text(CashMovementTypes.label(m['type'] as String), style: const TextStyle(fontSize: 17)),
              const SizedBox(width: 12),
              Expanded(child: Text((m['note'] as String?) ?? '', style: const TextStyle(color: AppColors.textMuted))),
              Text(formatPiasters(m['amount_piasters'] as int), style: const TextStyle(fontWeight: FontWeight.w700)),
            ]),
          ),
      ],
      const SizedBox(height: 22),
      const SectionTitle('سجل الورديات'),
      for (final s in _history)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Raised3D(
            radius: 20,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            child: Row(children: [
              Text('وردية #${s.id}', style: const TextStyle(fontSize: 17)),
              const SizedBox(width: 16),
              Text(s.openedAt.toString().substring(0, 16), style: const TextStyle(color: AppColors.textMuted)),
              const Spacer(),
              if (s.status == 'open')
                const StatusChip(label: 'مفتوحة', color: AppColors.success, icon: Icons.lock_open_rounded)
              else
                Text('فرق: ${formatPiasters(s.differencePiasters ?? 0)}',
                    style: TextStyle(
                        color: (s.differencePiasters ?? 0) == 0 ? AppColors.success : AppColors.danger,
                        fontWeight: FontWeight.w700)),
            ]),
          ),
        ),
    ]);
  }

  Widget _stat(String label, String value, Color c) => Raised3D(
        accent: c,
        padding: const EdgeInsets.all(22),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(color: AppColors.textMuted, fontSize: 15)),
          const SizedBox(height: 8),
          AnimatedMoney(value, style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: c)),
        ]),
      );
}
