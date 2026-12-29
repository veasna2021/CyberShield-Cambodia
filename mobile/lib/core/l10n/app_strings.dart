class AppStrings {
  AppStrings(this.locale);

  final String locale;

  bool get isKm => locale != 'en';

  String t(String km, String en) => isKm ? km : en;

  // App & Tabs
  String get appName => t('CyberShield កម្ពុជា', 'CyberShield Cambodia');
  String get tabHome => t('ទំព័រដើម', 'Home');
  String get tabScan => t('ស្កេន', 'Scan');
  String get tabThreats => t('ការគំរាម', 'Threats');
  String get tabLearn => t('រៀនសូត្រ', 'Academy');
  String get tabMore => t('បន្ថែម', 'More');

  // Home
  String get quickScan => t('ពិនិត្យសុវត្ថិភាពរហ័ស', 'Quick Safety Check');
  String get dailyTip => t('គន្លឹះសុវត្ថិភាពប្រចាំថ្ងៃ', 'Daily Safety Tip');
  String get latestAlerts => t('ការព្រមានសាធារណៈថ្មីៗ', 'Latest Public Alerts');
  String get recentScans => t('ប្រវត្តិស្កេនថ្មីៗ', 'Recent Scans');
  String get emergencyBannerTitle =>
      t('ត្រូវបានគេបោកប្រាស់ឬ? ជំនួយបន្ទាន់', 'Scammed? Emergency Help');
  String get emergencyBannerSub => t(
        'ជំហានបន្ទាន់ និងលេខទំនាក់ទំនងផ្លូវការដែលបានផ្ទៀងផ្ទាត់',
        'Immediate steps and verified official contacts',
      );

  // Scan modes
  String get scanMessage => t('សារ', 'Message');
  String get scanUrl => t('តំណភ្ជាប់', 'URL');
  String get scanQr => t('កូដ QR', 'QR / KHQR');
  String get scanFile => t('ឯកសារ', 'File');
  String get analyzeNow => t('ពិនិត្យឥឡូវនេះ', 'Analyze Now');
  String get ocrScreenshot => t('អានអក្សរពីរូបថត (OCR)', 'Read Screenshot (OCR)');
  String get pasteMessageHint => t(
        'បិទភ្ជាប់សារគួរឱ្យសង្ស័យពី Telegram, Facebook, ឬ SMS...',
        'Paste a suspicious message from Telegram, Facebook, or SMS...',
      );
  String get pasteUrlHint => t(
        'បិទភ្ជាប់តំណភ្ជាប់ (ឧ. hxxps://example.top/login)',
        'Paste a link (e.g. https://example.top/login)',
      );
  String get pasteQrHint => t(
        'ស្កេនកាមេរ៉ា ឬបិទភ្ជាប់ទិន្នន័យ QR / KHQR',
        'Scan with camera or paste raw QR / KHQR payload',
      );
  String get urlSafetyNote => t(
        'CyberShield មិនដែលបើកតំណភ្ជាប់ដែលអ្នកស្កេនដោយស្វ័យប្រវត្តិទេ។',
        'CyberShield never opens scanned URLs automatically.',
      );
  String get qrSafetyNote => t(
        'CyberShield មិនដែលចាប់ផ្តើមការទូទាត់ ឬបើកតំណពីកូដ QR ទេ។',
        'CyberShield never initiates payments or opens QR links.',
      );
  String get offlineBanner => t(
        'លទ្ធផលក្រៅបណ្តាញ៖ ពិនិត្យលើឧបករណ៍ដោយគ្មានបញ្ជីគំរាមកំហែងអនឡាញ។',
        'Offline result: checked on device without live threat intelligence lists.',
      );
  String get hashOnlyCheck =>
      t('ពិនិត្យស្នាមម្រាមដៃ SHA-256 (ឯកសារមិនផ្ញើឡើង)', 'Hash-Only Check (File Stays on Phone)');
  String get fullFileScan =>
      t('ស្កេនឯកសារពេញលេញ (Full Scan)', 'Full Scan');

  // Consent
  String get consentTitle => t('ការយល់ព្រមរបស់អ្នកប្រើប្រាស់', 'User Consent Required');
  String get externalAiConsentBody => t(
        'ការវិភាគដោយ AI នឹងផ្ញើសារដែលបានលុបទិន្នន័យផ្ទាល់ខ្លួន (លេខទូរសព្ទ កាត OTP) ទៅសេវា AI ខាងក្រៅ។ តើអ្នកយល់ព្រមទេ?',
        'AI analysis sends a redacted copy (phone numbers, cards, OTPs removed) to an external AI provider. Do you consent?',
      );
  String get ocrConsentBody => t(
        'រូបថតអេក្រង់នឹងត្រូវបានផ្ញើទៅម៉ាស៊ីនមេដាច់ដោយឡែកដើម្បីអានអក្សរ ហើយលុបចោលភ្លាមៗ។ អ្នកអាចពិនិត្យអក្សរមុនពេលវិភាគ។',
        'The screenshot is uploaded to an isolated worker for text extraction and deleted immediately. You will review the text before analysis.',
      );
  String get fileUploadConsentBody => t(
        'ឯកសារនឹងត្រូវបានផ្ញើទៅម៉ាស៊ីនស្កេនសុវត្ថិភាព (ពិនិត្យប្រភេទពិត សិទ្ធិ APK និង VirusTotal) ហើយលុបចោលភ្លាមក្រោយស្កេន។ តើអ្នកយល់ព្រមទេ?',
        'This file will be uploaded for full security inspection (file-type disguise, APK/PDF/macro analysis, and antivirus checks) and deleted after analysis. Do you consent?',
      );
  String get allow => t('យល់ព្រម', 'Allow');
  String get decline => t('មិនយល់ព្រម', 'Decline');
  String get cancel => t('បោះបង់', 'Cancel');

  // Risk Levels
  String riskLabel(String? level) {
    switch (level) {
      case 'critical':
        return t('គ្រោះថ្នាក់ខ្លាំង', 'Critical Risk');
      case 'high':
        return t('ហានិភ័យខ្ពស់', 'High Risk');
      case 'suspicious':
        return t('គួរឱ្យសង្ស័យ', 'Suspicious');
      case 'low':
        return t('សញ្ញាព្រមានតិចតួច', 'Low Warning Signs');
      default:
        return t('មិនអាចកំណត់បាន', 'Unknown');
    }
  }

  // Threats & Reports
  String get publicAlerts => t('ការព្រមាន', 'Alerts');
  String get threatFeed => t('សូចនាករគំរាម', 'Threat Feed');
  String get reportScam => t('រាយការណ៍បោកប្រាស់', 'Report Scam');
  String get trackReport => t('តាមដានរបាយការណ៍', 'Track Report');

  // Academy & Assistant
  String get courses => t('វគ្គសិក្សា', 'Courses');
  String get aiAssistant => t('ជំនួយការ AI', 'AI Assistant');
  String get myProgress => t('វឌ្ឍនភាពខ្ញុំ', 'My Progress');

  // Emergency & Settings
  String get emergencyHelp => t('ជំនួយបន្ទាន់', 'Emergency Help');
  String get verifiedContacts => t('លេខទំនាក់ទំនងដែលបានផ្ទៀងផ្ទាត់', 'Verified Official Contacts');
  String get emergencyGuides => t('មគ្គុទ្ទេសក៍ជំនួយបន្ទាន់', 'Emergency Action Guides');
  String get settings => t('ការកំណត់ និងគណនី', 'Account & Settings');
  String get signIn => t('ចូលគណនី', 'Sign In');
  String get register => t('បង្កើតគណនី', 'Register');
  String get signOut => t('ចាកចេញ', 'Sign Out');
  String get language => t('ភាសា', 'Language');
  String get theme => t('រូបរាង', 'Theme');
  String get biometricLock => t('ចាក់សោដោយស្កេនម្រាមដៃ / មុខ', 'Biometric App Lock');
}
