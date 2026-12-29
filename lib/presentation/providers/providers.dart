import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../data/db/database_provider.dart';
import '../../data/repositories/drift_repositories.dart';
import '../../domain/enums.dart';
import '../../domain/models.dart';
import '../../domain/repositories.dart';

final profileRepositoryProvider = Provider<ProfileRepository>(
    (ref) => DriftProfileRepository(ref.watch(databaseProvider)));
final personRepositoryProvider = Provider<PersonRepository>(
    (ref) => DriftPersonRepository(ref.watch(databaseProvider)));
final ledgerRepositoryProvider = Provider<LedgerRepository>(
    (ref) => DriftLedgerRepository(ref.watch(databaseProvider)));

final profilesProvider = StreamProvider(
    (ref) => ref.watch(profileRepositoryProvider).watchAll());

class SelectedProfileId extends Notifier<int?> {
  static const _key = 'selectedProfile';

  @override
  int? build() {
    _load();
    return null;
  }

  Future<void> _load() async {
    final saved = await SharedPreferencesAsync().getInt(_key);
    if (saved != null && state == null) state = saved;
  }

  Future<void> select(int id) async {
    state = id;
    await SharedPreferencesAsync().setInt(_key, id);
  }
}

final selectedProfileIdProvider =
    NotifierProvider<SelectedProfileId, int?>(SelectedProfileId.new);

/// Falls back to the first profile if the saved one no longer exists.
final activeProfileProvider = Provider<Profile?>((ref) {
  final all = ref.watch(profilesProvider).value ?? const <Profile>[];
  final id = ref.watch(selectedProfileIdProvider);
  return all.where((p) => p.id == id).firstOrNull ?? all.firstOrNull;
});

final personsProvider =
    StreamProvider.autoDispose.family<List<Person>, String>((ref, query) {
  final profile = ref.watch(activeProfileProvider);
  if (profile == null) return Stream.value(const []);
  return ref
      .watch(personRepositoryProvider)
      .watch(profile.id, query: query);
});

final personEntriesProvider = StreamProvider.autoDispose
    .family<List<LedgerEntry>, int>((ref, personId) =>
        ref.watch(ledgerRepositoryProvider).watchForPerson(personId));

typedef DateRange = ({String? from, String? to});

final reportProvider = StreamProvider.autoDispose
    .family<List<ReportRow>, DateRange>((ref, range) {
  final profile = ref.watch(activeProfileProvider);
  if (profile == null) return Stream.value(const []);
  return ref
      .watch(ledgerRepositoryProvider)
      .watchReport(profile.id, from: range.from, to: range.to);
});

typedef TotalsFilter = ({int? personId, String? from, String? to});

/// Open (not Done) debt and credit per currency.
final totalsProvider =
    StreamProvider.autoDispose.family((ref, TotalsFilter f) {
  final profile = ref.watch(activeProfileProvider);
  if (profile == null) return Stream.value(<Currency, Balance>{});
  return ref.watch(ledgerRepositoryProvider).watchTotals(profile.id,
      personId: f.personId, from: f.from, to: f.to);
});
