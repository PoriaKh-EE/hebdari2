import 'package:cryptography/cryptography.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/db/database_provider.dart';
import '../../data/sync/drive_sync.dart';
import '../../data/sync/snapshot.dart';

class SyncTile extends ConsumerStatefulWidget {
  const SyncTile({super.key});
  @override
  ConsumerState<SyncTile> createState() => _SyncTileState();
}

class _SyncTileState extends ConsumerState<SyncTile> {
  bool busy = false;

  Future<String?> _askPassphrase() {
    var first = '', second = '';
    return showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        scrollable: true,
        title: const Text('رمز پشتیبان (حداقل ۸ نویسه)'),
        content: Column(children: [
          const Text('اگر این رمز را فراموش کنید، پشتیبان باز نمی‌شود.'),
          TextField(
              obscureText: true,
              decoration: const InputDecoration(labelText: 'رمز'),
              onChanged: (v) => first = v),
          const SizedBox(height: 8),
          TextField(
              obscureText: true,
              decoration: const InputDecoration(labelText: 'تکرار رمز'),
              onChanged: (v) => second = v),
        ]),
        actions: [
          FilledButton(
              onPressed: () {
                if (first.length >= 8 && first == second) {
                  Navigator.pop(c, first);
                }
              },
              child: const Text('تأیید')),
        ],
      ),
    );
  }

  Future<void> _sync() async {
    final messenger = ScaffoldMessenger.of(context);
    final service = DriveSync(Snapshot(ref.read(databaseProvider)));
    setState(() => busy = true);
    var message = 'همگام‌سازی انجام شد';
    try {
      if (!await service.hasPassphrase) {
        final value = mounted ? await _askPassphrase() : null;
        if (value == null) return;
        await service.setPassphrase(value);
      }
      await service.sync();
    } on SecretBoxAuthenticationError {
      await service.storage.delete(key: 'passphrase');
      message = 'رمز پشتیبان اشتباه است';
    } catch (e) {
      message = 'خطا: $e';
    } finally {
      if (mounted) setState(() => busy = false);
    }
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          leading: const Icon(Icons.cloud_sync),
          title: const Text('همگام‌سازی با Google Drive'),
          subtitle: const Text('پشتیبان رمزنگاری‌شده'),
          trailing: busy
              ? const SizedBox.square(
                  dimension: 24, child: CircularProgressIndicator())
              : null,
          onTap: busy ? null : _sync,
        ),
      );
}
