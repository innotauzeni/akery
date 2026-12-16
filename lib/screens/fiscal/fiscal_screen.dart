import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/spacing.dart';
import '../../core/theme.dart';
import '../../providers/fiscal_providers.dart';
import '../../providers/inventory_providers.dart';
import '../../services/fiscal_api.dart';
import '../../services/fiscal_manager.dart';
import '../../services/fiscal_sync.dart';

Future<void> _open(Uri uri) => launchUrl(uri, mode: LaunchMode.externalApplication);

/// Link this phone to a Fiscal (FiscalHub / ZIMRA) account and send products to it.
class FiscalScreen extends ConsumerWidget {
  const FiscalScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final link = ref.watch(fiscalLinkProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Fiscal (ZIMRA)')),
      body: ContentWidth(
        child: link.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('$e')),
          data: (l) => l == null ? const _NotLinked() : _Linked(link: l),
        ),
      ),
    );
  }
}

// ───────────────────────── not linked ─────────────────────────

class _NotLinked extends ConsumerStatefulWidget {
  const _NotLinked();

  @override
  ConsumerState<_NotLinked> createState() => _NotLinkedState();
}

class _NotLinkedState extends ConsumerState<_NotLinked> {
  final _form = GlobalKey<FormState>();
  final _id = TextEditingController();
  final _pw = TextEditingController();
  final _code = TextEditingController();
  bool _hide = true;
  bool _busy = false;
  String? _error;
  String? _mfaToken;

  @override
  void dispose() {
    _id.dispose();
    _pw.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final manager = ref.read(fiscalManagerProvider);
    try {
      final s = _mfaToken == null
          ? await manager.signIn(_id.text, _pw.text)
          : await manager.completeMfa(_mfaToken!, _code.text);
      if (s.needsMfaCode) {
        setState(() {
          _mfaToken = s.mfaToken;
          _busy = false;
        });
        return;
      }
      ref.read(fiscalVersionProvider.notifier).state++;
    } on FiscalException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final small = Theme.of(context).textTheme.bodySmall;
    Widget step(String n, String title, Widget child) => Card(
          child: Padding(
            padding: EdgeInsets.all(context.gapMd),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                CircleAvatar(
                    radius: 14,
                    backgroundColor: Brand.purple,
                    child: Text(n, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800))),
                SizedBox(width: context.gapSm * 1.5),
                Expanded(
                    child: Text(title,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
              ]),
              SizedBox(height: context.gapSm * 1.5),
              child,
            ]),
          ),
        );

    return ListView(
      padding: context.pagePadding,
      children: [
        Card(
          color: Brand.purple.withValues(alpha: 0.06),
          child: Padding(
            padding: EdgeInsets.all(context.gapMd),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('What is Fiscal?',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              SizedBox(height: context.gapXs),
              const Text('Fiscal is an online service that fiscalises sales with ZIMRA and keeps your products, '
                  'stock and accounts online. Link your account and Akery can send your products to it, so you '
                  'manage them online as well. Akery keeps working offline either way.'),
            ]),
          ),
        ),
        SizedBox(height: context.gapMd),
        step(
          '1',
          'No Fiscal account yet?',
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Create one on the Fiscal website, choose a plan and pay there. Then come back here and sign in.',
                style: small),
            SizedBox(height: context.gapSm),
            OutlinedButton.icon(
              onPressed: () => _open(FiscalConfig.registerUri()),
              icon: const Icon(Icons.open_in_new),
              label: const Text('Create a Fiscal account online'),
            ),
          ]),
        ),
        SizedBox(height: context.gapMd),
        step(
          '2',
          'Link your account',
          Form(
            key: _form,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (_mfaToken == null) ...[
                TextFormField(
                  controller: _id,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.username],
                  decoration: const InputDecoration(
                      labelText: 'Fiscal email or username', prefixIcon: Icon(Icons.person_outline)),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
                SizedBox(height: context.gapMd),
                TextFormField(
                  controller: _pw,
                  obscureText: _hide,
                  onFieldSubmitted: (_) => _signIn(),
                  decoration: InputDecoration(
                    labelText: 'Fiscal password',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                      onPressed: () => setState(() => _hide = !_hide),
                    ),
                  ),
                  validator: (v) => (v == null || v.isEmpty) ? 'Required' : null,
                ),
              ] else ...[
                Text('Enter the 6-digit code from your authenticator app (or a recovery code).', style: small),
                SizedBox(height: context.gapSm),
                TextFormField(
                  controller: _code,
                  autofocus: true,
                  keyboardType: TextInputType.number,
                  onFieldSubmitted: (_) => _signIn(),
                  decoration: const InputDecoration(
                      labelText: 'Code', prefixIcon: Icon(Icons.verified_user_outlined)),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
              ],
              if (_error != null) ...[
                SizedBox(height: context.gapSm),
                Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
              SizedBox(height: context.gapMd),
              FilledButton.icon(
                onPressed: _busy ? null : _signIn,
                icon: _busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.link),
                label: Text(_mfaToken == null ? 'Link my account' : 'Confirm code'),
              ),
              SizedBox(height: context.gapSm),
              Text('Your password is used once to sign in and is not stored on this phone.', style: small),
            ]),
          ),
        ),
      ],
    );
  }
}

// ───────────────────────── linked ─────────────────────────

class _Linked extends ConsumerStatefulWidget {
  const _Linked({required this.link});
  final FiscalLink link;

  @override
  ConsumerState<_Linked> createState() => _LinkedState();
}

class _LinkedState extends ConsumerState<_Linked> {
  late final _currency = TextEditingController(text: widget.link.currency);
  FiscalSession? _session;
  String? _statusError;
  bool _checking = true;
  bool _busy = false;
  bool _openingStock = false;

  @override
  void initState() {
    super.initState();
    _checkStatus();
  }

  @override
  void dispose() {
    _currency.dispose();
    super.dispose();
  }

  Future<void> _checkStatus() async {
    try {
      final s = await ref.read(fiscalManagerProvider).checkStatus();
      if (mounted) setState(() => _session = s);
    } on FiscalException catch (e) {
      if (!mounted) return;
      if (e.unauthorized) {
        ref.read(fiscalVersionProvider.notifier).state++; // signed out: back to the link screen
      } else {
        setState(() => _statusError = e.noConnection ? 'Offline – cannot check your Fiscal account right now.' : e.message);
      }
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  void _msg(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Future<void> _run(Future<void> Function() job) async {
    setState(() => _busy = true);
    try {
      await job();
    } on FiscalException catch (e) {
      if (!mounted) return;
      if (e.needsPayment) {
        _msg('${e.message} Open the Fiscal website to pay.');
      } else {
        _msg(e.message);
      }
      if (e.unauthorized) ref.read(fiscalVersionProvider.notifier).state++;
    } catch (e) {
      if (mounted) _msg('Something went wrong: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String get _cur => FiscalMapper.currencyOrDefault(_currency.text);

  Future<void> _send() => _run(() async {
        final sync = await ref.read(fiscalManagerProvider).sync();
        await ref.read(fiscalManagerProvider).setCurrency(_cur);
        final check = await sync.check(openingStock: _openingStock, currency: _cur);
        if (!mounted) return;
        final go = await showDialog<bool>(
          context: context,
          builder: (ctx) => _CheckDialog(check: check, openingStock: _openingStock),
        );
        if (go != true || !mounted) return;
        final out = await sync.push(openingStock: _openingStock, currency: _cur);
        refreshInventory(ref);
        ref.read(fiscalVersionProvider.notifier).state++;
        if (!mounted) return;
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Products sent to Fiscal'),
            content: Text('${out.result.created} added • ${out.result.updated} updated'
                '${out.result.categories > 0 ? ' • ${out.result.categories} new categories' : ''}'
                '${out.openingSent > 0 ? '\n${out.openingSent} products sent with opening stock.' : ''}'
                '\n\nYou can now see and manage them on the Fiscal website.'),
            actions: [
              FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('OK')),
            ],
          ),
        );
      });

  Future<void> _pull() => _run(() async {
        final sync = await ref.read(fiscalManagerProvider).sync();
        final offered = await sync.previewPull();
        if (!mounted) return;
        if (offered.isEmpty) {
          _msg('Nothing new on Fiscal – every item there is already in Akery.');
          return;
        }
        final go = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text('Bring in ${offered.length} item${offered.length == 1 ? '' : 's'}?'),
            content: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('These are on Fiscal but not in Akery yet. Their stock on Fiscal becomes the starting stock here.'),
                const SizedBox(height: 8),
                for (final f in offered.take(12)) Text('• ${f.name}'),
                if (offered.length > 12) Text('… and ${offered.length - 12} more'),
              ]),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
              FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size(110, 44)),
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Bring in')),
            ],
          ),
        );
        if (go != true) return;
        final n = await sync.pull(offered);
        refreshInventory(ref);
        if (mounted) _msg('$n product${n == 1 ? '' : 's'} added from Fiscal.');
      });

  Future<void> _unlink() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Unlink Fiscal?'),
        content: const Text('This phone is signed out of Fiscal. Your products stay in Akery and on Fiscal. '
            'You can link again any time.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Unlink', style: TextStyle(color: Brand.danger))),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(fiscalManagerProvider).signOut();
    if (mounted) ref.read(fiscalVersionProvider.notifier).state++;
  }

  @override
  Widget build(BuildContext context) {
    final readiness = ref.watch(fiscalReadinessProvider).valueOrNull;
    final s = _session;
    final small = Theme.of(context).textTheme.bodySmall;

    Widget banner(IconData icon, Color color, String text, {Widget? action}) => Padding(
          padding: EdgeInsets.only(bottom: context.gapSm),
          child: Card(
            color: color.withValues(alpha: 0.10),
            child: Padding(
              padding: EdgeInsets.all(context.gapMd),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(icon, color: color),
                  SizedBox(width: context.gapSm),
                  Expanded(child: Text(text)),
                ]),
                ?action,
              ]),
            ),
          ),
        );

    return ListView(
      padding: context.pagePadding,
      children: [
        // ---- account ----
        Card(
          child: ListTile(
            contentPadding: EdgeInsets.all(context.gapMd),
            leading: const CircleAvatar(
                backgroundColor: Brand.ok, child: Icon(Icons.link, color: Colors.white)),
            title: Text(widget.link.company.isEmpty ? 'Fiscal account' : widget.link.company,
                style: const TextStyle(fontWeight: FontWeight.w800)),
            subtitle: Text([
              if (widget.link.user.isNotEmpty) widget.link.user,
              widget.link.lastPush == null
                  ? 'Products not sent yet'
                  : 'Products sent ${DateFormat('d MMM y, HH:mm').format(widget.link.lastPush!)}',
            ].join('\n')),
            isThreeLine: widget.link.user.isNotEmpty,
            trailing: _checking
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : null,
          ),
        ),
        SizedBox(height: context.gapSm),
        if (_statusError != null) banner(Icons.cloud_off_outlined, Brand.warn, _statusError!),
        if (s != null && s.billingLocked)
          banner(
            Icons.payments_outlined,
            Brand.danger,
            'Your Fiscal subscription is not paid. Pay it on the Fiscal website to keep using it.',
            action: TextButton(onPressed: () => _open(FiscalConfig.billingUri()), child: const Text('Open Fiscal to pay')),
          ),
        if (s != null && s.demoOnly)
          banner(Icons.science_outlined, Brand.warn,
              'Free trial: you can use demo (test) devices. A live ZIMRA device needs a paid plan.'),
        if (s != null && !s.canManageStock)
          banner(Icons.lock_outline, Brand.warn,
              s.permissions.isEmpty
                  ? 'Fiscal did not list any permissions for this user. Sending may be refused. Check on Fiscal that this user has a role (Roles & access).'
                  : 'Fiscal says your role (${s.roles.isEmpty ? 'none' : s.roles.join(', ')}) does not include "keep stock" (inventory.manage), so sending may be refused. '
                      'This usually means the Fiscal server is an older version without the Inventory module, or the role was edited. '
                      'You can still try: Fiscal will answer with the exact reason.'),
        if (s != null && s.mfaSetupRequired)
          banner(Icons.security, Brand.warn,
              'Fiscal asks your company to turn on two-step protection. Set it up on the Fiscal website, then come back.'),
        if (s != null && s.mustChangePassword)
          banner(Icons.password, Brand.warn,
              'Fiscal asks you to change your temporary password. Do that on the Fiscal website, then come back.'),

        // ---- send products ----
        Card(
          child: Padding(
            padding: EdgeInsets.all(context.gapMd),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Send products to Fiscal',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              SizedBox(height: context.gapXs),
              Text('Your products appear in Fiscal under Inventory. Products already there are updated, never copied.',
                  style: small),
              if (readiness != null) ...[
                SizedBox(height: context.gapMd),
                _Fact(Icons.inventory_2_outlined, '${readiness.total} products'),
                _Fact(readiness.missingHs == 0 ? Icons.check_circle_outline : Icons.warning_amber_rounded,
                    readiness.missingHs == 0 ? 'All have an HS code' : '${readiness.missingHs} without an HS code',
                    warn: readiness.missingHs > 0),
                _Fact(readiness.missingVat == 0 ? Icons.check_circle_outline : Icons.warning_amber_rounded,
                    readiness.missingVat == 0 ? 'All have a VAT %' : '${readiness.missingVat} without a VAT %',
                    warn: readiness.missingVat > 0),
                _Fact(Icons.cloud_upload_outlined, '${readiness.neverSent} not sent yet'),
                if (readiness.missingHs > 0 || readiness.missingVat > 0)
                  Padding(
                    padding: EdgeInsets.only(top: context.gapXs),
                    child: Text(
                        'HS code and VAT % are needed to fiscalise sales. Add them in each product under "Tax & fiscal". '
                        'You can still send products without them.',
                        style: small),
                  ),
              ],
              SizedBox(height: context.gapMd),
              TextFormField(
                controller: _currency,
                maxLength: 3,
                textCapitalization: TextCapitalization.characters,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                    labelText: 'Currency code',
                    helperText: 'Prices are sent in this currency, e.g. USD or ZWG',
                    counterText: ''),
              ),
              SizedBox(height: context.gapSm),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _openingStock,
                onChanged: (v) => setState(() => _openingStock = v),
                title: const Text('Also send my current stock'),
                subtitle: const Text(
                    'First time only, as opening stock. This posts entries in your Fiscal books and needs a cost '
                    'price on each product. Leave off if you already count stock on Fiscal.'),
              ),
              SizedBox(height: context.gapSm),
              FilledButton.icon(
                onPressed: _busy ? null : _send,
                icon: _busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.cloud_upload_outlined),
                label: const Text('Check and send'),
              ),
              SizedBox(height: context.gapXs),
              Text('You see a summary first. Nothing is sent until you confirm.', style: small),
            ]),
          ),
        ),
        SizedBox(height: context.gapMd),

        // ---- bring in ----
        Card(
          child: Padding(
            padding: EdgeInsets.all(context.gapMd),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Bring in products from Fiscal',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              SizedBox(height: context.gapXs),
              Text('Added a product on the Fiscal website? Bring it into Akery so you can sell it here. '
                  'Only items Akery does not have yet are added.',
                  style: small),
              SizedBox(height: context.gapSm),
              OutlinedButton.icon(
                onPressed: _busy ? null : _pull,
                icon: const Icon(Icons.cloud_download_outlined),
                label: const Text('Look for new items on Fiscal'),
              ),
            ]),
          ),
        ),
        SizedBox(height: context.gapMd),
        Card(
          child: Padding(
            padding: EdgeInsets.all(context.gapMd),
            child: Text(
                'Akery is the source for the details it sends (name, price, cost, VAT, HS code). If you change a '
                'price on the Fiscal website, sending again from Akery will put Akery\'s price back. '
                'Stock counts are not kept in step automatically.',
                style: small),
          ),
        ),
        SizedBox(height: context.gapMd),
        Wrap(spacing: context.gapSm, children: [
          TextButton.icon(
              onPressed: () => _open(FiscalConfig.billingUri()),
              icon: const Icon(Icons.open_in_new),
              label: const Text('Open Fiscal website')),
          TextButton.icon(
              onPressed: _unlink,
              icon: const Icon(Icons.link_off, color: Brand.danger),
              label: const Text('Unlink', style: TextStyle(color: Brand.danger))),
        ]),
        SizedBox(height: context.gapLg),
      ],
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.icon, this.text, {this.warn = false});
  final IconData icon;
  final String text;
  final bool warn;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(children: [
          Icon(icon, size: 18, color: warn ? Brand.warn : Brand.ok),
          SizedBox(width: context.gapSm),
          Expanded(child: Text(text)),
        ]),
      );
}

/// The dry-run result: what would be added / updated, and any problems.
class _CheckDialog extends StatelessWidget {
  const _CheckDialog({required this.check, required this.openingStock});
  final ItemCheck check;
  final bool openingStock;

  @override
  Widget build(BuildContext context) {
    final problems = check.problems;
    return AlertDialog(
      title: const Text('Ready to send?'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${check.newItems} new • ${check.updatedItems} updated • ${check.unchanged} unchanged',
              style: const TextStyle(fontWeight: FontWeight.w700)),
          if (check.newCategories > 0) Text('${check.newCategories} new categories will be created.'),
          if (openingStock && check.openingLines > 0)
            Text('${check.openingLines} products will carry opening stock.'),
          if (problems.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Text('Fix these first:', style: TextStyle(color: Brand.danger, fontWeight: FontWeight.w700)),
            for (final p in problems.take(10)) Text('• $p', style: const TextStyle(fontSize: 13)),
            if (problems.length > 10) Text('… and ${problems.length - 10} more'),
          ],
          if (check.warnings.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Text('Please note:', style: TextStyle(color: Brand.warn, fontWeight: FontWeight.w700)),
            for (final w in check.warnings.take(8)) Text('• $w', style: const TextStyle(fontSize: 13)),
          ],
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(110, 44)),
          onPressed: check.canPost ? () => Navigator.pop(context, true) : null,
          child: const Text('Send'),
        ),
      ],
    );
  }
}
