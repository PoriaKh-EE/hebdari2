import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/security/lock.dart';
import '../../core/utils/text.dart';

/// Hides the app (keeping its state) until unlocked.
class LockGate extends ConsumerStatefulWidget {
  const LockGate({super.key, required this.child});
  final Widget child;
  @override
  ConsumerState<LockGate> createState() => _LockGateState();
}

class _LockGateState extends ConsumerState<LockGate> {
  late final AppLifecycleListener listener;

  @override
  void initState() {
    super.initState();
    // Locks again when minimized or sent to the background.
    listener = AppLifecycleListener(
        onHide: () => ref.read(lockProvider.notifier).lock());
  }

  @override
  void dispose() {
    listener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(lockProvider);
    final hidden = state == AppLockState.locked || state == AppLockState.loading;
    return Stack(children: [
      ExcludeFocus(
          excluding: hidden,
          child: Offstage(offstage: hidden, child: widget.child)),
      if (state == AppLockState.locked) const _PinPad(),
    ]);
  }
}

class _PinPad extends ConsumerStatefulWidget {
  const _PinPad();
  @override
  ConsumerState<_PinPad> createState() => _PinPadState();
}

class _PinPadState extends ConsumerState<_PinPad> {
  var pin = '';
  var message = 'رمز عبور را وارد کنید';
  var busy = false;
  var failures = 0;

  Future<void> _submit() async {
    if (busy || pin.length < 4) return;
    setState(() => busy = true);
    final ok = await ref.read(lockProvider.notifier).unlock(pin);
    if (ok || !mounted) return;
    // Slows down guessing after five wrong tries.
    if (++failures >= 5) {
      setState(() => message = '۳۰ ثانیه صبر کنید');
      await Future<void>.delayed(const Duration(seconds: 30));
      if (!mounted) return;
    }
    setState(() {
      pin = '';
      busy = false;
      message = 'رمز اشتباه است';
    });
  }

  void _type(String digit) {
    if (!busy && pin.length < 8) setState(() => pin += digit);
  }

  void _erase() {
    if (!busy && pin.isNotEmpty) {
      setState(() => pin = pin.substring(0, pin.length - 1));
    }
  }

  @override
  void initState() {
    super.initState();
    ref.read(lockProvider.notifier).unlockWithBiometric();
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final char = toLatinDigits(event.character ?? '');
    if (RegExp(r'^[0-9]$').hasMatch(char)) {
      _type(char);
    } else if (event.logicalKey == LogicalKeyboardKey.backspace) {
      _erase();
    } else if (event.logicalKey == LogicalKeyboardKey.enter) {
      _submit();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    Widget key(Widget label, VoidCallback onTap) => Padding(
          padding: const EdgeInsets.all(6),
          child: SizedBox.square(
            dimension: 68,
            child: FilledButton.tonal(
                style: FilledButton.styleFrom(
                    shape: const CircleBorder(), padding: EdgeInsets.zero),
                onPressed: onTap,
                child: label),
          ),
        );
    Widget digit(int d) => key(
        Text(String.fromCharCode(0x06F0 + d),
            style: const TextStyle(fontSize: 24)),
        () => _type('$d'));

    return Focus(
      autofocus: true,
      onKeyEvent: _onKey,
      child: Scaffold(
        body: Center(
          child: SingleChildScrollView(
            child: Column(children: [
              const Icon(Icons.lock_outline, size: 48),
              const SizedBox(height: 12),
              Text(message),
              SizedBox(
                  height: 48,
                  child: Center(
                      child: Text('●' * pin.length,
                          style: const TextStyle(fontSize: 22)))),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Column(children: [
                  for (var r = 0; r < 3; r++)
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      for (var c = 1; c <= 3; c++) digit(r * 3 + c),
                    ]),
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    key(const Icon(Icons.backspace_outlined), _erase),
                    digit(0),
                    key(const Icon(Icons.check), _submit),
                  ]),
                ]),
              ),
              TextButton(
                  onPressed: () =>
                      ref.read(lockProvider.notifier).unlockWithBiometric(),
                  child: const Text('ورود با اثر انگشت / چهره')),
            ]),
          ),
        ),
      ),
    );
  }
}
