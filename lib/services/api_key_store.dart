import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// The accounting API key is a secret: it is kept in the platform secure
/// storage (Android Keystore), never in the normal database or backups.
class ApiKeyStore {
  ApiKeyStore([FlutterSecureStorage? s]) : _s = s ?? const FlutterSecureStorage();
  final FlutterSecureStorage _s;
  static const _k = 'accounting_api_key';

  Future<String> read() async => (await _s.read(key: _k)) ?? '';

  Future<void> write(String key) async {
    if (key.trim().isEmpty) {
      await _s.delete(key: _k);
    } else {
      await _s.write(key: _k, value: key.trim());
    }
  }
}
