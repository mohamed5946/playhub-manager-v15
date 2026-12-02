import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playhub_manager/core/constants.dart';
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
  Future<({Database db, int partitionId})> expiredFixedSetup() async {
    final db = await fresh();
    Diag.attach(db);
    final empId = await UsersRepo(db).create(
        username: 'emp1',
        displayName: 'موظف',
        role: Roles.cashier,
        defaultPassword: 'password1');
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
    // _reload غير متزامن — لا نستخدم pumpAndSettle أبدًا
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  testWidgets('expired fixed session shows the expired chip', (tester) async {
    final setup = await expiredFixedSetup();
    await pumpDetail(tester, setup.db, setup.partitionId);
    expect(find.text('انتهت المدة — بانتظار الإنهاء والدفع'), findsOneWidget);
    // والجلسة ما زالت مفتوحة: زر الإنهاء موجود
    expect(find.text('إنهاء ودفع'), findsOneWidget);
  }, timeout: const Timeout(Duration(minutes: 2)));

  testWidgets('adding from menu is blocked after fixed expiry',
      (tester) async {
    final setup = await expiredFixedSetup();
    await pumpDetail(tester, setup.db, setup.partitionId);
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
