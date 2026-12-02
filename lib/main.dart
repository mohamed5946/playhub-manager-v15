/// نقطة البداية — تهيئة النافذة وقاعدة البيانات والنسخ التلقائي اليومي
library;

import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:window_manager/window_manager.dart';

import 'core/theme.dart';
import 'data/database.dart';
import 'features/app_gate.dart';
import 'state/providers.dart';

String _shorten(String m) => m.length > 500 ? '${m.substring(0, 500)}…' : m;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // قاعدة دائمة: كل الأرقام في التطبيق غربية (0-9) — DateFormat للعربية
  // يطبع أرقامًا مشرقية (٠-٩) افتراضيًا، وهذا يشمل منتقي التاريخ في
  // التقارير. النص العربي يبقى عربيًا؛ الأرقام فقط إنجليزية.
  DateFormat.useNativeDigitsByDefaultFor('ar', false);
  // أي خطأ غير ممسوك في Flutter يُكتب في سجل التشخيص (شاشة الإعدادات ← التشخيص)
  final previousOnError = FlutterError.onError;
  FlutterError.onError = (details) {
    Diag.log('error', 'flutter', _shorten(details.exceptionAsString()));
    previousOnError?.call(details);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    Diag.log('error', 'platform', _shorten(error.toString()));
    return false;
  };
  await windowManager.ensureInitialized();
  const options = WindowOptions(
    size: Size(1380, 840),
    minimumSize: Size(1120, 700),
    center: true,
    title: 'PlayHub Manager',
    backgroundColor: Colors.transparent,
  );
  windowManager.waitUntilReadyToShow(options, () async {
    await windowManager.show();
    await windowManager.focus();
  });
  runApp(const ProviderScope(child: PlayHubApp()));
}

class PlayHubApp extends ConsumerWidget {
  const PlayHubApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      title: 'PlayHub Manager',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const _Bootstrap(),
    );
  }
}

/// تهيئة أولية: فتح القاعدة + نسخ تلقائي يومي
class _Bootstrap extends ConsumerStatefulWidget {
  const _Bootstrap();

  @override
  ConsumerState<_Bootstrap> createState() => _BootstrapState();
}

class _BootstrapState extends ConsumerState<_Bootstrap> {
  bool _backupChecked = false;

  @override
  Widget build(BuildContext context) {
    final dbAsync = ref.watch(databaseProvider);
    return dbAsync.when(
      loading: () => const Scaffold(
        body: AppBackground(
          child: Center(child: CircularProgressIndicator()),
        ),
      ),
      error: (e, _) => Scaffold(
        body: AppBackground(
          child: Center(child: Text('تعذر فتح قاعدة البيانات: $e')),
        ),
      ),
      data: (_) {
        if (!_backupChecked) {
          _backupChecked = true;
          Future.microtask(() => Diag.log('info', 'app', 'بدء تشغيل البرنامج'));
          Future.microtask(() async {
            try {
              await ref.read(backupRepoProvider).autoBackupIfDue();
            } catch (e) {
              await Diag.log('error', 'backup', 'فشل النسخ التلقائي: $e');
            }
          });
        }
        return const AppGate();
      },
    );
  }
}
