import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../data/settings_repository.dart';
import 'ai_client.dart';

/// Remembers which AI the owner picked. The choices live in settings; each key is a secret and
/// lives in the phone's secure storage only (not in the database and not in backups).
class AiStore {
  AiStore({SettingsRepository? settings, FlutterSecureStorage? secure})
      : _s = settings ?? SettingsRepository(),
        _k = secure ?? const FlutterSecureStorage();
  final SettingsRepository _s;
  final FlutterSecureStorage _k;

  static const _provider = 'ai_provider';
  static const _share = 'ai_share_names';
  static const _consent = 'ai_consent';
  static String _model(AiProvider p) => 'ai_model_${p.id}';
  static String _base(AiProvider p) => 'ai_base_${p.id}';
  static String _key(AiProvider p) => 'ai_key_${p.id}';

  Future<AiProvider> provider() async => AiProvider.fromId(await _s.get(_provider));
  Future<void> setProvider(AiProvider p) => _s.set(_provider, p.id);

  Future<bool> shareNames() async => (await _s.get(_share)) == '1';
  Future<void> setShareNames(bool v) => _s.set(_share, v ? '1' : '0');

  /// The owner has read what is sent and agreed.
  Future<bool> consented() async => (await _s.get(_consent)) == '1';
  Future<void> setConsented(bool v) => _s.set(_consent, v ? '1' : '0');

  Future<AiConfig> load([AiProvider? which]) async {
    final p = which ?? await provider();
    final model = await _s.get(_model(p));
    final base = await _s.get(_base(p));
    String key = '';
    try {
      key = (await _k.read(key: _key(p))) ?? '';
    } catch (_) {}
    return AiConfig(
      provider: p,
      model: (model == null || model.isEmpty) ? p.defaultModel : model,
      baseUrl: (base == null || base.isEmpty) ? p.defaultBaseUrl : base,
      apiKey: key,
    );
  }

  Future<void> save(AiConfig c) async {
    await _s.set(_provider, c.provider.id);
    await _s.set(_model(c.provider), c.model.trim());
    await _s.set(_base(c.provider), c.provider == AiProvider.custom ? c.baseUrl.trim() : '');
    if (c.apiKey.trim().isEmpty) {
      await _k.delete(key: _key(c.provider));
    } else {
      await _k.write(key: _key(c.provider), value: c.apiKey.trim());
    }
  }
}
