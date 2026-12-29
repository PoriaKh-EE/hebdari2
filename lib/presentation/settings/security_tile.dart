import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';
import '../../core/security/lock.dart';
import '../../core/utils/text.dart';

class SecurityTile extends ConsumerStatefulWidget {
  const SecurityTile({super.key});
  @override
  ConsumerState<SecurityTile> createState() => _SecurityTileState();
}

class _SecurityTileState extends ConsumerState<SecurityTile> {
  bool supported = false, biometric = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    var can = false;
    try {
      can = await LocalAuthentication().isDeviceSupported();
    } catch (_) {} // no plugin on Linux
    final on = await ref.read(lockProvider.notifier).biometricOn;
    if (mounted) {
      setState(() {
        supported = can;
        biometric = on;
      });
    }
  }

  Future<void> _newPin() async {
    var first = '', second = '';
    Widget field(String label, ValueChanged<String> onChanged) => TextField(
        obscureText: true,
        keyboardType: TextInputType.number,
        maxLength: 8,
        decoration: InputDecoration(labelText: label),
        onChanged: (v) => onChanged(toLatinDigits(v)));
    final pin = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        scrollable: true,
        title: const Text('رمز ۴ تا ۸ رقمی'),
        content: Column(children: [
          field('رمز', (v) => first = v),
          field('تکرار رمز', (v) => second = v),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c), child: const Text('انصراف')),
          FilledButton(
              onPressed: () {
                if (first == second && RegExp(r'^\d{4,8}$').hasMatch(first)) {
                  Navigator.pop(c, first);
                }
              },
              child: const Text('ذخیره')),
        ],
      ),
    );
    if (pin != null) await ref.read(lockProvider.notifier).setPin(pin);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = ref.watch(lockProvider) != AppLockState.off;
    final lock = ref.read(lockProvider.notifier);
    return Card(
      child: Column(children: [
        SwitchListTile(
          title: const Text('قفل برنامه با رمز'),
          value: enabled,
          onChanged: (on) async {
            if (on) {
              await _newPin();
            } else {
              await lock.disable();
              setState(() => biometric = false);
            }
          },
        ),
        if (enabled && supported)
          SwitchListTile(
            title: const Text('ورود بیومتریک'),
            value: biometric,
            onChanged: (on) async {
              await lock.setBiometric(on);
              setState(() => biometric = on);
            },
          ),
      ]),
    );
  }
}
