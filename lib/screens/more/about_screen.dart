import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/developer_info.dart';
import '../../core/spacing.dart';
import '../../core/theme.dart';
import 'legal_screen.dart';

Future<void> _open(BuildContext context, Uri uri) async {
  bool ok = false;
  try {
    ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {}
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('Could not open ${uri.scheme == 'tel' ? 'the phone app' : uri.toString()}')));
  }
}

/// About the app, the developer, and the legal pages.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final gap = SizedBox(height: context.gapMd);
    return Scaffold(
      appBar: AppBar(title: const Text('About')),
      body: ContentWidth(
        child: ListView(padding: context.pagePadding, children: [
          Column(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Image.asset('assets/logo_small.jpg', width: 84, height: 84, fit: BoxFit.cover),
            ),
            SizedBox(height: context.gapSm),
            Text(DeveloperInfo.appName, style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
            Text('Version ${DeveloperInfo.appVersion}', style: t.bodySmall),
            SizedBox(height: context.gapXs),
            Text('Works offline. Your data stays on your phone.', style: t.bodyMedium, textAlign: TextAlign.center),
          ]),
          gap,
          Card(
            child: Padding(
              padding: EdgeInsets.all(context.gapMd),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Developer', style: t.labelLarge?.copyWith(color: Brand.purple, fontWeight: FontWeight.w800)),
                SizedBox(height: context.gapXs),
                Text(DeveloperInfo.name, style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                Text(DeveloperInfo.title, style: t.titleSmall),
                SizedBox(height: context.gapXs),
                Text(DeveloperInfo.experience, style: t.bodyMedium),
                SizedBox(height: context.gapXs),
                Row(children: [
                  const Icon(Icons.location_on_outlined, size: 18),
                  const SizedBox(width: 6),
                  Text(DeveloperInfo.location),
                ]),
              ]),
            ),
          ),
          SizedBox(height: context.gapSm),
          Card(
            child: Column(children: [
              _tile(context, Icons.language, 'Website', 'daraerp.co.zw', Uri.parse(DeveloperInfo.website)),
              const Divider(height: 1),
              _tile(context, Icons.email_outlined, 'Email support', DeveloperInfo.email,
                  Uri(scheme: 'mailto', path: DeveloperInfo.email, query: 'subject=Akery Shop support')),
              for (final p in DeveloperInfo.phones) ...[
                const Divider(height: 1),
                _tile(context, Icons.call_outlined, 'Call', p.shown, Uri(scheme: 'tel', path: p.dial),
                    trailing: IconButton(
                      tooltip: 'WhatsApp',
                      icon: const Icon(Icons.chat_outlined),
                      onPressed: () => _open(context, Uri.parse('https://wa.me/${p.dial.replaceAll('+', '')}')),
                    )),
              ],
              const Divider(height: 1),
              _tile(context, Icons.work_outline, 'LinkedIn', 'linkedin.com/in/innocent-tauzeni', Uri.parse(DeveloperInfo.linkedIn)),
              const Divider(height: 1),
              _tile(context, Icons.code, 'GitHub', 'github.com/innotauzeni', Uri.parse(DeveloperInfo.github)),
            ]),
          ),
          SizedBox(height: context.gapSm),
          Card(
            child: Column(children: [
              ListTile(
                leading: const Icon(Icons.privacy_tip_outlined),
                title: const Text('Privacy policy'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LegalScreen(LegalDoc.privacy))),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.gavel_outlined),
                title: const Text('Terms and conditions'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LegalScreen(LegalDoc.terms))),
              ),
            ]),
          ),
          SizedBox(height: context.gapMd),
          Text('Need a custom app or website? Get in touch.', style: t.bodySmall, textAlign: TextAlign.center),
          SizedBox(height: context.gapLg),
        ]),
      ),
    );
  }

  Widget _tile(BuildContext context, IconData icon, String title, String subtitle, Uri uri, {Widget? trailing}) =>
      ListTile(
        leading: Icon(icon),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: trailing,
        onTap: () => _open(context, uri),
      );
}
