import 'dart:convert';

import 'package:http/http.dart' as http;

/// The AI services the owner can choose from. They all use their own key, which the
/// owner pastes in; nothing is sent anywhere until a question is asked.
enum AiProvider {
  gemini('gemini', 'Google Gemini', 'https://generativelanguage.googleapis.com/v1beta', 'gemini-2.5-flash',
      'Get a key at aistudio.google.com/apikey (has a free tier).'),
  openrouter('openrouter', 'OpenRouter', 'https://openrouter.ai/api/v1', 'openai/gpt-4o-mini',
      'One key, hundreds of models from many makers. Get it at openrouter.ai/keys.'),
  openai('openai', 'OpenAI', 'https://api.openai.com/v1', 'gpt-4o-mini', 'Get a key at platform.openai.com/api-keys.'),
  anthropic('anthropic', 'Anthropic Claude', 'https://api.anthropic.com/v1', 'claude-haiku-5-5',
      'Get a key at console.anthropic.com.'),
  custom('custom', 'Other (OpenAI-compatible)', '', '',
      'Any service that follows the OpenAI format (Groq, Together, DeepSeek, a local server...). Give its web address.');

  const AiProvider(this.id, this.label, this.defaultBaseUrl, this.defaultModel, this.keyHelp);
  final String id;
  final String label;
  final String defaultBaseUrl;
  final String defaultModel;
  final String keyHelp;

  static AiProvider fromId(String? id) =>
      AiProvider.values.firstWhere((p) => p.id == id, orElse: () => AiProvider.gemini);
}

class AiMessage {
  final bool fromUser;
  final String text;
  const AiMessage(this.fromUser, this.text);
}

class AiException implements Exception {
  final String message;
  final int? status;
  const AiException(this.message, [this.status]);
  @override
  String toString() => message;
}

class AiConfig {
  final AiProvider provider;
  final String model;
  final String baseUrl;
  final String apiKey;
  const AiConfig({required this.provider, required this.model, required this.baseUrl, required this.apiKey});

  bool get isReady => apiKey.trim().isNotEmpty && model.trim().isNotEmpty && baseUrl.trim().isNotEmpty;
}

/// Talks to one provider. [http.Client] is injectable so tests never touch the internet.
class AiClient {
  AiClient(this.config, {http.Client? client, this.timeout = const Duration(seconds: 60)})
      : _http = client ?? http.Client();
  final AiConfig config;
  final http.Client _http;
  final Duration timeout;

  String get _base => config.baseUrl.trim().replaceAll(RegExp(r'/+$'), '');

  Future<String> chat(List<AiMessage> history, {String system = ''}) async {
    if (!config.isReady) throw const AiException('Add your key and choose a model first (AI settings).');
    switch (config.provider) {
      case AiProvider.gemini:
        return _gemini(history, system);
      case AiProvider.anthropic:
        return _anthropic(history, system);
      case AiProvider.openrouter:
      case AiProvider.openai:
      case AiProvider.custom:
        return _openAi(history, system);
    }
  }

  /// Model ids the key can use, sorted. Throws [AiException] with a plain reason.
  Future<List<String>> listModels() async {
    if (config.apiKey.trim().isEmpty) throw const AiException('Add your key first.');
    final p = config.provider;
    final res = await _send(() => _http.get(Uri.parse('$_base/models${p == AiProvider.gemini ? '?pageSize=200' : ''}'),
        headers: _headers()));
    final j = _decode(res);
    final ids = <String>[];
    if (p == AiProvider.gemini) {
      for (final m in (j['models'] as List? ?? [])) {
        final methods = (m['supportedGenerationMethods'] as List?) ?? const [];
        if (methods.contains('generateContent')) {
          ids.add((m['name'] as String).replaceFirst('models/', ''));
        }
      }
    } else {
      for (final m in (j['data'] as List? ?? [])) {
        final id = m['id'];
        if (id is String) ids.add(id);
      }
    }
    ids.sort();
    return ids;
  }

  Map<String, String> _headers() {
    final k = config.apiKey.trim();
    switch (config.provider) {
      case AiProvider.gemini:
        return {'x-goog-api-key': k, 'Content-Type': 'application/json'};
      case AiProvider.anthropic:
        return {'x-api-key': k, 'anthropic-version': '2023-06-01', 'Content-Type': 'application/json'};
      default:
        return {'Authorization': 'Bearer $k', 'Content-Type': 'application/json'};
    }
  }

  Future<String> _gemini(List<AiMessage> h, String system) async {
    final body = {
      if (system.isNotEmpty)
        'systemInstruction': {
          'parts': [
            {'text': system}
          ]
        },
      'contents': [
        for (final m in h)
          {
            'role': m.fromUser ? 'user' : 'model',
            'parts': [
              {'text': m.text}
            ]
          }
      ],
    };
    final res = await _send(() => _http.post(Uri.parse('$_base/models/${config.model}:generateContent'),
        headers: _headers(), body: jsonEncode(body)));
    final j = _decode(res);
    final cands = j['candidates'] as List?;
    final parts = (cands == null || cands.isEmpty) ? null : (cands.first['content']?['parts'] as List?);
    final text = parts?.map((e) => e['text'] ?? '').join().trim() ?? '';
    if (text.isEmpty) {
      final why = j['promptFeedback']?['blockReason'] ?? cands?.firstOrNull?['finishReason'];
      throw AiException('The AI sent no answer${why == null ? '' : ' ($why)'}. Try asking in a different way.');
    }
    return text;
  }

  Future<String> _openAi(List<AiMessage> h, String system) async {
    final body = {
      'model': config.model,
      'messages': [
        if (system.isNotEmpty) {'role': 'system', 'content': system},
        for (final m in h) {'role': m.fromUser ? 'user' : 'assistant', 'content': m.text},
      ],
    };
    final res = await _send(
        () => _http.post(Uri.parse('$_base/chat/completions'), headers: _headers(), body: jsonEncode(body)));
    final j = _decode(res);
    final choices = j['choices'] as List?;
    final text = (choices == null || choices.isEmpty ? '' : (choices.first['message']?['content'] ?? '')).toString().trim();
    if (text.isEmpty) throw const AiException('The AI sent no answer. Try again or choose another model.');
    return text;
  }

  Future<String> _anthropic(List<AiMessage> h, String system) async {
    final body = {
      'model': config.model,
      'max_tokens': 1500,
      if (system.isNotEmpty) 'system': system,
      'messages': [
        for (final m in h) {'role': m.fromUser ? 'user' : 'assistant', 'content': m.text}
      ],
    };
    final res =
        await _send(() => _http.post(Uri.parse('$_base/messages'), headers: _headers(), body: jsonEncode(body)));
    final j = _decode(res);
    final text = ((j['content'] as List?) ?? []).map((e) => e['text'] ?? '').join().trim();
    if (text.isEmpty) throw const AiException('The AI sent no answer. Try again.');
    return text;
  }

  Future<http.Response> _send(Future<http.Response> Function() call) async {
    try {
      return await call().timeout(timeout);
    } on AiException {
      rethrow;
    } catch (e) {
      final s = e.toString();
      if (s.contains('TimeoutException')) {
        throw const AiException('The AI took too long. Check your internet and try again.');
      }
      throw const AiException('No internet, or the AI service cannot be reached. Everything else in the app still works offline.');
    }
  }

  Map<String, dynamic> _decode(http.Response r) {
    Map<String, dynamic> j = {};
    try {
      final d = jsonDecode(utf8.decode(r.bodyBytes));
      if (d is Map<String, dynamic>) j = d;
    } catch (_) {}
    if (r.statusCode >= 200 && r.statusCode < 300) return j;
    final raw = j['error'];
    final detail = raw is Map ? (raw['message'] ?? '').toString() : (raw ?? j['message'] ?? '').toString();
    final why = switch (r.statusCode) {
      400 => 'The AI did not accept the request',
      401 || 403 => 'The key was refused. Check it is correct and allowed to use this model',
      404 => 'That model or address was not found. Pick a model from the list',
      402 => 'The account has no credit left',
      429 => 'Too many questions or the free limit is used up. Wait a bit and try again',
      >= 500 => 'The AI service is having trouble. Try again later',
      _ => 'The AI returned an error',
    };
    throw AiException('$why (${r.statusCode}).${detail.isEmpty ? '' : ' $detail'}', r.statusCode);
  }
}
