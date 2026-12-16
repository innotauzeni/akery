import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/spacing.dart';
import '../../core/theme.dart';
import '../../providers/ai_providers.dart';
import '../../services/ai_client.dart';

/// Choose the AI service, paste your key, pick the model.
class AiSettingsScreen extends ConsumerStatefulWidget {
  const AiSettingsScreen({super.key});

  @override
  ConsumerState<AiSettingsScreen> createState() => _AiSettingsScreenState();
}

class _AiSettingsScreenState extends ConsumerState<AiSettingsScreen> {
  final _key = TextEditingController();
  final _model = TextEditingController();
  final _base = TextEditingController();
  AiProvider _provider = AiProvider.gemini;
  bool _share = false;
  bool _hide = true;
  bool _loading = true;
  bool _busy = false;
  String? _message;
  bool _messageOk = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load([AiProvider? p]) async {
    final store = ref.read(aiStoreProvider);
    final c = await store.load(p);
    final share = await store.shareNames();
    if (!mounted) return;
    setState(() {
      _provider = c.provider;
      _key.text = c.apiKey;
      _model.text = c.model;
      _base.text = c.baseUrl;
      _share = share;
      _loading = false;
      _message = null;
    });
  }

  @override
  void dispose() {
    for (final c in [_key, _model, _base]) {
      c.dispose();
    }
    super.dispose();
  }

  AiConfig get _config => AiConfig(
      provider: _provider, model: _model.text.trim(), baseUrl: _base.text.trim(), apiKey: _key.text.trim());

  Future<void> _save() async {
    final store = ref.read(aiStoreProvider);
    await store.save(_config);
    await store.setShareNames(_share);
    ref.invalidate(aiConfigProvider);
    if (!mounted) return;
    setState(() {
      _message = 'Saved.';
      _messageOk = true;
    });
  }

  Future<void> _pickModel() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final ids = await ref.read(aiClientFactoryProvider)(_config).listModels();
      if (!mounted) return;
      setState(() => _busy = false);
      if (ids.isEmpty) {
        setState(() {
          _message = 'The service returned no models. Type the model name yourself.';
          _messageOk = false;
        });
        return;
      }
      final chosen = await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => _ModelSheet(ids: ids, current: _model.text.trim()),
      );
      if (chosen != null) setState(() => _model.text = chosen);
    } on AiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = e.message;
        _messageOk = false;
      });
    }
  }

  Future<void> _test() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final r = await ref
          .read(aiClientFactoryProvider)(_config)
          .chat([const AiMessage(true, 'Reply with the single word: ready')], system: 'You are a connection test.');
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = 'Working. The AI answered: ${r.length > 60 ? '${r.substring(0, 60)}...' : r}';
        _messageOk = true;
      });
    } on AiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = e.message;
        _messageOk = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final gap = SizedBox(height: context.gapMd);
    return Scaffold(
      appBar: AppBar(title: const Text('AI settings')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ContentWidth(
              child: ListView(padding: context.pagePadding, children: [
                Text(
                  'Use your own account with any of these services. You pay them directly (some have a free tier). '
                  'Akery never sees your key.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                gap,
                DropdownButtonFormField<AiProvider>(
                  key: ValueKey(_provider),
                  initialValue: _provider,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'AI service'),
                  items: [for (final p in AiProvider.values) DropdownMenuItem(value: p, child: Text(p.label))],
                  onChanged: (p) {
                    if (p != null) _load(p);
                  },
                ),
                Padding(
                  padding: EdgeInsets.only(top: context.gapXs, left: 4),
                  child: Text(_provider.keyHelp, style: Theme.of(context).textTheme.bodySmall),
                ),
                gap,
                if (_provider == AiProvider.custom) ...[
                  TextField(
                    controller: _base,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(
                        labelText: 'Web address', hintText: 'https://api.groq.com/openai/v1'),
                  ),
                  gap,
                ],
                TextField(
                  controller: _key,
                  obscureText: _hide,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(
                    labelText: 'Your key',
                    suffixIcon: IconButton(
                      icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                      onPressed: () => setState(() => _hide = !_hide),
                    ),
                  ),
                ),
                gap,
                TextField(
                  controller: _model,
                  autocorrect: false,
                  decoration: InputDecoration(
                    labelText: 'Model',
                    helperText: 'Tap the list button to see every model your key can use.',
                    suffixIcon: IconButton(
                      tooltip: 'Show models',
                      icon: const Icon(Icons.list_alt_outlined),
                      onPressed: _busy ? null : _pickModel,
                    ),
                  ),
                ),
                gap,
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Share customer names'),
                  subtitle: const Text('Off: debtors are sent as "Customer 1, 2..." with amounts only. Phone numbers and emails are never sent.'),
                  value: _share,
                  onChanged: (v) => setState(() => _share = v),
                ),
                if (_message != null)
                  Container(
                    margin: EdgeInsets.only(bottom: context.gapSm),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: (_messageOk ? Brand.ok : Brand.danger).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(_message!, style: TextStyle(color: _messageOk ? Brand.ok : Brand.danger, fontWeight: FontWeight.w600)),
                  ),
                if (_busy) const LinearProgressIndicator(),
                gap,
                FilledButton.icon(onPressed: _busy ? null : _save, icon: const Icon(Icons.save_outlined), label: const Text('Save')),
                SizedBox(height: context.gapSm),
                OutlinedButton.icon(
                    onPressed: _busy ? null : _test, icon: const Icon(Icons.wifi_tethering), label: const Text('Test connection')),
                SizedBox(height: context.gapLg),
              ]),
            ),
    );
  }
}

class _ModelSheet extends StatefulWidget {
  const _ModelSheet({required this.ids, required this.current});
  final List<String> ids;
  final String current;

  @override
  State<_ModelSheet> createState() => _ModelSheetState();
}

class _ModelSheetState extends State<_ModelSheet> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final shown = widget.ids.where((e) => e.toLowerCase().contains(_q.toLowerCase())).toList();
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.75,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: 'Search ${widget.ids.length} models'),
              onChanged: (v) => setState(() => _q = v),
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: shown.length,
              itemBuilder: (_, i) => ListTile(
                title: Text(shown[i]),
                trailing: shown[i] == widget.current ? const Icon(Icons.check, color: Brand.ok) : null,
                onTap: () => Navigator.pop(context, shown[i]),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
