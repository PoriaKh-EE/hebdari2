import 'dart:convert';
import 'dart:math';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

enum AppLockState { loading, off, locked, unlocked }

const _storage = FlutterSecureStorage();

Future<String> _hash(String pin, List<int> salt) async {
  final key = await Pbkdf2(
          macAlgorithm: Hmac.sha256(), iterations: 100000, bits: 256)
      .deriveKeyFromPassword(password: pin, nonce: salt);
  return base64Encode(await key.extractBytes());
}

class Lock extends Notifier<AppLockState> {
  @override
  AppLockState build() {
    _load();
    return AppLockState.loading;
  }

  Future<void> _load() async {
    final enabled = await _storage.containsKey(key: 'pin');
    state = enabled ? AppLockState.locked : AppLockState.off;
  }

  Future<void> setPin(String pin) async {
    final random = Random.secure();
    final salt = List.generate(16, (_) => random.nextInt(256));
    await _storage.write(
        key: 'pin',
        value: '${base64Encode(salt)}:${await _hash(pin, salt)}');
    state = AppLockState.unlocked;
  }

  Future<void> disable() async {
    await _storage.delete(key: 'pin');
    await _storage.delete(key: 'biometric');
    state = AppLockState.off;
  }

  Future<bool> unlock(String pin) async {
    final parts = (await _storage.read(key: 'pin'))!.split(':');
    final ok = await _hash(pin, base64Decode(parts[0])) == parts[1];
    if (ok) state = AppLockState.unlocked;
    return ok;
  }

  void lock() {
    if (state == AppLockState.unlocked) state = AppLockState.locked;
  }

  Future<bool> get biometricOn async =>
      await _storage.read(key: 'biometric') == 'yes';

  Future<void> setBiometric(bool on) =>
      _storage.write(key: 'biometric', value: on ? 'yes' : 'no');

  Future<void> unlockWithBiometric() async {
    if (!await biometricOn) return;
    try {
      final ok = await LocalAuthentication()
          .authenticate(localizedReason: 'برای ورود به حسابداری');
      if (ok) state = AppLockState.unlocked;
    } catch (_) {
      // Cancelled or unavailable: the PIN still works.
    }
  }
}

final lockProvider = NotifierProvider<Lock, AppLockState>(Lock.new);
