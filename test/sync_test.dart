import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hesabdari/data/db/app_database.dart';
import 'package:hesabdari/data/sync/backup_crypto.dart';
import 'package:hesabdari/data/sync/snapshot.dart';

void main() {
  test('encrypted backup restores into another database', () async {
    final a = AppDatabase(NativeDatabase.memory());
    final b = AppDatabase(NativeDatabase.memory());
    addTearDown(a.close);
    addTearDown(b.close);
    final profile = (await a.profilesDao.watchAll().first).single;
    await a.personsDao.add(profile.id, 'رضا');

    final bytes = await encryptBackup(await Snapshot(a).export(), 'secret-123');
    final data = await decryptBackup(bytes, 'secret-123');
    await Snapshot(b).merge(data);
    await Snapshot(b).merge(data); // merging twice must not duplicate

    final other = (await b.profilesDao.watchAll().first).single;
    final people = await b.personsDao.watch(other.id).first;
    expect(people.single.name, 'رضا');
  });
}
