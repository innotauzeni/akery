import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../data/settings_repository.dart';
import 'fiscal_api.dart';
import 'fiscal_sync.dart';

/// Who this phone is linked to on Fiscal.
class FiscalLink {
  final String apiUrl;
  final String company;
  final String user;
  final String currency;
  final DateTime? lastPush;
  const FiscalLink(this.apiUrl, this.company, this.user, this.currency, this.lastPush);
}

/// Holds the link between this phone and a Fiscal account.
///
/// What is stored: the Fiscal address, the company and user name (to show on screen), and the
/// refresh token in the phone's secure storage. The password is never stored.
class FiscalManager {
  FiscalManager({SettingsRepository? settings, FlutterSecureStorage? storage, http.Client? client})
      : _settings = settings ?? SettingsRepository(),
        _storage = storage ?? const FlutterSecureStorage(),
        _client = client;

  final SettingsRepository _settings;
  final FlutterSecureStorage _storage;
  final http.Client? _client;

  static const _kRefresh = 'fiscal_refresh_token';

  FiscalApi? _api;

  /// The latest answer from Fiscal (subscription state, permissions).
  FiscalSession? lastSession;

  Future<String> apiUrl() async {
    final saved = (await _settings.get(SK.fiscalApiUrl) ?? '').trim();
    return saved.isEmpty ? FiscalConfig.defaultApiUrl : saved;
  }

  /// Null when this phone is not linked.
  Future<FiscalLink?> link() async {
    final token = await _storage.read(key: _kRefresh);
    if (token == null || token.isEmpty) return null;
    return FiscalLink(
      await apiUrl(),
      await _settings.get(SK.fiscalCompany) ?? '',
      await _settings.get(SK.fiscalUser) ?? '',
      FiscalMapper.currencyOrDefault(await _settings.get(SK.fiscalCurrency)),
      DateTime.tryParse(await _settings.get(SK.fiscalLastPush) ?? ''),
    );
  }

  Future<void> setCurrency(String code) => _settings.set(SK.fiscalCurrency, FiscalMapper.currencyOrDefault(code));

  Future<void> _remember(FiscalSession s) async {
    lastSession = s;
    if (s.accessToken.isEmpty) return; // first step of a two-step sign-in
    if (s.refreshToken.isNotEmpty) await _storage.write(key: _kRefresh, value: s.refreshToken);
    if (s.companyName.isNotEmpty) await _settings.set(SK.fiscalCompany, s.companyName);
    if (s.email.isNotEmpty) await _settings.set(SK.fiscalUser, s.email);
  }

  Future<FiscalApi> _newApi({String? refreshToken, String? url}) async =>
      FiscalApi(baseUrl: url ?? await apiUrl(), client: _client, refreshToken: refreshToken, onSession: _remember);

  /// Step 1. If [FiscalSession.needsMfaCode], call [completeMfa] next.
  Future<FiscalSession> signIn(String identifier, String password) async {
    _api = await _newApi();
    return _api!.login(identifier, password);
  }

  /// Step 2 for accounts with two-step sign-in.
  Future<FiscalSession> completeMfa(String mfaToken, String code) async {
    final api = _api ?? await _newApi();
    _api = api;
    return api.loginMfa(mfaToken, code);
  }

  /// The API, restored from the saved refresh token when the app was restarted.
  Future<FiscalApi> api() async {
    final cached = _api;
    if (cached != null) return cached;
    final token = await _storage.read(key: _kRefresh);
    if (token == null || token.isEmpty) {
      throw const FiscalException(401, 'NOT_SIGNED_IN', 'Sign in to Fiscal first.');
    }
    return _api = await _newApi(refreshToken: token);
  }

  /// Confirms the link still works and reads the subscription state.
  Future<FiscalSession> checkStatus() async {
    final client = await api();
    try {
      return await client.refresh();
    } on FiscalException catch (e) {
      if (e.unauthorized) await signOut(); // the saved sign-in is no longer valid
      rethrow;
    }
  }

  Future<FiscalSyncService> sync() async => FiscalSyncService(api: await api());

  Future<void> signOut() async {
    try {
      await _api?.logout();
    } catch (_) {}
    _api = null;
    lastSession = null;
    await _storage.delete(key: _kRefresh);
    await _settings.set(SK.fiscalCompany, '');
    await _settings.set(SK.fiscalUser, '');
    await _settings.set(SK.fiscalLastPush, '');
  }
}
