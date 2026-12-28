import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/app_constants.dart';

/// Root dependency provider overridden in `main()` with the loaded instance.
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError(
    'sharedPreferencesProvider must be overridden inside ProviderScope.',
  );
});

/// Immutable snapshot of all offline-persisted user preferences.
@immutable
class AppPreferencesState {
  const AppPreferencesState({
    required this.themeMode,
    required this.selectedBranch,
    required this.selectedSemester,
    required this.onboardingCompleted,
  });

  final ThemeMode themeMode;
  final String selectedBranch;
  final int selectedSemester;
  final bool onboardingCompleted;

  AppPreferencesState copyWith({
    ThemeMode? themeMode,
    String? selectedBranch,
    int? selectedSemester,
    bool? onboardingCompleted,
  }) {
    return AppPreferencesState(
      themeMode: themeMode ?? this.themeMode,
      selectedBranch: selectedBranch ?? this.selectedBranch,
      selectedSemester: selectedSemester ?? this.selectedSemester,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AppPreferencesState &&
        other.themeMode == themeMode &&
        other.selectedBranch == selectedBranch &&
        other.selectedSemester == selectedSemester &&
        other.onboardingCompleted == onboardingCompleted;
  }

  @override
  int get hashCode => Object.hash(
        themeMode,
        selectedBranch,
        selectedSemester,
        onboardingCompleted,
      );
}

/// Manages theme, branch, semester, and onboarding persistence via SharedPreferences.
class AppPreferencesNotifier extends Notifier<AppPreferencesState> {
  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  @override
  AppPreferencesState build() {
    final prefs = ref.watch(sharedPreferencesProvider);

    final storedTheme = prefs.getString(AppConstants.prefThemeModeKey);
    final storedBranch = prefs.getString(AppConstants.prefSelectedBranchKey);
    final storedSemester = prefs.getInt(AppConstants.prefSelectedSemesterKey);
    final onboardingCompleted =
        prefs.getBool(AppConstants.prefOnboardingCompletedKey) ?? false;

    final safeBranch = (storedBranch != null &&
            AppConstants.branchNames.contains(storedBranch))
        ? storedBranch
        : AppConstants.defaultBranch;

    final safeSemester = (storedSemester ?? AppConstants.defaultSemester).clamp(
      AppConstants.semesters.first,
      AppConstants.semesters.last,
    );

    return AppPreferencesState(
      themeMode: _parseThemeMode(storedTheme),
      selectedBranch: safeBranch,
      selectedSemester: safeSemester,
      onboardingCompleted: onboardingCompleted,
    );
  }

  /// Persists the selected [ThemeMode] and updates reactive listeners.
  Future<void> setThemeMode(ThemeMode mode) async {
    final previous = state;
    if (previous.themeMode == mode) return;

    state = previous.copyWith(themeMode: mode);
    try {
      await _prefs.setString(
        AppConstants.prefThemeModeKey,
        _serializeThemeMode(mode),
      );
    } catch (_) {
      state = previous;
      rethrow;
    }
  }

  /// Flips visibly between dark and light based on the rendered brightness.
  Future<void> toggleTheme({required Brightness currentBrightness}) {
    final nextMode = currentBrightness == Brightness.dark
        ? ThemeMode.light
        : ThemeMode.dark;
    return setThemeMode(nextMode);
  }

  /// Persists a single diploma branch change.
  Future<void> setBranch(String branch) async {
    final safeBranch = AppConstants.branchNames.contains(branch)
        ? branch
        : AppConstants.defaultBranch;
    final previous = state;
    if (previous.selectedBranch == safeBranch) return;

    state = previous.copyWith(selectedBranch: safeBranch);
    try {
      await _prefs.setString(AppConstants.prefSelectedBranchKey, safeBranch);
    } catch (_) {
      state = previous;
      rethrow;
    }
  }

  /// Persists a single semester change (clamped to 1..6).
  Future<void> setSemester(int semester) async {
    final safeSemester = semester.clamp(
      AppConstants.semesters.first,
      AppConstants.semesters.last,
    );
    final previous = state;
    if (previous.selectedSemester == safeSemester) return;

    state = previous.copyWith(selectedSemester: safeSemester);
    try {
      await _prefs.setInt(AppConstants.prefSelectedSemesterKey, safeSemester);
    } catch (_) {
      state = previous;
      rethrow;
    }
  }

  /// Persists both branch and semester together (e.g., from quick switcher).
  Future<void> setBranchAndSemester({
    required String branch,
    required int semester,
  }) async {
    final safeBranch = AppConstants.branchNames.contains(branch)
        ? branch
        : AppConstants.defaultBranch;
    final safeSemester = semester.clamp(
      AppConstants.semesters.first,
      AppConstants.semesters.last,
    );
    final previous = state;

    state = previous.copyWith(
      selectedBranch: safeBranch,
      selectedSemester: safeSemester,
    );

    try {
      await Future.wait<bool>([
        _prefs.setString(AppConstants.prefSelectedBranchKey, safeBranch),
        _prefs.setInt(AppConstants.prefSelectedSemesterKey, safeSemester),
      ]);
    } catch (_) {
      state = previous;
      rethrow;
    }
  }

  /// Saves initial academic preferences and completes first-launch onboarding.
  Future<void> completeOnboarding({
    required String branch,
    required int semester,
  }) async {
    final safeBranch = AppConstants.branchNames.contains(branch)
        ? branch
        : AppConstants.defaultBranch;
    final safeSemester = semester.clamp(
      AppConstants.semesters.first,
      AppConstants.semesters.last,
    );
    final previous = state;

    try {
      await Future.wait<bool>([
        _prefs.setString(AppConstants.prefSelectedBranchKey, safeBranch),
        _prefs.setInt(AppConstants.prefSelectedSemesterKey, safeSemester),
        _prefs.setBool(AppConstants.prefOnboardingCompletedKey, true),
      ]);
      state = previous.copyWith(
        selectedBranch: safeBranch,
        selectedSemester: safeSemester,
        onboardingCompleted: true,
      );
    } catch (_) {
      state = previous;
      rethrow;
    }
  }

  static ThemeMode _parseThemeMode(String? raw) {
    return switch (raw) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  static String _serializeThemeMode(ThemeMode mode) {
    return switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
  }
}

/// Global Riverpod provider exposing [AppPreferencesState] and mutations.
final appPreferencesProvider =
    NotifierProvider<AppPreferencesNotifier, AppPreferencesState>(
  AppPreferencesNotifier.new,
);
