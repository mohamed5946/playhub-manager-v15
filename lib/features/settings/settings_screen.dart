/// الإعدادات (أدمن فقط): منتجات، أسعار، أجهزة، موظفون، المحل، السجل، نسخ احتياطي
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../core/money.dart';
import '../../core/security.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/providers.dart';
import '../../core/gamepad_logo.dart';
import '../../widgets/common.dart';
import '../../widgets/dialogs.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 8,
      child: Column(children: [
        const TabBar(isScrollable: true, tabs: [
          Tab(text: 'المنتجات'),
          Tab(text: 'أسعار اللعب'),
          Tab(text: 'الأجهزة'),
          Tab(text: 'الموظفون'),
          Tab(text: 'المحل'),
          Tab(text: 'سجل العمليات'),
          Tab(text: 'نسخ احتياطي'),
          Tab(text: 'التشخيص'),
        ]),
        const SizedBox(height: 14),
        Expanded(
          child: TabBarView(children: [
            _ProductsTab(),
            _PricesTab(),
            _PartitionsTab(),
            _EmployeesTab(),
            _ShopTab(),
            _AuditTab(),
            _BackupTab(),
            _DiagnosticsTab(),
          ]),
        ),
      ]),
    );
  }
}

Future<void> _audit(WidgetRef ref, String action, String entity, [String? details]) async {
  final u = ref.read(authProvider).user!;
  await ref.read(auditRepoProvider).log(
      actorName: u.displayName, actorRole: u.role, action: action, entity: entity, details: details);
}

// ---------------- المنتجات ----------------
class _ProductsTab extends ConsumerStatefulWidget {
  @override
  ConsumerState<_ProductsTab> createState() => _ProductsTabState();
}

class _ProductsTabState extends ConsumerState<_ProductsTab> {
  List<Product> _list = [];
  Future<void> _load() async {
    final l = await ref.read(productsRepoProvider).all();
    if (mounted) setState(() => _list = l);
    ref.invalidate(menuProvider);
  }

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  Future<void> _edit([Product? p]) async {
    final nameC = TextEditingController(text: p?.name ?? '');
    final priceC = TextEditingController(text: p == null ? '' : formatPiastersPlain(p.pricePiasters));
    var cat = p?.category ?? Categories.hot;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(p == null ? 'منتج جديد' : 'تعديل منتج'),
          content: SizedBox(
            width: 360,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: nameC, decoration: const InputDecoration(labelText: 'الاسم')),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: cat,
                decoration: const InputDecoration(labelText: 'الفئة'),
                items: [for (final c in Categories.all) DropdownMenuItem(value: c, child: Text(Categories.label(c)))],
                onChanged: (v) => setS(() => cat = v!),
              ),
              const SizedBox(height: 10),
              TextField(controller: priceC, decoration: const InputDecoration(labelText: 'السعر (ج.م)')),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حفظ')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final price = parsePoundsToPiasters(priceC.text);
    if (nameC.text.trim().isEmpty || price == null || price <= 0) {
      if (mounted) showBlocked(context, 'الاسم والسعر مطلوبان والسعر أكبر من صفر');
      return;
    }
    final repo = ref.read(productsRepoProvider);
    if (p == null) {
      await repo.create(name: nameC.text, category: cat, pricePiasters: price);
      await _audit(ref, 'product_create', 'product', nameC.text);
    } else {
      await repo.update(id: p.id, name: nameC.text, category: cat, pricePiasters: price);
      await _audit(ref, 'product_update', 'product', '${p.name}: ${formatPiasters(p.pricePiasters)} -> ${formatPiasters(price)}');
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FilledButton.icon(onPressed: () => _edit(), icon: const Icon(Icons.add), label: const Text('منتج جديد')),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: StaggeredList(children: [
            for (final p in _list)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Raised3D(
                  radius: 20,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                  child: Row(children: [
                    Expanded(child: Text(p.name, style: TextStyle(fontSize: 17, color: p.isActive ? null : AppColors.textMuted))),
                    Text(Categories.label(p.category), style: const TextStyle(color: AppColors.textMuted)),
                    const SizedBox(width: 18),
                    Text(formatPiasters(p.pricePiasters), style: const TextStyle(fontWeight: FontWeight.w700)),
                    IconButton(onPressed: () => _edit(p), icon: const Icon(Icons.edit_outlined)),
                    Switch(
                        value: p.isActive,
                        onChanged: (v) async {
                          await ref.read(productsRepoProvider).setActive(p.id, v);
                          await _audit(ref, v ? 'product_activate' : 'product_deactivate', 'product', p.name);
                          await _load();
                        }),
                  ]),
                ),
              ),
          ]),
        ),
      ]);
}

// ---------------- أسعار اللعب ----------------
class _PricesTab extends ConsumerStatefulWidget {
  @override
  ConsumerState<_PricesTab> createState() => _PricesTabState();
}

class _PricesTabState extends ConsumerState<_PricesTab> {
  final _base = TextEditingController();
  final _vip = TextEditingController();
  final _extra = TextEditingController();
  final _minCharge = TextEditingController();
  final _minMin = TextEditingController();
  String _mode = 'fixed';
  String _rounding = 'minute';

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      final pr = await ref.read(pricingProvider.future);
      setState(() {
        _base.text = formatPiastersPlain(pr.baseHourly);
        _vip.text = formatPiastersPlain(pr.vipHourly);
        _mode = pr.groupMode;
        _extra.text = pr.groupMode == 'percent' ? '${pr.groupExtraPercent}' : formatPiastersPlain(pr.groupExtraPiasters);
        _rounding = pr.rounding;
        _minCharge.text = formatPiastersPlain(pr.minChargePiasters);
        _minMin.text = '${pr.minSessionMinutes}';
      });
    });
  }

  Future<void> _save() async {
    final base = parsePoundsToPiasters(_base.text);
    final vip = parsePoundsToPiasters(_vip.text) ?? 0;
    final minCharge = parsePoundsToPiasters(_minCharge.text) ?? 0;
    final minMin = int.tryParse(_minMin.text.trim()) ?? 0;
    if (base == null || base <= 0) {
      showBlocked(context, 'سعر الساعة الأساسي مطلوب ويجب أن يكون أكبر من صفر');
      return;
    }
    final s = ref.read(settingsRepoProvider);
    await s.set(SettingKeys.baseHourly, '$base');
    await s.set(SettingKeys.vipHourly, '$vip');
    await s.set(SettingKeys.groupMode, _mode);
    if (_mode == 'percent') {
      await s.set(SettingKeys.groupExtraPercent, '${int.tryParse(_extra.text.trim()) ?? 0}');
    } else {
      await s.set(SettingKeys.groupExtraPiasters, '${parsePoundsToPiasters(_extra.text) ?? 0}');
    }
    await s.set(SettingKeys.rounding, _rounding);
    await s.set(SettingKeys.minCharge, '$minCharge');
    await s.set(SettingKeys.minSessionMinutes, '$minMin');
    await _audit(ref, 'pricing_update', 'settings', 'base=${formatPiasters(base)}');
    ref.invalidate(pricingProvider);
    if (mounted) showAppSnack(context, 'تم حفظ الأسعار. تسري على الجلسات الجديدة فقط');
  }

  @override
  Widget build(BuildContext context) => StaggeredList(children: [
        Raised3D(
          padding: const EdgeInsets.all(22),
          child: Column(children: [
            TextField(controller: _base, decoration: const InputDecoration(labelText: 'سعر الساعة الأساسي (ج.م)')),
            const SizedBox(height: 10),
            TextField(controller: _vip, decoration: const InputDecoration(labelText: 'سعر ساعة VIP (0 = نفس الأساسي)')),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              value: _mode,
              decoration: const InputDecoration(labelText: 'رسوم المجموعات (٢ لاعب فأكثر)'),
              items: const [
                DropdownMenuItem(value: 'fixed', child: Text('مبلغ ثابت إضافي')),
                DropdownMenuItem(value: 'percent', child: Text('نسبة مئوية')),
              ],
              onChanged: (v) => setState(() => _mode = v!),
            ),
            const SizedBox(height: 10),
            TextField(controller: _extra, decoration: InputDecoration(labelText: _mode == 'percent' ? 'النسبة %' : 'المبلغ الإضافي (ج.م)')),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              value: _rounding,
              decoration: const InputDecoration(labelText: 'تقريب الوقت'),
              items: const [
                DropdownMenuItem(value: 'minute', child: Text('بالدقيقة')),
                DropdownMenuItem(value: '5', child: Text('كل ٥ دقائق')),
                DropdownMenuItem(value: '15', child: Text('كل ١٥ دقيقة')),
              ],
              onChanged: (v) => setState(() => _rounding = v!),
            ),
            const SizedBox(height: 10),
            TextField(controller: _minMin, decoration: const InputDecoration(labelText: 'أقل مدة محتسبة (دقيقة)')),
            const SizedBox(height: 10),
            TextField(controller: _minCharge, decoration: const InputDecoration(labelText: 'أقل مبلغ للجلسة (ج.م)')),
            const SizedBox(height: 18),
            Align(alignment: AlignmentDirectional.centerStart, child: FilledButton(onPressed: _save, child: const Text('حفظ'))),
          ]),
        ),
      ]);
}

// ---------------- الأجهزة ----------------
class _PartitionsTab extends ConsumerStatefulWidget {
  @override
  ConsumerState<_PartitionsTab> createState() => _PartitionsTabState();
}

class _PartitionsTabState extends ConsumerState<_PartitionsTab> {
  Future<void> _edit([Partition? p]) async {
    final nameC = TextEditingController(text: p?.name ?? '');
    final typeC = TextEditingController(text: p?.deviceType ?? 'PS4');
    final rateC = TextEditingController(text: p?.hourlyRatePiasters == null ? '' : formatPiastersPlain(p!.hourlyRatePiasters!));
    var vip = p?.isVip ?? false;
    var status = p?.status ?? PartitionStatus.available;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(p == null ? 'جهاز جديد' : 'تعديل جهاز'),
          content: SizedBox(
            width: 360,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: nameC, decoration: const InputDecoration(labelText: 'الاسم')),
              const SizedBox(height: 10),
              TextField(controller: typeC, decoration: const InputDecoration(labelText: 'النوع (PS4 / PS5)')),
              const SizedBox(height: 10),
              TextField(controller: rateC, decoration: const InputDecoration(labelText: 'سعر ساعة خاص (اختياري، ج.م)')),
              SwitchListTile(value: vip, onChanged: (v) => setS(() => vip = v), title: const Text('VIP')),
              DropdownButtonFormField<String>(
                value: status,
                decoration: const InputDecoration(labelText: 'الحالة'),
                items: const [
                  DropdownMenuItem(value: PartitionStatus.available, child: Text('متاح')),
                  DropdownMenuItem(value: PartitionStatus.maintenance, child: Text('صيانة')),
                  DropdownMenuItem(value: PartitionStatus.disabled, child: Text('معطّل')),
                ],
                onChanged: (v) => setS(() => status = v!),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حفظ')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    if (nameC.text.trim().isEmpty) {
      if (mounted) showBlocked(context, 'اسم الجهاز مطلوب');
      return;
    }
    if (p != null && status != PartitionStatus.available) {
      final s = await ref.read(sessionsRepoProvider).activeForPartition(p.id);
      if (s != null) {
        if (mounted) showBlocked(context, 'لا يمكن تعطيل الجهاز أو وضعه في صيانة وعليه جلسة نشطة');
        return;
      }
    }
    final rate = rateC.text.trim().isEmpty ? null : parsePoundsToPiasters(rateC.text);
    final repo = ref.read(partitionsRepoProvider);
    if (p == null) {
      await repo.create(name: nameC.text, deviceType: typeC.text, hourlyRatePiasters: rate, isVip: vip, status: status);
      await _audit(ref, 'partition_create', 'partition', nameC.text);
    } else {
      await repo.update(Partition(
          id: p.id, name: nameC.text.trim(), deviceType: typeC.text, deviceModel: p.deviceModel,
          hourlyRatePiasters: rate, isVip: vip, status: status, notes: p.notes, isArchived: false));
      await _audit(ref, 'partition_update', 'partition', nameC.text);
    }
    ref.invalidate(partitionsProvider);
  }

  Future<void> _delete(Partition p) async {
    // لا حذف لجهاز عليه جلسة نشطة
    final s = await ref.read(sessionsRepoProvider).activeForPartition(p.id);
    if (s != null) {
      if (mounted) showBlocked(context, 'لا يمكن حذف ${p.name}: عليه جلسة نشطة. أنهِها أولًا');
      return;
    }
    if (!mounted) return;
    final yes = await confirmDialog(context, 'حذف ${p.name}', 'لو له سجل فواتير سيتم أرشفته بدل الحذف النهائي.');
    if (!yes) return;
    final r = await ref.read(partitionsRepoProvider).deleteOrArchive(p.id);
    await _audit(ref, 'partition_$r', 'partition', p.name);
    ref.invalidate(partitionsProvider);
    if (mounted) {
      if (r == 'archived') {
        showBlocked(context, 'لم يُحذف ${p.name} نهائيًا لأن له سجل فواتير، تمت أرشفته بدلًا من ذلك');
      } else {
        showAppSnack(context, 'تم الحذف');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(partitionsProvider).valueOrNull ?? [];
    return Column(children: [
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: FilledButton.icon(onPressed: () => _edit(), icon: const Icon(Icons.add), label: const Text('جهاز جديد')),
      ),
      const SizedBox(height: 12),
      Expanded(
        child: StaggeredList(children: [
          for (final p in list)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Raised3D(
                radius: 20,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                child: Row(children: [
                  Expanded(child: Text('${p.name}  ·  ${p.deviceType}${p.isVip ? '  ·  VIP' : ''}', style: const TextStyle(fontSize: 17))),
                  IconButton(onPressed: () => _edit(p), icon: const Icon(Icons.edit_outlined)),
                  IconButton(onPressed: () => _delete(p), icon: const Icon(Icons.delete_outline, color: AppColors.danger)),
                ]),
              ),
            ),
        ]),
      ),
    ]);
  }
}

// ---------------- الموظفون ----------------
class _EmployeesTab extends ConsumerStatefulWidget {
  @override
  ConsumerState<_EmployeesTab> createState() => _EmployeesTabState();
}

class _EmployeesTabState extends ConsumerState<_EmployeesTab> {
  List<AppUser> _users = [];
  Future<void> _load() async {
    final l = await ref.read(usersRepoProvider).all();
    if (mounted) setState(() => _users = l);
  }

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  Future<void> _add() async {
    final u = TextEditingController();
    final n = TextEditingController();
    final pw = TextEditingController();
    var role = Roles.cashier;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('موظف جديد'),
          content: SizedBox(
            width: 360,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: n, decoration: const InputDecoration(labelText: 'الاسم')),
              const SizedBox(height: 10),
              TextField(controller: u, decoration: const InputDecoration(labelText: 'اسم المستخدم')),
              const SizedBox(height: 10),
              TextField(controller: pw, decoration: const InputDecoration(labelText: 'باسورد مبدئي (يغيّره عند أول دخول)')),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: role,
                decoration: const InputDecoration(labelText: 'الدور'),
                items: [for (final r in [Roles.cashier, Roles.manager]) DropdownMenuItem(value: r, child: Text(Roles.label(r)))],
                onChanged: (v) => setS(() => role = v!),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('إضافة')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    if (u.text.trim().isEmpty || n.text.trim().isEmpty || pw.text.length < minPasswordLength) {
      if (mounted) showBlocked(context, 'الاسم واسم المستخدم مطلوبان والباسورد $minPasswordLength أحرف على الأقل');
      return;
    }
    if (await ref.read(usersRepoProvider).findByUsername(u.text.trim()) != null) {
      if (mounted) showBlocked(context, 'اسم المستخدم مستخدم بالفعل');
      return;
    }
    await ref.read(usersRepoProvider).create(username: u.text, displayName: n.text, role: role, defaultPassword: pw.text);
    await _audit(ref, 'user_create', 'user', u.text);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(authProvider).user!;
    return Column(children: [
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: FilledButton.icon(onPressed: _add, icon: const Icon(Icons.person_add_alt_1_rounded), label: const Text('موظف جديد')),
      ),
      const SizedBox(height: 12),
      Expanded(
        child: StaggeredList(children: [
          for (final u in _users)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Raised3D(
                radius: 20,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                child: Row(children: [
                  Expanded(child: Text('${u.displayName}  (${u.username})', style: const TextStyle(fontSize: 17))),
                  Text(Roles.label(u.role), style: const TextStyle(color: AppColors.textMuted)),
                  const SizedBox(width: 12),
                  TextButton(
                      onPressed: () async {
                        final tmp = await askText(context, 'باسورد مؤقت لـ ${u.username} ($minPasswordLength أحرف على الأقل)');
                        if (tmp == null) return;
                        if (tmp.length < minPasswordLength) {
                          if (context.mounted) showBlocked(context, 'الباسورد لازم يكون $minPasswordLength أحرف على الأقل');
                          return;
                        }
                        await ref.read(usersRepoProvider).resetPassword(u.id, tmp);
                        await _audit(ref, 'user_reset_password', 'user', u.username);
                        if (context.mounted) showAppSnack(context, 'تم تعيين باسورد مؤقت ويُغيَّر عند الدخول');
                      },
                      child: const Text('تصفير الباسورد')),
                  Switch(
                    value: u.isActive,
                    onChanged: (v) async {
                      if (u.id == me.id) {
                        showBlocked(context, 'لا يمكنك تعطيل حسابك الحالي');
                        return;
                      }
                      await ref.read(usersRepoProvider).setActive(u.id, v);
                      await _audit(ref, v ? 'user_activate' : 'user_deactivate', 'user', u.username);
                      await _load();
                    },
                  ),
                ]),
              ),
            ),
        ]),
      ),
    ]);
  }
}

// ---------------- المحل ----------------
class _ShopTab extends ConsumerStatefulWidget {
  @override
  ConsumerState<_ShopTab> createState() => _ShopTabState();
}

class _ShopTabState extends ConsumerState<_ShopTab> {
  final _name = TextEditingController();
  final _lock = TextEditingController();

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      final s = ref.read(settingsRepoProvider);
      _name.text = (await s.get(SettingKeys.shopName)) ?? '';
      _lock.text = '${await s.getInt(SettingKeys.autoLockMinutes, 0)}';
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) => StaggeredList(children: [
        Raised3D(
          padding: const EdgeInsets.all(22),
          child: Column(children: [
            TextField(controller: _name, decoration: const InputDecoration(labelText: 'اسم المحل')),
            const SizedBox(height: 10),
            TextField(controller: _lock, decoration: const InputDecoration(labelText: 'قفل تلقائي بعد (دقيقة، 0 = بدون)')),
            const SizedBox(height: 16),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FilledButton(
                  onPressed: () async {
                    final s = ref.read(settingsRepoProvider);
                    await s.set(SettingKeys.shopName, _name.text.trim());
                    await s.set(SettingKeys.autoLockMinutes, '${int.tryParse(_lock.text.trim()) ?? 0}');
                    await _audit(ref, 'shop_update', 'settings');
                    if (context.mounted) showAppSnack(context, 'تم الحفظ');
                  },
                  child: const Text('حفظ')),
            ),
          ]),
        ),
      ]);
}

// ---------------- السجل ----------------
class _AuditTab extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return FutureBuilder<List<AuditEntry>>(
      future: ref.read(auditRepoProvider).recent(),
      builder: (c, snap) {
        final l = snap.data ?? [];
        if (l.isEmpty) return const Center(child: Text('لا توجد عمليات مسجلة'));
        return StaggeredList(children: [
          for (final e in l)
            ListTile(
              dense: true,
              title: Text('${e.action}  ·  ${e.entity}${e.details != null ? '  ·  ${e.details}' : ''}'),
              subtitle: Text('${e.actorName} (${Roles.label(e.actorRole)})  ·  ${e.createdAt.toString().substring(0, 19)}',
                  style: const TextStyle(color: AppColors.textMuted, fontSize: 15)),
            ),
        ]);
      },
    );
  }
}

// ---------------- النسخ الاحتياطي ----------------
class _BackupTab extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) => StaggeredList(children: [
        Raised3D(
          padding: const EdgeInsets.all(22),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('النسخ الاحتياطي', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            const Text('ينسخ قاعدة البيانات كاملة إلى مجلد النسخ الاحتياطي.', style: TextStyle(color: AppColors.textMuted)),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () async {
                final r = await ref.read(backupRepoProvider).backupNow();
                await _audit(ref, 'backup_now', 'backup', r.message);
                if (context.mounted) {
                  r.ok ? showAppSnack(context, r.message) : showBlocked(context, r.message);
                }
              },
              icon: const Icon(Icons.backup_rounded),
              label: const Text('نسخ احتياطي الآن'),
            ),
          ]),
        ),
      ]);
}

// ---------------- التشخيص ----------------
class _DiagnosticsTab extends ConsumerStatefulWidget {
  @override
  ConsumerState<_DiagnosticsTab> createState() => _DiagnosticsTabState();
}

class _DiagnosticsTabState extends ConsumerState<_DiagnosticsTab> {
  List<DiagnosticEntry> _rows = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  Future<void> _load() async {
    final l = await ref.read(diagnosticsRepoProvider).recent();
    if (mounted) {
      setState(() {
        _rows = l;
        _loading = false;
      });
    }
  }

  Color _color(String level) => switch (level) {
        'error' => AppColors.danger,
        'warn' => AppColors.warning,
        _ => AppColors.textMuted,
      };

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Row(children: [
        FilledButton.icon(
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('تحديث')),
        const SizedBox(width: 10),
        OutlinedButton.icon(
            onPressed: () async {
              final yes = await confirmDialog(
                  context, 'مسح سجل التشخيص', 'سيتم مسح كل سجل التشخيص. متأكد؟');
              if (!yes) return;
              await ref.read(diagnosticsRepoProvider).clear();
              await _audit(ref, 'diagnostics_clear', 'diagnostics');
              await _load();
            },
            icon: const Icon(Icons.delete_sweep_rounded),
            label: const Text('مسح السجل')),
      ]),
      const SizedBox(height: 12),
      Expanded(
        child: _loading
            ? const Center(child: SpinningGamepadLoader(size: 72))
            : _rows.isEmpty
                ? const Center(child: Text('لا توجد سجلات تشخيص'))
                : StaggeredList(children: [
                    for (final e in _rows)
                      ListTile(
                        dense: true,
                        leading: Icon(Icons.circle, size: 10, color: _color(e.level)),
                        title: Text(e.message, style: TextStyle(color: _color(e.level))),
                        subtitle: Text(
                            '${e.source}  ·  ${e.createdAt.toString().substring(0, 19)}',
                            style: const TextStyle(color: AppColors.textMuted)),
                      ),
                  ]),
      ),
    ]);
  }
}
