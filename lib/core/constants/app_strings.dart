import 'package:material_ui/material_ui.dart';

import '../../features/student/models/learning_grade.dart';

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
