/// الإطار الرئيسي: شريط تنقل جانبي + قفل الإعدادات بباسورد الأدمن (القسم 5.2)
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../cashbox/cashbox_screen.dart';
import '../reports/reports_screen.dart';
import '../settings/settings_screen.dart';
import '../stations/stations_screen.dart';

class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  int _index = 0;

  static const _titles = ['الأجهزة', 'الخزنة والوردية', 'التقارير', 'الإعدادات'];

  Future<void> _onSelect(int i) async {
    final user = ref.read(authProvider).user!;
    if (i == 3) {
      // الموظف لا يصل للإعدادات بأي طريق — وتُسجَّل المحاولة
      if (user.role == Roles.cashier) {
        await ref.read(auditRepoProvider).log(
            actorName: user.displayName,
            actorRole: user.role,
            action: 'settings_denied',
            entity: 'settings');
        if (mounted) {
          showAppSnack(context, 'الإعدادات للأدمن فقط', error: true);
        }
        return;
      }
      final ok = await _askAdminPassword();
      if (!ok) return;
    }
    setState(() => _index = i);
  }

  Future<bool> _askAdminPassword() async {
    final c = TextEditingController();
    final user = ref.read(authProvider).user!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('باسورد الأدمن'),
        content: TextField(
          controller: c,
          obscureText: true,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'اكتب باسورد الأدمن'),
          onSubmitted: (_) => Navigator.pop(ctx, true),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('فتح')),
        ],
      ),
    );
    if (ok != true) return false;
    final valid =
        await ref.read(settingsRepoProvider).verifyAdminPassword(c.text);
    if (!valid) {
      await ref.read(auditRepoProvider).log(
          actorName: user.displayName,
          actorRole: user.role,
          action: 'settings_wrong_password',
          entity: 'settings');
      if (mounted) showAppSnack(context, 'باسورد خاطئ', error: true);
    }
    return valid;
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user!;
    final screens = <Widget>[
      const StationsScreen(),
      const CashboxScreen(),
      const ReportsScreen(),
      // الإعدادات تُقفل تلقائيًا عند الخروج منها لأن الشاشة تُبنى فقط عند فتحها
      if (_index == 3) const SettingsScreen() else const SizedBox.shrink(),
    ];
    return Scaffold(
      body: AppBackground(
        child: Row(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Text(_titles[_index],
                          style: Theme.of(context).textTheme.headlineMedium),
                      const Spacer(),
                      StatusChip(
                          label: '${user.displayName} · ${Roles.label(user.role)}',
                          color: AppColors.cyan,
                          icon: Icons.person_rounded),
                      const SizedBox(width: 12),
                      OutlinedButton.icon(
                        onPressed: () => ref.read(authProvider.notifier).logout(),
                        icon: const Icon(Icons.logout_rounded, size: 18),
                        label: const Text('خروج'),
                      ),
                    ]),
                    const SizedBox(height: 16),
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 280),
                        child: KeyedSubtree(
                            key: ValueKey(_index), child: screens[_index]),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Container(
              width: 104,
              margin: const EdgeInsets.all(12),
              // قائمة جانبية بمظهر 3D: تدرج + حافة علوية مضيئة + ظل عميق
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28),
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF1B2A47), Color(0xFF0B1426)],
                ),
                border: Border(
                  top: BorderSide(color: Colors.white.withOpacity(0.22), width: 1.2),
                  left: BorderSide(color: Colors.white.withOpacity(0.07)),
                  right: BorderSide(color: Colors.white.withOpacity(0.07)),
                  bottom: BorderSide(color: Colors.black.withOpacity(0.5)),
                ),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withOpacity(0.7),
                      blurRadius: 28,
                      offset: const Offset(0, 12)),
                  BoxShadow(
                      color: AppColors.cyan.withOpacity(0.08),
                      blurRadius: 30,
                      spreadRadius: -6),
                ],
              ),
              child: NavigationRail(
                selectedIndex: _index,
                onDestinationSelected: _onSelect,
                destinations: const [
                  NavigationRailDestination(
                      icon: Icon(Icons.sports_esports_outlined),
                      selectedIcon: Icon(Icons.sports_esports_rounded),
                      label: Text('الأجهزة')),
                  NavigationRailDestination(
                      icon: Icon(Icons.account_balance_wallet_outlined),
                      selectedIcon: Icon(Icons.account_balance_wallet_rounded),
                      label: Text('الخزنة')),
                  NavigationRailDestination(
                      icon: Icon(Icons.bar_chart_outlined),
                      selectedIcon: Icon(Icons.bar_chart_rounded),
                      label: Text('التقارير')),
                  NavigationRailDestination(
                      icon: Icon(Icons.settings_outlined),
                      selectedIcon: Icon(Icons.settings_rounded),
                      label: Text('الإعدادات')),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
