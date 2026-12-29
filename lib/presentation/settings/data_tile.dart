import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../core/backup_dir.dart';
import '../../core/utils/jalali_utils.dart';
import '../../data/db/database_provider.dart';
import '../../data/sync/snapshot.dart';

/// Plain JSON backup: one tap to save, one file to restore.
class DataTile extends ConsumerWidget {
  const DataTile({super.key});

  Future<void> _backup(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final data = await Snapshot(ref.read(databaseProvider)).export();
      final bytes = utf8.encode(jsonEncode(data));
      final name = 'hesabdari-${todayJalali().replaceAll('/', '-')}.json';
      final dir = ref.read(backupDirProvider);
      if (dir != null) {
        await Directory(dir).create(recursive: true);
        await File(p.join(dir, name)).writeAsBytes(bytes, flush: true);
      } else if (await FilePicker.saveFile(fileName: name, bytes: bytes) ==
          null) {
        return;
      }
      messenger.showSnackBar(const SnackBar(content: Text('پشتیبان ذخیره شد')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('ذخیره نشد: $e')));
    }
  }

  Future<void> _restore(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final snapshot = Snapshot(ref.read(databaseProvider));
    try {
      final file = await openFile();
      if (file == null || !context.mounted) return;
      final overwrite = await showDialog<bool>(
        context: context,
        builder: (c) => SimpleDialog(title: const Text('بازیابی'), children: [
          ListTile(
              leading: const Icon(Icons.merge),
              title: const Text('ترکیب با داده‌های فعلی'),
              onTap: () => Navigator.pop(c, false)),
          ListTile(
              leading: const Icon(Icons.restore),
              title: const Text('جایگزینی'),
              subtitle: const Text('داده‌های فعلی حذف می‌شود'),
              onTap: () => Navigator.pop(c, true)),
        ]),
      );
      if (overwrite == null) return;
      final data = jsonDecode(utf8.decode(await file.readAsBytes()));
      await snapshot.restore(data as Map<String, Object?>,
          overwrite: overwrite);
      messenger.showSnackBar(const SnackBar(content: Text('بازیابی انجام شد')));
    } catch (e) {
      messenger.showSnackBar(
          const SnackBar(content: Text('این فایل پشتیبان معتبر نیست')));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dir = ref.watch(backupDirProvider);
    return Card(
      child: Column(children: [
        ListTile(
            leading: const Icon(Icons.save_alt),
            title: const Text('تهیه پشتیبان'),
            onTap: () => _backup(context, ref)),
        ListTile(
            leading: const Icon(Icons.restore),
            title: const Text('بازیابی از فایل'),
            onTap: () => _restore(context, ref)),
        ListTile(
          leading: const Icon(Icons.folder_outlined),
          title: const Text('پوشه پشتیبان'),
          subtitle: Text(dir ?? 'هر بار پرسیده می‌شود'),
          onTap: () async {
            final selected = await getDirectoryPath();
            if (selected != null) {
              await ref.read(backupDirProvider.notifier).set(selected);
            }
          },
          trailing: dir == null
              ? null
              : IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () =>
                      ref.read(backupDirProvider.notifier).set(null)),
        ),
      ]),
    );
  }
}
