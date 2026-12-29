import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';
import '../../domain/enums.dart';
import 'daos.dart';
import 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [Profiles, Persons, LedgerTransactions, BankAccounts, BankMoves],
  daos: [ProfilesDao, PersonsDao, TransactionsDao],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
      : super(executor ??
            driftDatabase(
              name: 'hesabdari',
              native: const DriftNativeOptions(
                databaseDirectory: getApplicationSupportDirectory,
              ),
            ));

  @override
  int get schemaVersion => 4;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          // Unique among live rows only, so a deleted name can be reused.
          await customStatement(
              'CREATE UNIQUE INDEX profiles_name ON profiles(name) WHERE deleted_at IS NULL');
          await customStatement(
              'CREATE INDEX persons_profile ON persons(profile_id)');
          await customStatement(
              'CREATE INDEX tx_person_date ON transactions(person_id, date)');
          // Fixed syncId: every device's default profile merges into one.
          await into(profiles).insert(ProfilesCompanion.insert(
              name: 'شخصی', syncId: const Value('default-profile')));
        },
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.createTable(bankAccounts);
            await m.createTable(bankMoves);
          }
          if (from < 3) {
            final t = ledgerTransactions;
            await m.addColumn(t, t.settledDate);
            await m.addColumn(t, t.settleNote);
            await m.addColumn(t, t.settleMove);
            // Bank money used to be stored in rial; now toman everywhere.
            await customStatement(
                "UPDATE bank_moves SET amount = amount / 10.0 WHERE account_id IN (SELECT id FROM bank_accounts WHERE kind = 'rial')");
          }
          if (from < 4) {
            await m.addColumn(ledgerTransactions, ledgerTransactions.rentId);
          }
        },
        beforeOpen: (_) => customStatement('PRAGMA foreign_keys = ON'),
      );
}
