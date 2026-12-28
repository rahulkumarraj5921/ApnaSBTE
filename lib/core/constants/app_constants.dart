import 'package:flutter/material.dart';

/// Immutable metadata for a supported SBTE Bihar Diploma branch.
@immutable
class DiplomaBranch {
  const DiplomaBranch({
    required this.name,
    required this.shortCode,
    required this.icon,
  });

  final String name;
  final String shortCode;
  final IconData icon;
}

/// Immutable descriptor for an official SBTE Bihar portal link.
@immutable
class OfficialPortalLink {
  const OfficialPortalLink({
    required this.title,
    required this.subtitle,
    required this.url,
    required this.icon,
  });

  final String title;
  final String subtitle;
  final String url;
  final IconData icon;
}

/// App-wide constants, official SBTE Bihar URLs, branches, and disclaimers.
final class AppConstants {
  const AppConstants._();

  // Branding & release metadata.
  static const String appName = 'Apna SBTE';
  static const String appTagline =
      'All-in-One Companion for SBTE Bihar Diploma Students';
  static const String appVersion = '1.0.0';
  static const String phaseLabel = 'Phase 7';

  // Official SBTE Bihar URLs.
  static const String sbteHomeUrl = 'https://sbte.bihar.gov.in/';
  static const String sbteCurriculumUrl = 'https://sbte.bihar.gov.in/curriculum';
  static const String sbteOfficialLettersUrl =
      'https://sbte.bihar.gov.in/official-letters';

  // Configurable remote endpoints.
  // Paste your deployed Render backend URL below after deploying `backend/`
  // (for example: 'https://apna-sbte-backend.onrender.com').
  // Leave empty to use the built-in offline demo preview in AskAiBottomSheet.
  static const String syllabusRemoteBaseUrl = '';
  static const String aiBackendBaseUrl = '';
  static const String askAiPath = '/api/ask-ai';

  // Required unofficial affiliation disclaimer.
  static const String unofficialDisclaimer =
      'Apna SBTE is an independent, unofficial app and is not affiliated with '
      'SBTE Bihar (https://sbte.bihar.gov.in/).';

  // SharedPreferences storage keys.
  static const String prefThemeModeKey = 'apna_sbte_theme_mode';
  static const String prefSelectedBranchKey = 'apna_sbte_selected_branch';
  static const String prefSelectedSemesterKey = 'apna_sbte_selected_semester';
  static const String prefOnboardingCompletedKey =
      'apna_sbte_onboarding_completed';
  static const String prefCompletedTopicIdsKey =
      'apna_sbte_completed_topic_ids';
  static const String prefDownloadedPyqsKey = 'apna_sbte_downloaded_pyqs';
  static const String prefAttendanceKey = 'apna_sbte_attendance_data';
  static const String prefTimetableKey = 'apna_sbte_timetable_data';
  static const String prefCalculatorHistoryKey = 'apna_sbte_calculator_history';
  static const String prefCachedNoticesKey = 'apna_sbte_cached_notices';
  static const String prefCachedHolidaysKey = 'apna_sbte_cached_holidays';
  static const String prefSavedRollsKey = 'apna_sbte_saved_rolls';
  static const String prefExamPrepCompletedKey =
      'apna_sbte_exam_prep_completed';

  // Supported Diploma / Polytechnic branches (SBTE Bihar).
  static const List<DiplomaBranch> diplomaBranches = [
    DiplomaBranch(
      name: 'Civil Engineering',
      shortCode: 'CE',
      icon: Icons.architecture_rounded,
    ),
    DiplomaBranch(
      name: 'Mechanical Engineering',
      shortCode: 'ME',
      icon: Icons.precision_manufacturing_rounded,
    ),
    DiplomaBranch(
      name: 'Electrical Engineering',
      shortCode: 'EE',
      icon: Icons.bolt_rounded,
    ),
    DiplomaBranch(
      name: 'Electronics Engineering',
      shortCode: 'ECE',
      icon: Icons.memory_rounded,
    ),
    DiplomaBranch(
      name: 'Computer Science & Engineering',
      shortCode: 'CSE',
      icon: Icons.computer_rounded,
    ),
    DiplomaBranch(
      name: 'Automobile Engineering',
      shortCode: 'AE',
      icon: Icons.directions_car_rounded,
    ),
    DiplomaBranch(
      name: 'Artificial Intelligence & ML',
      shortCode: 'AI & ML',
      icon: Icons.auto_awesome_rounded,
    ),
  ];

  static const List<String> branchNames = [
    'Civil Engineering',
    'Mechanical Engineering',
    'Electrical Engineering',
    'Electronics Engineering',
    'Computer Science & Engineering',
    'Automobile Engineering',
    'Artificial Intelligence & ML',
  ];

  static const String defaultBranch = 'Computer Science & Engineering';

  // Supported semesters (1 to 6).
  static const List<int> semesters = [1, 2, 3, 4, 5, 6];
  static const int defaultSemester = 1;

  // Official portal reference list for Settings and links.
  static const List<OfficialPortalLink> officialLinks = [
    OfficialPortalLink(
      title: 'SBTE Bihar Official Portal',
      subtitle: 'Results, board notices, and student services',
      url: sbteHomeUrl,
      icon: Icons.language_rounded,
    ),
    OfficialPortalLink(
      title: 'Curriculum & Syllabus',
      subtitle: 'Official semester-wise syllabus documents',
      url: sbteCurriculumUrl,
      icon: Icons.menu_book_rounded,
    ),
    OfficialPortalLink(
      title: 'Official Letters & Circulars',
      subtitle: 'Exam notices, academic schedules, and orders',
      url: sbteOfficialLettersUrl,
      icon: Icons.campaign_rounded,
    ),
  ];

  /// Returns the full ordinal label such as `1st Semester`.
  static String semesterLabel(int semester) {
    final safeSemester = semester.clamp(1, 6);
    final suffix = switch (safeSemester) {
      1 => 'st',
      2 => 'nd',
      3 => 'rd',
      _ => 'th',
    };
    return '$safeSemester$suffix Semester';
  }

  /// Returns a compact label such as `Sem 1` for tight headers and chips.
  static String semesterShortLabel(int semester) {
    final safeSemester = semester.clamp(1, 6);
    return 'Sem $safeSemester';
  }

  /// Returns an ordinal compact label such as `1st Sem` for chip grids.
  static String semesterChipLabel(int semester) {
    final safeSemester = semester.clamp(1, 6);
    final suffix = switch (safeSemester) {
      1 => 'st',
      2 => 'nd',
      3 => 'rd',
      _ => 'th',
    };
    return '$safeSemester$suffix Sem';
  }

  /// Looks up a [DiplomaBranch] by its canonical display name.
  static DiplomaBranch branchByName(String name) {
    for (final branch in diplomaBranches) {
      if (branch.name == name) {
        return branch;
      }
    }
    return diplomaBranches.firstWhere(
      (branch) => branch.name == defaultBranch,
      orElse: () => diplomaBranches.first,
    );
  }

  /// Returns the compact branch short code (e.g., `CSE`, `AI & ML`).
  static String shortCodeForBranch(String name) => branchByName(name).shortCode;

  /// Returns the formatted compact pill text (e.g., `CSE • Sem 4`).
  static String contextPillLabel({
    required String branch,
    required int semester,
  }) {
    return '${shortCodeForBranch(branch)} • ${semesterShortLabel(semester)}';
  }
}
