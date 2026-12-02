/// تفاصيل الـ Partition: بدء جلسة، عدّاد حي، منيو، إيقاف/استئناف، إنهاء ودفع (7.4)
library;

import 'dart:ui' show FontFeature, ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../core/gamepad_logo.dart';
import '../../core/money.dart';
import '../../core/theme.dart';
import '../../core/time_utils.dart';
import '../../data/database.dart';
import '../../data/models.dart';
import '../../services/billing.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../../widgets/dialogs.dart';
import 'stations_screen.dart' show visualFor;

class PartitionDetailScreen extends ConsumerStatefulWidget {
  final int partitionId;
  const PartitionDetailScreen({super.key, required this.partitionId});

  @override
  ConsumerState<PartitionDetailScreen> createState() => _PartitionDetailState();
}

class _PartitionDetailState extends ConsumerState<PartitionDetailScreen> {
  Partition? _partition;
  GameSession? _session;
  List<OrderItem> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final p = await ref.read(partitionsRepoProvider).byId(widget.partitionId);
    final s =
        await ref.read(sessionsRepoProvider).activeForPartition(widget.partitionId);
    final items = s == null
        ? <OrderItem>[]
        : await ref.read(orderItemsRepoProvider).forSession(s.id);
    if (!mounted) return;
    setState(() {
      _partition = p;
      _session = s;
      _items = items;
      _loading = false;
    });
    ref.invalidate(activeSessionsProvider);
  }

  Future<void> _audit(String action, {String? details}) async {
    final u = ref.read(authProvider).user!;
    await ref.read(auditRepoProvider).log(
        actorName: u.displayName,
        actorRole: u.role,
        action: action,
        entity: 'session',
        entityId: _session?.id.toString(),
        details: details);
  }

  Future<void> _startDialog() async {
    final p = _partition!;
    if (p.status != PartitionStatus.available) {
      showBlocked(context, 'لا يمكن بدء جلسة: الجهاز في حالة صيانة أو معطّل');
      return;
    }
    final active =
        await ref.read(sessionsRepoProvider).activeForPartition(p.id);
    if (!mounted) return;
    if (active != null) {
      showBlocked(context, 'يوجد جلسة نشطة بالفعل على هذا الجهاز');
      return;
    }
    var type = SessionTypes.payAsYouPlay;
    var players = 1;
    final minutesC = TextEditingController(text: '60');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text('بدء جلسة على ${p.name}'),
          content: SizedBox(
            width: 380,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              DropdownButtonFormField<String>(
                value: type,
                decoration: const InputDecoration(labelText: 'نوع الجلسة'),
                items: [
                  for (final t in [
                    SessionTypes.payAsYouPlay,
                    SessionTypes.fixedDuration,
                    SessionTypes.open
                  ])
                    DropdownMenuItem(value: t, child: Text(SessionTypes.label(t)))
                ],
                onChanged: (v) => setS(() => type = v!),
              ),
              const SizedBox(height: 12),
              if (type == SessionTypes.fixedDuration)
                TextField(
                    controller: minutesC,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'المدة (دقيقة)')),
              const SizedBox(height: 12),
              Row(children: [
                const Text('عدد اللاعبين'),
                const Spacer(),
                IconButton(
                    onPressed: players > 1 ? () => setS(() => players--) : null,
                    icon: const Icon(Icons.remove_circle_outline)),
                Text('$players',
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w700)),
                IconButton(
                    onPressed: players < 8 ? () => setS(() => players++) : null,
                    icon: const Icon(Icons.add_circle_outline)),
              ]),
            ]),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('إلغاء')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('ابدأ')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    int? planned;
    if (type == SessionTypes.fixedDuration) {
      planned = int.tryParse(minutesC.text.trim());
      if (planned == null || planned <= 0) {
        if (mounted) showBlocked(context, 'المدة المحددة غير صالحة');
        return;
      }
    }
    final pricing = await ref.read(pricingProvider.future);
    var rate = await ref.read(settingsRepoProvider).effectiveHourlyRate(p);
    // رسوم إضافية للمجموعات (لاعبان فأكثر) حسب إعدادات الأدمن — لا حقل سعر حر
    if (players > 1) {
      if (pricing.groupMode == 'percent') {
        rate += (rate * pricing.groupExtraPercent / 100).round();
      } else {
        rate += pricing.groupExtraPiasters;
      }
    }
    final user = ref.read(authProvider).user!;
    final id = await ref.read(sessionsRepoProvider).start(
        partitionId: p.id,
        employeeId: user.id,
        sessionType: type,
        playersCount: players,
        hourlyRatePiasters: rate,
        plannedMinutes: planned);
    await ref.read(auditRepoProvider).log(
        actorName: user.displayName,
        actorRole: user.role,
        action: 'session_start',
        entity: 'session',
        entityId: '$id');
    await _reload();
  }

  Future<void> _addFromMenu() async {
    final s = _session!;
    if (s.isFixedExpiredAt(DateTime.now())) {
      showBlocked(context,
          'انتهت مدة الجلسة المحددة. أنهِ الجلسة والدفع قبل إضافة أي طلب');
      return;
    }
    final menu = await ref.read(menuProvider.future);
    if (!mounted) return;
    final user = ref.read(authProvider).user!;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _MenuSheet(
        menu: menu,
        onAdd: (product, qty) async {
          await ref.read(orderItemsRepoProvider).add(
              sessionId: s.id,
              product: product,
              quantity: qty,
              addedBy: user.displayName);
          await _reload();
        },
      ),
    );
  }

  Future<void> _removeItem(OrderItem it) async {
    final user = ref.read(authProvider).user!;
    // الكاشير يحتاج موافقة الأدمن لحذف بند؛ الحذف يُسجَّل دائمًا
    if (user.role == Roles.cashier) {
      final ok = await askAdminApproval(
          context, ref, 'حذف بند «${it.productNameSnapshot}» يحتاج موافقة الأدمن');
      if (!ok) return;
    }
    if (!mounted) return;
    final reason = await askText(context, 'سبب الحذف', label: 'السبب');
    if (!mounted) return;
    if (reason == null) return;
    if (reason.isEmpty) {
      showBlocked(context, 'سبب الحذف مطلوب ولا يمكن حذف بند بدون سبب');
      return;
    }
    await ref.read(orderItemsRepoProvider).remove(it.id, reason: reason);
    await _audit('order_item_removed',
        details: '${it.productNameSnapshot} x${it.quantity}: $reason');
    await _reload();
  }

  Future<void> _togglePause() async {
    final s = _session!;
    final repo = ref.read(sessionsRepoProvider);
    if (s.status == SessionStatus.paused) {
      await repo.resume(s.id);
      await _audit('session_resume');
    } else {
      await repo.pause(s.id);
      await _audit('session_pause');
    }
    await _reload();
  }

  Future<void> _checkout() async {
    final s = _session!;
    final shift = await ref.read(cashboxRepoProvider).openShift();
    if (shift == null) {
      if (mounted) {
        showBlocked(context, 'لا توجد وردية مفتوحة. افتح الوردية من الخزنة قبل إنهاء الجلسة');
      }
      return;
    }
    final pricing = await ref.read(pricingProvider.future);
    final products = await ref.read(orderItemsRepoProvider).sumForSession(s.id);
    final bill = computeBill(
        session: s, pricing: pricing, productsPiasters: products, now: DateTime.now());
    if (!mounted) return;
    final res = await showDialog<_CheckoutResult>(
      context: context,
      builder: (ctx) => _CheckoutDialog(bill: bill, ref: ref),
    );
    if (res == null) return;
    final user = ref.read(authProvider).user!;
    final db = await ref.read(databaseProvider.future);
    // عملية واحدة: إنهاء الجلسة + الفاتورة + الخزنة — إما كلها أو لا شيء
    await db.transaction((txn) async {
      final now = DateTime.now();
      var paused = s.pausedSeconds;
      if (s.pauseStart != null) paused += now.difference(s.pauseStart!).inSeconds;
      await txn.update(
          'sessions',
          {
            'status': SessionStatus.completed,
            'end_time': now.toIso8601String(),
            'pause_start': null,
            'paused_seconds': paused,
          },
          where: 'id = ?',
          whereArgs: [s.id]);
      final total = (bill.totalPiasters - res.discount).clamp(0, 1 << 40);
      int cash = 0, elec = 0;
      if (res.method == PaymentMethods.cash) {
        cash = total;
      } else if (res.method == PaymentMethods.electronic) {
        elec = total;
      } else {
        cash = res.cashPart.clamp(0, total);
        elec = total - cash;
      }
      await txn.insert('invoices', {
        'session_id': s.id,
        'employee_id': user.id,
        'shift_id': shift.id,
        'partition_name': _partition!.name,
        'play_amount_piasters': bill.playPiasters,
        'products_amount_piasters': bill.productsPiasters,
        'discount_piasters': res.discount,
        'discount_reason': res.discountReason,
        'total_piasters': total,
        'payment_method': res.method,
        'cash_part_piasters': cash,
        'electronic_part_piasters': elec,
        'billable_minutes': bill.billableMinutes,
        'created_at': nowIso(),
      });
      if (cash > 0) {
        await txn.rawUpdate(
            'UPDATE shifts SET expected_balance_piasters = expected_balance_piasters + ? WHERE id = ?',
            [cash, shift.id]);
      }
    });
    await _audit('session_end',
        details: 'discount=${res.discount} method=${res.method}');
    if (mounted) showAppSnack(context, 'تم إنهاء الجلسة وإصدار الفاتورة');
    await _reload();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(clockProvider);
    if (_loading || _partition == null) {
      return const Scaffold(body: Center(child: SpinningGamepadLoader(size: 72)));
    }
    final p = _partition!;
    final s = _session;
    final v = visualFor(p, s);
    final pricing = ref.watch(pricingProvider).valueOrNull;
    SessionBill? bill;
    if (s != null && pricing != null) {
      final products =
          _items.fold<int>(0, (a, b) => a + b.lineTotalPiasters);
      bill = computeBill(
          session: s, pricing: pricing, productsPiasters: products, now: DateTime.now());
    }
    return Scaffold(
      body: AppBackground(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                IconButton.filledTonal(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_forward_rounded)),
                const SizedBox(width: 14),
                Text(p.name, style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(width: 14),
                StatusChip(label: v.label, color: v.color, icon: v.icon),
              ]),
              const SizedBox(height: 22),
              Expanded(
                child: s == null || bill == null
                    ? Center(
                        child: Raised3D(
                          padding: const EdgeInsets.all(40),
                          child: Column(mainAxisSize: MainAxisSize.min, children: [
                            const NeonGamepadIcon(size: 72),
                            const SizedBox(height: 14),
                            const Text('لا توجد جلسة نشطة'),
                            const SizedBox(height: 18),
                            FilledButton.icon(
                                onPressed: _startDialog,
                                icon: const Icon(Icons.play_arrow_rounded),
                                label: const Text('بدء جلسة')),
                          ]),
                        ),
                      )
                    : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(
                          flex: 5,
                          child: Raised3D(
                            padding: const EdgeInsets.all(28),
                            accent: v.color,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(formatDuration(bill.elapsedSeconds),
                                    style: TextStyle(
                                        fontSize: 52,
                                        fontWeight: FontWeight.w800,
                                        color: v.color,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures()
                                        ])),
                                const SizedBox(height: 6),
                                Text(
                                    '${SessionTypes.label(s.sessionType)} · ${s.playersCount} لاعب · ${formatPiasters(s.hourlyRatePiasters)}/ساعة',
                                    style: const TextStyle(
                                        color: AppColors.textMuted)),
                                if (s.isFixedExpiredAt(DateTime.now())) ...[
                                  const SizedBox(height: 10),
                                  const StatusChip(
                                      label: 'انتهت المدة — بانتظار الإنهاء والدفع',
                                      color: AppColors.danger,
                                      icon: Icons.timer_off_rounded),
                                ],
                                const SizedBox(height: 20),
                                AnimatedMoney(formatPiasters(bill.totalPiasters),
                                    style: const TextStyle(
                                        fontSize: 28, fontWeight: FontWeight.w800)),
                                const SizedBox(height: 28),
                                Wrap(spacing: 12, runSpacing: 12, children: [
                                  FilledButton.tonalIcon(
                                      onPressed: _togglePause,
                                      icon: Icon(s.status == SessionStatus.paused
                                          ? Icons.play_arrow_rounded
                                          : Icons.pause_rounded),
                                      label: Text(s.status == SessionStatus.paused
                                          ? 'استئناف'
                                          : 'إيقاف مؤقت')),
                                  FilledButton.tonalIcon(
                                      onPressed: _addFromMenu,
                                      icon: const Icon(Icons.local_cafe_rounded),
                                      label: const Text('إضافة من المنيو')),
                                  FilledButton.icon(
                                      onPressed: _checkout,
                                      icon: const Icon(Icons.stop_rounded),
                                      label: const Text('إنهاء ودفع')),
                                ]),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 22),
                        Expanded(
                          flex: 4,
                          child: Raised3D(
                            padding: const EdgeInsets.all(22),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SectionTitle('فاتورة الجلسة'),
                                _line('وقت اللعب (${bill.billableMinutes} د)',
                                    formatPiasters(bill.playPiasters)),
                                const Divider(height: 24),
                                Expanded(
                                  child: _items.isEmpty
                                      ? const Center(
                                          child: Text('لا توجد طلبات',
                                              style: TextStyle(
                                                  color: AppColors.textMuted)))
                                      : StaggeredList(children: [
                                          for (final it in _items)
                                            ListTile(
                                              dense: true,
                                              contentPadding: EdgeInsets.zero,
                                              title: Text(
                                                  '${it.productNameSnapshot} × ${it.quantity}'),
                                              subtitle: Text(formatPiasters(
                                                  it.unitPricePiastersSnapshot)),
                                              trailing: Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    Text(formatPiasters(
                                                        it.lineTotalPiasters)),
                                                    IconButton(
                                                        tooltip: 'حذف',
                                                        onPressed: () =>
                                                            _removeItem(it),
                                                        icon: const Icon(
                                                            Icons.delete_outline,
                                                            color: AppColors.danger)),
                                                  ]),
                                            ),
                                        ]),
                                ),
                                const Divider(height: 24),
                                _line('المشروبات والمأكولات',
                                    formatPiasters(bill.productsPiasters)),
                                const SizedBox(height: 6),
                                _line('الإجمالي', formatPiasters(bill.totalPiasters),
                                    big: true),
                              ],
                            ),
                          ),
                        ),
                      ]),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _line(String a, String b, {bool big = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Text(a,
              style: TextStyle(
                  fontSize: big ? 18 : 14,
                  color: big ? AppColors.textPrimary : AppColors.textMuted)),
          const Spacer(),
          Text(b,
              style: TextStyle(
                  fontSize: big ? 22 : 15, fontWeight: FontWeight.w700)),
        ]),
      );
}

class _MenuSheet extends StatefulWidget {
  final List<Product> menu;
  final Future<void> Function(Product, int) onAdd;
  const _MenuSheet({required this.menu, required this.onAdd});

  @override
  State<_MenuSheet> createState() => _MenuSheetState();
}

class _MenuSheetState extends State<_MenuSheet> {
  String _cat = Categories.hot;
  String _q = '';
  final Map<int, int> _qty = {};

  @override
  Widget build(BuildContext context) {
    final list = widget.menu
        .where((p) => p.category == _cat && p.name.contains(_q))
        .toList();
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
      height: MediaQuery.of(context).size.height * 0.75,
      margin: const EdgeInsets.all(24),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withOpacity(0.10),
            Colors.white.withOpacity(0.06),
          ],
        ),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppColors.glassBorder),
      ),
      child: Column(children: [
        Row(children: [
          for (final c in Categories.all)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: ChoiceChip(
                  label: Text(Categories.label(c)),
                  selected: _cat == c,
                  onSelected: (_) => setState(() => _cat = c)),
            ),
          const Spacer(),
          SizedBox(
            width: 220,
            child: TextField(
                onChanged: (v) => setState(() => _q = v),
                decoration: const InputDecoration(
                    hintText: 'بحث', prefixIcon: Icon(Icons.search))),
          ),
        ]),
        const SizedBox(height: 14),
        Expanded(
          child: list.isEmpty
              ? const Center(child: Text('لا توجد منتجات في هذه الفئة'))
              : StaggeredList(children: [
                  for (final p in list)
                    ListTile(
                      title: Text(p.name),
                      subtitle: Text(formatPiasters(p.pricePiasters)),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        IconButton(
                            onPressed: () => setState(() =>
                                _qty[p.id] = ((_qty[p.id] ?? 1) - 1).clamp(1, 99)),
                            icon: const Icon(Icons.remove_circle_outline)),
                        Text('${_qty[p.id] ?? 1}'),
                        IconButton(
                            onPressed: () => setState(() =>
                                _qty[p.id] = ((_qty[p.id] ?? 1) + 1).clamp(1, 99)),
                            icon: const Icon(Icons.add_circle_outline)),
                        const SizedBox(width: 8),
                        FilledButton(
                            onPressed: () async {
                              final q = _qty[p.id] ?? 1;
                              await widget.onAdd(p, q);
                              if (context.mounted) {
                                showAppSnack(context,
                                    'تمت إضافة ${p.name} × $q');
                              }
                            },
                            child: Text(
                                'إضافة ${formatPiasters(p.pricePiasters * (_qty[p.id] ?? 1))}')),
                      ]),
                    ),
                ]),
        ),
      ]),
        ),
      ),
    );
  }
}

class _CheckoutResult {
  final String method;
  final int discount;
  final String? discountReason;
  final int cashPart;
  const _CheckoutResult(this.method, this.discount, this.discountReason, this.cashPart);
}

class _CheckoutDialog extends StatefulWidget {
  final SessionBill bill;
  final WidgetRef ref;
  const _CheckoutDialog({required this.bill, required this.ref});

  @override
  State<_CheckoutDialog> createState() => _CheckoutDialogState();
}

class _CheckoutDialogState extends State<_CheckoutDialog> {
  String _method = PaymentMethods.cash;
  int _discount = 0;
  String? _reason;
  final _cashC = TextEditingController();

  int get _total => (widget.bill.totalPiasters - _discount).clamp(0, 1 << 40);

  Future<void> _applyDiscount() async {
    final amount = await askMoney(context, 'قيمة الخصم', allowZero: false);
    if (amount == null || !mounted) return;
    if (amount > widget.bill.totalPiasters) {
      showBlocked(context, 'الخصم أكبر من إجمالي الفاتورة');
      return;
    }
    final reason = await askText(context, 'سبب الخصم', label: 'السبب');
    if (reason == null || !mounted) return;
    if (reason.isEmpty) {
      showBlocked(context, 'سبب الخصم مطلوب');
      return;
    }
    // الخصم يحتاج موافقة الأدمن دائمًا
    final ok = await askAdminApproval(context, widget.ref, 'الخصم يحتاج موافقة الأدمن');
    if (!ok || !mounted) return;
    setState(() {
      _discount = amount;
      _reason = reason;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('إنهاء الجلسة والدفع'),
      content: SizedBox(
        width: 400,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          _row('وقت اللعب', formatPiasters(widget.bill.playPiasters)),
          _row('المنتجات', formatPiasters(widget.bill.productsPiasters)),
          if (_discount > 0) _row('خصم', '- ${formatPiasters(_discount)}'),
          const Divider(),
          _row('الإجمالي', formatPiasters(_total), big: true),
          const SizedBox(height: 12),
          SegmentedButton<String>(
            segments: [
              for (final m in [
                PaymentMethods.cash,
                PaymentMethods.electronic,
                PaymentMethods.mixed
              ])
                ButtonSegment(value: m, label: Text(PaymentMethods.label(m)))
            ],
            selected: {_method},
            onSelectionChanged: (s) => setState(() => _method = s.first),
          ),
          if (_method == PaymentMethods.mixed)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: TextField(
                  controller: _cashC,
                  decoration: const InputDecoration(
                      labelText: 'الجزء النقدي (ج.م)، والباقي إلكتروني')),
            ),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
                onPressed: _applyDiscount,
                icon: const Icon(Icons.percent_rounded),
                label: const Text('خصم (بموافقة الأدمن)')),
          ),
        ]),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: const Text('رجوع')),
        FilledButton(
          onPressed: () {
            var cash = 0;
            if (_method == PaymentMethods.mixed) {
              final c = parsePoundsToPiasters(_cashC.text);
              if (c == null || c > _total) {
                showBlocked(context, 'الجزء النقدي غير صالح أو أكبر من الإجمالي');
                return;
              }
              cash = c;
            }
            Navigator.pop(
                context, _CheckoutResult(_method, _discount, _reason, cash));
          },
          child: const Text('تأكيد الدفع'),
        ),
      ],
    );
  }

  Widget _row(String a, String b, {bool big = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Text(a, style: TextStyle(fontSize: big ? 18 : 14)),
          const Spacer(),
          Text(b,
              style: TextStyle(
                  fontSize: big ? 22 : 15, fontWeight: FontWeight.w800)),
        ]),
      );
}
