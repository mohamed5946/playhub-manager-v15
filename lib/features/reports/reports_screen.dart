/// التقارير: يومي / فترة، إيراد لكل جهاز، تصدير CSV (القسم 10)
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/money.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  late DateTimeRange _range;
  List<Invoice> _inv = [];

  @override
  void initState() {
    super.initState();
    final n = DateTime.now();
    final d = DateTime(n.year, n.month, n.day);
    _range = DateTimeRange(start: d, end: d);
    Future.microtask(_load);
  }

  Future<void> _load() async {
    final to = DateTime(_range.end.year, _range.end.month, _range.end.day + 1);
    final list = await ref.read(invoicesRepoProvider).inPeriod(_range.start, to);
    if (mounted) setState(() => _inv = list);
  }

  Future<void> _pick() async {
    final r = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2024),
        lastDate: DateTime.now().add(const Duration(days: 1)),
        initialDateRange: _range);
    if (r != null) {
      _range = r;
      await _load();
    }
  }

  Future<void> _export() async {
    final b = StringBuffer('\uFEFFرقم,التاريخ,الجهاز,اللعب,المنتجات,الخصم,الإجمالي,الدفع\n');
    for (final i in _inv) {
      b.writeln('${i.id},${i.createdAt.toIso8601String()},"${i.partitionName}",'
          '${formatPiastersPlain(i.playAmountPiasters)},${formatPiastersPlain(i.productsAmountPiasters)},'
          '${formatPiastersPlain(i.discountPiasters)},${formatPiastersPlain(i.totalPiasters)},${i.paymentMethod}');
    }
    try {
      final dir = await getApplicationDocumentsDirectory();
      final f = File(p.join(dir.path, 'playhub_report_${DateTime.now().millisecondsSinceEpoch}.csv'));
      await f.writeAsString(b.toString());
      if (mounted) showAppSnack(context, 'تم التصدير: ${f.path}');
    } catch (e) {
      if (mounted) showBlocked(context, 'تعذر حفظ الملف: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final total = _inv.fold<int>(0, (a, b) => a + b.totalPiasters);
    final play = _inv.fold<int>(0, (a, b) => a + b.playAmountPiasters);
    final prod = _inv.fold<int>(0, (a, b) => a + b.productsAmountPiasters);
    final disc = _inv.fold<int>(0, (a, b) => a + b.discountPiasters);
    final byPart = <String, int>{};
    for (final i in _inv) {
      byPart[i.partitionName] = (byPart[i.partitionName] ?? 0) + i.totalPiasters;
    }
    return StaggeredList(children: [
      Row(children: [
        const Expanded(child: SectionTitle('التقارير')),
        OutlinedButton.icon(
            onPressed: _pick,
            icon: const Icon(Icons.date_range_rounded),
            label: Text('${_range.start.toString().substring(0, 10)}  ←  ${_range.end.toString().substring(0, 10)}')),
        const SizedBox(width: 10),
        FilledButton.icon(
            onPressed: _inv.isEmpty ? null : _export,
            icon: const Icon(Icons.download_rounded),
            label: const Text('تصدير CSV')),
      ]),
      const SizedBox(height: 14),
      Row(children: [
        Expanded(child: _k('إجمالي الإيراد', total, AppColors.accent)),
        const SizedBox(width: 18),
        Expanded(child: _k('اللعب', play, AppColors.running)),
        const SizedBox(width: 18),
        Expanded(child: _k('المنتجات', prod, AppColors.paused)),
        const SizedBox(width: 18),
        Expanded(child: _k('الخصومات', disc, AppColors.warning)),
      ]),
      const SizedBox(height: 22),
      const SectionTitle('الإيراد لكل جهاز'),
      if (byPart.isEmpty) const Text('لا توجد فواتير في هذه الفترة', style: TextStyle(color: AppColors.textMuted)),
      for (final e in byPart.entries)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Raised3D(
            radius: 20,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            child: Row(children: [Text(e.key, style: const TextStyle(fontSize: 17)), const Spacer(), Text(formatPiasters(e.value), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700))]),
          ),
        ),
      const SizedBox(height: 18),
      const SectionTitle('الفواتير'),
      for (final i in _inv)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Raised3D(
            radius: 20,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            child: Row(children: [
              Text('#${i.id}', style: const TextStyle(fontSize: 16)),
              const SizedBox(width: 14),
              Text(i.partitionName, style: const TextStyle(fontSize: 17)),
              const SizedBox(width: 14),
              Text(i.createdAt.toString().substring(0, 16), style: const TextStyle(color: AppColors.textMuted)),
              const Spacer(),
              Text(formatPiasters(i.totalPiasters), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            ]),
          ),
        ),
    ]);
  }

  Widget _k(String l, int v, Color c) => Raised3D(
        accent: c,
        padding: const EdgeInsets.all(22),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l, style: const TextStyle(color: AppColors.textMuted, fontSize: 15)),
          const SizedBox(height: 6),
          AnimatedMoney(formatPiasters(v), style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: c)),
        ]),
      );
}
