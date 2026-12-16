import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

/// Where Fiscal (FiscalHub, the ZIMRA FDMS gateway) lives.
class FiscalConfig {
  static const defaultApiUrl = 'https://fiscalapi.daraerp.co.zw';
  static const webUrl = 'https://fiscal.daraerp.co.zw';

  /// Your partner or referral code. When someone creates a Fiscal account through
  /// the app, this code is attached so you are credited. Leave empty for none.
  static const referralCode = '';

  /// The website page where a company registers and chooses / pays for a plan.
  static Uri registerUri() => Uri.parse(
      '$webUrl/app/register${referralCode.isEmpty ? '' : '?ref=${Uri.encodeComponent(referralCode)}'}');

  static Uri billingUri() => Uri.parse('$webUrl/app/');
}

/// A failed call. [statusCode] is null when the phone could not reach the server.
class FiscalException implements Exception {
  final int? statusCode;
  final String code; // Fiscal's stable errorCode, or NO_CONNECTION
  final String message;
  const FiscalException(this.statusCode, this.code, this.message);

  bool get noConnection => statusCode == null;
  bool get needsPayment => statusCode == 402;
  bool get unauthorized => statusCode == 401;

  @override
  String toString() => message;
}

/// What a sign-in (or token refresh) returns.
class FiscalSession {
  final String accessToken;
  final String refreshToken;
  final DateTime? expiresAt;
  final String email;
  final String userName;
  final String companyName;
  final List<String> permissions;
  final List<String> roles; // e.g. ClientAdmin, Operator, Viewer
  final bool billingLocked; // subscription unpaid
  final bool demoOnly; // free trial: demo devices only
  final bool mfaRequired;
  final String? mfaToken;
  final bool mfaSetupRequired;
  final bool mustChangePassword;

  const FiscalSession({
    this.accessToken = '',
    this.refreshToken = '',
    this.expiresAt,
    this.email = '',
    this.userName = '',
    this.companyName = '',
    this.permissions = const [],
    this.roles = const [],
    this.billingLocked = false,
    this.demoOnly = false,
    this.mfaRequired = false,
    this.mfaToken,
    this.mfaSetupRequired = false,
    this.mustChangePassword = false,
  });

  /// Two-step sign-in: the code from the authenticator app is still needed.
  bool get needsMfaCode => mfaRequired && (mfaToken ?? '').isNotEmpty;

  bool get canManageStock => permissions.contains('inventory.manage');
  bool get canViewStock => canManageStock || permissions.contains('inventory.view');

  factory FiscalSession.fromJson(Map<String, dynamic> j) {
    final u = (j['user'] as Map?)?.cast<String, dynamic>() ?? const {};
    final name = [u['name'], u['surname']].whereType<String>().where((s) => s.isNotEmpty).join(' ');
    return FiscalSession(
      accessToken: (j['accessToken'] as String?) ?? '',
      refreshToken: (j['refreshToken'] as String?) ?? '',
      expiresAt: DateTime.tryParse((j['expiresAt'] as String?) ?? ''),
      email: (u['email'] as String?) ?? '',
      userName: name.isNotEmpty ? name : ((u['userName'] as String?) ?? ''),
      companyName: (u['clientName'] as String?) ?? '',
      permissions: [for (final p in (j['permissions'] as List? ?? const [])) '$p'],
      roles: [for (final r in (u['roles'] as List? ?? const [])) '$r'],
      billingLocked: j['billingLocked'] == true,
      demoOnly: j['demoOnly'] == true,
      mfaRequired: j['mfaRequired'] == true,
      mfaToken: j['mfaToken'] as String?,
      mfaSetupRequired: j['mfaSetupRequired'] == true,
      mustChangePassword: u['mustChangePassword'] == true,
    );
  }
}

/// Result of the dry run (nothing is changed on Fiscal).
class ItemCheck {
  final int newItems;
  final int updatedItems;
  final int unchanged;
  final int newCategories;
  final int openingLines;
  final List<String> problems;
  final List<String> warnings;
  final bool canPost;
  const ItemCheck({
    this.newItems = 0,
    this.updatedItems = 0,
    this.unchanged = 0,
    this.newCategories = 0,
    this.openingLines = 0,
    this.problems = const [],
    this.warnings = const [],
    this.canPost = false,
  });

  factory ItemCheck.fromJson(Map<String, dynamic> j) => ItemCheck(
        newItems: (j['newItems'] as num?)?.toInt() ?? 0,
        updatedItems: (j['updatedItems'] as num?)?.toInt() ?? 0,
        unchanged: (j['unchanged'] as num?)?.toInt() ?? 0,
        newCategories: (j['newCategories'] as num?)?.toInt() ?? 0,
        openingLines: (j['openingLines'] as num?)?.toInt() ?? 0,
        problems: [for (final p in (j['problems'] as List? ?? const [])) '$p'],
        warnings: [for (final p in (j['warnings'] as List? ?? const [])) '$p'],
        canPost: j['canPost'] == true,
      );
}

class ItemPushResult {
  final int created;
  final int updated;
  final int categories;
  const ItemPushResult({this.created = 0, this.updated = 0, this.categories = 0});

  factory ItemPushResult.fromJson(Map<String, dynamic> j) => ItemPushResult(
        created: (j['created'] as num?)?.toInt() ?? 0,
        updated: (j['updated'] as num?)?.toInt() ?? 0,
        categories: (j['categories'] as num?)?.toInt() ?? 0,
      );
}

/// An item as Fiscal holds it.
class FiscalItem {
  final String id;
  final String? code;
  final String name;
  final String? barcode;
  final String? hsCode;
  final String? category;
  final double unitPrice;
  final String currency;
  final double? taxPercent;
  final bool isActive;
  final bool trackStock;
  final double averageCost;
  final double lastCost;
  final double reorderLevel;
  final double onHand;

  const FiscalItem({
    required this.id,
    this.code,
    required this.name,
    this.barcode,
    this.hsCode,
    this.category,
    this.unitPrice = 0,
    this.currency = 'USD',
    this.taxPercent,
    this.isActive = true,
    this.trackStock = true,
    this.averageCost = 0,
    this.lastCost = 0,
    this.reorderLevel = 0,
    this.onHand = 0,
  });

  factory FiscalItem.fromJson(Map<String, dynamic> j) => FiscalItem(
        id: '${j['id']}',
        code: j['code'] as String?,
        name: (j['name'] as String?) ?? '',
        barcode: j['barcode'] as String?,
        hsCode: j['hsCode'] as String?,
        category: j['category'] as String?,
        unitPrice: (j['unitPrice'] as num?)?.toDouble() ?? 0,
        currency: (j['currency'] as String?) ?? 'USD',
        taxPercent: (j['taxPercent'] as num?)?.toDouble(),
        isActive: j['isActive'] != false,
        trackStock: j['trackStock'] != false,
        averageCost: (j['averageCost'] as num?)?.toDouble() ?? 0,
        lastCost: (j['lastCost'] as num?)?.toDouble() ?? 0,
        reorderLevel: (j['reorderLevel'] as num?)?.toDouble() ?? 0,
        onHand: (j['onHand'] as num?)?.toDouble() ?? 0,
      );
}

/// Talks to Fiscal's HTTP API. Signs in as a real Fiscal user (device tokens cannot
/// reach inventory). The password is used once to sign in and is never kept: only the
/// rotating refresh token is stored, by the caller, via [onSession].
class FiscalApi {
  FiscalApi({
    required String baseUrl,
    http.Client? client,
    String? refreshToken,
    this.onSession,
  })  : baseUrl = baseUrl.trim().replaceAll(RegExp(r'/+$'), ''),
        _client = client ?? http.Client(),
        _refresh = refreshToken;

  final String baseUrl;
  final http.Client _client;
  /// Called after every sign-in / refresh. Awaited: the refresh token rotates, so the
  /// new one must be saved before anything else happens.
  final FutureOr<void> Function(FiscalSession session)? onSession;

  String? _access;
  String? _refresh;

  bool get hasRefreshToken => (_refresh ?? '').isNotEmpty;

  // ---------- sign in ----------

  Future<FiscalSession> login(String identifier, String password) async {
    final j = await _json('POST', '/api/v1/auth/login',
        body: {'identifier': identifier.trim(), 'password': password}, auth: false);
    return _accept(FiscalSession.fromJson(j));
  }

  /// Second step, when the account uses an authenticator app.
  Future<FiscalSession> loginMfa(String mfaToken, String code) async {
    final j = await _json('POST', '/api/v1/auth/login/mfa',
        body: {'mfaToken': mfaToken, 'code': code.trim()}, auth: false);
    return _accept(FiscalSession.fromJson(j));
  }

  /// Gets a new access token. Fiscal rotates the refresh token every time.
  Future<FiscalSession> refresh() async {
    final token = _refresh;
    if (token == null || token.isEmpty) {
      throw const FiscalException(401, 'NOT_SIGNED_IN', 'Sign in to Fiscal again.');
    }
    final j = await _json('POST', '/api/v1/auth/refresh', body: {'refreshToken': token}, auth: false);
    return _accept(FiscalSession.fromJson(j));
  }

  Future<void> logout() async {
    final token = _refresh;
    _access = null;
    _refresh = null;
    if (token == null || token.isEmpty) return;
    try {
      await _client
          .post(Uri.parse('$baseUrl/api/v1/auth/logout'),
              headers: const {'Content-Type': 'application/json'},
              body: jsonEncode({'refreshToken': token}))
          .timeout(const Duration(seconds: 15));
    } catch (_) {
      // signing out locally is what matters; the token also expires on its own
    }
  }

  Future<FiscalSession> _accept(FiscalSession s) async {
    if (s.accessToken.isNotEmpty) {
      _access = s.accessToken;
      if (s.refreshToken.isNotEmpty) _refresh = s.refreshToken;
    }
    await onSession?.call(s);
    return s;
  }

  // ---------- items ----------

  /// Dry run: reports what would be created / updated and any problems. Changes nothing.
  Future<ItemCheck> checkItems(List<Map<String, Object?>> rows, {required DateTime date}) async =>
      ItemCheck.fromJson(await _json('POST', '/api/v1/inventory/import/items/check',
          body: _itemsBody(rows, date), timeout: const Duration(seconds: 90)));

  /// Creates new items and updates existing ones (matched by code, then by name).
  Future<ItemPushResult> importItems(List<Map<String, Object?>> rows, {required DateTime date}) async =>
      ItemPushResult.fromJson(await _json('POST', '/api/v1/inventory/import/items',
          body: _itemsBody(rows, date), timeout: const Duration(seconds: 180)));

  Future<List<FiscalItem>> items() async {
    final res = await _request('GET', '/api/v1/inventory/items');
    final decoded = jsonDecode(res.body);
    final list = decoded is List ? decoded : const [];
    return [for (final e in list) FiscalItem.fromJson((e as Map).cast<String, dynamic>())];
  }

  static Map<String, Object?> _itemsBody(List<Map<String, Object?>> rows, DateTime date) => {
        'rows': rows,
        'date':
            '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}',
        'updateExisting': true,
      };

  // ---------- plumbing ----------

  Future<Map<String, dynamic>> _json(String method, String path,
      {Object? body, bool auth = true, Duration timeout = const Duration(seconds: 30)}) async {
    final res = await _request(method, path, body: body, auth: auth, timeout: timeout);
    final decoded = res.body.isEmpty ? <String, dynamic>{} : jsonDecode(res.body);
    return decoded is Map ? decoded.cast<String, dynamic>() : <String, dynamic>{};
  }

  /// Sends the request. If the access token has expired, refreshes it once and retries.
  Future<http.Response> _request(String method, String path,
      {Object? body, bool auth = true, Duration timeout = const Duration(seconds: 30), bool retried = false}) async {
    if (auth && (_access == null || _access!.isEmpty)) {
      if (hasRefreshToken) {
        await refresh();
      } else {
        throw const FiscalException(401, 'NOT_SIGNED_IN', 'Sign in to Fiscal first.');
      }
    }
    final http.Response res;
    try {
      final req = http.Request(method, Uri.parse('$baseUrl$path'))
        ..headers['Accept'] = 'application/json'
        ..headers['Content-Type'] = 'application/json';
      if (auth) req.headers['Authorization'] = 'Bearer $_access';
      if (body != null) req.body = jsonEncode(body);
      res = await http.Response.fromStream(await _client.send(req).timeout(timeout));
    } on TimeoutException {
      throw const FiscalException(null, 'NO_CONNECTION', 'Fiscal did not answer in time. Check your internet and try again.');
    } on SocketException {
      throw const FiscalException(null, 'NO_CONNECTION', 'No internet connection.');
    } on http.ClientException {
      throw const FiscalException(null, 'NO_CONNECTION', 'No internet connection.');
    } on HandshakeException {
      throw const FiscalException(null, 'NO_CONNECTION', 'Could not make a secure connection to Fiscal.');
    }

    if (res.statusCode == 401 && auth && !retried && hasRefreshToken) {
      _access = null;
      await refresh();
      return _request(method, path, body: body, auth: auth, timeout: timeout, retried: true);
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      final err = _error(res);
      // the Inventory endpoints do not exist on an older Fiscal server: say so plainly
      if (res.statusCode == 404 && path.startsWith('/api/v1/inventory')) {
        throw const FiscalException(404, 'INVENTORY_UNAVAILABLE',
            'Fiscal answered "not found" for Inventory. The Fiscal server you are connected to may be an older '
            'version without the Inventory module. Ask the Fiscal administrator to update it.');
      }
      throw err;
    }
    return res;
  }

  FiscalException _error(http.Response res) {
    var code = 'HTTP_${res.statusCode}';
    String? text;
    try {
      final j = jsonDecode(res.body);
      if (j is Map) {
        code = (j['errorCode'] as String?) ?? code;
        text = (j['detail'] as String?) ?? (j['title'] as String?);
      }
    } catch (_) {}
    text ??= switch (res.statusCode) {
      401 => 'The email or password is not correct, or the session has ended.',
      402 => 'This Fiscal account needs its subscription paid.',
      403 => 'This Fiscal user is not allowed to do that.',
      429 => 'Too many attempts. Wait a minute and try again.',
      >= 500 => 'Fiscal is having a problem. Try again later.',
      _ => 'Fiscal refused the request (${res.statusCode}).',
    };
    return FiscalException(res.statusCode, code, text);
  }
}
