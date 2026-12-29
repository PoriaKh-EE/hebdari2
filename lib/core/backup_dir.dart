import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class BackupDirSetting extends Notifier<String?> {
  @override
  String? build() {
    _load();
    return null;
  }

  Future<void> _load() async {
    final p = SharedPreferencesAsync();
    state = await p.getString('backupDir');
  }

  Future<void> set(String? path) async {
    state = (path == null || path.isEmpty) ? null : path;
    final p = SharedPreferencesAsync();
    if (state == null) {
      await p.remove('backupDir');
    } else {
      await p.setString('backupDir', state!);
    }
  }
}

final backupDirProvider =
    NotifierProvider<BackupDirSetting, String?>(BackupDirSetting.new);
