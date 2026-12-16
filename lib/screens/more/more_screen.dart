import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/spacing.dart';
import '../../core/theme.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/inputs.dart';
import '../../providers/sales_providers.dart';
import '../../widgets/common.dart';
import '../ai/ai_chat_screen.dart';
import '../suppliers/suppliers_screen.dart';
import '../auth/login_screen.dart';
import '../expenses/expenses_screen.dart';
import '../reports/reports_screen.dart';
import '../settings/settings_screen.dart';
import '../../services/pin_service.dart';
import '../fiscal/fiscal_screen.dart';
import 'about_screen.dart';
import 'account_screen.dart';
import 'backup_screen.dart';
import 'staff_screen.dart';

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final owner = user?.isOwner ?? false;
    return Scaffold(
      appBar: AppBar(title: const Text('More')),
      body: ContentWidth(
        child: ListView(
          padding: context.pagePadding,
          children: [
            Card(
              child: ListTile(
                contentPadding: EdgeInsets.all(context.gapMd),
                leading: CircleAvatar(
                  backgroundColor: Brand.purple,
                  child: Text(
                      (user?.name.isNotEmpty ?? false) ? user!.name[0].toUpperCase() : '?',
                      style: const TextStyle(color: Brand.gold, fontWeight: FontWeight.bold)),
                ),
                title: Text(user?.name ?? '',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(
                    '${user?.username == null ? '' : '@${user!.username}  '}${user?.email ?? ''}\n'
                    '${owner ? 'Owner • back office' : 'Staff • front office'}'),
                isThreeLine: true,
                trailing: const Icon(Icons.edit_outlined),
                onTap: () => Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => const AccountScreen())),
              ),
            ),
            SizedBox(height: context.gapMd),
            if (owner) ...[
              ActionCard(
                icon: Icons.groups_outlined,
                title: 'Staff & access',
                subtitle: 'Add assistants who can sell',
                onTap: () => Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => const StaffScreen())),
              ),
              SizedBox(height: context.gapSm),
              ActionCard(
                icon: Icons.receipt_long_outlined,
                title: 'Expenses',
                subtitle: 'Rent, transport, airtime… (reduces profit)',
                onTap: () => Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => const ExpensesScreen())),
              ),
              SizedBox(height: context.gapSm),
              ActionCard(
                icon: Icons.bar_chart_outlined,
                title: 'Reports',
                subtitle: 'Daily, monthly, stock, debtors, statements',
                onTap: () => Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => const ReportsScreen())),
              ),
              SizedBox(height: context.gapSm),
              ActionCard(
                icon: Icons.settings_outlined,
                title: 'Settings',
                subtitle: 'Shop, currency, reminder message, notifications',
                onTap: () => Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
              ),
              SizedBox(height: context.gapSm),
              ActionCard(
                icon: Icons.backup_outlined,
                title: 'Backup & data',
                subtitle: 'Back up, restore, CSV import and export',
                onTap: () => Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => const BackupScreen())),
              ),
              SizedBox(height: context.gapSm),
              ActionCard(
                icon: Icons.local_shipping_outlined,
                title: 'Suppliers & what I owe',
                subtitle: 'Purchases on credit, who is due, and payments to suppliers',
                onTap: () => Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => const SuppliersScreen())),
              ),
              SizedBox(height: context.gapSm),
              ActionCard(
                icon: Icons.auto_awesome_outlined,
                title: 'Ask AI',
                subtitle: 'Get advice on what to buy. Choose Gemini, OpenRouter, OpenAI, Claude...',
                onTap: () => Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => const AiChatScreen())),
              ),
              SizedBox(height: context.gapSm),
              ActionCard(
                icon: Icons.verified_outlined,
                title: 'Fiscal (ZIMRA)',
                subtitle: 'Link your Fiscal account and send your products online',
                onTap: () => Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => const FiscalScreen())),
              ),
            ],
            SizedBox(height: context.gapSm),
            const _PinCard(),
            SizedBox(height: context.gapSm),
            ActionCard(
              icon: Icons.info_outline,
              title: 'About, privacy and terms',
              subtitle: 'The developer, contact details and legal pages',
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AboutScreen())),
            ),
            SizedBox(height: context.gapMd),
            OutlinedButton.icon(
              onPressed: () {
                ref.read(currentUserProvider.notifier).state = null;
                ref.read(cartProvider.notifier).clear();
                Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(builder: (_) => const LoginScreen()), (_) => false);
              },
              icon: const Icon(Icons.logout),
              label: const Text('Log out'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Turn the quick-unlock PIN on / off or change it.
class _PinCard extends ConsumerStatefulWidget {
  const _PinCard();

  @override
  ConsumerState<_PinCard> createState() => _PinCardState();
}

class _PinCardState extends ConsumerState<_PinCard> {
  bool? _on;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final pin = ref.read(pinServiceProvider);
    final me = ref.read(currentUserProvider);
    final on = await pin.isSet() && await pin.userId() == me?.id;
    if (mounted) setState(() => _on = on);
  }

  Future<void> _setPin() async {
    final me = ref.read(currentUserProvider);
    if (me == null) return;
    final a = TextEditingController();
    final b = TextEditingController();
    final form = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Set a 4-digit PIN'),
        content: Form(
          key: form,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextFormField(
              controller: a,
              autofocus: true,
              obscureText: true,
              keyboardType: TextInputType.number,
              maxLength: PinService.length,
              decoration: const InputDecoration(labelText: 'PIN', counterText: ''),
              validator: (v) => PinService.isValidFormat(v ?? '') ? null : 'Use exactly 4 digits',
            ),
            SizedBox(height: ctx.gapMd),
            TextFormField(
              controller: b,
              obscureText: true,
              keyboardType: TextInputType.number,
              maxLength: PinService.length,
              decoration: const InputDecoration(labelText: 'Repeat PIN', counterText: ''),
              validator: (v) => v == a.text ? null : 'PINs do not match',
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
              onPressed: () {
                if (form.currentState!.validate()) Navigator.pop(ctx, true);
              },
              child: const Text('Save')),
        ],
      ),
    );
    final pin = a.text;
    disposeAfterRoute([a, b]);
    if (ok == true) {
      await ref.read(pinServiceProvider).setPin(me.id!, pin);
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('PIN saved. It is asked when you open the app or come back to it.')));
      }
    }
  }

  Future<void> _manage() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Change PIN'),
              onTap: () => Navigator.pop(ctx, 'change')),
          ListTile(
              leading: const Icon(Icons.lock_open_outlined),
              title: const Text('Turn PIN off'),
              onTap: () => Navigator.pop(ctx, 'off')),
        ]),
      ),
    );
    if (choice == 'change') {
      await _setPin();
    } else if (choice == 'off') {
      await ref.read(pinServiceProvider).clear();
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final on = _on ?? false;
    return ActionCard(
      icon: on ? Icons.lock_outline : Icons.lock_open_outlined,
      title: 'PIN lock',
      subtitle: on
          ? 'On – asked when you open or return to the app'
          : 'Off – unlock quickly with a 4-digit PIN',
      onTap: _on == null ? null : (on ? _manage : _setPin),
    );
  }
}
