import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../core/spacing.dart';
import '../../models/app_settings.dart';
import '../../providers/settings_providers.dart';
import '../../services/api_key_store.dart';
import '../../services/notification_service.dart';
import 'sync_status_screen.dart';
import '../../services/reminder_service.dart';
import '../../widgets/inputs.dart';

/// Owner settings. (API / backup / PIN options are added in later phases.)
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(appSettingsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (s) => _Form(s),
      ),
    );
  }
}

class _Form extends ConsumerStatefulWidget {
  const _Form(this.initial);
  final AppSettings initial;

  @override
  ConsumerState<_Form> createState() => _FormState();
}

class _FormState extends ConsumerState<_Form> {
  final _key = GlobalKey<FormState>();
  late final _shop = TextEditingController(text: widget.initial.shopName);
  late final _phone = TextEditingController(text: widget.initial.ownerPhone);
  late final _symbol = TextEditingController(text: widget.initial.currencySymbol);
  late final _days = TextEditingController(text: '${widget.initial.creditDays}');
  late final _apiUrl = TextEditingController(text: widget.initial.apiUrl);
  final _apiKey = TextEditingController();
  bool _hideKey = true;
  late final _template = TextEditingController(text: widget.initial.reminderTemplate);
  late bool _notify = widget.initial.dailyNotify;
  late bool _dailyReport = widget.initial.dailyReport;
  late TimeOfDay _time =
      TimeOfDay(hour: widget.initial.notifyHour, minute: widget.initial.notifyMinute);
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    ApiKeyStore().read().then((k) {
      if (mounted) setState(() => _apiKey.text = k);
    });
  }

  @override
  void dispose() {
    for (final c in [_shop, _phone, _symbol, _days, _template, _apiUrl, _apiKey]) {
      c.dispose();
    }
    super.dispose();
  }

  void _insert(String token) {
    final sel = _template.selection;
    final t = _template.text;
    final start = sel.isValid ? sel.start : t.length;
    final end = sel.isValid ? sel.end : t.length;
    _template.value = TextEditingValue(
      text: t.replaceRange(start, end, token),
      selection: TextSelection.collapsed(offset: start + token.length),
    );
    setState(() {});
  }

  Future<void> _save() async {
    if (!_key.currentState!.validate()) return;
    setState(() => _saving = true);
    if (_notify) await NotificationService.requestPermission();
    await ApiKeyStore().write(_apiKey.text); // secret: secure storage, not the database
    await saveSettings(
      ref,
      AppSettings(
        shopName: _shop.text.trim(),
        ownerPhone: _phone.text.trim(),
        apiUrl: _apiUrl.text.trim(),
        currencySymbol: _symbol.text.trim(),
        creditDays: int.parse(_days.text),
        reminderTemplate: _template.text.trim().isEmpty ? defaultReminderTemplate : _template.text.trim(),
        dailyNotify: _notify,
        dailyReport: _dailyReport,
        notifyHour: _time.hour,
        notifyMinute: _time.minute,
      ),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Settings saved')));
  }

  @override
  Widget build(BuildContext context) {
    final gap = SizedBox(height: context.gapMd);
    final preview = ReminderService.render(
      _template.text,
      name: 'Tendai',
      amount: '${_symbol.text}25.00',
      date: '2 Nov 2026',
      dueDate: '16 Nov 2026',
      shopName: _shop.text,
    );
    Widget title(String t) => Padding(
          padding: EdgeInsets.only(top: context.gapMd, bottom: context.gapSm),
          child: Text(t,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
        );

    return ContentWidth(
      child: Form(
        key: _key,
        child: ListView(
          padding: context.pagePadding,
          children: [
            title('Shop'),
            TextFormField(
              controller: _shop,
              decoration: const InputDecoration(labelText: 'Shop name'),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
            ),
            gap,
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Owner phone'),
            ),
            gap,
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: TextFormField(
                  controller: _symbol,
                  decoration: const InputDecoration(labelText: 'Currency symbol'),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                  onChanged: (_) => setState(() {}),
                ),
              ),
              SizedBox(width: context.gapMd),
              Expanded(
                child: IntField(
                    controller: _days, label: 'Default credit days', min: 1),
              ),
            ]),
            title('Payment reminder message'),
            TextFormField(
              controller: _template,
              maxLines: 5,
              minLines: 3,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: 'Message template'),
            ),
            SizedBox(height: context.gapSm),
            Wrap(spacing: context.gapSm, runSpacing: context.gapXs, children: [
              for (final t in ['{name}', '{amount}', '{date}', '{due_date}', '{shop_name}'])
                ActionChip(label: Text(t), onPressed: () => _insert(t)),
            ]),
            SizedBox(height: context.gapSm),
            Card(
              child: Padding(
                padding: EdgeInsets.all(context.gapMd),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Preview', style: Theme.of(context).textTheme.bodySmall),
                  SizedBox(height: context.gapXs),
                  Text(preview),
                ]),
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => setState(() => _template.text = defaultReminderTemplate),
                child: const Text('Reset to default message'),
              ),
            ),
            title('Daily reminder notification'),
            Card(
              child: Column(children: [
                SwitchListTile(
                  value: _notify,
                  onChanged: (v) => setState(() => _notify = v),
                  title: const Text('Tell me who is overdue'),
                  subtitle: const Text('e.g. "3 customers are overdue – tap to remind"'),
                ),
                if (_notify)
                  ListTile(
                    leading: const Icon(Icons.schedule),
                    title: const Text('Time of day'),
                    trailing: Text(_time.format(context),
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    onTap: () async {
                      final t = await showTimePicker(context: context, initialTime: _time);
                      if (t != null) setState(() => _time = t);
                    },
                  ),
              ]),
            ),
            title('Accounting system (sync)'),
            TextFormField(
              controller: _apiUrl,
              keyboardType: TextInputType.url,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Server address',
                hintText: 'https://accounts.example.com',
                helperText: 'Leave empty to keep everything on this phone only',
              ),
              validator: (v) {
                final s = v?.trim() ?? '';
                if (s.isEmpty) return null;
                return RegExp(r'^https?://').hasMatch(s) ? null : 'Start with https:// (or http://)';
              },
            ),
            if (_apiUrl.text.trim().startsWith('http://'))
              Padding(
                padding: EdgeInsets.only(top: context.gapSm),
                child: const Text(
                  'This address is not encrypted (http). Data and the key can be read on the '
                  'network. Use https if you can.',
                  style: TextStyle(color: Color(0xFFE08A00)),
                ),
              ),
            gap,
            TextFormField(
              controller: _apiKey,
              obscureText: _hideKey,
              decoration: InputDecoration(
                labelText: 'API key',
                helperText: 'Stored securely on this phone',
                suffixIcon: IconButton(
                  icon: Icon(_hideKey ? Icons.visibility : Icons.visibility_off),
                  onPressed: () => setState(() => _hideKey = !_hideKey),
                ),
              ),
            ),
            SizedBox(height: context.gapSm),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => const SyncStatusScreen())),
              icon: const Icon(Icons.list_alt_outlined),
              label: const Text('Sync status'),
            ),
            SizedBox(height: context.gapXs),
            Text('Save, then press "Sync now" on the Home screen or in Sync status.',
                style: Theme.of(context).textTheme.bodySmall),
            title('Daily report file'),
            Card(
              child: SwitchListTile(
                value: _dailyReport,
                onChanged: (v) => setState(() => _dailyReport = v),
                title: const Text('Save a daily summary every evening'),
                subtitle: const Text('Written automatically at about 9 pm. Find it in Reports > Saved files.'),
              ),
            ),
            SizedBox(height: context.gapLg),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.check),
              label: const Text('Save settings'),
            ),
            SizedBox(height: context.gapLg),
          ],
        ),
      ),
    );
  }
}
