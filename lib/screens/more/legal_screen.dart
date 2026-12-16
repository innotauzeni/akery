import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../../core/spacing.dart';
import '../ai/ai_chat_screen.dart' show MarkdownLite;

enum LegalDoc {
  privacy('Privacy policy', 'docs/PRIVACY_POLICY.md'),
  terms('Terms and conditions', 'docs/TERMS_AND_CONDITIONS.md');

  const LegalDoc(this.title, this.asset);
  final String title;
  final String asset;
}

/// Shows the privacy policy or the terms, read from the same files that are in /docs, so they work offline.
class LegalScreen extends StatelessWidget {
  const LegalScreen(this.doc, {super.key, this.loader});
  final LegalDoc doc;

  /// Tests pass their own loader.
  final Future<String> Function(String asset)? loader;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(doc.title)),
      body: ContentWidth(
        child: FutureBuilder<String>(
          future: (loader ?? rootBundle.loadString)(doc.asset),
          builder: (context, snap) {
            if (snap.hasError) {
              return const Center(child: Text('Could not open this page. Write to support@daraerp.co.zw'));
            }
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            return SingleChildScrollView(
              padding: context.pagePadding,
              child: MarkdownLite(snap.data!),
            );
          },
        ),
      ),
    );
  }
}
