import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../providers/auth_provider.dart';
import '../../services/auth_service.dart';
import '../../widgets/auth_scaffold.dart';
import '../more/legal_screen.dart';
import '../more/restore_flow.dart';
import 'login_screen.dart';
import 'splash_screen.dart' show goHome;

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _shop = TextEditingController();
  final _username = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _hide = true;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_name, _shop, _username, _email, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final user = await ref.read(authServiceProvider).registerOwner(
            name: _name.text,
            shopName: _shop.text,
            email: _email.text,
            username: _username.text,
            password: _password.text,
          );
      if (!mounted) return;
      ref.read(currentUserProvider.notifier).state = user;
      goHome(context);
    } on StateError {
      // The owner account already exists on this phone.
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('An account already exists on this phone. Log in, or ask the owner '
              'to add you under Staff & access.')));
    }
  }

  String? _required(String? v, String msg) =>
      (v == null || v.trim().isEmpty) ? msg : null;

  @override
  Widget build(BuildContext context) => AuthScaffold(
        heading: 'Create your account',
        footer: Column(mainAxisSize: MainAxisSize.min, children: [
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text('Already have an account?', style: TextStyle(color: Colors.white70)),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: Brand.gold,
                  textStyle: const TextStyle(fontWeight: FontWeight.w700),
                ),
                onPressed: () => Navigator.of(context).pushReplacement(
                    MaterialPageRoute(builder: (_) => const LoginScreen())),
                child: const Text('Log in'),
              ),
            ],
          ),
          // new phone / crashed phone: bring the old data back before logging in
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: Colors.white70),
            onPressed: () => runRestoreFlow(context, ref, newPhone: true),
            icon: const Icon(Icons.restore, size: 18),
            label: const Text('Restore my data from a backup'),
          ),
        ]),
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                    labelText: 'Your name', prefixIcon: Icon(Icons.person_outline)),
                validator: (v) => _required(v, 'Enter your name'),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _shop,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                    labelText: 'Shop name',
                    hintText: "e.g. Sarah's Boutique",
                    prefixIcon: Icon(Icons.storefront_outlined)),
                validator: (v) => _required(v, 'Enter the shop name'),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _username,
                autocorrect: false,
                enableSuggestions: false,
                decoration: const InputDecoration(
                    labelText: 'Username (short, to log in)',
                    hintText: 'e.g. sarah',
                    prefixIcon: Icon(Icons.alternate_email)),
                validator: AuthService.usernameError,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                    labelText: 'Email', prefixIcon: Icon(Icons.email_outlined)),
                validator: (v) {
                  final s = v?.trim() ?? '';
                  return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(s)
                      ? null
                      : 'Enter a valid email';
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _password,
                obscureText: _hide,
                decoration: InputDecoration(
                  labelText: 'Password (min 6 characters)',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    icon: Icon(_hide ? Icons.visibility : Icons.visibility_off),
                    onPressed: () => setState(() => _hide = !_hide),
                  ),
                ),
                validator: (v) =>
                    (v == null || v.length < 6) ? 'At least 6 characters' : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _confirm,
                obscureText: _hide,
                decoration: const InputDecoration(
                    labelText: 'Confirm password',
                    prefixIcon: Icon(Icons.lock_outline)),
                validator: (v) => v != _password.text ? 'Passwords do not match' : null,
              ),
              const SizedBox(height: 10),
              Text(
                'Your account is stored only on this phone. Keep your password safe – '
                'it cannot be recovered if forgotten.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.white60),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _busy ? null : _submit,
                child: _busy
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.4, color: Brand.deepPurple))
                    : const Text('Create account'),
              ),
              const SizedBox(height: 8),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('By creating an account you agree to the ',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.white60)),
                  _legalLink(context, 'Terms', LegalDoc.terms),
                  Text(' and ', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.white60)),
                  _legalLink(context, 'Privacy policy', LegalDoc.privacy),
                ],
              ),
            ],
          ),
        ),
      );

  Widget _legalLink(BuildContext context, String text, LegalDoc doc) => InkWell(
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => LegalScreen(doc))),
        child: Text(text,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: Brand.gold, decoration: TextDecoration.underline, fontWeight: FontWeight.w700)),
      );
}
