import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';
import '../../domain/models.dart';
import '../db/app_database.dart';

class SettlementRepository {
  SettlementRepository(this.db);
  final AppDatabase db;

  /// Marks entries settled and, if an account is given, records the money.
  Future<void> settle(List<LedgerEntry> entries,
          {required String date,
          required String note,
          int? accountId,
          required bool Function(LedgerEntry) deposit}) =>
      db.transaction(() async {
        for (final e in entries) {
          String? moveId;
          if (accountId != null) {
            moveId = const Uuid().v4();
            await db.into(db.bankMoves).insert(BankMovesCompanion.insert(
                syncId: Value(moveId),
                accountId: accountId,
                date: date,
                amount: deposit(e) ? e.amount : -e.amount,
                description: Value(note.isEmpty ? 'تسویه' : 'تسویه: $note')));
          }
          await db.transactionsDao.edit(
              e.id,
              LedgerTransactionsCompanion(
                  done: const Value(true),
                  settledDate: Value(date),
                  settleNote: Value(note),
                  settleMove: Value(moveId)));
        }
      });

  /// Undoes a settlement, including its bank record.
  Future<void> reopen(LedgerEntry e) => db.transaction(() async {
        final move = e.settleMove;
        if (move != null) {
          final now = Value(DateTime.now().toUtc());
          await (db.update(db.bankMoves)..where((m) => m.syncId.equals(move)))
              .write(BankMovesCompanion(deletedAt: now, updatedAt: now));
        }
        await db.transactionsDao.edit(
            e.id,
            const LedgerTransactionsCompanion(
                done: Value(false),
                settledDate: Value(null),
                settleNote: Value(''),
                settleMove: Value(null)));
      });

  Future<(BankMove, BankAccount)?> bankRecord(String moveId) async {
    final m = db.bankMoves, a = db.bankAccounts;
    final row = await (db.select(m).join([
      innerJoin(a, a.id.equalsExp(m.accountId))
    ])
          ..where(m.syncId.equals(moveId) & m.deletedAt.isNull()))
        .getSingleOrNull();
    return row == null ? null : (row.readTable(m), row.readTable(a));
  }
}
