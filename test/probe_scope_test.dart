// PROBE (تشخيص فقط — يُحذف بعد تثبيت السبب): هل ProviderScope نفسه
// مع الـ overrides (بلا أي Consumer) يعلّق pumpWidget؟
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playhub_manager/core/theme.dart';
import 'package:playhub_manager/data/database.dart';
import 'package:playhub_manager/data/repos_core.dart';
import 'package:playhub_manager/data/repos_ops.dart';
import 'package:playhub_manager/state/providers.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  Future<Database> fresh() => databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
          version: dbVersion, onCreate: createSchema, singleInstance: false));

  testWidgets('probe: ProviderScope with no consumer pumps', (tester) async {
    final db = await fresh();
    Diag.attach(db);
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
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('plain'), findsOneWidget);
  }, timeout: const Timeout(Duration(minutes: 1)));
}
