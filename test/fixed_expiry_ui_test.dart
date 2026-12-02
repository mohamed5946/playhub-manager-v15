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
  /// ثم التخلص منها يغلق الـ DB (onDispose في databaseProvider).
  /// صف الموظف يُدرج مباشرة بلا تشفير: هذان الاختباران لا يسجّلان دخولًا
  /// أبدًا — الصف مطلوب فقط كمفتاح أجنبي لمنشئ الجلسة.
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

  // تسعير ثابت للاختبار (60 ج.م/ساعة، تقريب للدقيقة، بلا حد أدنى) — حساب
  // الأسعار نفسه مغطى بـ billing_test؛ هنا يهمّنا ظهور الشريحة والحظر فقط.
  const testPricing = PricingConfig(
    baseHourly: 6000,
    vipHourly: 9000,
    groupMode: 'fixed',
    groupExtraPiasters: 0,
    groupExtraPercent: 0,
    rounding: 'minute',
    minSessionMinutes: 0,
    minChargePiasters: 0,
  );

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
        // المزودان غير المتزامنان بقيم جاهزة: مراقبة StreamProvider/
        // FutureProvider حيّين داخل pumpWidget تعلّق الإطار الأول في بيئة
        // FakeAsync (شُخّص بـ probes منفصلة) — فلا نترك أي مزود حيّ يقرأ
        // من الـ DB أو من مؤقت دوري في هذا الاختبار. (Riverpod 2.x لا
        // يملك overrideWithValue على Future/StreamProvider، فنعيد
        // التوجيه بدالة ترجع القيمة الجاهزة فورًا.)
        clockProvider.overrideWith((ref) => Stream.value(DateTime.now())),
        pricingProvider.overrideWith((ref) async => testPricing),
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
