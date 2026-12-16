/// Who made the app and how to reach them. Shown in More → About.
class DeveloperInfo {
  static const appName = 'Akery Shop';
  static const appVersion = '1.1.1'; // keep in step with pubspec.yaml

  static const name = 'Innocent Tauzeni';
  static const title = 'Software developer';
  static const experience = '5+ years of experience building mobile apps and websites';
  static const location = 'Harare, Zimbabwe';

  static const website = 'https://daraerp.co.zw';
  static const email = 'support@daraerp.co.zw';
  static const linkedIn = 'https://www.linkedin.com/in/innocent-tauzeni-a5a18273/';
  static const github = 'https://github.com/innotauzeni';

  /// Display form and dialling form (no spaces, with country code).
  static const phones = <({String shown, String dial})>[
    (shown: '+263 77 491 4150', dial: '+263774914150'),
    (shown: '+263 71 991 4150', dial: '+263719914150'),
  ];
}
