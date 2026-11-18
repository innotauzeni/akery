import 'package:flutter/material.dart';

import '../core/spacing.dart';
import '../core/theme.dart';

/// Full-screen branded background for login / register / PIN.
/// No card: the logo sits on the purple and the form fields sit straight on it.
/// Sizes are fractions of the screen, so it fits every phone and tablet.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({super.key, this.heading, required this.child, this.footer});

  /// Optional small heading (login has none).
  final String? heading;
  final Widget child;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height;
    return Scaffold(
      backgroundColor: Brand.deepPurple,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Brand.purple, Brand.deepPurple],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: context.gapLg, vertical: context.gapMd),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ConstrainedBox(
                      constraints: BoxConstraints(maxHeight: height * 0.3),
                      child: Image.asset('assets/logo_small.jpg', fit: BoxFit.contain),
                    ),
                    SizedBox(height: context.gapMd),
                    if (heading != null) ...[
                      Text(heading!,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              color: Colors.white, fontWeight: FontWeight.w700)),
                      SizedBox(height: context.gapMd),
                    ],
                    Theme(data: authFormTheme(Theme.of(context)), child: child),
                    if (footer != null) ...[SizedBox(height: context.gapLg), footer!],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Input + button styling for forms that sit directly on the purple background.
ThemeData authFormTheme(ThemeData base) {
  OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: c, width: w),
      );
  return base.copyWith(
    textSelectionTheme: const TextSelectionThemeData(
        cursorColor: Brand.gold, selectionColor: Color(0x55F5C518)),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.10),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      labelStyle: const TextStyle(color: Colors.white70),
      floatingLabelStyle: const TextStyle(color: Brand.gold),
      hintStyle: const TextStyle(color: Colors.white38),
      prefixIconColor: Colors.white70,
      suffixIconColor: Colors.white70,
      errorStyle: const TextStyle(color: Color(0xFFFFB4AB)),
      border: border(Colors.white24),
      enabledBorder: border(Colors.white24),
      focusedBorder: border(Brand.gold, 1.6),
      errorBorder: border(const Color(0xFFFFB4AB)),
      focusedErrorBorder: border(const Color(0xFFFFB4AB), 1.6),
    ),
    textTheme: base.textTheme.apply(bodyColor: Colors.white, displayColor: Colors.white),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Brand.gold,
        foregroundColor: Brand.deepPurple,
        disabledBackgroundColor: Brand.gold.withValues(alpha: 0.4),
        minimumSize: const Size.fromHeight(54),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, letterSpacing: 0.3),
      ),
    ),
  );
}
