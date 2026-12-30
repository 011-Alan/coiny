import 'package:material_ui/material_ui.dart';

import '../models/student_profile.dart';

/// Manages the local list of mock student profiles and the currently selected
/// student for the active session using Flutter's built-in [ChangeNotifier].
class StudentSessionController extends ChangeNotifier {
  StudentSessionController({
    List<StudentProfile>? initialProfiles,
    StudentProfile? initialSelectedStudent,
  }) : _profiles = List<StudentProfile>.unmodifiable(
         initialProfiles ?? StudentProfile.mockProfiles,
       ),
       _selectedStudent = initialSelectedStudent;

  final List<StudentProfile> _profiles;
  StudentProfile? _selectedStudent;

  List<StudentProfile> get profiles => _profiles;

  StudentProfile? get selectedStudent => _selectedStudent;

  void selectStudent(StudentProfile profile) {
    if (_selectedStudent?.id == profile.id) return;
    _selectedStudent = profile;
    notifyListeners();
  }

  void clearSelection() {
    if (_selectedStudent == null) return;
    _selectedStudent = null;
    notifyListeners();
  }
}

/// Provides [StudentSessionController] down the widget tree so the active
/// student remains identifiable throughout the session.
class StudentSessionScope extends InheritedNotifier<StudentSessionController> {
  const StudentSessionScope({
    super.key,
    required StudentSessionController controller,
    required super.child,
  }) : super(notifier: controller);

  static StudentSessionController of(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<StudentSessionScope>();
    assert(
      scope != null,
      'StudentSessionScope.of() called without a StudentSessionScope ancestor.',
    );
    return scope!.notifier!;
  }

  static StudentSessionController? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<StudentSessionScope>()
        ?.notifier;
  }
}
