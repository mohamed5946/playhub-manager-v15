/// أول تشغيل: إنشاء باسورد الأدمن + تحديد عدد الـ Partitions الابتدائي
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../core/gamepad_logo.dart';
import '../../core/security.dart';
import '../../core/theme.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../../data/database.dart';
import '../app_gate.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  int _step = 0;
  final _p1 = TextEditingController();
  final _p2 = TextEditingController();
  int _partitionCount = 4;
  bool _busy = false;
  String? _error;

  Future<void> _createAdminPassword() async {
    final p1 = _p1.text;
    final p2 = _p2.text;
    if (p1.length < minPasswordLength) {
      setState(() => _error = 'كلمة المرور قصيرة — $minPasswordLength أحرف على الأقل');
      return;
    }
    if (p1 != p2) {
      setState(() => _error = 'كلمتا المرور غير متطابقتين');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final settings = ref.read(settingsRepoProvider);
    await settings.setAdminPassword(p1);
    // الأدمن يحتاج صفًا في users وإلا لن يستطيع تسجيل الدخول بعد الإعداد
    final users = ref.read(usersRepoProvider);
    if ((await users.all()).every((u) => u.username != 'admin')) {
      await users.createAdminRow(
        hash: (await settings.get(SettingKeys.adminHash))!,
        salt: (await settings.get(SettingKeys.adminSalt))!,
      );
    }
    await ref.read(auditRepoProvider).log(
        actorName: 'الأدمن',
        actorRole: Roles.admin,
        action: 'admin_password_created',
        entity: 'settings');
    setState(() {
      _busy = false;
      _step = 1;
    });
  }

  Future<void> _finishSetup() async {
    setState(() => _busy = true);
    final settings = ref.read(settingsRepoProvider);
    await ref.read(partitionsRepoProvider).createInitialBatch(_partitionCount);
    await settings.set(SettingKeys.setupDone, '1');
    await ref.read(auditRepoProvider).log(
        actorName: 'الأدمن',
        actorRole: Roles.admin,
        action: 'initial_partitions',
        entity: 'partitions',
        details: 'عدد ابتدائي: $_partitionCount');
    await Diag.log('info', 'setup', 'اكتمل الإعداد الأول (عدد الأجهزة $_partitionCount)');
    ref.invalidate(setupStateProvider);
    ref.invalidate(partitionsProvider);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AppBackground(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: GlassPanel(
              padding: const EdgeInsets.all(40),
              child: _step == 0 ? _passwordStep() : _partitionsStep(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _passwordStep() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Center(child: NeonGamepadIcon(size: 84)),
        const SizedBox(height: 16),
        Text('أهلاً بك في PlayHub Manager',
            textAlign: TextAlign.center,
            style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                  fontFamily: 'Cairo')),
        const SizedBox(height: 6),
        const Text(
          'الخطوة الأولى: أنشئ باسورد الأدمن (٨ أحرف على الأقل). تدخل به باسم المستخدم admin، وهو أيضًا مفتاح شاشة الإعدادات.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textMuted),
        ),
        const SizedBox(height: 24),
        TextField(
          controller: _p1,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'باسورد الأدمن'),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _p2,
          obscureText: true,
          decoration:
              const InputDecoration(labelText: 'تأكيد باسورد الأدمن'),
          onSubmitted: (_) => _createAdminPassword(),
        ),
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(_error!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.danger)),
        ],
        const SizedBox(height: 24),
        FilledButton(
          onPressed: _busy ? null : _createAdminPassword,
          child: const Text('إنشاء الباسورد'),
        ),
      ],
    );
  }

  Widget _partitionsStep() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('عدد الـ Partitions الابتدائي',
            textAlign: TextAlign.center,
            style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                  fontFamily: 'Cairo')),
        const SizedBox(height: 6),
        const Text(
          'كل Partition = غرفة + جهاز PlayStation واحد. العدد هنا هو عدد الأجهزة التي يبدأ بها الشغل، ويمكن إضافة المزيد لاحقًا من الإعدادات في أي وقت.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textMuted),
        ),
        const SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton.filledTonal(
              onPressed: _partitionCount > 1
                  ? () => setState(() => _partitionCount--)
                  : null,
              icon: const Icon(Icons.remove),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text('$_partitionCount',
                  style: Theme.of(context).textTheme.headlineLarge),
            ),
            IconButton.filledTonal(
              onPressed: () => setState(() => _partitionCount++),
              icon: const Icon(Icons.add),
            ),
          ],
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: _busy ? null : _finishSetup,
          child: Text(_busy ? 'جارٍ الإنشاء…' : 'ابدأ العمل'),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _p1.dispose();
    _p2.dispose();
    super.dispose();
  }
}
