import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../core/currency.dart';
import '../core/spacing.dart';
import '../models/customer.dart';
import '../models/reminder_log.dart';
import '../providers/inventory_providers.dart';
import '../providers/repositories.dart';
import '../providers/sales_providers.dart';
import '../providers/settings_providers.dart';
import '../services/reminder_service.dart';

/// Pick a channel and send a payment reminder (message pre-filled, editable).
Future<void> showReminderSheet(BuildContext context, Customer customer) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _ReminderSheet(customer),
    );

class _ReminderSheet extends ConsumerStatefulWidget {
  const _ReminderSheet(this.customer);
  final Customer customer;

  @override
  ConsumerState<_ReminderSheet> createState() => _ReminderSheetState();
}

class _ReminderSheetState extends ConsumerState<_ReminderSheet> {
  final _text = TextEditingController();
  ReminderDraft? _draft;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final settings = await ref.read(appSettingsProvider.future);
    final sales = await ref.read(saleRepoProvider).forCustomer(widget.customer.id!);
    final draft = ReminderService.compose(
      template: settings.reminderTemplate,
      shopName: settings.shopName,
      customer: widget.customer,
      sales: sales,
    );
    if (!mounted) return;
    setState(() {
      _draft = draft;
      _text.text = draft.message;
    });
  }

  Future<bool> _online() async {
    final r = await Connectivity().checkConnectivity();
    return r.any((e) => e != ConnectivityResult.none);
  }

  Future<void> _send(ReminderChannel channel) async {
    final c = widget.customer;
    final msg = ref.read(messagingProvider);
    final text = _text.text.trim();
    if (text.isEmpty) return;
    final messenger = ScaffoldMessenger.of(context);

    if (channel != ReminderChannel.sms && !await _online()) {
      messenger.showSnackBar(SnackBar(
          content: Text('You are offline. ${channel == ReminderChannel.whatsapp ? 'WhatsApp' : 'Email'} '
              'needs internet – use SMS, or try again when online.')));
      return;
    }
    final settings = await ref.read(appSettingsProvider.future);
    final ok = switch (channel) {
      ReminderChannel.sms => await msg.sms(c.phone!, text),
      ReminderChannel.whatsapp => await msg.whatsapp(c.effectiveWhatsapp!, text),
      ReminderChannel.email => await msg.email(c.email!, 'Payment reminder – ${settings.shopName}', text),
    };
    if (!mounted) return;
    if (!ok) {
      messenger.showSnackBar(const SnackBar(content: Text('Could not open that app on this phone.')));
      return;
    }
    // Log every reminder in reminders_log.
    await ref.read(reminderLogRepoProvider).insert(ReminderLog(
          customerId: c.id!,
          saleId: _draft?.saleId,
          channel: channel,
          message: text,
          sentAt: DateTime.now(),
        ));
    refreshInventory(ref);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.customer;
    final draft = _draft;
    final hasPhone = (c.phone ?? '').trim().isNotEmpty;
    final hasWa = (c.effectiveWhatsapp ?? '').trim().isNotEmpty;
    final hasEmail = (c.email ?? '').trim().isNotEmpty;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: draft == null
          ? const SizedBox(height: 200, child: Center(child: CircularProgressIndicator()))
          : SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(context.gapMd, 0, context.gapMd, context.gapMd),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('Remind ${c.name}',
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.w800)),
                Text('Owes ${Money.format(draft.totalOwing)}'),
                SizedBox(height: context.gapMd),
                if (draft.totalOwing <= 0)
                  const Text('This customer has nothing outstanding.')
                else ...[
                  TextField(
                    controller: _text,
                    maxLines: 6,
                    minLines: 3,
                    decoration: const InputDecoration(labelText: 'Message (you can edit it)'),
                  ),
                  SizedBox(height: context.gapMd),
                  FilledButton.icon(
                    onPressed: hasPhone ? () => _send(ReminderChannel.sms) : null,
                    icon: const Icon(Icons.sms_outlined),
                    label: Text(hasPhone ? 'Send by SMS (works offline)' : 'SMS – no phone saved'),
                  ),
                  SizedBox(height: context.gapSm),
                  FilledButton.icon(
                    onPressed: hasWa ? () => _send(ReminderChannel.whatsapp) : null,
                    icon: const Icon(Icons.chat),
                    label: Text(hasWa ? 'Send by WhatsApp' : 'WhatsApp – no number saved'),
                  ),
                  SizedBox(height: context.gapSm),
                  FilledButton.icon(
                    onPressed: hasEmail ? () => _send(ReminderChannel.email) : null,
                    icon: const Icon(Icons.email_outlined),
                    label: Text(hasEmail ? 'Send by email' : 'Email – no address saved'),
                  ),
                  SizedBox(height: context.gapSm),
                  Text(
                    'This opens your SMS / WhatsApp / email app with the message ready. '
                    'Press send there.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ]),
            ),
    );
  }
}
