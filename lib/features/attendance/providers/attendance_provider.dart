import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/providers/app_preferences_provider.dart';
import '../../syllabus/models/syllabus_models.dart';
import '../models/attendance_model.dart';

/// Immutable offline state for the Attendance Tracker.
@immutable
class AttendanceState {
  const AttendanceState({
    required this.subjects,
    required this.targetPercent,
  });

  static const int defaultTargetPercent = 75;

  final List<AttendanceSubject> subjects;
  final int targetPercent;

  int get totalPresent =>
      subjects.fold<int>(0, (sum, s) => sum + s.presentCount);

  int get totalClasses =>
      subjects.fold<int>(0, (sum, s) => sum + s.totalClasses);

  double get overallRatio =>
      totalClasses <= 0 ? 0.0 : (totalPresent / totalClasses).clamp(0.0, 1.0);

  double get overallPercentage => overallRatio * 100.0;

  bool get hasLoggedClasses => totalClasses > 0;

  String get homeSubtitle {
    if (!hasLoggedClasses) return '75% criteria';
    return '${overallPercentage.round()}% attendance';
  }

  AttendanceState copyWith({
    List<AttendanceSubject>? subjects,
    int? targetPercent,
  }) {
    return AttendanceState(
      subjects: subjects ?? this.subjects,
      targetPercent: targetPercent ?? this.targetPercent,
    );
  }
}

/// Persists subject attendance logs and target percentage inside SharedPreferences.
class AttendanceNotifier extends Notifier<AttendanceState> {
  static const int _maxHistoryLength = 60;

  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  @override
  AttendanceState build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final raw = prefs.getString(AppConstants.prefAttendanceKey);
    if (raw == null || raw.trim().isEmpty) {
      return const AttendanceState(
        subjects: <AttendanceSubject>[],
        targetPercent: AttendanceState.defaultTargetPercent,
      );
    }

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return const AttendanceState(
          subjects: <AttendanceSubject>[],
          targetPercent: AttendanceState.defaultTargetPercent,
        );
      }
      final target = ((decoded['targetPercent'] as num?)?.toInt() ??
              AttendanceState.defaultTargetPercent)
          .clamp(50, 99);
      final rawSubjects =
          decoded['subjects'] as List<dynamic>? ?? const <dynamic>[];
      final subjects = rawSubjects
          .whereType<Map<String, dynamic>>()
          .map(AttendanceSubject.fromJson)
          .where((s) => s.id.isNotEmpty && s.subjectName.isNotEmpty)
          .toList(growable: false);

      return AttendanceState(
        subjects: List<AttendanceSubject>.unmodifiable(subjects),
        targetPercent: target,
      );
    } catch (_) {
      return const AttendanceState(
        subjects: <AttendanceSubject>[],
        targetPercent: AttendanceState.defaultTargetPercent,
      );
    }
  }

  Future<void> setTargetPercent(int percent) async {
    final clamped = percent.clamp(50, 99);
    if (clamped == state.targetPercent) return;
    final next = state.copyWith(targetPercent: clamped);
    await _save(next);
  }

  Future<void> addSubject({
    required String name,
    String code = '',
    int initialPresent = 0,
    int initialTotal = 0,
  }) async {
    final safePresent = initialPresent < 0 ? 0 : initialPresent;
    final safeTotal = initialTotal < safePresent ? safePresent : initialTotal;
    final newSubject = AttendanceSubject(
      id: 'att_${DateTime.now().microsecondsSinceEpoch}',
      subjectName: name.trim(),
      subjectCode: code.trim(),
      presentCount: safePresent,
      totalClasses: safeTotal,
    );
    await _save(
      state.copyWith(
        subjects: List<AttendanceSubject>.unmodifiable(
          <AttendanceSubject>[...state.subjects, newSubject],
        ),
      ),
    );
  }

  Future<void> updateSubject({
    required String id,
    required String name,
    required String code,
    required int presentCount,
    required int totalClasses,
  }) async {
    final safePresent = presentCount < 0 ? 0 : presentCount;
    final safeTotal = totalClasses < safePresent ? safePresent : totalClasses;
    final updated = state.subjects.map((subject) {
      if (subject.id != id) return subject;
      return subject.copyWith(
        subjectName: name.trim(),
        subjectCode: code.trim(),
        presentCount: safePresent,
        totalClasses: safeTotal,
      );
    }).toList(growable: false);
    await _save(state.copyWith(subjects: List<AttendanceSubject>.unmodifiable(updated)));
  }

  Future<void> deleteSubject(String id) async {
    final updated = state.subjects
        .where((subject) => subject.id != id)
        .toList(growable: false);
    await _save(state.copyWith(subjects: List<AttendanceSubject>.unmodifiable(updated)));
  }

  Future<void> markPresent(String id) async {
    final updated = state.subjects.map((subject) {
      if (subject.id != id) return subject;
      final nextHistory = _appendHistory(subject.history, 'P');
      return subject.copyWith(
        presentCount: subject.presentCount + 1,
        totalClasses: subject.totalClasses + 1,
        history: nextHistory,
      );
    }).toList(growable: false);
    await _save(state.copyWith(subjects: List<AttendanceSubject>.unmodifiable(updated)));
  }

  Future<void> markAbsent(String id) async {
    final updated = state.subjects.map((subject) {
      if (subject.id != id) return subject;
      final nextHistory = _appendHistory(subject.history, 'A');
      return subject.copyWith(
        totalClasses: subject.totalClasses + 1,
        history: nextHistory,
      );
    }).toList(growable: false);
    await _save(state.copyWith(subjects: List<AttendanceSubject>.unmodifiable(updated)));
  }

  Future<void> undoLast(String id) async {
    final updated = state.subjects.map((subject) {
      if (subject.id != id || subject.history.isEmpty) return subject;
      final last = subject.history.last;
      final nextHistory = List<String>.unmodifiable(
        subject.history.sublist(0, subject.history.length - 1),
      );
      final nextPresent = last == 'P'
          ? (subject.presentCount - 1).clamp(0, subject.presentCount)
          : subject.presentCount;
      final nextTotal = (subject.totalClasses - 1).clamp(nextPresent, subject.totalClasses);
      return subject.copyWith(
        presentCount: nextPresent,
        totalClasses: nextTotal,
        history: nextHistory,
      );
    }).toList(growable: false);
    await _save(state.copyWith(subjects: List<AttendanceSubject>.unmodifiable(updated)));
  }

  /// Imports subjects from the active syllabus without duplicating existing entries.
  Future<int> importFromSyllabus(List<SubjectModel> syllabusSubjects) async {
    final existingCodes = state.subjects
        .map((s) => s.subjectCode.trim().toLowerCase())
        .where((c) => c.isNotEmpty)
        .toSet();
    final existingNames = state.subjects
        .map((s) => s.subjectName.trim().toLowerCase())
        .toSet();

    final additions = <AttendanceSubject>[];
    final baseTs = DateTime.now().microsecondsSinceEpoch;
    var counter = 0;

    for (final subject in syllabusSubjects) {
      final codeKey = subject.code.trim().toLowerCase();
      final nameKey = subject.name.trim().toLowerCase();
      if ((codeKey.isNotEmpty && existingCodes.contains(codeKey)) ||
          existingNames.contains(nameKey)) {
        continue;
      }
      additions.add(
        AttendanceSubject(
          id: 'att_${baseTs}_${counter++}',
          subjectCode: subject.code.trim(),
          subjectName: subject.name.trim(),
        ),
      );
      if (codeKey.isNotEmpty) existingCodes.add(codeKey);
      existingNames.add(nameKey);
    }

    if (additions.isEmpty) return 0;

    await _save(
      state.copyWith(
        subjects: List<AttendanceSubject>.unmodifiable(
          <AttendanceSubject>[...state.subjects, ...additions],
        ),
      ),
    );
    return additions.length;
  }

  List<String> _appendHistory(List<String> current, String action) {
    final next = <String>[...current, action];
    if (next.length > _maxHistoryLength) {
      return List<String>.unmodifiable(
        next.sublist(next.length - _maxHistoryLength),
      );
    }
    return List<String>.unmodifiable(next);
  }

  Future<void> _save(AttendanceState next) async {
    final previous = state;
    state = next;
    try {
      final encoded = jsonEncode(<String, dynamic>{
        'targetPercent': next.targetPercent,
        'subjects': next.subjects.map((s) => s.toJson()).toList(),
      });
      await _prefs.setString(AppConstants.prefAttendanceKey, encoded);
    } catch (_) {
      state = previous;
      rethrow;
    }
  }
}

/// Global Riverpod provider exposing [AttendanceState].
final attendanceProvider =
    NotifierProvider<AttendanceNotifier, AttendanceState>(
  AttendanceNotifier.new,
);
