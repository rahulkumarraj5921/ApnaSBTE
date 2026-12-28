import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/providers/app_preferences_provider.dart';
import '../data/syllabus_repository.dart';
import '../models/syllabus_models.dart';

/// Immutable completion progress snapshot for a unit, subject, or semester.
@immutable
class SyllabusProgress {
  const SyllabusProgress({
    required this.completed,
    required this.total,
  });

  static const SyllabusProgress zero = SyllabusProgress(completed: 0, total: 0);

  final int completed;
  final int total;

  double get ratio => total <= 0 ? 0.0 : (completed / total).clamp(0.0, 1.0);

  int get percent => (ratio * 100).round();

  String get completedLabel => '$percent% Completed';

  String get shortCompletedLabel => '$percent% completed';

  String get fractionLabel => '$completed/$total done';

  bool get isComplete => total > 0 && completed >= total;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SyllabusProgress &&
        other.completed == completed &&
        other.total == total;
  }

  @override
  int get hashCode => Object.hash(completed, total);
}

/// Provides the shared [SyllabusRepository] instance.
final syllabusRepositoryProvider = Provider<SyllabusRepository>((ref) {
  return SyllabusRepository();
});

/// Loads the syllabus bundle for the currently selected branch and semester.
///
/// Only rebuilds when branch or semester changes (ignoring theme toggles).
final currentSyllabusProvider = FutureProvider<BranchSyllabus>((ref) async {
  final selection = ref.watch(
    appPreferencesProvider.select(
      (prefs) => (branch: prefs.selectedBranch, semester: prefs.selectedSemester),
    ),
  );
  final repository = ref.watch(syllabusRepositoryProvider);
  return repository.loadSyllabus(
    branch: selection.branch,
    semester: selection.semester,
  );
});

/// Persists completed syllabus topic IDs locally via SharedPreferences.
class CompletedTopicIdsNotifier extends Notifier<Set<String>> {
  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  @override
  Set<String> build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final stored = prefs.getStringList(AppConstants.prefCompletedTopicIdsKey) ??
        const <String>[];
    return Set<String>.unmodifiable(stored);
  }

  /// Toggles completion state for [topicId] and persists immediately offline.
  Future<void> toggleTopic(String topicId) async {
    final previous = state;
    final updated = Set<String>.from(previous);
    if (!updated.remove(topicId)) {
      updated.add(topicId);
    }
    await _commit(updated, rollback: previous);
  }

  /// Marks every topic in [topicIds] as completed or incomplete in one write.
  Future<void> setTopicsCompleted(
    Iterable<String> topicIds, {
    required bool completed,
  }) async {
    final previous = state;
    final updated = Set<String>.from(previous);
    if (completed) {
      updated.addAll(topicIds);
    } else {
      updated.removeAll(topicIds);
    }
    if (setEquals(updated, previous)) return;
    await _commit(updated, rollback: previous);
  }

  Future<void> _commit(
    Set<String> updated, {
    required Set<String> rollback,
  }) async {
    state = Set<String>.unmodifiable(updated);
    final sortedIds = updated.toList()..sort();
    try {
      await _prefs.setStringList(
        AppConstants.prefCompletedTopicIdsKey,
        sortedIds,
      );
    } catch (_) {
      state = rollback;
      rethrow;
    }
  }
}

/// Global provider holding all locally completed topic IDs.
final completedTopicIdsProvider =
    NotifierProvider<CompletedTopicIdsNotifier, Set<String>>(
  CompletedTopicIdsNotifier.new,
);

/// Computes live progress for a single [SubjectModel].
final subjectProgressProvider =
    Provider.family<SyllabusProgress, SubjectModel>((ref, subject) {
  final completedIds = ref.watch(completedTopicIdsProvider);
  final total = subject.totalTopics;
  var completed = 0;
  for (final topicId in subject.allTopicIds) {
    if (completedIds.contains(topicId)) {
      completed++;
    }
  }
  return SyllabusProgress(completed: completed, total: total);
});

/// Computes live progress for a single [UnitModel].
final unitProgressProvider =
    Provider.family<SyllabusProgress, UnitModel>((ref, unit) {
  final completedIds = ref.watch(completedTopicIdsProvider);
  var completed = 0;
  for (final topic in unit.topics) {
    if (completedIds.contains(topic.id)) {
      completed++;
    }
  }
  return SyllabusProgress(completed: completed, total: unit.totalTopics);
});

/// Computes live overall semester completion percentage across all subjects.
final overallSyllabusProgressProvider = Provider<SyllabusProgress>((ref) {
  final syllabus = ref.watch(currentSyllabusProvider).value;
  if (syllabus == null) return SyllabusProgress.zero;

  final completedIds = ref.watch(completedTopicIdsProvider);
  var completed = 0;
  var total = 0;
  for (final subject in syllabus.subjects) {
    for (final topicId in subject.allTopicIds) {
      total++;
      if (completedIds.contains(topicId)) {
        completed++;
      }
    }
  }
  return SyllabusProgress(completed: completed, total: total);
});
