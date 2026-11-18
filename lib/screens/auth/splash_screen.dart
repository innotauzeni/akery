import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../providers/auth_provider.dart';
import '../shell/app_shell.dart';
import 'login_screen.dart';
import 'pin_lock_screen.dart';
import 'register_screen.dart';

/// Animated splash. Decides where to go: Register (first run) or Login.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1200))
    ..forward();

  @override
  void initState() {
    super.initState();
    _route();
  }

  Future<void> _route() async {
    // Show the logo for at least ~1.8s while we check for an account.
    final results = await Future.wait([
      ref.read(authServiceProvider).hasAccount(),
      Future<void>.delayed(const Duration(milliseconds: 1800)),
    ]);
    if (!mounted) return;
    final hasAccount = results.first as bool;
    // With a PIN set, start on the quick PIN screen instead of the password.
    final usePin = hasAccount && await ref.read(pinServiceProvider).isSet();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(
        builder: (_) => !hasAccount
            ? const RegisterScreen()
            : usePin
                ? const PinLockScreen()
                : const LoginScreen()));
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fade = CurvedAnimation(parent: _c, curve: Curves.easeOut);
    return Scaffold(
      backgroundColor: Brand.purple,
      body: Center(
        child: FadeTransition(
          opacity: fade,
          child: ScaleTransition(
            scale: Tween(begin: 0.85, end: 1.0).animate(fade),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: FractionallySizedBox(
                    widthFactor: 0.75,
                    child: Image.asset('assets/logo_small.jpg', fit: BoxFit.contain),
                  ),
                ),
                SizedBox(height: MediaQuery.sizeOf(context).height * 0.03),
                const CircularProgressIndicator(color: Brand.gold, strokeWidth: 3),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Used after a successful login/registration.
void goHome(BuildContext context) => Navigator.of(context)
    .pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const AppShell()), (_) => false);
