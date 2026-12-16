import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/spacing.dart';
import '../../providers/auth_provider.dart';
import '../../services/auth_service.dart';

/// Change your own username and password.
class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen({super.key});

  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen> {
  final _nameForm = GlobalKey<FormState>();
  final _pwForm = GlobalKey<FormState>();
  late final _username = TextEditingController(text: ref.read(currentUserProvider)?.username ?? '');
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  bool _hide = true;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_username, _current, _next, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  void _msg(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Future<void> _saveUsername() async {
    if (!_nameForm.currentState!.validate()) return;
    final me = ref.read(currentUserProvider);
    if (me == null) return;
    setState(() => _busy = true);
    try {
      final v = _username.text.trim();
      await ref.read(authServiceProvider).changeUsername(me.id!, v);
      ref.read(currentUserProvider.notifier).state = me.withUsername(v.isEmpty ? null : v);
      if (mounted) _msg(v.isEmpty ? 'Username removed. Log in with your email.' : 'Saved. You can now log in as "$v".');
    } on StateError catch (e) {
      if (mounted) _msg(e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _savePassword() async {
    if (!_pwForm.currentState!.validate()) return;
    final me = ref.read(currentUserProvider);
    if (me == null) return;
    setState(() => _busy = true);
    try {
      await ref.read(authServiceProvider).changePassword(me.id!, _current.text, _next.text);
      _current.clear();
      _next.clear();
      _confirm.clear();
      if (mounted) _msg('Password changed.');
    } on StateError catch (e) {
      if (mounted) _msg(e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(currentUserProvider);
    final small = Theme.of(context).textTheme.bodySmall;
    Widget title(String t) => Padding(
          padding: EdgeInsets.only(top: context.gapLg, bottom: context.gapSm),
          child: Text(t, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        );

    return Scaffold(
      appBar: AppBar(title: const Text('My account')),
      body: ContentWidth(
        child: ListView(
          padding: context.pagePadding,
          children: [
            Card(
              child: ListTile(
                leading: const Icon(Icons.person_outline),
                title: Text(me?.name ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(me?.email ?? ''),
              ),
            ),
            title('Username'),
            Form(
              key: _nameForm,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                TextFormField(
                  controller: _username,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: const InputDecoration(
                      labelText: 'Username', prefixIcon: Icon(Icons.alternate_email), hintText: 'e.g. inno'),
                  validator: (v) => AuthService.usernameError(v, required: false),
                ),
                SizedBox(height: context.gapXs),
                Text('A short name to log in with, instead of typing your email. Capital letters do not matter. '
                    'Your email still works.',
                    style: small),
                SizedBox(height: context.gapSm),
                FilledButton(onPressed: _busy ? null : _saveUsername, child: const Text('Save username')),
              ]),
            ),
            title('Change password'),
            Form(
              key: _pwForm,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                TextFormField(
                  controller: _current,
                  obscureText: _hide,
                  decoration: const InputDecoration(labelText: 'Current password'),
                  validator: (v) => (v == null || v.isEmpty) ? 'Required' : null,
                ),
                SizedBox(height: context.gapMd),
                TextFormField(
                  controller: _next,
                  obscureText: _hide,
                  decoration: InputDecoration(
                    labelText: 'New password (min 6)',
                    suffixIcon: IconButton(
                      icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                      onPressed: () => setState(() => _hide = !_hide),
                    ),
                  ),
                  validator: (v) => (v == null || v.length < 6) ? 'At least 6 characters' : null,
                ),
                SizedBox(height: context.gapMd),
                TextFormField(
                  controller: _confirm,
                  obscureText: _hide,
                  decoration: const InputDecoration(labelText: 'Repeat new password'),
                  validator: (v) => v != _next.text ? 'Passwords do not match' : null,
                ),
                SizedBox(height: context.gapSm),
                FilledButton(onPressed: _busy ? null : _savePassword, child: const Text('Change password')),
              ]),
            ),
            SizedBox(height: context.gapLg),
          ],
        ),
      ),
    );
  }
}
