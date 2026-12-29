import 'package:drift/drift.dart';
import '../../domain/enums.dart';
import '../db/app_database.dart';

typedef AccountBalance = (BankAccount, double);

class BankRepository {
  BankRepository(this.db);
  final AppDatabase db;

  Stream<List<AccountBalance>> watchAccounts(int? profileId) {
    final a = db.bankAccounts, m = db.bankMoves;
    final sum = m.amount.sum();
    final query = db.select(a).join([
      leftOuterJoin(m, m.accountId.equalsExp(a.id) & m.deletedAt.isNull(),
          useColumns: false),
    ])
      ..addColumns([sum])
      ..where(profileId == null
          ? a.deletedAt.isNull()
          : a.profileId.equals(profileId) & a.deletedAt.isNull())
      ..groupBy([a.id]);
    return query.watch().map(
        (rows) => [for (final r in rows) (r.readTable(a), r.read(sum) ?? 0)]);
  }

  Stream<List<BankMove>> watchMoves(int accountId) => (db.select(db.bankMoves)
        ..where((m) => m.accountId.equals(accountId) & m.deletedAt.isNull())
        ..orderBy([
          (m) => OrderingTerm.desc(m.date),
          (m) => OrderingTerm.desc(m.id)
        ]))
      .watch();

  Future<void> addAccount(int profileId, String name, AccountKind kind) =>
      db.into(db.bankAccounts).insert(BankAccountsCompanion.insert(
          profileId: profileId, name: name.trim(), kind: kind));

  Future<void> addMove(
          int accountId, String date, double amount, String description) =>
      db.into(db.bankMoves).insert(BankMovesCompanion.insert(
          accountId: accountId,
          date: date,
          amount: amount,
          description: Value(description)));

  Future<void> deleteAccount(int id) {
    final now = Value(DateTime.now().toUtc());
    return (db.update(db.bankAccounts)..where((a) => a.id.equals(id)))
        .write(BankAccountsCompanion(deletedAt: now, updatedAt: now));
  }

  Future<void> deleteMove(int id) {
    final now = Value(DateTime.now().toUtc());
    return (db.update(db.bankMoves)..where((m) => m.id.equals(id)))
        .write(BankMovesCompanion(deletedAt: now, updatedAt: now));
  }

  Future<void> rename(int id, String name) =>
      (db.update(db.bankAccounts)..where((a) => a.id.equals(id))).write(
          BankAccountsCompanion(
              name: Value(name.trim()),
              updatedAt: Value(DateTime.now().toUtc())));

  Future<void> editMove(
          int id, String date, double amount, String description) =>
      (db.update(db.bankMoves)..where((m) => m.id.equals(id))).write(
          BankMovesCompanion(
              date: Value(date),
              amount: Value(amount),
              description: Value(description),
              updatedAt: Value(DateTime.now().toUtc())));

  Future<void> transfer(BankAccount from, BankAccount to, String date,
          double amount, String note) =>
      db.transaction(() async {
        await addMove(from.id, date, -amount, 'انتقال به ${to.name} $note');
        await addMove(to.id, date, amount, 'انتقال از ${from.name} $note');
      });

  /// Moves created by a settlement; they are changed by reopening it.
  Stream<Set<String>> watchSettlementMoves() =>
      (db.select(db.ledgerTransactions)
            ..where((t) => t.settleMove.isNotNull() & t.deletedAt.isNull()))
          .watch()
          .map((rows) => {for (final r in rows) r.settleMove!});
}
