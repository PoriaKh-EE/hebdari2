import 'enums.dart';
import 'models.dart';

abstract interface class ProfileRepository {
  Stream<List<Profile>> watchAll();
  Future<int> add(String name);
  Future<void> rename(int id, String name);
  Future<void> delete(int id);
}

abstract interface class PersonRepository {
  Stream<List<Person>> watch(int profileId, {String query});

  /// Inserts when id is 0, otherwise updates.
  Future<void> save(Person person);
  Future<void> delete(int id);
}

abstract interface class LedgerRepository {
  Stream<List<LedgerEntry>> watchForPerson(int personId);
  Stream<List<ReportRow>> watchReport(int profileId, {String? from, String? to});
  Stream<Map<Currency, Balance>> watchTotals(int profileId,
      {int? personId, String? from, String? to});

  /// Inserts when id is 0, otherwise updates.
  Future<void> save(LedgerEntry entry);
  Future<void> setDone(int id, bool done);
  Future<void> delete(int id);
}
