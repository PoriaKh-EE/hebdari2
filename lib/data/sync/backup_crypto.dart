import 'dart:convert';
import 'dart:math';
import 'package:cryptography/cryptography.dart';

/// File layout: 16-byte salt, 12-byte nonce, ciphertext, 16-byte tag.
final _aes = AesGcm.with256bits();

Future<SecretKey> _key(String passphrase, List<int> salt) => Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: 210000,
      bits: 256,
    ).deriveKeyFromPassword(password: passphrase, nonce: salt);

Future<List<int>> encryptBackup(Object data, String passphrase) async {
  final random = Random.secure();
  final salt = List.generate(16, (_) => random.nextInt(256));
  final box = await _aes.encrypt(utf8.encode(jsonEncode(data)),
      secretKey: await _key(passphrase, salt));
  return [...salt, ...box.concatenation()];
}

/// Throws SecretBoxAuthenticationError for a wrong passphrase or altered file.
Future<Map<String, Object?>> decryptBackup(
    List<int> bytes, String passphrase) async {
  final box = SecretBox.fromConcatenation(bytes.sublist(16),
      nonceLength: 12, macLength: 16);
  final clear = await _aes.decrypt(box,
      secretKey: await _key(passphrase, bytes.sublist(0, 16)));
  return jsonDecode(utf8.decode(clear)) as Map<String, Object?>;
}
