import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playhub_manager/core/constants.dart';
import 'package:playhub_manager/core/gamepad_logo.dart';
import 'package:playhub_manager/core/theme.dart';
import 'package:playhub_manager/data/database.dart';
import 'package:playhub_manager/data/repos_core.dart';
import 'package:playhub_manager/data/repos_ops.dart';
import 'package:playhub_manager/features/stations/partition_detail_screen.dart';
import 'package:playhub_manager/state/providers.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  Future<Database> fresh() => databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
          version: dbVersion, onCreate: createSchema, singleInstance: false));

  /// DB فيها جهاز + جلسة محددة المدة (60 دقيقة) بدأت من ساعتين — منتهية.
  /// نستخدم الـ repos مباشرة على الـ DB، بلا ProviderContainer: إنشاء حاوية
  /// ثم التخلص منها يغلق الـ DB (onDispose في databaseProvider)، وبناء
  /// الشاشة قبل اكتمال مستقبل الـ DB يجعل requireValue يرمي، فيبقى
  /// _loading صحيحًا وتعلق الشاشة على الدراع الدوّار (repeat) فيعلق الاختبار.
  /// صف الموظف يُدرج مباشرة بلا تشفير: هذان الاختباران لا يسجّلان دخولًا
  /// أبدًا — الصف مطلوب فقط كمفتاح أجنبي لمنشئ الجلسة — فيبقى الاختبار
  /// بلا Isolate.run (Argon2id) أصلًا.
  Future<({Database db, int partitionId})> expiredFixedSetup() async {
    final db = await fresh();
    Diag.attach(db);
    final empId = await db.insert('users', {
      'username': 'emp1',
      'display_name': 'موظف',
      'password_hash': 'test-only-not-a-real-hash',
      'password_salt': 'test-only-salt',
      'role': Roles.cashier,
      'must_change_password': 0,
      'is_active': 1,
      'created_at': DateTime.now().toIso8601String(),
    });
    final pid = await PartitionsRepo(db).create(
        name: 'جهاز 1',
        deviceType: 'PS4',
        isVip: false,
        status: PartitionStatus.available);
    final sid = await SessionsRepo(db).start(
        partitionId: pid,
        employeeId: empId,
        sessionType: SessionTypes.fixedDuration,
        playersCount: 1,
        hourlyRatePiasters: 6000,
        plannedMinutes: 60);
    await db.update(
        'sessions',
        {
          'start_time':
              DateTime.now().subtract(const Duration(hours: 2)).toIso8601String()
        },
        where: 'id = ?',
        whereArgs: [sid]);
    return (db: db, partitionId: pid);
  }

  Future<void> pumpDetail(WidgetTester tester, Database db, int pid) async {
    debugPrint('MARK pumpDetail: pumpWidget start');
    await tester.pumpWidget(ProviderScope(
      overrides: [
        databaseProvider.overrideWith((ref) async => db),
        // الـ repos بالقيمة مباشرة: بلا سباق requireValue مع مستقبل الـ DB
        settingsRepoProvider.overrideWithValue(SettingsRepo(db)),
        usersRepoProvider.overrideWithValue(UsersRepo(db)),
        auditRepoProvider.overrideWithValue(AuditRepo(db)),
        diagnosticsRepoProvider.overrideWithValue(DiagnosticsRepo(db)),
        partitionsRepoProvider.overrideWithValue(PartitionsRepo(db)),
        productsRepoProvider.overrideWithValue(ProductsRepo(db)),
        sessionsRepoProvider.overrideWithValue(SessionsRepo(db)),
        orderItemsRepoProvider.overrideWithValue(OrderItemsRepo(db)),
        invoicesRepoProvider.overrideWithValue(InvoicesRepo(db)),
        cashboxRepoProvider.overrideWithValue(CashboxRepo(db)),
        // نبضة واحدة بدل Stream.periodic كل ثانية — لا مؤقتات دورية في الاختبار
        clockProvider.overrideWith((ref) => Stream.value(DateTime.now())),
      ],
      child: MaterialApp(
        theme: buildAppTheme(),
        home: PartitionDetailScreen(partitionId: pid),
      ),
    ));
    debugPrint('MARK pumpDetail: pumpWidget done');
    // _reload غير متزامن — لا نستخدم pumpAndSettle أبدًا
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
      debugPrint('MARK pumpDetail: pump $i done');
    }
    debugPrint('MARK pumpDetail: done');
  }

  // ---- PROBES: تضييق مكان التعليق داخل pumpWidget (تحذف بعد التشخيص) ----
  testWidgets('probe: loader alone pumps', (tester) async {
    debugPrint('MARK probe1: pumpWidget start');
    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(),
      home:
          const Scaffold(body: Center(child: SpinningGamepadLoader(size: 72))),
    ));
    debugPrint('MARK probe1: pumpWidget done');
    await tester.pump(const Duration(milliseconds: 200));
    debugPrint('MARK probe1: pump done');
    expect(find.byType(SpinningGamepadLoader), findsOneWidget);
  }, timeout: const Timeout(Duration(minutes: 1)));

  testWidgets('probe: minimal consumer watching clock+pricing pumps',
      (tester) async {
    debugPrint('MARK probe3: setup start');
    final db = await fresh();
    Diag.attach(db);
    debugPrint('MARK probe3: setup done');
    await tester.pumpWidget(ProviderScope(
      overrides: [
        databaseProvider.overrideWith((ref) async => db),
        settingsRepoProvider.overrideWithValue(SettingsRepo(db)),
        usersRepoProvider.overrideWithValue(UsersRepo(db)),
        auditRepoProvider.overrideWithValue(AuditRepo(db)),
        diagnosticsRepoProvider.overrideWithValue(DiagnosticsRepo(db)),
        partitionsRepoProvider.overrideWithValue(PartitionsRepo(db)),
        productsRepoProvider.overrideWithValue(ProductsRepo(db)),
        sessionsRepoProvider.overrideWithValue(SessionsRepo(db)),
        orderItemsRepoProvider.overrideWithValue(OrderItemsRepo(db)),
        invoicesRepoProvider.overrideWithValue(InvoicesRepo(db)),
        cashboxRepoProvider.overrideWithValue(CashboxRepo(db)),
        clockProvider.overrideWith((ref) => Stream.value(DateTime.now())),
      ],
      child: MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: Consumer(builder: (context, ref, _) {
            ref.watch(clockProvider);
            final pricing = ref.watch(pricingProvider).valueOrNull;
            return Text(pricing == null ? 'loading' : 'ready');
          }),
        ),
      ),
    ));
    debugPrint('MARK probe3: pumpWidget done');
    await tester.pump(const Duration(milliseconds: 200));
    debugPrint('MARK probe3: pump done');
    expect(find.text('ready'), findsOneWidget);
  }, timeout: const Timeout(Duration(minutes: 1)));

  testWidgets('probe: consumer watching ONLY clock pumps', (tester) async {
    debugPrint('MARK probe4: setup start');
    final db = await fresh();
    Diag.attach(db);
    debugPrint('MARK probe4: setup done');
    await tester.pumpWidget(ProviderScope(
      overrides: [
        databaseProvider.overrideWith((ref) async => db),
        settingsRepoProvider.overrideWithValue(SettingsRepo(db)),
        usersRepoProvider.overrideWithValue(UsersRepo(db)),
        auditRepoProvider.overrideWithValue(AuditRepo(db)),
        diagnosticsRepoProvider.overrideWithValue(DiagnosticsRepo(db)),
        partitionsRepoProvider.overrideWithValue(PartitionsRepo(db)),
        productsRepoProvider.overrideWithValue(ProductsRepo(db)),
        sessionsRepoProvider.overrideWithValue(SessionsRepo(db)),
        orderItemsRepoProvider.overrideWithValue(OrderItemsRepo(db)),
        invoicesRepoProvider.overrideWithValue(InvoicesRepo(db)),
        cashboxRepoProvider.overrideWithValue(CashboxRepo(db)),
        clockProvider.overrideWith((ref) => Stream.value(DateTime.now())),
      ],
      child: MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: Consumer(builder: (context, ref, _) {
            final c = ref.watch(clockProvider).valueOrNull;
            return Text(c == null ? 'loading' : 'ready');
          }),
        ),
      ),
    ));
    debugPrint('MARK probe4: pumpWidget done');
    await tester.pump(const Duration(milliseconds: 200));
    debugPrint('MARK probe4: pump done');
    expect(find.text('ready'), findsOneWidget);
  }, timeout: const Timeout(Duration(minutes: 1)));

  testWidgets('probe: consumer watching ONLY pricing pumps', (tester) async {
    debugPrint('MARK probe5: setup start');
    final db = await fresh();
    Diag.attach(db);
    debugPrint('MARK probe5: setup done');
    await tester.pumpWidget(ProviderScope(
      overrides: [
        databaseProvider.overrideWith((ref) async => db),
        settingsRepoProvider.overrideWithValue(SettingsRepo(db)),
        usersRepoProvider.overrideWithValue(UsersRepo(db)),
        auditRepoProvider.overrideWithValue(AuditRepo(db)),
        diagnosticsRepoProvider.overrideWithValue(DiagnosticsRepo(db)),
        partitionsRepoProvider.overrideWithValue(PartitionsRepo(db)),
        productsRepoProvider.overrideWithValue(ProductsRepo(db)),
        sessionsRepoProvider.overrideWithValue(SessionsRepo(db)),
        orderItemsRepoProvider.overrideWithValue(OrderItemsRepo(db)),
        invoicesRepoProvider.overrideWithValue(InvoicesRepo(db)),
        cashboxRepoProvider.overrideWithValue(CashboxRepo(db)),
        clockProvider.overrideWith((ref) => Stream.value(DateTime.now())),
      ],
      child: MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: Consumer(builder: (context, ref, _) {
            final pricing = ref.watch(pricingProvider).valueOrNull;
            return Text(pricing == null ? 'loading' : 'ready');
          }),
        ),
      ),
    ));
    debugPrint('MARK probe5: pumpWidget done');
    await tester.pump(const Duration(milliseconds: 200));
    debugPrint('MARK probe5: pump done');
    expect(find.text('ready'), findsOneWidget);
  }, timeout: const Timeout(Duration(minutes: 1)));

  testWidgets('probe: ProviderScope with no consumer pumps', (tester) async {
    debugPrint('MARK probe6: setup start');
    final db = await fresh();
    Diag.attach(db);
    debugPrint('MARK probe6: setup done');
    await tester.pumpWidget(ProviderScope(
      overrides: [
        databaseProvider.overrideWith((ref) async => db),
        settingsRepoProvider.overrideWithValue(SettingsRepo(db)),
        usersRepoProvider.overrideWithValue(UsersRepo(db)),
        auditRepoProvider.overrideWithValue(AuditRepo(db)),
        diagnosticsRepoProvider.overrideWithValue(DiagnosticsRepo(db)),
        partitionsRepoProvider.overrideWithValue(PartitionsRepo(db)),
        productsRepoProvider.overrideWithValue(ProductsRepo(db)),
        sessionsRepoProvider.overrideWithValue(SessionsRepo(db)),
        orderItemsRepoProvider.overrideWithValue(OrderItemsRepo(db)),
        invoicesRepoProvider.overrideWithValue(InvoicesRepo(db)),
        cashboxRepoProvider.overrideWithValue(CashboxRepo(db)),
        clockProvider.overrideWith((ref) => Stream.value(DateTime.now())),
      ],
      child: MaterialApp(
        theme: buildAppTheme(),
        home: const Scaffold(body: Text('plain')),
      ),
    ));
    debugPrint('MARK probe6: pumpWidget done');
    await tester.pump(const Duration(milliseconds: 200));
    debugPrint('MARK probe6: pump done');
    expect(find.text('plain'), findsOneWidget);
  }, timeout: const Timeout(Duration(minutes: 1)));

  testWidgets('probe: screen with idle partition pumps', (tester) async {
    debugPrint('MARK probe2: setup start');
    final db = await fresh();
    Diag.attach(db);
    final pid = await PartitionsRepo(db).create(
        name: 'جهاز 1',
        deviceType: 'PS4',
        isVip: false,
        status: PartitionStatus.available);
    debugPrint('MARK probe2: setup done');
    await pumpDetail(tester, db, pid);
    debugPrint('MARK probe2: pumped');
    expect(find.text('لا توجد جلسة نشطة'), findsOneWidget);
  }, timeout: const Timeout(Duration(minutes: 1)));

  testWidgets('expired fixed session shows the expired chip', (tester) async {
    debugPrint('MARK test1: setup start');
    final setup = await expiredFixedSetup();
    debugPrint('MARK test1: setup done');
    await pumpDetail(tester, setup.db, setup.partitionId);
    debugPrint('MARK test1: pumped, checking expects');
    expect(find.text('انتهت المدة — بانتظار الإنهاء والدفع'), findsOneWidget);
    // والجلسة ما زالت مفتوحة: زر الإنهاء موجود
    expect(find.text('إنهاء ودفع'), findsOneWidget);
  }, timeout: const Timeout(Duration(minutes: 2)));

  testWidgets('adding from menu is blocked after fixed expiry',
      (tester) async {
    debugPrint('MARK test2: setup start');
    final setup = await expiredFixedSetup();
    debugPrint('MARK test2: setup done');
    await pumpDetail(tester, setup.db, setup.partitionId);
    debugPrint('MARK test2: pumped, tapping menu');
    await tester.tap(find.text('إضافة من المنيو'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(
        find.text('انتهت مدة الجلسة المحددة. أنهِ الجلسة والدفع قبل إضافة أي طلب'),
        findsOneWidget);
    // شيت المنيو نفسه لا يفتح
    expect(find.text('بحث'), findsNothing);
  }, timeout: const Timeout(Duration(minutes: 2)));
}
