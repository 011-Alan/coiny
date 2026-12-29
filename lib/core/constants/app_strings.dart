import 'package:material_ui/material_ui.dart';

/// Languages supported by Coiny.
enum AppLanguage {
  english(
    code: 'en',
    nativeLabel: 'English',
    englishLabel: 'English',
  ),
  tamil(
    code: 'ta',
    nativeLabel: 'தமிழ்',
    englishLabel: 'Tamil',
  );

  const AppLanguage({
    required this.code,
    required this.nativeLabel,
    required this.englishLabel,
  });

  final String code;
  final String nativeLabel;
  final String englishLabel;

  Locale get locale => Locale(code);
}

/// Centralized English and Tamil UI strings for Coiny.
///
/// Designed as a lightweight, strongly typed lookup table so future milestones
/// can expand strings or migrate to ARB files without changing widget APIs.
class AppStrings {
  const AppStrings._(this.language);

  final AppLanguage language;

  static const AppStrings english = AppStrings._(AppLanguage.english);
  static const AppStrings tamil = AppStrings._(AppLanguage.tamil);

  static AppStrings forLanguage(AppLanguage language) {
    return switch (language) {
      AppLanguage.english => english,
      AppLanguage.tamil => tamil,
    };
  }

  bool get _isTamil => language == AppLanguage.tamil;

  // Brand & Welcome Screen
  String get appName => _isTamil ? 'காய்னி (Coiny)' : 'Coiny';

  String get appBrandWordmark => 'Coiny';

  String get mascotSemanticLabel => _isTamil ? 'காய்னி சின்னம்' : 'Coiny mascot';

  String get tagline => _isTamil
      ? 'பணம் மற்றும் கற்றலின் சிறிய உலகம்'
      : 'A Little World of Money & Learning';

  String get welcomeGreeting => _isTamil
      ? 'வரவேற்கிறோம்! தொடங்க உங்கள் வழியைத் தேர்ந்தெடுக்கவும்.'
      : 'Welcome! Choose how you would like to begin.';

  String get studentButtonTitle => _isTamil ? 'மாணவர்' : 'Student';

  String get studentButtonSubtitle => _isTamil
      ? 'பணம் பற்றி விளையாடி கற்றுக்கொள்ளுங்கள்'
      : 'Explore, play, and learn about money';

  String get studentButtonSemanticHint => _isTamil
      ? 'மாணவர் பகுதியைத் திறக்க தட்டவும்'
      : 'Opens the student area';

  String get teacherButtonTitle => _isTamil ? 'ஆசிரியர்' : 'Teacher';

  String get teacherButtonSubtitle => _isTamil
      ? 'வழிகாட்டிகள் மற்றும் கற்றல் கருவிகள்'
      : 'Classroom guidance and learning tools';

  String get teacherButtonSemanticHint => _isTamil
      ? 'ஆசிரியர் பகுதியைத் திறக்க தட்டவும்'
      : 'Opens the teacher area';

  String get accessibilityButtonLabel =>
      _isTamil ? 'அணுகல்தன்மை' : 'Accessibility';

  String get accessibilityButtonHint => _isTamil
      ? 'எழுத்து அளவு, மாறுபாடு, இயக்கம் மற்றும் ஒலி அமைப்புகளைத் திறக்கவும்'
      : 'Opens text size, high contrast, reduced motion, and audio settings';

  String get languageSelectorLabel => _isTamil ? 'மொழி' : 'Language';

  String languageOptionHint(AppLanguage option) => _isTamil
      ? '${option.nativeLabel} மொழிக்கு மாற்றவும்'
      : 'Switch language to ${option.englishLabel}';

  // Navigation
  String get backButtonLabel => _isTamil ? 'பின்செல்' : 'Back';

  String get backButtonHint => _isTamil
      ? 'வரவேற்புத் திரைக்குத் திரும்பவும்'
      : 'Returns to the welcome screen';

  // Student Placeholder Screen
  String get studentScreenTitle =>
      _isTamil ? 'மாணவர் பகுதி' : 'Student Space';

  String get studentPlaceholderHeading => _isTamil
      ? 'மாணவர் கற்றல் உலகம் விரைவில் வருகிறது!'
      : 'Your Learning Space Is Coming Soon!';

  String get studentPlaceholderDescription => _isTamil
      ? 'இங்கு மாணவர்கள் நாணயங்களை அறிந்து கொள்ளவும், சேமிக்கவும், பாதுகாப்பாக செலவிடவும் எளிய மற்றும் மகிழ்ச்சியான பயிற்சிகளைக் காண்பார்கள்.'
      : 'This is where students will explore coins, practice counting, and build everyday money skills through friendly, accessible activities.';

  String get placeholderMilestoneNote => _isTamil
      ? 'அடிப்படை பயன்பாடு தயாராக உள்ளது. அடுத்த கட்டங்களில் கற்றல் அம்சங்கள் சேர்க்கப்படும்.'
      : 'Foundation milestone complete. Interactive learning features will be added in upcoming steps.';

  // Teacher Placeholder Screen
  String get teacherScreenTitle =>
      _isTamil ? 'ஆசிரியர் பகுதி' : 'Teacher Space';

  String get teacherPlaceholderHeading => _isTamil
      ? 'ஆசிரியர் கருவிகள் விரைவில் வருகின்றன'
      : 'Teacher Tools Are Coming Soon';

  String get teacherPlaceholderDescription => _isTamil
      ? 'வகுப்பறை கற்றலை வழிநடத்தவும், அணுகல்தன்மை விருப்பங்களை அமைக்கவும், மாணவர்களின் முன்னேற்றத்தை ஆதரிக்கவும் ஆசிரியர் கருவிகள் இங்கு இணைக்கப்படும்.'
      : 'This space will provide simple classroom guides, activity setup options, and inclusive teaching supports in future milestones.';

  // Accessibility Settings Screen
  String get accessibilityScreenTitle =>
      _isTamil ? 'அணுகல்தன்மை அமைப்புகள்' : 'Accessibility Settings';

  String get accessibilityIntro => _isTamil
      ? 'காய்னியை உங்களுக்கு வசதியாக மாற்ற கீழே உள்ள விருப்பங்களைத் தேர்ந்தெடுக்கவும்.'
      : 'Personalize Coiny so reading, viewing, and interacting feel comfortable for every learner.';

  String get textSizeTitle => _isTamil ? 'எழுத்து அளவு' : 'Text Size';

  String get textSizeDescription => _isTamil
      ? 'திரையில் உள்ள எழுத்துகளைப் பெரிதாக்க ஒரு அளவைத் தேர்ந்தெடுக்கவும்.'
      : 'Choose a comfortable text size across the entire app.';

  String textScaleLabel(double scale) {
    final percent = (scale * 100).round();
    if (_isTamil) {
      return switch (percent) {
        100 => 'இயல்பு ($percent%)',
        115 => 'பெரியது ($percent%)',
        130 => 'மிகப் பெரியது ($percent%)',
        _ => 'அதிகபட்சம் ($percent%)',
      };
    }
    return switch (percent) {
      100 => 'Standard ($percent%)',
      115 => 'Large ($percent%)',
      130 => 'Larger ($percent%)',
      _ => 'Extra Large ($percent%)',
    };
  }

  String get highContrastTitle =>
      _isTamil ? 'அதிக மாறுபாடு' : 'High-Contrast Mode';

  String get highContrastDescription => _isTamil
      ? 'தெளிவாகப் படிக்க அடர்த்தியான நிறங்கள் மற்றும் தடிமனான எல்லைகளைப் பயன்படுத்தவும்.'
      : 'Uses stronger color contrast and clearer borders for easier reading.';

  String get reducedMotionTitle =>
      _isTamil ? 'குறைந்த இயக்கம்' : 'Reduced Motion';

  String get reducedMotionDescription => _isTamil
      ? 'திரை மாற்றங்கள் மற்றும் அசைவுகளைக் குறைத்து அமைதியான அனுபவத்தைப் பெறுங்கள்.'
      : 'Turns off screen transitions and animations for a calmer experience.';

  String get audioPreferenceTitle => _isTamil ? 'ஒலி உதவி' : 'Audio Feedback';

  String get audioPreferenceDescription => _isTamil
      ? 'பொத்தான் அழுத்த ஒலிகள் மற்றும் எதிர்கால குரல் வழிகாட்டுதலை இயக்கவும்.'
      : 'Enables gentle click sounds and future spoken learning prompts.';

  String get resetDefaultsLabel =>
      _isTamil ? 'இயல்புநிலைக்கு மீட்டமை' : 'Reset to Defaults';

  String get resetDefaultsHint => _isTamil
      ? 'அனைத்து அணுகல்தன்மை அமைப்புகளையும் இயல்புநிலைக்கு மாற்றவும்'
      : 'Restores standard text size, colors, motion, and audio settings';

  String get onLabel => _isTamil ? 'இயக்கத்தில்' : 'On';
  String get offLabel => _isTamil ? 'நிறுத்தத்தில்' : 'Off';

  String get assistiveReadyNote => _isTamil
      ? 'விசைப்பலகை வழிசெலுத்தல் மற்றும் எதிர்கால உதவி சாதனங்களுக்கான ஆதரவுடன் வடிவமைக்கப்பட்டுள்ளது.'
      : 'Designed for touch, keyboard navigation, and future switch, eye-pointer, and AAC picture support.';
}
