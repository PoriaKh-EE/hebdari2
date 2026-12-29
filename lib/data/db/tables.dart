import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';
import '../../domain/enums.dart';

class TxTypeConverter extends TypeConverter<TxType, String> {
  const TxTypeConverter();
  @override
  TxType fromSql(String db) => TxType.values.firstWhere((e) => e.dbValue == db);
  @override
  String toSql(TxType value) => value.dbValue;
}

class CurrencyConverter extends TypeConverter<Currency, String> {
  const CurrencyConverter();
  @override
  Currency fromSql(String db) =>
      Currency.values.firstWhere((e) => e.dbValue == db);
  @override
  String toSql(Currency value) => value.dbValue;
}

/// syncId identifies a row across devices (int ids collide),
/// updatedAt drives last-write-wins, deletedAt lets deletions sync.
mixin SyncColumns on Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get syncId =>
      text().clientDefault(() => const Uuid().v4()).unique()();
  DateTimeColumn get createdAt =>
      dateTime().clientDefault(() => DateTime.now().toUtc())();
  DateTimeColumn get updatedAt =>
      dateTime().clientDefault(() => DateTime.now().toUtc())();
  DateTimeColumn get deletedAt => dateTime().nullable()();
}

class Profiles extends Table with SyncColumns {
  TextColumn get name => text().withLength(min: 1, max: 100)();
  TextColumn get type => text().withDefault(const Constant('Personal'))();
}

@DataClassName('Person')
class Persons extends Table with SyncColumns {
  IntColumn get profileId => integer().references(Profiles, #id)();
  TextColumn get name => text().withLength(min: 1, max: 200)();
  TextColumn get phone => text().withDefault(const Constant(''))();
  TextColumn get address => text().withDefault(const Constant(''))();
  TextColumn get notes => text().withDefault(const Constant(''))();
}

@DataClassName('LedgerTransaction')
class LedgerTransactions extends Table with SyncColumns {
  @override
  String get tableName => 'transactions';

  IntColumn get personId => integer().references(Persons, #id)();
  TextColumn get date => text().withLength(min: 10, max: 10)();
  TextColumn get type => text().map(const TxTypeConverter())();
  RealColumn get amount => real()();
  TextColumn get currency => text().map(const CurrencyConverter())();
  TextColumn get description => text().withDefault(const Constant(''))();
  BoolColumn get done => boolean().withDefault(const Constant(false))();
  TextColumn get settledDate => text().nullable()();
  TextColumn get settleNote => text().withDefault(const Constant(''))();
  TextColumn get rentId => text().nullable()(); // groups a rent contract
  TextColumn get settleMove => text().nullable()(); // bank move syncId
}

class BankAccounts extends Table with SyncColumns {
  IntColumn get profileId => integer().references(Profiles, #id)();
  TextColumn get name => text().withLength(min: 1, max: 100)();
  TextColumn get kind => textEnum<AccountKind>()();
}

/// Positive amount = deposit, negative = withdrawal.
class BankMoves extends Table with SyncColumns {
  IntColumn get accountId => integer().references(BankAccounts, #id)();
  TextColumn get date => text().withLength(min: 10, max: 10)();
  RealColumn get amount => real()();
  TextColumn get description => text().withDefault(const Constant(''))();
}
