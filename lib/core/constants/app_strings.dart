import 'package:material_ui/material_ui.dart';

import '../../features/student/models/learning_grade.dart';
import '../accessibility/accessibility_settings.dart';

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

  String get mascotSemanticLabel =>
      _isTamil ? 'காய்னி சின்னம்' : 'Coiny mascot';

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
      ? 'மாணவர் சுயவிவரத் தேர்வைத் திறக்க தட்டவும்'
      : 'Opens student profile selection';

  String get teacherButtonTitle => _isTamil ? 'ஆசிரியர்' : 'Teacher';

  String get teacherButtonSubtitle => _isTamil
      ? 'வழிகாட்டிகள் மற்றும் கற்றல் கருவிகள்'
      : 'Classroom guidance and learning tools';

  String get teacherButtonSemanticHint => _isTamil
      ? 'ஆசிரியர் பகுதியைத் திறக்க தட்டவும்'
      : 'Opens the teacher area';

  String get adminButtonLabel => _isTamil ? 'நிர்வாகம்' : 'Admin';

  String get adminButtonSemanticHint => _isTamil
      ? 'நிறுவன நிர்வாக உள்நுழைவைத் திறக்கவும்'
      : 'Opens institution administrator login';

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

  String get genericBackButtonHint =>
      _isTamil ? 'முந்தைய திரைக்குத் திரும்பவும்' : 'Returns to the previous screen';

  String get homeButtonLabel => _isTamil ? 'முகப்பு' : 'Welcome';

  String get homeButtonHint => _isTamil
      ? 'வரவேற்புத் திரைக்குத் திரும்பவும்'
      : 'Returns to the Coiny welcome screen';

  String get switchProfileLabel =>
      _isTamil ? 'சுயவிவரத்தை மாற்று' : 'Switch Profile';

  String get switchProfileHint => _isTamil
      ? 'வேறொரு மாணவர் சுயவிவரத்தைத் தேர்ந்தெடுக்கவும்'
      : 'Returns to student profile selection';

  // Student Profile Selection Screen
  String get studentProfilesTitle =>
      _isTamil ? 'மாணவர் சுயவிவரங்கள்' : 'Student Profiles';

  String get whosLearningTodayHeading =>
      _isTamil ? 'இன்று யார் கற்கிறார்கள்?' : "Who's learning today?";

  String get selectProfileSubtitle => _isTamil
      ? 'உங்கள் சுயவிவரத்தைத் தேர்ந்தெடுக்கவும் அல்லது அம்புப் பொத்தான்களைப் பயன்படுத்தி மேலும் பார்க்கவும்.'
      : 'Choose your profile to begin, or use the Previous and Next buttons to browse.';

  String selectStudentHint(String studentName) => _isTamil
      ? '$studentName முகப்புப் பக்கத்தைத் திறக்க தட்டவும்'
      : 'Opens the student home page for $studentName';

  String get previousProfilesLabel => _isTamil ? 'முந்தைய' : 'Previous';

  String get previousProfilesHint => _isTamil
      ? 'முந்தைய மாணவர் சுயவிவரங்களைக் காட்டவும்'
      : 'Shows the previous group of student profiles';

  String get nextProfilesLabel => _isTamil ? 'அடுத்த' : 'Next';

  String get nextProfilesHint => _isTamil
      ? 'அடுத்த மாணவர் சுயவிவரங்களைக் காட்டவும்'
      : 'Shows the next group of student profiles';

  String profileRangeStatus({
    required int start,
    required int end,
    required int total,
    required int currentPage,
    required int totalPages,
  }) => _isTamil
      ? '$total மாணவர்களில் $start–$end காட்டப்படுகிறது • பக்கம் $currentPage / $totalPages'
      : 'Showing $start–$end of $total profiles  •  Page $currentPage of $totalPages';

  String get addAnotherAccountLabel =>
      _isTamil ? 'மற்றொரு கணக்கைச் சேர்க்கவும்' : 'Add another account';

  String get addAnotherAccountHint => _isTamil
      ? 'புதிய மாணவர் கணக்கைச் சேர்க்கும் பக்கத்தைத் திறக்கவும்'
      : 'Opens the add another student account placeholder page';

  String get addAccountHeading =>
      _isTamil ? 'புதிய மாணவர் கணக்கு' : 'Add Another Account';

  String get addAccountDescription => _isTamil
      ? 'இந்த சாதனத்தில் புதிய மாணவர் சுயவிவரங்களை உருவாக்கி தனிப்பயனாக்கும் வசதி விரைவில் சேர்க்கப்படும்.'
      : 'Creating and personalizing additional local student accounts on this device will be available soon.';

  // Student Home Screen
  String get studentHomeTitle =>
      _isTamil ? 'மாணவர் முகப்பு' : 'Student Home';

  String studentGreeting(String studentName) =>
      _isTamil ? 'வணக்கம், $studentName!' : 'Hello, $studentName!';

  String get studentHomePrompt => _isTamil
      ? 'இன்று நீங்கள் எதைக் கற்றுக்கொள்ள விரும்புகிறீர்கள்?'
      : 'What would you like to explore today?';

  String activeLearnerLabel(String studentName) =>
      _isTamil ? 'கற்பவர்: $studentName' : 'Learning as $studentName';

  String get learningSectionTitle => _isTamil ? 'கற்றல்' : 'Learning';

  String get learningSectionSubtitle => _isTamil
      ? 'உங்கள் வகுப்பைத் தேர்ந்தெடுத்து பாடங்களை ஆராயுங்கள்'
      : 'Choose your grade and explore money lessons';

  String get learningSectionHint => _isTamil
      ? 'வகுப்புத் தேர்வுப் பக்கத்தைத் திறக்கவும்'
      : 'Opens the learning grade selection page';

  String get practiceSectionTitle => _isTamil ? 'பயிற்சி' : 'Practice';

  String get practiceSectionSubtitle => _isTamil
      ? 'எண்ணுதல் மற்றும் நாணயப் பயிற்சிகள்'
      : 'Fun counting and everyday money practice';

  String get practiceSectionHint => _isTamil
      ? 'பயிற்சிப் பக்கத்தைத் திறக்கவும்'
      : 'Opens the practice placeholder page';

  String get myMarketSectionTitle => _isTamil ? 'என் சந்தை' : 'My Market';

  String get myMarketSectionSubtitle => _isTamil
      ? 'பொருட்களை வாங்கி சரியான மாற்றத்தைப் பழகுங்கள்'
      : 'Play shop and practice making smart choices';

  String get myMarketSectionHint => _isTamil
      ? 'என் சந்தைப் பக்கத்தைத் திறக்கவும்'
      : 'Opens the My Market placeholder page';

  String get virtualWalletSectionTitle =>
      _isTamil ? 'மெய்நிகர் பணப்பை' : 'Virtual Wallet';

  String get virtualWalletSectionSubtitle => _isTamil
      ? 'உங்கள் சேமிப்பு மற்றும் நாணயங்களைப் பாருங்கள்'
      : 'View your coins, savings, and goals';

  String get virtualWalletSectionHint => _isTamil
      ? 'மெய்நிகர் பணப்பைப் பக்கத்தைத் திறக்கவும்'
      : 'Opens the Virtual Wallet placeholder page';

  // Learning: Grade Selection Screen
  String get gradeSelectionTitle =>
      _isTamil ? 'கற்றல் • வகுப்பைத் தேர்ந்தெடுக்கவும்' : 'Learning';

  String get gradeSelectionHeading =>
      _isTamil ? 'உங்கள் வகுப்பைத் தேர்ந்தெடுக்கவும்' : 'Choose Your Grade';

  String get gradeSelectionSubtitle => _isTamil
      ? 'எல்லா வகுப்புகளும் உடனே திறந்துள்ளன. தொடங்க ஒன்றைத் தேர்ந்தெடுக்கவும்!'
      : 'All six grades are open to explore. Pick any grade to begin!';

  String gradeName(LearningGrade grade) {
    if (_isTamil) {
      return switch (grade) {
        LearningGrade.kindergarten => 'மழலையர் (KG)',
        LearningGrade.class1 => 'வகுப்பு 1',
        LearningGrade.class2 => 'வகுப்பு 2',
        LearningGrade.class3 => 'வகுப்பு 3',
        LearningGrade.class4 => 'வகுப்பு 4',
        LearningGrade.class5 => 'வகுப்பு 5',
      };
    }
    return switch (grade) {
      LearningGrade.kindergarten => 'Kindergarten (KG)',
      LearningGrade.class1 => 'Class 1',
      LearningGrade.class2 => 'Class 2',
      LearningGrade.class3 => 'Class 3',
      LearningGrade.class4 => 'Class 4',
      LearningGrade.class5 => 'Class 5',
    };
  }

  String gradeSubtitle(LearningGrade grade) {
    if (_isTamil) {
      return switch (grade) {
        LearningGrade.kindergarten => 'நாணயங்களை அறிமுகம் செய்தல்',
        LearningGrade.class1 => 'எளிய எண்ணுதல் மற்றும் நாணயங்கள்',
        LearningGrade.class2 => 'நாணய மதிப்புகளும் சேமிப்பும்',
        LearningGrade.class3 => 'வாங்குதல் மற்றும் மீதி கணக்கிடல்',
        LearningGrade.class4 => 'திட்டமிடல் மற்றும் புத்திசாலி செலவு',
        LearningGrade.class5 => 'இலக்குகள் மற்றும் பண மேலாண்மை',
      };
    }
    return switch (grade) {
      LearningGrade.kindergarten => 'Discovering coins & shapes',
      LearningGrade.class1 => 'Counting & matching coins',
      LearningGrade.class2 => 'Coin values & simple totals',
      LearningGrade.class3 => 'Making change & shopping',
      LearningGrade.class4 => 'Saving & smart spending',
      LearningGrade.class5 => 'Budgets & money goals',
    };
  }

  String openGradeHint(LearningGrade grade) => _isTamil
      ? '${gradeName(grade)} பக்கத்தைத் திறக்க தட்டவும்'
      : 'Opens ${gradeName(grade)} learning space';

  String gradePlaceholderHeading(LearningGrade grade) =>
      _isTamil ? '${gradeName(grade)} கற்றல் பகுதி' : gradeName(grade);

  String gradePlaceholderDescription(LearningGrade grade) => _isTamil
      ? '${gradeName(grade)} மாணவர்களுக்கான ஊடாடும் பணக் கற்றல் பாடங்களும் செயல்பாடுகளும் விரைவில் இங்கு சேர்க்கப்படும்.'
      : 'Interactive money lessons and accessible learning activities for ${gradeName(grade)} will be built here soon.';

  // Feature Placeholder Descriptions
  String get practicePlaceholderHeading =>
      _isTamil ? 'பயிற்சிப் பகுதி' : 'Practice';

  String get practicePlaceholderDescription => _isTamil
      ? 'நாணயங்களை அடையாளம் காணுதல் மற்றும் எளிய கணக்கு பயிற்சிகள் விரைவில் இங்கு கிடைக்கும்.'
      : 'Guided coin-counting exercises and friendly skill builders are coming soon.';

  String get myMarketPlaceholderHeading =>
      _isTamil ? 'என் சந்தை' : 'My Market';

  String get myMarketPlaceholderDescription => _isTamil
      ? 'பாதுகாப்பான விளையாட்டு சந்தையில் பொருட்களைத் தேர்ந்தெடுத்து பணம் செலுத்தும் அனுபவம் விரைவில் வருகிறது.'
      : 'An interactive play shop for practicing everyday buying choices and change is coming soon.';

  String get virtualWalletPlaceholderHeading =>
      _isTamil ? 'மெய்நிகர் பணப்பை' : 'Virtual Wallet';

  String get virtualWalletPlaceholderDescription => _isTamil
      ? 'உங்கள் சேமிப்பு நாணயங்களையும் இலக்குகளையும் கண்காணிக்கும் மெய்நிகர் பணப்பை விரைவில் வருகிறது.'
      : 'Your virtual coin jar, savings goals, and reward tracker will appear here soon.';

  String get featureUnderDevelopmentNote => _isTamil
      ? 'இந்த அம்சம் தற்போது உருவாக்கத்தில் உள்ளது. அடுத்த கட்டங்களில் இது சேர்க்கப்படும்.'
      : 'This feature is currently under development and will be added in an upcoming milestone.';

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
      ? 'நீங்கள் பார்க்கும், கேட்கும் மற்றும் பயன்படுத்தும் விதத்தை உங்களுக்கு வசதியாக தனிப்பயனாக்குங்கள்.'
      : 'Personalize how you see, hear, and interact with Coiny so every activity feels comfortable.';

  String personalizingForProfile(String studentName) => _isTamil
      ? '$studentName சுயவிவரத்திற்கான தனிப்பட்ட அமைப்புகள் சேமிக்கப்படும்'
      : 'Personalizing saved settings for $studentName';

  String get defaultDeviceProfileNote => _isTamil
      ? 'இயல்புநிலை சாதன அமைப்புகள் (ஒவ்வொரு மாணவரும் தனி அமைப்புகளைச் சேமிக்கலாம்)'
      : 'Device default settings (each student profile saves its own preferences independently)';

  // Section headings
  String get sectionLanguageTitle =>
      _isTamil ? 'மொழி தேர்வு' : 'Language';

  String get sectionVisualTitle =>
      _isTamil ? 'காட்சி அணுகல்தன்மை' : 'Visual Accessibility';

  String get sectionTextTitle =>
      _isTamil ? 'எழுத்து தனிப்பயனாக்கம்' : 'Text Customization';

  String get sectionInterfaceScalingTitle =>
      _isTamil ? 'முகப்பு அளவு மாற்றம்' : 'Interface Scaling';

  String get sectionSpeechTitle =>
      _isTamil ? 'பேச்சு மற்றும் வாசிப்பு உதவி' : 'Speech & Text-to-Speech';

  String get sectionSoundTitle =>
      _isTamil ? 'ஒலி விளைவுகள்' : 'Sound Effects';

  String get sectionNavigationComfortTitle =>
      _isTamil ? 'வழிசெலுத்தல் மற்றும் எளிமை' : 'Motion, Reading & Simplified View';

  // Color & Contrast
  String get colorThemeTitle =>
      _isTamil ? 'வண்ணம் மற்றும் மாறுபாடு' : 'Color & Contrast Theme';

  String get colorThemeDescription => _isTamil
      ? 'படிக்க எளிதான வண்ணத் தீமைத் தேர்ந்தெடுக்கவும்.'
      : 'Choose the visual color theme that feels clearest and easiest to read.';

  String contrastModeLabel(ContrastThemeMode mode) {
    if (_isTamil) {
      return switch (mode) {
        ContrastThemeMode.standard => 'இயல்பு வண்ணம்',
        ContrastThemeMode.highContrastLight => 'அதிக மாறுபாடு (வெளிச்சம்)',
        ContrastThemeMode.highContrastDark => 'அதிக மாறுபாடு (இருள்)',
      };
    }
    return switch (mode) {
      ContrastThemeMode.standard => 'Standard',
      ContrastThemeMode.highContrastLight => 'High-Contrast Light',
      ContrastThemeMode.highContrastDark => 'High-Contrast Dark',
    };
  }

  String get enhancedContrastTitle =>
      _isTamil ? 'கூடுதல் மாறுபாடு மேம்பாடு' : 'Extra Contrast Enhancement';

  String get enhancedContrastDescription => _isTamil
      ? 'அனைத்து தீம்களிலும் எல்லைகளையும் எழுத்துத் தெளிவையும் மேலும் வலுப்படுத்தவும்.'
      : 'Strengthens borders, outlines, and text clarity across all color themes.';

  String get reduceDistractionsTitle =>
      _isTamil ? 'காட்சி கவனச்சிதறல்களைக் குறை' : 'Reduce Visual Distractions';

  String get reduceDistractionsDescription => _isTamil
      ? 'மென்மையான பின்னணிகளையும் நிழல்களையும் அமைதியான காட்சியாக மாற்றவும்.'
      : 'Softens colorful backgrounds and removes shadows for calmer visual focus.';

  // Brightness
  String get brightnessTitle =>
      _isTamil ? 'பயன்பாட்டு பிரகாச வசதி' : 'In-App Brightness Comfort';

  String get brightnessDescription => _isTamil
      ? 'கண்களுக்கு வசதியாக காய்னி திரையின் பிரகாசத்தை மென்மையாகக் குறைக்கவும்.'
      : 'Comfortably dims Coiny inside the app without forcing operating-system brightness.';

  String get brightnessLimitationNote => _isTamil
      ? 'குறிப்பு: இது காய்னி உள்ளே மட்டும் மென்மையான ஒளிக் குறைப்பைச் செய்கிறது. கணினி அளவிலான பிரகாசத்தை மாற்ற Android அல்லது Windows அமைப்புகளைப் பயன்படுத்தவும்.'
      : 'Platform note: Adjusts in-app dimming inside Coiny without modifying OS-level display brightness. Use Android or Windows system controls to raise hardware brightness.';

  String brightnessOptionLabel(double level) {
    final pct = (level * 100).round();
    if (_isTamil) {
      return switch (pct) {
        55 => 'மிக மென்மை ($pct%)',
        70 => 'மென்மை ($pct%)',
        85 => 'சிறிது குறைவு ($pct%)',
        _ => 'முழுமை ($pct%)',
      };
    }
    return switch (pct) {
      55 => 'Dim ($pct%)',
      70 => 'Soft ($pct%)',
      85 => 'Gentle ($pct%)',
      _ => 'Full ($pct%)',
    };
  }

  // Text Customization
  String get textSizeTitle => _isTamil ? 'எழுத்து அளவு' : 'Text Size';

  String get textSizeDescription => _isTamil
      ? 'பயன்பாடு முழுவதும் பொதுவான எழுத்து அளவை மாற்றவும்.'
      : 'Adjust the base text size across every screen in Coiny.';

  String textSizeLevelLabel(TextSizeLevel level) {
    if (_isTamil) {
      return switch (level) {
        TextSizeLevel.small => 'சிறியது',
        TextSizeLevel.medium => 'நடுத்தரம்',
        TextSizeLevel.large => 'பெரியது',
        TextSizeLevel.extraLarge => 'மிகப் பெரியது',
      };
    }
    return switch (level) {
      TextSizeLevel.small => 'Small',
      TextSizeLevel.medium => 'Medium',
      TextSizeLevel.large => 'Large',
      TextSizeLevel.extraLarge => 'Extra Large',
    };
  }

  String textScaleLabel(double scale) =>
      textSizeLevelLabel(TextSizeLevel.fromFactor(scale));

  String get headingSizeTitle => _isTamil ? 'தலைப்பு அளவு' : 'Heading Size';

  String get headingSizeDescription => _isTamil
      ? 'பக்கத் தலைப்புகள் மற்றும் பிரிவுத் தலைப்புகளின் அளவைத் தனித்தனியாக மாற்றவும்.'
      : 'Independently adjust page titles and section headings.';

  String get buttonLabelSizeTitle =>
      _isTamil ? 'பொத்தான் எழுத்து அளவு' : 'Button Label Size';

  String get buttonLabelSizeDescription => _isTamil
      ? 'பொத்தான்களில் உள்ள எழுத்துகளைப் படிக்க எளிதாக்கவும்.'
      : 'Independently adjust the text size inside buttons and controls.';

  String get lineSpacingTitle =>
      _isTamil ? 'வரி இடைவெளி' : 'Line Spacing';

  String get lineSpacingDescription => _isTamil
      ? 'வரிகளுக்கு இடையே கூடுதல் இடைவெளி சேர்த்து எளிதாகப் படிக்கவும்.'
      : 'Adds breathing room between lines of text for comfortable reading.';

  String get letterSpacingTitle =>
      _isTamil ? 'எழுத்து இடைவெளி' : 'Text Spacing';

  String get letterSpacingDescription => _isTamil
      ? 'எழுத்துகள் மற்றும் சொற்களுக்கு இடையே இடைவெளியை அதிகரிக்கவும்.'
      : 'Increases space between letters and words to improve legibility.';

  String threeStepScaleLabel(int index, {bool spacing = false}) {
    if (_isTamil) {
      if (spacing) {
        return switch (index) {
          0 => 'இயல்பு',
          1 => 'வசதியானது',
          _ => 'அதிக இடைவெளி',
        };
      }
      return switch (index) {
        0 => 'இயல்பு',
        1 => 'பெரியது',
        _ => 'மிகப் பெரியது',
      };
    }
    if (spacing) {
      return switch (index) {
        0 => 'Standard',
        1 => 'Relaxed',
        _ => 'Extra Wide',
      };
    }
    return switch (index) {
      0 => 'Standard',
      1 => 'Large',
      _ => 'Extra Large',
    };
  }

  // Interface Scaling
  String get buttonSizeTitle => _isTamil ? 'பொத்தான் அளவு' : 'Button Size';

  String get buttonSizeDescription => _isTamil
      ? 'எளிதாகத் தட்டவும் கிளிக் செய்யவும் பொத்தான்களைப் பெரிதாக்கவும்.'
      : 'Makes buttons taller and easier to tap, click, or target.';

  String get cardSizeTitle =>
      _isTamil ? 'அட்டை அளவு' : 'Interactive Card Size';

  String get cardSizeDescription => _isTamil
      ? 'சுயவிவரம், கற்றல் மற்றும் வகுப்பு அட்டைகளைப் பெரிதாக்கவும்.'
      : 'Increases the size and padding of profile, dashboard, and grade cards.';

  String get iconSizeTitle => _isTamil ? 'சின்ன அளவு' : 'Icon Size';

  String get iconSizeDescription => _isTamil
      ? 'பொத்தான்கள் மற்றும் அட்டைகளில் உள்ள சின்னங்களைப் பெரிதாக்கவும்.'
      : 'Makes icons larger and clearer across buttons and cards.';

  String get elementSpacingTitle =>
      _isTamil ? 'உறுப்பு இடைவெளி' : 'Spacing Between Controls';

  String get elementSpacingDescription => _isTamil
      ? 'தவறான தட்டல்களைத் தவிர்க்க பொத்தான்களுக்கு இடையே கூடுதல் இடம் விடவும்.'
      : 'Adds extra space between interactive buttons and cards.';

  // Speech & Audio Accessibility
  String get speechEnabledTitle =>
      _isTamil ? 'உரையைப் பேச்சாக வாசி (TTS)' : 'Text-to-Speech (Read Aloud)';

  String get speechEnabledDescription => _isTamil
      ? 'விருப்பமான குரல் அறிவிப்புகள் மற்றும் பக்க வாசிப்பை இயக்கவும்.'
      : 'Enables optional spoken announcements and read-aloud assistance.';

  String get hoverToSpeakTitle =>
      _isTamil ? 'சுட்டி / விசைப்பலகை குவிப்பில் பேசு' : 'Hover & Focus to Speak';

  String get hoverToSpeakDescription => _isTamil
      ? 'சுட்டியை நகர்த்தும்போது அல்லது Tab விசைப்பலகை மூலம் நகரும்போது பொத்தானின் பெயரை ஒருமுறை வாசிக்கும்.'
      : 'Reads an interactive button or card label once when hovered with a mouse or focused with the keyboard.';

  String get speechSpeedTitle => _isTamil ? 'பேச்சு வேகம்' : 'Speech Speed';

  String get speechSpeedDescription => _isTamil
      ? 'மெதுவானதிலிருந்து வேகமானது வரை வசதியான பேச்சு வேகத்தைத் தேர்ந்தெடுக்கவும்.'
      : 'Choose a comfortable speaking speed from slower to faster.';

  String speechSpeedLabel(double rate) {
    if (_isTamil) {
      if (rate <= 0.70) return 'மிக மெதுவாக';
      if (rate <= 0.90) return 'மெதுவாக';
      if (rate <= 1.05) return 'இயல்பு';
      if (rate <= 1.25) return 'வேகமாக';
      return 'மிக வேகமாக';
    }
    if (rate <= 0.70) return 'Slow';
    if (rate <= 0.90) return 'Gentle';
    if (rate <= 1.05) return 'Normal';
    if (rate <= 1.25) return 'Fast';
    return 'Faster';
  }

  String get previewSpeechLabel =>
      _isTamil ? 'வேகத்தைக் கேள்' : 'Preview Speech';

  String get previewSpeechHint => _isTamil
      ? 'தேர்ந்தெடுக்கப்பட்ட மொழி, குரல் மற்றும் வேகத்தில் மாதிரி வாக்கியத்தைக் கேட்கவும்'
      : 'Speaks a short sample using the active language, voice, and speed';

  String get sampleVoicePreviewText => _isTamil
      ? 'வணக்கம்! நான் காய்னி. இன்று நாம் ஒன்றாகப் பணம் பற்றி கற்றுக்கொள்வோம்.'
      : 'Hello! I am Coiny. Let us explore a little world of money and learning together.';

  String get voiceSelectionTitle =>
      _isTamil ? 'குரல் தேர்வு' : 'Voice Selection';

  String get voiceSelectionDescription => _isTamil
      ? 'இந்த சாதனத்தில் கிடைக்கும் தமிழ் குரல்களில் ஒன்றைத் தேர்ந்தெடுத்து முன்னோட்டம் கேளுங்கள்.'
      : 'Choose and preview an available English voice from your device.';

  String get systemDefaultVoiceLabel =>
      _isTamil ? 'சாதன இயல்புநிலை குரல்' : 'Device Default Voice';

  String get previewVoiceButtonLabel =>
      _isTamil ? 'முன்னோட்டம்' : 'Preview';

  String get selectedVoiceBadge =>
      _isTamil ? 'தேர்ந்தெடுக்கப்பட்டது' : 'Selected';

  String get refreshVoicesLabel =>
      _isTamil ? 'குரல்களைப் புதுப்பி' : 'Refresh Voices';

  String get noVoicesForLanguageNotice => _isTamil
      ? 'இந்த சாதனத்தில் தமிழ் பேச்சுக் குரல் நிறுவப்படவில்லை. தமிழ் உரை ஆங்கிலக் குரலில் வாசிக்கப்படாது. Android அல்லது Windows மொழி அமைப்புகளில் தமிழ் பேச்சுத் தொகுப்பை (Tamil TTS) நிறுவவும்.'
      : 'No English text-to-speech voice was detected on this device. Please install a system speech voice in Android or Windows settings.';

  String get fallbackVoiceNotice => _isTamil
      ? 'நீங்கள் முன்பு தேர்ந்தெடுத்த குரல் இந்த சாதனத்தில் கிடைக்கவில்லை; அதற்குப் பதிலாக கிடைக்கும் தமிழ் குரல் பயன்படுத்தப்படுகிறது.'
      : 'Your previously selected voice is unavailable on this device, so Coiny is using an available matching voice instead.';

  String get speechEngineUnavailableNotice => _isTamil
      ? 'இந்த சாதனத்தில் பேச்சு இயந்திரம் தற்போது கிடைக்கவில்லை.'
      : 'The text-to-speech engine is currently unavailable on this device.';

  // Sound Effects
  String get soundEffectsTitle =>
      _isTamil ? 'பொத்தான் அழுத்த ஒலி' : 'Button Click Sounds';

  String get soundEffectsDescription => _isTamil
      ? 'பொத்தானை அழுத்தும்போது மென்மையான, ஒரே சீரான ஒலியை இயக்கவும்.'
      : 'Plays a gentle, non-overlapping tap sound when interactive buttons are activated.';

  String get soundVolumeTitle =>
      _isTamil ? 'ஒலி அளவு' : 'Sound Effects Volume';

  String get soundVolumeDescription => _isTamil
      ? 'பொத்தான் ஒலியின் மென்மையான அளவைத் தேர்ந்தெடுக்கவும்.'
      : 'Choose a comfortable volume level for button click sounds.';

  String volumeOptionLabel(double volume) {
    final pct = (volume * 100).round();
    if (_isTamil) {
      return switch (pct) {
        25 => 'மிக மென்மை ($pct%)',
        50 => 'மென்மை ($pct%)',
        75 => 'நடுத்தரம் ($pct%)',
        _ => 'தெளிவு ($pct%)',
      };
    }
    return switch (pct) {
      25 => 'Very Soft ($pct%)',
      50 => 'Soft ($pct%)',
      75 => 'Medium ($pct%)',
      _ => 'Clear ($pct%)',
    };
  }

  String get testSoundLabel =>
      _isTamil ? 'ஒலியைச் சோதி' : 'Test Click Sound';

  // Reading Assistance & Simplified Interface
  String get readingAssistantTitle =>
      _isTamil ? 'வாசிப்பு உதவி' : 'Reading Assistant';

  String get readingAssistantDescription => _isTamil
      ? 'ஒவ்வொரு பக்கத்திலும் பக்கத்தை வாசி, மீண்டும் கேள் மற்றும் நிறுத்து பொத்தான்களைக் காட்டும்.'
      : 'Shows a helpful bar on every screen to read the page aloud, repeat the last announcement, or stop speech.';

  String get readPageAloudLabel =>
      _isTamil ? 'பக்கத்தை வாசி' : 'Read Page';

  String get readPageAloudHint => _isTamil
      ? 'தற்போதைய பக்கத்தின் உள்ளடக்கத்தை உரக்க வாசிக்கும்'
      : 'Reads a summary of the current screen aloud';

  String get repeatLastLabel =>
      _isTamil ? 'மீண்டும் கேள்' : 'Repeat Last';

  String get repeatLastHint => _isTamil
      ? 'கடைசியாக வாசிக்கப்பட்ட அறிவிப்பை மீண்டும் ஒலிக்கும்'
      : 'Replays the most recent spoken announcement';

  String get stopSpeechLabel => _isTamil ? 'நிறுத்து' : 'Stop';

  String get stopSpeechHint => _isTamil
      ? 'தற்போது ஒலிக்கும் பேச்சை உடனே நிறுத்தும்'
      : 'Stops any active speech announcement immediately';

  String get simplifiedInterfaceTitle =>
      _isTamil ? 'எளிமைப்படுத்தப்பட்ட முகப்பு' : 'Simplified Interface';

  String get simplifiedInterfaceDescription => _isTamil
      ? 'ஒரே நேரத்தில் குறைவான கூறுகள், பெரிய பொத்தான்கள் மற்றும் குறைந்த கவனச்சிதறலுடன் எளிய காட்சியைக் காட்டும்.'
      : 'Reduces simultaneous on-screen elements, enlarges navigation controls, and hides extra secondary descriptions.';

  // Legacy & existing settings strings
  String get highContrastTitle =>
      _isTamil ? 'அதிக மாறுபாடு' : 'High-Contrast Mode';

  String get highContrastDescription => _isTamil
      ? 'தெளிவாகப் படிக்க அடர்த்தியான நிறங்கள் மற்றும் தடிமனான எல்லைகளைப் பயன்படுத்தவும்.'
      : 'Uses stronger color contrast and clearer borders for easier reading.';

  String get reducedMotionTitle =>
      _isTamil ? 'குறைந்த இயக்கம்' : 'Reduced Motion';

  String get reducedMotionDescription => _isTamil
      ? 'திரை மாற்றங்கள் மற்றும் அசைவுகளைக் குறைத்து அமைதியான அனுபவத்தைப் பெறுங்கள்.'
      : 'Disables unnecessary animations, flashing effects, and screen transitions.';

  String get audioPreferenceTitle => _isTamil ? 'ஒலி உதவி' : 'Audio Feedback';

  String get audioPreferenceDescription => _isTamil
      ? 'பொத்தான் அழுத்த ஒலிகள் மற்றும் எதிர்கால குரல் வழிகாட்டுதலை இயக்கவும்.'
      : 'Enables gentle click sounds and spoken learning prompts.';

  // Reset confirmation dialog
  String get resetDefaultsLabel =>
      _isTamil ? 'இயல்புநிலைக்கு மீட்டமை' : 'Reset to Defaults';

  String get resetDefaultsHint => _isTamil
      ? 'அனைத்து அணுகல்தன்மை அமைப்புகளையும் மீட்டமைக்க உறுதிப்படுத்தல் கேட்கும்'
      : 'Asks for confirmation before restoring default accessibility settings';

  String get resetDialogTitle => _isTamil
      ? 'அணுகல்தன்மை அமைப்புகளை மீட்டமைக்கவா?'
      : 'Reset Accessibility Settings?';

  String get resetDialogMessage => _isTamil
      ? 'தற்போதைய சுயவிவரத்தின் காட்சி, எழுத்து, பேச்சு மற்றும் ஒலி அமைப்புகள் இயல்புநிலைக்கு மாற்றப்படும். உங்கள் மொழித் தேர்வு பாதுகாக்கப்படும்.'
      : 'This will restore visual, text, interface scaling, speech, and sound settings for this profile back to their defaults. Your selected language will stay the same.';

  String get cancelLabel => _isTamil ? 'ரத்து செய்' : 'Cancel';

  String get confirmResetLabel =>
      _isTamil ? 'ஆம், மீட்டமை' : 'Yes, Reset Settings';

  String get onLabel => _isTamil ? 'இயக்கத்தில்' : 'On';
  String get offLabel => _isTamil ? 'நிறுத்தத்தில்' : 'Off';

  String get assistiveReadyNote => _isTamil
      ? 'விசைப்பலகை (Tab, Shift+Tab, Enter, Space, Escape), திரை வாசிப்பான் மற்றும் பெரிய தொடு இலக்குகளுக்கான முழு ஆதரவுடன் வடிவமைக்கப்பட்டுள்ளது.'
      : 'Supports keyboard navigation (Tab, Shift+Tab, Enter, Space, Escape), screen readers, large touch targets, and non-dragging controls.';
}
