import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/spacing.dart';
import '../../core/theme.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/auth_scaffold.dart';
import 'register_screen.dart';
import 'splash_screen.dart' show goHome;

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _hide = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final user = await ref.read(authServiceProvider).login(_email.text, _password.text);
    if (!mounted) return;
    if (user != null) {
      ref.read(currentUserProvider.notifier).state = user;
      goHome(context);
    } else {
      setState(() {
        _busy = false;
        _error = 'Incorrect username, email or password';
      });
    }
  }

  @override
  Widget build(BuildContext context) => AuthScaffold(
        footer: Column(mainAxisSize: MainAxisSize.min, children: [
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text("Don't have an account?", style: TextStyle(color: Colors.white70)),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: Brand.gold,
                  textStyle: const TextStyle(fontWeight: FontWeight.w700),
                ),
                onPressed: () => Navigator.of(context).pushReplacement(
                    MaterialPageRoute(builder: (_) => const RegisterScreen())),
                child: const Text('Register'),
              ),
            ],
          ),
          SizedBox(height: context.gapSm),
          Text(
            'Akery Pvt Ltd',
            textAlign: TextAlign.center,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: Colors.white38, letterSpacing: 0.6),
          ),
        ]),
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.text,
                autocorrect: false,
                enableSuggestions: false,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.username],
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                    labelText: 'Username or email', prefixIcon: Icon(Icons.person_outline_rounded)),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Enter your username or email' : null,
              ),
              SizedBox(height: context.gapMd),
              TextFormField(
                controller: _password,
                obscureText: _hide,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _submit(),
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  labelText: 'Password',
                  prefixIcon: const Icon(Icons.lock_outline_rounded),
                  suffixIcon: IconButton(
                    icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                    onPressed: () => setState(() => _hide = !_hide),
                  ),
                ),
                validator: (v) => (v == null || v.isEmpty) ? 'Enter your password' : null,
              ),
              if (_error != null) ...[
                SizedBox(height: context.gapMd),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Icon(Icons.error_outline, size: 18, color: Color(0xFFFFB4AB)),
                  SizedBox(width: context.gapSm),
                  Flexible(
                    child: Text(_error!, style: const TextStyle(color: Color(0xFFFFB4AB))),
                  ),
                ]),
              ],
              SizedBox(height: context.gapLg),
              FilledButton(
                onPressed: _busy ? null : _submit,
                child: _busy
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.4, color: Brand.deepPurple))
                    : const Text('Log in'),
              ),
            ],
          ),
        ),
      );
}
