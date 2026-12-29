import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:googleapis_auth/auth_io.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'backup_crypto.dart';
import 'snapshot.dart';

const _clientId = String.fromEnvironment('GOOGLE_CLIENT_ID');
const _clientSecret = String.fromEnvironment('GOOGLE_CLIENT_SECRET');
const _scopes = [drive.DriveApi.driveAppdataScope];
const _file = 'hesabdari.bak';

/// Desktop only: signs in through the browser.
class DriveSync {
  DriveSync(this.snapshot);
  final Snapshot snapshot;
  final storage = const FlutterSecureStorage();

  Future<bool> get hasPassphrase => storage.containsKey(key: 'passphrase');
  Future<void> setPassphrase(String value) =>
      storage.write(key: 'passphrase', value: value);

  Future<AutoRefreshingAuthClient> _signIn() async {
    if (_clientId.isEmpty) throw StateError('GOOGLE_CLIENT_ID تنظیم نشده');
    final id = ClientId(_clientId, _clientSecret);
    final token = await storage.read(key: 'refreshToken');
    if (token != null) {
      final expired = AccessToken('Bearer', '', DateTime.utc(2000));
      return autoRefreshingClient(
          id, AccessCredentials(expired, token, _scopes), http.Client());
    }
    final client = await clientViaUserConsent(
            id, _scopes, (url) => launchUrl(Uri.parse(url)))
        .timeout(const Duration(minutes: 3));
    await storage.write(
        key: 'refreshToken', value: client.credentials.refreshToken);
    return client;
  }

  /// Download, merge, upload. A failed decrypt stops before any upload.
  Future<void> sync() async {
    final passphrase = (await storage.read(key: 'passphrase'))!;
    final client = await _signIn();
    try {
      final files = drive.DriveApi(client).files;
      final found = await files.list(
          spaces: 'appDataFolder', q: "name = '$_file'");
      final id = found.files?.firstOrNull?.id;
      if (id != null) {
        final media = await files.get(id,
            downloadOptions: drive.DownloadOptions.fullMedia) as drive.Media;
        final bytes = await media.stream.expand((chunk) => chunk).toList();
        await snapshot.merge(await decryptBackup(bytes, passphrase));
      }
      final bytes = await encryptBackup(await snapshot.export(), passphrase);
      final upload = drive.Media(Stream.value(bytes), bytes.length);
      if (id == null) {
        await files.create(
            drive.File(name: _file, parents: ['appDataFolder']),
            uploadMedia: upload);
      } else {
        await files.update(drive.File(), id, uploadMedia: upload);
      }
    } on ServerRequestFailedException {
      await storage.delete(key: 'refreshToken'); // sign in again next time
      rethrow;
    } finally {
      client.close();
    }
  }
}
