import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/providers/app_preferences_provider.dart';
import '../data/exam_prep_repository.dart';
import '../models/exam_prep_model.dart';

/// Immutable completion progress snapshot for an exam track or overall prep.
@immutable
class ExamPrepProgress {
  const ExamPrepProgress({
    required this.completed,
    required this.total,
  });

  static const ExamPrepProgress zero = ExamPrepProgress(completed: 0, total: 0);

  final int completed;
  final int total;

  double get ratio => total <= 0 ? 0.0 : (completed / total).clamp(0.0, 1.0);

  int get percent => (ratio * 100).round();

  String get doneLabel => '$percent% done';

  String get fractionLabel => '$completed/$total topics';

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ExamPrepProgress &&
        other.completed == completed &&
        other.total == total;
  }

  @override
  int get hashCode => Object.hash(completed, total);
}

/// Shared [ExamPrepRepository] provider.
final examPrepRepositoryProvider = Provider<ExamPrepRepository>((ref) {
  return const ExamPrepRepository();
});

/// Exposes all 3 exam prep tracks (`SSC JE`, `RRB JE`, `BCECE LE`).
final examTracksProvider = Provider<List<ExamTrack>>((ref) {
  return ref.watch(examPrepRepositoryProvider).getTracks();
});

/// Persists completed topic IDs per exam track in SharedPreferences as JSON.
class ExamPrepCompletedNotifier extends Notifier<Map<String, Set<String>>> {
  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  @override
  Map<String, Set<String>> build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final raw = prefs.getString(AppConstants.prefExamPrepCompletedKey);
    if (raw == null || raw.trim().isEmpty) {
      return const <String, Set<String>>{};
    }

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return const <String, Set<String>>{};
      }

      final result = <String, Set<String>>{};
      for (final entry in decoded.entries) {
        final value = entry.value;
        if (value is! List<dynamic>) continue;
        result[entry.key] = Set<String>.unmodifiable(
          value.whereType<String>(),
        );
      }
      return Map<String, Set<String>>.unmodifiable(result);
    } catch (_) {
      return const <String, Set<String>>{};
    }
  }

  /// Toggles completion for [topicId] inside [trackId] and saves offline.
  Future<void> toggleTopic({
    required String trackId,
    required String topicId,
  }) async {
    final previous = state;
    final nextMap = <String, Set<String>>{
      for (final entry in previous.entries) entry.key: Set<String>.from(entry.value),
    };
    final trackSet = nextMap.putIfAbsent(trackId, () => <String>{});
    if (!trackSet.remove(topicId)) {
      trackSet.add(topicId);
    }

    final immutableNext = Map<String, Set<String>>.unmodifiable(
      nextMap.map(
        (key, value) => MapEntry<String, Set<String>>(
          key,
          Set<String>.unmodifiable(value),
        ),
      ),
    );
    state = immutableNext;

    try {
      final encoded = jsonEncode(
        immutableNext.map(
          (key, value) => MapEntry<String, List<String>>(
            key,
            value.toList()..sort(),
          ),
        ),
      );
      await _prefs.setString(AppConstants.prefExamPrepCompletedKey, encoded);
    } catch (_) {
      state = previous;
      rethrow;
    }
  }
}

/// Global provider holding completed exam topic IDs grouped by track ID.
final examPrepCompletedProvider =
    NotifierProvider<ExamPrepCompletedNotifier, Map<String, Set<String>>>(
  ExamPrepCompletedNotifier.new,
);

/// Computes live progress for a single [ExamTrack].
final examTrackProgressProvider =
    Provider.family<ExamPrepProgress, ExamTrack>((ref, track) {
  final allCompleted = ref.watch(examPrepCompletedProvider);
  final trackSet = allCompleted[track.id] ?? const <String>{};
  var done = 0;
  var total = 0;
  for (final id in track.allTopicIds) {
    total++;
    if (trackSet.contains(id)) {
      done++;
    }
  }
  return ExamPrepProgress(completed: done, total: total);
});

/// Computes combined progress across SSC JE, RRB JE, and BCECE LE.
final overallExamPrepProgressProvider = Provider<ExamPrepProgress>((ref) {
  final tracks = ref.watch(examTracksProvider);
  final allCompleted = ref.watch(examPrepCompletedProvider);
  var done = 0;
  var total = 0;
  for (final track in tracks) {
    final trackSet = allCompleted[track.id] ?? const <String>{};
    for (final id in track.allTopicIds) {
      total++;
      if (trackSet.contains(id)) {
        done++;
      }
    }
  }
  return ExamPrepProgress(completed: done, total: total);
});
