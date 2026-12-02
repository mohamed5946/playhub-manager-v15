/// بوابة التطبيق: أول تشغيل ← إعداد الأدمن ← تسجيل الدخول ← الشاشة الرئيسية
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/force_change_password_screen.dart';
import '../features/shell/main_shell.dart';
import '../state/providers.dart';

final setupStateProvider = FutureProvider<({bool adminConfigured, bool setupDone})>(
  (ref) async {
    final s = ref.watch(settingsRepoProvider);
    return (
      adminConfigured: await s.isAdminConfigured,
      setupDone: await s.isSetupDone,
    );
  },
);

class AppGate extends ConsumerWidget {
  const AppGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final setup = ref.watch(setupStateProvider);
    final auth = ref.watch(authProvider);

    return setup.when(
      loading: () => const Scaffold(
          body: AppBackground(
              child: Center(child: CircularProgressIndicator()))),
      error: (e, _) => Scaffold(
          body: AppBackground(child: Center(child: Text('خطأ: $e')))),
      data: (s) {
        if (!s.adminConfigured || !s.setupDone) {
          return const OnboardingScreen();
        }
        if (auth.user == null) {
          return const LoginScreen();
        }
        if (auth.needsPasswordChange) {
          return const ForceChangePasswordScreen();
        }
        return const MainShell();
      },
    );
  }
}
