import 'package:flutter/foundation.dart';

/// Immutable attendance record for a single diploma subject.
@immutable
class AttendanceSubject {
  const AttendanceSubject({
    required this.id,
    required this.subjectName,
    this.subjectCode = '',
    this.presentCount = 0,
    this.totalClasses = 0,
    this.history = const <String>[],
  });

  factory AttendanceSubject.fromJson(Map<String, dynamic> json) {
    final rawHistory = json['history'] as List<dynamic>? ?? const <dynamic>[];
    final present = (json['presentCount'] as num?)?.toInt() ?? 0;
    final total = (json['totalClasses'] as num?)?.toInt() ?? 0;
    final safePresent = present < 0 ? 0 : present;
    final safeTotal = total < safePresent ? safePresent : total;

    return AttendanceSubject(
      id: (json['id'] as String?) ?? '',
      subjectName: (json['subjectName'] as String?) ?? '',
      subjectCode: (json['subjectCode'] as String?) ?? '',
      presentCount: safePresent,
      totalClasses: safeTotal,
      history: List<String>.unmodifiable(
        rawHistory.whereType<String>().where((e) => e == 'P' || e == 'A'),
      ),
    );
  }

  final String id;
  final String subjectCode;
  final String subjectName;
  final int presentCount;
  final int totalClasses;

  /// Chronological log of recent `'P'` / `'A'` taps enabling safe Undo across restarts.
  final List<String> history;

  int get absentCount =>
      (totalClasses - presentCount).clamp(0, totalClasses);

  double get ratio =>
      totalClasses <= 0 ? 0.0 : (presentCount / totalClasses).clamp(0.0, 1.0);

  double get percentage => ratio * 100.0;

  bool meetsTarget(int targetPercent) =>
      totalClasses == 0 || percentage >= targetPercent;

  bool get canUndo => history.isNotEmpty;

  /// Maximum consecutive future classes that can be missed while staying >= [targetPercent].
  int safeToSkip(int targetPercent) {
    if (totalClasses <= 0 || targetPercent <= 0) return 0;
    if (percentage < targetPercent) return 0;
    final t = targetPercent / 100.0;
    if (t >= 1.0) return 0;
    final value = ((presentCount / t) - totalClasses).floor();
    return value < 0 ? 0 : value;
  }

  /// Minimum consecutive future classes to attend to reach >= [targetPercent].
  int neededToReach(int targetPercent) {
    if (totalClasses <= 0 || percentage >= targetPercent) return 0;
    final t = targetPercent.clamp(1, 99) / 100.0;
    final raw = ((t * totalClasses) - presentCount) / (1.0 - t);
    final value = raw.ceil();
    return value < 0 ? 0 : value;
  }

  String statusMessage(int targetPercent) {
    if (totalClasses <= 0) {
      return 'No classes logged yet. Tap + Present or + Absent to start.';
    }
    if (percentage >= targetPercent) {
      final skip = safeToSkip(targetPercent);
      if (skip == 0) {
        return 'Safe, right on $targetPercent%. Do not miss the next class.';
      }
      final label = skip == 1 ? 'class' : 'classes';
      return 'Safe! You can skip $skip more $label.';
    }
    final need = neededToReach(targetPercent);
    final label = need == 1 ? 'class' : 'classes';
    return 'Attend next $need consecutive $label to reach $targetPercent%.';
  }

  AttendanceSubject copyWith({
    String? id,
    String? subjectCode,
    String? subjectName,
    int? presentCount,
    int? totalClasses,
    List<String>? history,
  }) {
    return AttendanceSubject(
      id: id ?? this.id,
      subjectCode: subjectCode ?? this.subjectCode,
      subjectName: subjectName ?? this.subjectName,
      presentCount: presentCount ?? this.presentCount,
      totalClasses: totalClasses ?? this.totalClasses,
      history: history ?? this.history,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'subjectCode': subjectCode,
      'subjectName': subjectName,
      'presentCount': presentCount,
      'totalClasses': totalClasses,
      'history': history,
    };
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AttendanceSubject &&
        other.id == id &&
        other.subjectCode == subjectCode &&
        other.subjectName == subjectName &&
        other.presentCount == presentCount &&
        other.totalClasses == totalClasses &&
        listEquals(other.history, history);
  }

  @override
  int get hashCode => Object.hash(
        id,
        subjectCode,
        subjectName,
        presentCount,
        totalClasses,
        Object.hashAll(history),
      );
}
