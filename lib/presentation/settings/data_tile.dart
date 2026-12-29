import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../core/backup_dir.dart';
import '../../core/utils/jalali_utils.dart';
import '../../data/db/database_provider.dart';
import '../../data/sync/backup_crypto.dart';
import '../../data/sync/snapshot.dart';

/// Encrypted backup file, restored by combining or overwriting.
class DataTile extends ConsumerWidget {
  const DataTile({super.key});

  Future<String?> _password(BuildContext context) async {
    var value = '';
    final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
                title: const Text('رمز پشتیبان (حداقل ۸ نویسه)'),
                content: TextField(
                    obscureText: true, onChanged: (v) => value = v),
                actions: [
                  FilledButton(
                      onPressed: () => Navigator.pop(c, true),
                      child: const Text('تأیید')),
                ]));
    return ok == true && value.length >= 8 ? value : null;
  }

  Future<void> _run(BuildContext context, WidgetRef ref, bool? overwrite,
      {bool forceDialog = false}) async {
    final messenger = ScaffoldMessenger.of(context);
    final snapshot = Snapshot(ref.read(databaseProvider));
    void say(String text) =>
        messenger.showSnackBar(SnackBar(content: Text(text)));
    try {
      final file = overwrite == null ? null : await openFile();
      if (overwrite != null && file == null) return;
      if (!context.mounted) return;
      final password = await _password(context);
      if (password == null) return;
      if (overwrite == null) {
        final bytes = await encryptBackup(await snapshot.export(), password);
        final fileName =
            'hesabdari-${todayJalali().replaceAll('/', '-')}.hsb';

        final preferredDir =
            forceDialog ? null : ref.read(backupDirProvider);

        if (preferredDir != null && preferredDir.isNotEmpty) {
          final dir = Directory(preferredDir);
          if (!await dir.exists()) {
            await dir.create(recursive: true);
          }
          final path = p.join(preferredDir, fileName);
          final out = File(path);
          await out.writeAsBytes(bytes, flush: true);

          if (await out.exists()) {
            say('پشتیبان ذخیره شد:\n$path');
          } else {
            say('فایل نوشته نشد: $path');
          }
        } else {
          final saved = await FilePicker.saveFile(
            fileName: fileName,
            bytes: Uint8List.fromList(bytes),
          );
          if (saved != null) {
            say('پشتیبان ذخیره شد:\n$saved');
          } else {
            say('ذخیره لغو شد');
          }
        }
      } else {
        final data = await decryptBackup(await file!.readAsBytes(), password);
        await snapshot.restore(data, overwrite: overwrite);
        say('بازیابی انجام شد');
      }
    } catch (e, st) {
      debugPrint('backup failed: $e\n$st');
      say('ناموفق: $e');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dir = ref.watch(backupDirProvider);

    return Card(
      child: Column(children: [
        ListTile(
          leading: const Icon(Icons.folder_outlined),
          title: const Text('پوشه پشتیبان'),
          subtitle: Text(
              dir ?? 'انتخاب نشده — هر بار مسیر پرسیده می‌شود'),
          trailing: IconButton(
            icon: const Icon(Icons.folder_open),
            tooltip: 'انتخاب پوشه',
            onPressed: () async {
              final selected = await getDirectoryPath(
                confirmButtonText: 'انتخاب',
              );
              if (selected != null) {
                await ref.read(backupDirProvider.notifier).set(selected);
              }
            },
          ),
          onLongPress: dir == null
              ? null
              : () async {
                  await ref.read(backupDirProvider.notifier).set(null);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text('پوشه پیش‌فرض پاک شد')),
                    );
                  }
                },
        ),
        ListTile(
            leading: const Icon(Icons.save_alt),
            title: const Text('تهیه پشتیبان'),
            subtitle: const Text('نگه‌داشتن = انتخاب مسیر دستی'),
            onTap: () => _run(context, ref, null),
            onLongPress: () =>
                _run(context, ref, null, forceDialog: true)),
        ListTile(
            leading: const Icon(Icons.merge),
            title: const Text('بازیابی: ترکیب'),
            subtitle:
                const Text('داده‌ها ادغام می‌شوند؛ تغییر جدیدتر می‌ماند'),
            onTap: () => _run(context, ref, false)),
        ListTile(
            leading: const Icon(Icons.restore),
            title: const Text('بازیابی: جایگزینی'),
            subtitle: const Text('همه داده‌های فعلی حذف می‌شود'),
            onTap: () => _run(context, ref, true)),
      ]),
    );
  }
}
