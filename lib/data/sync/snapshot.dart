import 'package:drift/drift.dart';
import '../db/app_database.dart';

/// Rows travel as raw columns, with parents referenced by syncId.
class Snapshot {
  Snapshot(this.db);
  final AppDatabase db;

  // Parents first: (table, foreign key column, parent table).
  List<(TableInfo, String?, String?)> get _tables => [
        (db.profiles, null, null),
        (db.persons, 'profile_id', 'profiles'),
        (db.ledgerTransactions, 'person_id', 'persons'),
        (db.bankAccounts, 'profile_id', 'profiles'),
        (db.bankMoves, 'account_id', 'bank_accounts'),
      ];

  Future<List<Map<String, Object?>>> _rows(String table) async => [
        for (final r in await db.customSelect('SELECT * FROM $table').get())
          {...r.data}
      ];

  Future<Map<String, Object?>> export() => db.transaction(() async {
        final out = <String, Object?>{'version': 1};
        for (final (table, fk, parent) in _tables) {
          final rows = await _rows(table.actualTableName);
          if (fk != null) {
            final ids = {
              for (final p in await _rows(parent!)) p['id']: p['sync_id']
            };
            for (final row in rows) {
              row[fk] = ids[row[fk]];
            }
          }
          for (final row in rows) {
            row.remove('id');
          }
          out[table.actualTableName] = rows;
        }
        return out;
      });

  Future<void> restore(Map<String, Object?> data,
          {required bool overwrite}) =>
      db.transaction(() async {
        if (overwrite) {
          for (final (table, _, _) in _tables.reversed) {
            await db.customStatement('DELETE FROM ${table.actualTableName}');
          }
        }
        await merge(data);
      });

  /// Last write wins, row by row.
  Future<void> merge(Map<String, Object?> data) async {
    if (data['version'] != 1) throw const FormatException('نسخه ناشناخته');
    await db.transaction(() async {
      for (final (table, fk, parent) in _tables) {
        final name = table.actualTableName;
        final columns = {for (final c in table.$columns) c.$name}..remove('id');
        final local = {for (final r in await _rows(name)) r['sync_id']: r};
        final parents = fk == null
            ? const {}
            : {for (final p in await _rows(parent!)) p['sync_id']: p['id']};
        final incoming = (data[name] as List).cast<Map<String, dynamic>>();

        // Updates before inserts, so renames free up names first.
        for (final update in [true, false]) {
          for (final source in incoming) {
            final old = local[source['sync_id']];
            if ((old != null) != update) continue;
            final row = {for (final c in columns) c: source[c] as Object?};
            if (old != null && !_wins(row, old)) continue;
            if (fk != null) row[fk] = parents[row[fk]];
            if (name == 'profiles') await _uniqueName(row);

            final keys = row.keys.toList();
            await db.customStatement(
              old == null
                  ? 'INSERT INTO $name (${keys.join(',')}) VALUES (${keys.map((_) => '?').join(',')})'
                  : 'UPDATE $name SET ${keys.map((k) => '$k = ?').join(',')} WHERE id = ?',
              [...row.values, if (old != null) old['id']],
            );
          }
        }
      }
    });
    db.markTablesUpdated(db.allTables);
  }

  bool _wins(Map<String, Object?> remote, Map<String, Object?> local) {
    DateTime at(Object? v) => DateTime.parse(v as String);
    // A fresh install's untouched default profile never beats the backup.
    if (local['sync_id'] == 'default-profile' &&
        at(local['updated_at']).difference(at(local['created_at'])).inSeconds ==
            0) {
      return true;
    }
    return at(remote['updated_at']).isAfter(at(local['updated_at']));
  }

  /// Two devices may each create a profile with the same name.
  Future<void> _uniqueName(Map<String, Object?> row) async {
    if (row['deleted_at'] != null) return;
    final taken = {
      for (final p in await _rows('profiles'))
        if (p['deleted_at'] == null && p['sync_id'] != row['sync_id'])
          p['name']
    };
    final base = row['name'];
    for (var i = 2; taken.contains(row['name']); i++) {
      row['name'] = '$base ($i)';
      row['updated_at'] = DateTime.now().toUtc().toIso8601String();
    }
  }
}
