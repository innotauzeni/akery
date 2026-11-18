import 'package:url_launcher/url_launcher.dart';

/// Opens the phone's SMS / WhatsApp / email app with a pre-filled message.
/// SMS works offline; WhatsApp and email need the respective app / internet.
class MessagingService {
  /// "+263 77 123 4567" → "263771234567" (wa.me wants digits only).
  static String digits(String s) => s.replaceAll(RegExp(r'[^0-9]'), '');

  Future<bool> sms(String number, String text) => _open(
      Uri.parse('sms:${number.replaceAll(' ', '')}?body=${Uri.encodeComponent(text)}'));

  Future<bool> whatsapp(String number, String text) => _open(
      Uri.parse('https://wa.me/${digits(number)}?text=${Uri.encodeComponent(text)}'),
      external: true);

  Future<bool> email(String address, String subject, String text) => _open(Uri.parse(
      'mailto:$address?subject=${Uri.encodeComponent(subject)}&body=${Uri.encodeComponent(text)}'));

  Future<bool> _open(Uri uri, {bool external = false}) async {
    try {
      return await launchUrl(uri,
          mode: external ? LaunchMode.externalApplication : LaunchMode.platformDefault);
    } catch (_) {
      return false;
    }
  }
}
