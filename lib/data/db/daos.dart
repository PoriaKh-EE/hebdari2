import 'package:drift/drift.dart';
import '../../core/utils/jalali_utils.dart';
import '../../core/utils/text.dart';
import '../../domain/enums.dart';
import '../../domain/models.dart' show Balance;
import 'app_database.dart';
import 'tables.dart';

part 'daos.g.dart';

DateTime _now() => DateTime.now().toUtc();

@DriftAccessor(tables: [Profiles, Persons, LedgerTransactions])
class ProfilesDao extends DatabaseAccessor<AppDatabase>
    with _$ProfilesDaoMixin {
  ProfilesDao(super.db);

  Stream<List<Profile>> watchAll() => (select(profiles)
        ..where((p) => p.deletedAt.isNull())
        ..orderBy([(p) => OrderingTerm.asc(p.name)]))
      .watch();

  Future<int> add(String name, {String type = 'Personal'}) =>
      into(profiles).insert(ProfilesCompanion.insert(
          name: normalizeFa(name), type: Value(type)));

  Future<void> rename(int id, String name) =>
      (update(profiles)..where((p) => p.id.equals(id))).write(ProfilesCompanion(
          name: Value(normalizeFa(name)), updatedAt: Value(_now())));

  /// Soft-deletes the profile with its people and transactions.
  Future<void> remove(int id) => transaction(() async {
        final people = await (select(persons)
              ..where((p) => p.profileId.equals(id) & p.deletedAt.isNull()))
            .get();
        for (final p in people) {
          await db.personsDao.remove(p.id);
        }
        await (update(profiles)..where((p) => p.id.equals(id))).write(
            ProfilesCompanion(
                deletedAt: Value(_now()), updatedAt: Value(_now())));
      });
}

@DriftAccessor(tables: [Persons, LedgerTransactions])
class PersonsDao extends DatabaseAccessor<AppDatabase> with _$PersonsDaoMixin {
  PersonsDao(super.db);

  Stream<List<Person>> watch(int profileId, {String query = ''}) {
    final q = '%${normalizeFa(query)}%';
    return (select(persons)
          ..where((p) =>
              p.profileId.equals(profileId) &
              p.deletedAt.isNull() &
              (p.name.like(q) | p.phone.like(q)))
          ..orderBy([(p) => OrderingTerm.asc(p.name)]))
        .watch();
  }

  Future<int> add(int profileId, String name,
          {String phone = '', String address = '', String notes = ''}) =>
      into(persons).insert(PersonsCompanion.insert(
          profileId: profileId,
          name: normalizeFa(name),
          phone: Value(toLatinDigits(phone)),
          address: Value(address),
          notes: Value(notes)));

  Future<void> edit(int id, PersonsCompanion c) =>
      (update(persons)..where((p) => p.id.equals(id)))
          .write(c.copyWith(updatedAt: Value(_now())));

  Future<void> remove(int id) => transaction(() async {
        final now = Value(_now());
        await (update(ledgerTransactions)
              ..where((t) => t.personId.equals(id) & t.deletedAt.isNull()))
            .write(LedgerTransactionsCompanion(deletedAt: now, updatedAt: now));
        await (update(persons)..where((p) => p.id.equals(id)))
            .write(PersonsCompanion(deletedAt: now, updatedAt: now));
      });
}

@DriftAccessor(tables: [Persons, LedgerTransactions])
class TransactionsDao extends DatabaseAccessor<AppDatabase>
    with _$TransactionsDaoMixin {
  TransactionsDao(super.db);

  Stream<List<LedgerTransaction>> watchForPerson(int personId) =>
      (select(ledgerTransactions)
            ..where((t) => t.personId.equals(personId) & t.deletedAt.isNull())
            ..orderBy([
              (t) => OrderingTerm.desc(t.date),
              (t) => OrderingTerm.desc(t.id),
            ]))
          .watch();

  Future<int> add(LedgerTransactionsCompanion entry) =>
      into(ledgerTransactions).insert(entry);

  Future<void> edit(int id, LedgerTransactionsCompanion c) =>
      (update(ledgerTransactions)..where((t) => t.id.equals(id)))
          .write(c.copyWith(updatedAt: Value(_now())));

  Future<void> setDone(int id, bool done) =>
      edit(id, LedgerTransactionsCompanion(done: Value(done)));

  Future<void> remove(int id) =>
      edit(id, LedgerTransactionsCompanion(deletedAt: Value(_now())));

  Stream<List<(LedgerTransaction, Person)>> watchReport(int profileId,
      {String? from, String? to}) {
    final t = ledgerTransactions;
    var filter = persons.profileId.equals(profileId) & t.deletedAt.isNull();
    if (from != null) filter &= t.date.isBiggerOrEqualValue(from);
    if (to != null) filter &= t.date.isSmallerOrEqualValue(to);
    final query = select(t).join(
        [innerJoin(persons, persons.id.equalsExp(t.personId))])
      ..where(filter)
      ..orderBy([OrderingTerm.desc(t.date), OrderingTerm.desc(t.id)]);
    return query.watch().map((rows) =>
        [for (final r in rows) (r.readTable(t), r.readTable(persons))]);
  }

  /// Totals per currency for a profile or one person, optionally by date range.
  /// Done (settled) rows are excluded unless includeDone is true.
  Stream<Map<Currency, Balance>> watchTotals(int profileId,
      {int? personId, String? from, String? to, bool includeDone = false}) {
    final t = ledgerTransactions;
    final sum = t.amount.sum();
    var filter = persons.profileId.equals(profileId) & t.deletedAt.isNull();
    if (personId != null) filter &= t.personId.equals(personId);
    if (from != null) filter &= t.date.isBiggerOrEqualValue(from);
    if (to != null) filter &= t.date.isSmallerOrEqualValue(to);
    if (!includeDone) filter &= t.done.equals(false);
    // Rent counts only once its due date arrives.
    filter &= t.rentId.isNull() | t.date.isSmallerOrEqualValue(todayJalali());

    final query = selectOnly(t).join([
      innerJoin(persons, persons.id.equalsExp(t.personId), useColumns: false),
    ])
      ..addColumns([t.currency, t.type, sum])
      ..where(filter)
      ..groupBy([t.currency, t.type]);

    return query.watch().map((rows) {
      final result = <Currency, Balance>{};
      for (final r in rows) {
        final c = r.readWithConverter(t.currency)!;
        final value = r.read(sum) ?? 0;
        final old = result[c] ?? (debt: 0.0, credit: 0.0);
        result[c] = r.readWithConverter(t.type) == TxType.debt
            ? (debt: value, credit: old.credit)
            : (debt: old.debt, credit: value);
      }
      return result;
    });
  }
}
