import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/spacing.dart';
import '../../core/theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/sales_providers.dart';
import '../../services/pin_service.dart';
import 'login_screen.dart';
import 'splash_screen.dart' show goHome;

/// Quick unlock with the 4-digit PIN.
/// [resumeMode]: shown over a running session (app was in the background);
/// otherwise it replaces the login screen at app start.
class PinLockScreen extends ConsumerStatefulWidget {
  const PinLockScreen({super.key, this.resumeMode = false});
  final bool resumeMode;

  @override
  ConsumerState<PinLockScreen> createState() => _PinLockScreenState();
}

class _PinLockScreenState extends ConsumerState<PinLockScreen> {
  static const _maxTries = 5;
  String _pin = '';
  int _tries = 0;
  String? _error;
  bool _busy = false;

  void _press(String d) {
    if (_busy || _pin.length >= PinService.length) return;
    setState(() {
      _pin += d;
      _error = null;
    });
    if (_pin.length == PinService.length) _check();
  }

  void _back() {
    if (_busy || _pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  Future<void> _check() async {
    setState(() => _busy = true);
    final id = await ref.read(pinServiceProvider).verify(_pin);
    final user = id == null ? null : await ref.read(authServiceProvider).userById(id);
    if (!mounted) return;
    if (user != null) {
      if (widget.resumeMode) {
        Navigator.of(context).pop();
      } else {
        ref.read(currentUserProvider.notifier).state = user;
        goHome(context);
      }
      return;
    }
    _tries++;
    if (_tries >= _maxTries) {
      _usePassword();
      return;
    }
    setState(() {
      _pin = '';
      _busy = false;
      _error = 'Wrong PIN. ${_maxTries - _tries} tries left.';
    });
  }

  void _usePassword() {
    ref.read(currentUserProvider.notifier).state = null;
    ref.read(cartProvider.notifier).clear();
    Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()), (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false, // the lock cannot be dismissed with the back button
      child: Scaffold(
        backgroundColor: Brand.purple,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: context.pagePadding,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  FractionallySizedBox(
                    widthFactor: 0.5,
                    child: Image.asset('assets/logo_small.jpg', fit: BoxFit.contain),
                  ),
                  SizedBox(height: context.gapMd),
                  Text('Enter your PIN',
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge
                          ?.copyWith(color: Colors.white, fontWeight: FontWeight.bold)),
                  SizedBox(height: context.gapMd),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    for (var i = 0; i < PinService.length; i++)
                      Container(
                        margin: EdgeInsets.symmetric(horizontal: context.gapSm),
                        width: 16 * context.scale,
                        height: 16 * context.scale,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i < _pin.length ? Brand.gold : Colors.transparent,
                          border: Border.all(color: Brand.gold, width: 2),
                        ),
                      ),
                  ]),
                  SizedBox(
                    height: context.gapLg,
                    child: Center(
                      child: Text(_error ?? '',
                          style: const TextStyle(color: Colors.orangeAccent)),
                    ),
                  ),
                  GridView.count(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisCount: 3,
                    mainAxisSpacing: context.gapSm,
                    crossAxisSpacing: context.gapSm,
                    childAspectRatio: 1.5,
                    children: [
                      for (final d in ['1', '2', '3', '4', '5', '6', '7', '8', '9'])
                        _Key(label: d, onTap: () => _press(d)),
                      const SizedBox.shrink(),
                      _Key(label: '0', onTap: () => _press('0')),
                      _Key(icon: Icons.backspace_outlined, onTap: _back),
                    ],
                  ),
                  SizedBox(height: context.gapSm),
                  TextButton(
                    onPressed: _usePassword,
                    child: const Text('Use password instead',
                        style: TextStyle(color: Colors.white70)),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({this.label, this.icon, required this.onTap});
  final String? label;
  final IconData? icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Center(
            child: icon != null
                ? Icon(icon, color: Colors.white)
                : Text(label!,
                    style: Theme.of(context)
                        .textTheme
                        .headlineSmall
                        ?.copyWith(color: Colors.white, fontWeight: FontWeight.w600)),
          ),
        ),
      );
}
