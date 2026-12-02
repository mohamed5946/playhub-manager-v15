/// شاشة الأجهزة: شبكة بطاقات Partitions بمظهر 3D (القسم 7.1)
library;

import 'dart:ui' show FontFeature;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../core/money.dart';
import '../../core/theme.dart';
import '../../core/time_utils.dart';
import '../../data/models.dart';
import '../../services/billing.dart';
import '../../state/providers.dart';
import '../../core/gamepad_logo.dart';
import '../../widgets/common.dart';
import 'partition_detail_screen.dart';

({String label, Color color, IconData icon}) visualFor(
    Partition p, GameSession? s) {
  if (p.status == PartitionStatus.disabled) {
    return (label: 'معطّل', color: AppColors.systemGray, icon: Icons.block_rounded);
  }
  if (p.status == PartitionStatus.maintenance) {
    return (label: 'صيانة', color: AppColors.maintenance, icon: Icons.build_rounded);
  }
  if (s == null) {
    return (label: 'متاح', color: AppColors.success, icon: Icons.check_circle_rounded);
  }
  // جلسة محددة المدة انتهى وقتها — تنتظر الإنهاء والدفع
  if (s.isFixedExpiredAt(DateTime.now())) {
    return (label: 'انتهت المدة', color: AppColors.danger, icon: Icons.timer_off_rounded);
  }
  if (s.status == SessionStatus.paused) {
    return (label: 'متوقف مؤقتًا', color: AppColors.paused, icon: Icons.pause_circle_rounded);
  }
  return (label: 'يعمل', color: AppColors.running, icon: Icons.play_circle_rounded);
}

class StationsScreen extends ConsumerWidget {
  const StationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final parts = ref.watch(partitionsProvider);
    final sessions = ref.watch(activeSessionsProvider);
    // نبضة كل ثانية — تعيد رسم البطاقات فقط
    ref.watch(clockProvider);

    return parts.when(
      loading: () => const Center(child: SpinningGamepadLoader(size: 72)),
      error: (e, _) => Center(child: Text('خطأ: $e')),
      data: (list) {
        final map = sessions.valueOrNull ?? {};
        final visible =
            list.where((p) => p.status != PartitionStatus.disabled).toList();
        if (visible.isEmpty) {
          return const Center(
              child: Text('لا توجد أجهزة. الأدمن يضيفها من الإعدادات.',
                  style: TextStyle(color: AppColors.textMuted)));
        }
        return GridView.builder(
          padding: const EdgeInsets.only(bottom: 24, top: 6),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 360,
            mainAxisExtent: 230,
            crossAxisSpacing: 18,
            mainAxisSpacing: 18,
          ),
          itemCount: visible.length,
          itemBuilder: (ctx, i) => StaggeredItem(
            index: i,
            child: _StationCard(partition: visible[i], session: map[visible[i].id]),
          ),
        );
      },
    );
  }
}

class _StationCard extends ConsumerWidget {
  final Partition partition;
  final GameSession? session;
  const _StationCard({required this.partition, required this.session});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = visualFor(partition, session);
    final pricing = ref.watch(pricingProvider).valueOrNull;
    String timer = '--:--:--';
    String amount = '';
    if (session != null && pricing != null) {
      final now = DateTime.now();
      final bill = computeBill(
          session: session!, pricing: pricing, productsPiasters: 0, now: now);
      timer = formatDuration(bill.elapsedSeconds);
      amount = formatPiasters(bill.playPiasters);
    }
    return Raised3D(
      accent: v.color,
      onTap: () async {
        await Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => PartitionDetailScreen(partitionId: partition.id)));
        ref.invalidate(activeSessionsProvider);
      },
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
              child: Text(partition.name,
                  style: Theme.of(context).textTheme.titleLarge,
                  overflow: TextOverflow.ellipsis),
            ),
            StatusChip(label: v.label, color: v.color, icon: v.icon),
          ]),
          const SizedBox(height: 4),
          Text(
              '${partition.deviceType}${partition.deviceModel != null ? ' · ${partition.deviceModel}' : ''}${partition.isVip ? ' · VIP' : ''}',
              style: const TextStyle(color: AppColors.textMuted, fontSize: 15)),
          const Spacer(),
          if (session != null) ...[
            Text(timer,
                style: TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w800,
                    color: v.color,
                    fontFeatures: const [FontFeature.tabularFigures()])),
            const SizedBox(height: 2),
            AnimatedMoney(amount,
                style: const TextStyle(
                    fontSize: 20, fontWeight: FontWeight.w700)),
          ] else
            Text(
              partition.status == PartitionStatus.maintenance
                  ? 'خارج الخدمة للصيانة'
                  : 'جاهز لبدء جلسة جديدة',
              style: const TextStyle(color: AppColors.textMuted),
            ),
        ],
      ),
    );
  }
}
