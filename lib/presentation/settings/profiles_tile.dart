import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/options.dart';
import '../providers/providers.dart';

class ProfilesTile extends ConsumerWidget {
  const ProfilesTile({super.key});

  Future<void> _name(BuildContext context, WidgetRef ref,
      {int? id, String initial = ''}) async {
    var value = initial;
    final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
                title: const Text('نام پروفایل'),
                content: TextFormField(
                    initialValue: initial, onChanged: (v) => value = v),
                actions: [
                  FilledButton(
                      onPressed: () => Navigator.pop(c, true),
                      child: const Text('ذخیره')),
                ]));
    if (ok != true || value.trim().isEmpty) return;
    final repo = ref.read(profileRepositoryProvider);
    try {
      id == null ? await repo.add(value) : await repo.rename(id, value);
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('این نام قبلاً استفاده شده است')));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profiles = ref.watch(profilesProvider).value ?? [];
    final active = ref.watch(activeProfileProvider);
    return Card(
      child: Column(children: [
        for (final p in profiles)
          ListTile(
            leading: Icon(p.id == active?.id
                ? Icons.radio_button_checked
                : Icons.radio_button_off),
            title: Text(p.name),
            onTap: () =>
                ref.read(selectedProfileIdProvider.notifier).select(p.id),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () =>
                      _name(context, ref, id: p.id, initial: p.name)),
              if (profiles.length > 1)
                IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () async {
                      final ok = await showDialog<bool>(
                          context: context,
                          builder: (c) => AlertDialog(
                                  content: Text(
                                      'پروفایل «${p.name}» با اشخاص و تراکنش‌هایش حذف شود؟'),
                                  actions: [
                                    TextButton(
                                        onPressed: () => Navigator.pop(c),
                                        child: const Text('انصراف')),
                                    FilledButton(
                                        onPressed: () =>
                                            Navigator.pop(c, true),
                                        child: const Text('حذف')),
                                  ]));
                      if (ok == true) {
                        await ref.read(profileRepositoryProvider).delete(p.id);
                      }
                    }),
            ]),
          ),
        ListTile(
            leading: const Icon(Icons.add),
            title: const Text('پروفایل جدید'),
            onTap: () => _name(context, ref)),
        SwitchListTile(
            title: const Text('حساب‌های بانکی مشترک'),
            subtitle: const Text('همه پروفایل‌ها همه حساب‌ها را ببینند'),
            value: ref.watch(optionsProvider).sharedBanks,
            onChanged: (v) =>
                ref.read(optionsProvider.notifier).set(sharedBanks: v)),
      ]),
    );
  }
}
