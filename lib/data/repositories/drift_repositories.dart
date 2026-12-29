import 'package:drift/drift.dart' show Value;
import '../../core/utils/jalali_utils.dart';
import '../../core/utils/text.dart';
import '../../domain/enums.dart';
import '../../domain/models.dart';
import '../../domain/repositories.dart';
import '../db/app_database.dart' as db;

Person _person(db.Person r) => Person(
    id: r.id,
    profileId: r.profileId,
    name: r.name,
    phone: r.phone,
    address: r.address,
    notes: r.notes);

LedgerEntry _entry(db.LedgerTransaction r) => LedgerEntry(
    id: r.id,
    personId: r.personId,
    date: r.date,
    type: r.type,
    amount: r.amount,
    currency: r.currency,
    description: r.description,
    done: r.done,
    settledDate: r.settledDate,
    rentId: r.rentId,
    settleNote: r.settleNote,
    settleMove: r.settleMove);

String _required(String name) {
  if (name.trim().isEmpty) throw ArgumentError('نام را وارد کنید');
  return name;
}

class DriftProfileRepository implements ProfileRepository {
  DriftProfileRepository(this._db);
  final db.AppDatabase _db;

  @override
  Stream<List<Profile>> watchAll() => _db.profilesDao.watchAll().map((rows) => [
        for (final r in rows) Profile(id: r.id, name: r.name, type: r.type)
      ]);

  @override
  Future<int> add(String name) => _db.profilesDao.add(_required(name));

  @override
  Future<void> rename(int id, String name) =>
      _db.profilesDao.rename(id, _required(name));

  @override
  Future<void> delete(int id) => _db.transaction(() async {
        if ((await watchAll().first).length <= 1) {
          throw StateError('آخرین پروفایل قابل حذف نیست');
        }
        await _db.profilesDao.remove(id);
      });
}

class DriftPersonRepository implements PersonRepository {
  DriftPersonRepository(this._db);
  final db.AppDatabase _db;

  @override
  Stream<List<Person>> watch(int profileId, {String query = ''}) => _db
      .personsDao
      .watch(profileId, query: query)
      .map((rows) => rows.map(_person).toList());

  @override
  Future<void> save(Person p) async {
    _required(p.name);
    if (p.id == 0) {
      await _db.personsDao.add(p.profileId, p.name,
          phone: p.phone, address: p.address, notes: p.notes);
    } else {
      await _db.personsDao.edit(
          p.id,
          db.PersonsCompanion(
              name: Value(normalizeFa(p.name)),
              phone: Value(toLatinDigits(p.phone)),
              address: Value(p.address),
              notes: Value(p.notes)));
    }
  }

  @override
  Future<void> delete(int id) => _db.personsDao.remove(id);
}

class DriftLedgerRepository implements LedgerRepository {
  DriftLedgerRepository(this._db);
  final db.AppDatabase _db;

  @override
  Stream<List<LedgerEntry>> watchForPerson(int personId) => _db.transactionsDao
      .watchForPerson(personId)
      .map((rows) => rows.map(_entry).toList());

  @override
  Stream<List<ReportRow>> watchReport(int profileId,
          {String? from, String? to}) =>
      _db.transactionsDao.watchReport(profileId, from: from, to: to).map(
          (rows) => [
                for (final (t, p) in rows) (entry: _entry(t), person: _person(p))
              ]);

  @override
  Stream<Map<Currency, Balance>> watchTotals(int profileId,
          {int? personId, String? from, String? to}) =>
      _db.transactionsDao
          .watchTotals(profileId, personId: personId, from: from, to: to);

  @override
  Future<void> save(LedgerEntry e) async {
    final date = tryParseJalali(e.date);
    if (date == null) throw ArgumentError('تاریخ نامعتبر است');
    if (!e.amount.isFinite || e.amount <= 0) {
      throw ArgumentError('مبلغ باید بیشتر از صفر باشد');
    }
    final row = db.LedgerTransactionsCompanion.insert(
        personId: e.personId,
        date: formatJalali(date),
        type: e.type,
        amount: e.amount,
        currency: e.currency,
        description: Value(e.description),
        done: Value(e.done),
        rentId: e.rentId == null ? const Value.absent() : Value(e.rentId));
    if (e.id == 0) {
      await _db.transactionsDao.add(row);
    } else {
      await _db.transactionsDao.edit(e.id, row);
    }
  }

  @override
  Future<void> setDone(int id, bool done) =>
      _db.transactionsDao.setDone(id, done);

  @override
  Future<void> delete(int id) => _db.transactionsDao.remove(id);
}
