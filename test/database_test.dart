import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hesabdari/data/db/app_database.dart';
import 'package:hesabdari/domain/enums.dart';

void main() {
  test('totals are grouped by currency and type', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final profile = (await db.profilesDao.watchAll().first).single;
    final person = await db.personsDao.add(profile.id, 'علي');

    for (final (type, amount) in [(TxType.debt, 100.0), (TxType.credit, 250.0)]) {
      await db.transactionsDao.add(LedgerTransactionsCompanion.insert(
          personId: person,
          date: '1405/10/08',
          type: type,
          amount: amount,
          currency: Currency.toman));
    }

    final totals = await db.transactionsDao.watchTotals(profile.id).first;
    expect(totals[Currency.toman], (debt: 100.0, credit: 250.0));
  });
}
