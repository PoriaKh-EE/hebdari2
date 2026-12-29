import 'package:file_picker/file_picker.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:typed_data';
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

  Future<void> _run(BuildContext context, WidgetRef ref, bool? overwrite) async {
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
        final saved = await FilePicker.saveFile(
            fileName:
                'hesabdari-${todayJalali().replaceAll('/', '-')}.hsb',
            bytes: Uint8List.fromList(bytes));
        if (saved != null) say('پشتیبان ذخیره شد');
      } else {
        final data = await decryptBackup(await file!.readAsBytes(), password);
        await snapshot.restore(data, overwrite: overwrite);
        say('بازیابی انجام شد');
      }
    } catch (e) {
      say('ناموفق: رمز یا فایل را بررسی کنید ($e)');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => Card(
        child: Column(children: [
          ListTile(
              leading: const Icon(Icons.save_alt),
              title: const Text('تهیه پشتیبان'),
              onTap: () => _run(context, ref, null)),
          ListTile(
              leading: const Icon(Icons.merge),
              title: const Text('بازیابی: ترکیب'),
              subtitle: const Text('داده‌ها ادغام می‌شوند؛ تغییر جدیدتر می‌ماند'),
              onTap: () => _run(context, ref, false)),
          ListTile(
              leading: const Icon(Icons.restore),
              title: const Text('بازیابی: جایگزینی'),
              subtitle: const Text('همه داده‌های فعلی حذف می‌شود'),
              onTap: () => _run(context, ref, true)),
        ]),
      );
}
