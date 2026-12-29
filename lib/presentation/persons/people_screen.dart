import 'package:flutter/material.dart';
import '../shared/glass.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../domain/models.dart';
import '../providers/providers.dart';
import '../shared/adaptive_shell.dart';
import '../shared/ui.dart';

Future<void> editPerson(BuildContext context, WidgetRef ref,
    {required int profileId, Person? person}) async {
  var name = person?.name ?? '', phone = person?.phone ?? '';
  var address = person?.address ?? '', notes = person?.notes ?? '';
  Widget field(String label, String initial, ValueChanged<String> onChanged) =>
      Padding(
        padding: const EdgeInsets.only(top: 12),
        child: TextFormField(
            initialValue: initial,
            decoration: InputDecoration(labelText: label),
            onChanged: onChanged),
      );
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      scrollable: true,
      title: Text(person == null ? 'شخص جدید' : 'ویرایش شخص'),
      content: Column(children: [
        field('نام', name, (v) => name = v),
        field('تلفن', phone, (v) => phone = v),
        field('نشانی', address, (v) => address = v),
        field('یادداشت', notes, (v) => notes = v),
      ]),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(c), child: const Text('انصراف')),
        FilledButton(
            onPressed: () => Navigator.pop(c, true), child: const Text('ذخیره')),
      ],
    ),
  );
  if (ok != true || name.trim().isEmpty) return;
  await ref.read(personRepositoryProvider).save(Person(
      id: person?.id ?? 0,
      profileId: profileId,
      name: name,
      phone: phone,
      address: address,
      notes: notes));
}

class PeopleScreen extends ConsumerStatefulWidget {
  const PeopleScreen({super.key});
  @override
  ConsumerState<PeopleScreen> createState() => _PeopleScreenState();
}

class _PeopleScreenState extends ConsumerState<PeopleScreen> {
  String query = '';
  bool onlyOpen = false;

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(activeProfileProvider);
    final people = ref.watch(personsProvider(query)).value ?? const <Person>[];
    final rows = ref.watch(reportProvider((from: null, to: null))).value ??
        const <ReportRow>[];
    final open = {
      for (final r in rows)
        if (!r.entry.done) r.person.id
    };
    final shown = [
      for (final p in people)
        if (!onlyOpen || open.contains(p.id)) p
    ];
    return GlassScaffold(
      appBar: AppBar(title: const Text('اشخاص')),
      floatingActionButton: profile == null
          ? null
          : FloatingActionButton.extended(
              heroTag: 'addPerson',
              onPressed: () => editPerson(context, ref, profileId: profile.id),
              icon: const Icon(Icons.person_add),
              label: const Text('شخص جدید')),
      body: PageBody(children: [
        TextField(
          decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search), hintText: 'جستجوی نام یا تلفن'),
          onChanged: (v) => setState(() => query = v),
        ),
        const SizedBox(height: 8),
        Wrap(spacing: 8, children: [
          for (final (value, label) in [(false, 'همه'), (true, 'حساب باز')])
            ChoiceChip(
                label: Text(label),
                selected: onlyOpen == value,
                onSelected: (_) => setState(() => onlyOpen = value)),
        ]),
        const SizedBox(height: 12),
        if (shown.isEmpty)
          const EmptyState(Icons.people_outline, 'کسی پیدا نشد'),
        for (final p in shown)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: CircleAvatar(child: Text(p.name.characters.first)),
              title: Text(p.name),
              subtitle: p.phone.isEmpty ? null : Text(faDigits(p.phone)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.go('/people/${p.id}'),
            ),
          ),
      ]),
    );
  }
}
