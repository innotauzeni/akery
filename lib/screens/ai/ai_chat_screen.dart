import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/spacing.dart';
import '../../core/theme.dart';
import '../../providers/ai_providers.dart';
import '../../providers/repositories.dart';
import '../../providers/settings_providers.dart';
import '../../services/ai_client.dart';
import '../../services/business_snapshot.dart';
import '../stock/restock_screen.dart';
import 'ai_settings_screen.dart';

/// Ask anything about your shop. Your sales and stock summary goes along with each question.
class AiChatScreen extends ConsumerStatefulWidget {
  const AiChatScreen({super.key});

  @override
  ConsumerState<AiChatScreen> createState() => _AiChatScreenState();
}

class _AiChatScreenState extends ConsumerState<AiChatScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _history = <AiMessage>[];
  bool _busy = false;
  String? _error;

  static const _quick = [
    'What should I buy this week, and how many?',
    'Which products make me the most profit?',
    'Which items are not selling and what can I do?',
    'Who owes me money and who should I remind first?',
    'How is my business doing this month?',
  ];

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<String> _snapshot() async {
    final store = ref.read(aiStoreProvider);
    final settings = await ref.read(appSettingsProvider.future);
    return BusinessSnapshot.load(
      sales: ref.read(saleRepoProvider),
      products: ref.read(productRepoProvider),
      customers: ref.read(customerRepoProvider),
      expenses: ref.read(expenseRepoProvider),
      shopName: settings.shopName,
      shareNames: await store.shareNames(),
    );
  }

  Future<bool> _consent() async {
    final store = ref.read(aiStoreProvider);
    if (await store.consented()) return true;
    if (!mounted) return false;
    final snap = await _snapshot();
    if (!mounted) return false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Before you ask'),
        content: SingleChildScrollView(
          child: Text(
            'To answer, a short summary of your shop (products, stock, sales and profit totals, and how much customers owe) '
            'is sent over the internet to the AI service you chose. Phone numbers and emails are never sent, and customer '
            'names stay hidden unless you allow them in AI settings.\n\nThis is what would be sent right now:\n\n$snap',
            style: const TextStyle(fontSize: 13),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Not now')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('I agree')),
        ],
      ),
    );
    if (ok == true) await store.setConsented(true);
    return ok == true;
  }

  Future<void> _send([String? text]) async {
    final q = (text ?? _input.text).trim();
    if (q.isEmpty || _busy) return;
    final config = await ref.read(aiStoreProvider).load();
    if (!config.isReady) {
      setState(() => _error = 'Add your key and choose a model first.');
      return;
    }
    if (!await _consent()) return;
    setState(() {
      _history.add(AiMessage(true, q));
      _input.clear();
      _busy = true;
      _error = null;
    });
    _toEnd();
    try {
      final snap = await _snapshot();
      final answer = await ref
          .read(aiClientFactoryProvider)(config)
          .chat(_history, system: '${BusinessSnapshot.systemPrompt}\n\nSHOP DATA:\n$snap');
      if (!mounted) return;
      setState(() {
        _history.add(AiMessage(false, answer));
        _busy = false;
      });
    } on AiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _busy = false;
      });
    }
    _toEnd();
  }

  void _toEnd() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.animateTo(_scroll.position.maxScrollExtent + 200,
              duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
        }
      });

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(aiConfigProvider).valueOrNull;
    final ready = config?.isReady ?? false;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ask AI'),
        actions: [
          if (_history.isNotEmpty)
            IconButton(
                tooltip: 'New chat',
                icon: const Icon(Icons.refresh),
                onPressed: () => setState(() {
                      _history.clear();
                      _error = null;
                    })),
          IconButton(
            tooltip: 'AI settings',
            icon: const Icon(Icons.tune),
            onPressed: () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => const AiSettingsScreen()));
              ref.invalidate(aiConfigProvider);
            },
          ),
        ],
      ),
      body: ContentWidth(
        child: Column(children: [
          Expanded(
            child: ListView(
              controller: _scroll,
              padding: context.pagePadding,
              children: [
                if (!ready && config != null) _setupCard(context),
                if (_history.isEmpty) ...[
                  Text('Ask anything about your shop',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                  SizedBox(height: context.gapXs),
                  Text(
                    config == null
                        ? ''
                        : 'Using ${config.provider.label}${config.model.isEmpty ? '' : ' • ${config.model}'}. '
                            'It sees a summary of your stock and sales.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  SizedBox(height: context.gapSm),
                  Wrap(spacing: context.gapSm, runSpacing: context.gapSm, children: [
                    for (final q in _quick) ActionChip(label: Text(q), onPressed: ready ? () => _send(q) : null),
                  ]),
                  SizedBox(height: context.gapMd),
                  OutlinedButton.icon(
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RestockScreen())),
                    icon: const Icon(Icons.insights_outlined),
                    label: const Text('Smart restock list (works without AI)'),
                  ),
                ],
                for (final m in _history) _Bubble(m),
                if (_busy)
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: Row(children: [
                      SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                      SizedBox(width: 12),
                      Text('Thinking...'),
                    ]),
                  ),
                if (_error != null)
                  Container(
                    margin: const EdgeInsets.only(top: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                        color: Brand.danger.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
                    child: Text(_error!, style: const TextStyle(color: Brand.danger, fontWeight: FontWeight.w600)),
                  ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(context.gapMd, context.gapXs, context.gapMd, context.gapSm),
              child: Row(children: [
                Expanded(
                  child: TextField(
                    controller: _input,
                    minLines: 1,
                    maxLines: 4,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _send(),
                    decoration: const InputDecoration(hintText: 'Type your question...'),
                  ),
                ),
                SizedBox(width: context.gapSm),
                IconButton.filled(
                  onPressed: _busy ? null : () => _send(),
                  icon: const Icon(Icons.send_rounded),
                ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _setupCard(BuildContext context) => Card(
        child: Padding(
          padding: EdgeInsets.all(context.gapMd),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Set up your AI first', style: TextStyle(fontWeight: FontWeight.w800)),
            SizedBox(height: context.gapXs),
            const Text('Choose Gemini, OpenRouter, OpenAI, Claude or another service, paste your key and pick a model.'),
            SizedBox(height: context.gapSm),
            FilledButton(
              onPressed: () async {
                await Navigator.push(context, MaterialPageRoute(builder: (_) => const AiSettingsScreen()));
                ref.invalidate(aiConfigProvider);
              },
              child: const Text('Open AI settings'),
            ),
          ]),
        ),
      );
}

class _Bubble extends StatelessWidget {
  const _Bubble(this.m);
  final AiMessage m;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bg = m.fromUser ? cs.primaryContainer : cs.surfaceContainerHighest;
    return Align(
      alignment: m.fromUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.all(12),
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.88),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          m.fromUser ? Text(m.text) : MarkdownLite(m.text),
          if (!m.fromUser)
            Align(
              alignment: Alignment.centerRight,
              child: InkWell(
                onTap: () {
                  Clipboard.setData(ClipboardData(text: m.text));
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(const SnackBar(content: Text('Copied')));
                },
                child: const Padding(padding: EdgeInsets.only(top: 6), child: Icon(Icons.copy, size: 16)),
              ),
            ),
        ]),
      ),
    );
  }
}

/// Just enough Markdown for chat answers: **bold**, "- " bullets, "#" headings. Everything else is plain text.
class MarkdownLite extends StatelessWidget {
  const MarkdownLite(this.text, {super.key});
  final String text;

  static List<InlineSpan> spans(String line, TextStyle base) {
    final out = <InlineSpan>[];
    final re = RegExp(r'\*\*(.+?)\*\*');
    var last = 0;
    for (final m in re.allMatches(line)) {
      if (m.start > last) out.add(TextSpan(text: line.substring(last, m.start)));
      out.add(TextSpan(text: m.group(1), style: base.copyWith(fontWeight: FontWeight.w800)));
      last = m.end;
    }
    if (last < line.length) out.add(TextSpan(text: line.substring(last)));
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final base = DefaultTextStyle.of(context).style;
    final rows = <Widget>[];
    for (final raw in text.split('\n')) {
      final line = raw.trimRight();
      if (line.trim().isEmpty) {
        rows.add(const SizedBox(height: 6));
        continue;
      }
      final bullet = RegExp(r'^\s*[-*•]\s+(.*)$').firstMatch(line);
      final heading = RegExp(r'^\s*#{1,6}\s+(.*)$').firstMatch(line);
      if (heading != null) {
        rows.add(Text.rich(TextSpan(children: spans(heading.group(1)!, base), style: base.copyWith(fontWeight: FontWeight.w800))));
      } else if (bullet != null) {
        rows.add(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Padding(padding: EdgeInsets.only(left: 4, right: 8), child: Text('•')),
          Expanded(child: Text.rich(TextSpan(children: spans(bullet.group(1)!, base)))),
        ]));
      } else {
        rows.add(Text.rich(TextSpan(children: spans(line, base))));
      }
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: rows);
  }
}
