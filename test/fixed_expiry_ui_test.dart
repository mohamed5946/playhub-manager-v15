import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playhub_manager/core/constants.dart';
import 'package:playhub_manager/core/theme.dart';
import 'package:playhub_manager/data/database.dart';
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
  Future<({Database db, int partitionId})> expiredFixedSetup() async {
    final db = await fresh();
    Diag.attach(db);
    final c = ProviderContainer(overrides: [
      databaseProvider.overrideWith((ref) async => db),
    ]);
    final empId = await c.read(usersRepoProvider).create(
        username: 'emp1',
        displayName: 'موظف',
        role: Roles.cashier,
        defaultPassword: 'password1');
    final pid = await c.read(partitionsRepoProvider).create(
        name: 'جهاز 1',
        deviceType: 'PS4',
        isVip: false,
        status: PartitionStatus.available);
    final sid = await c.read(sessionsRepoProvider).start(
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
    c.dispose();
    return (db: db, partitionId: pid);
  }

  Future<void> pumpDetail(WidgetTester tester, Database db, int pid) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWith((ref) async => db)],
      child: MaterialApp(
        theme: buildAppTheme(),
        home: PartitionDetailScreen(partitionId: pid),
      ),
    ));
    // العدّاد الحي Stream.periodic كل ثانية — لا نستخدم pumpAndSettle أبدًا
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
  });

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
  });
}
