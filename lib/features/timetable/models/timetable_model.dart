import 'package:flutter/foundation.dart';

/// Whether a timetable slot is a Theory lecture or Practical/Lab session.
enum ClassType {
  theory('Theory'),
  practical('Practical');

  const ClassType(this.label);
  final String label;

  static ClassType fromRaw(String? raw) {
    return raw == 'practical' ? ClassType.practical : ClassType.theory;
  }
}

/// Immutable weekly class schedule entry stored offline as JSON.
@immutable
class TimetableSlot {
  const TimetableSlot({
    required this.id,
    required this.dayOfWeek,
    required this.subjectName,
    required this.startMinutes,
    required this.endMinutes,
    this.room = '',
    this.faculty = '',
    this.type = ClassType.theory,
    this.reminderEnabled = false,
  });

  factory TimetableSlot.fromJson(Map<String, dynamic> json) {
    final start = ((json['startMinutes'] as num?)?.toInt() ?? 540).clamp(0, 1439);
    final rawEnd = ((json['endMinutes'] as num?)?.toInt() ?? (start + 60)).clamp(1, 1439);
    final end = rawEnd <= start ? (start + 30).clamp(1, 1439) : rawEnd;

    return TimetableSlot(
      id: (json['id'] as String?) ?? '',
      dayOfWeek: ((json['dayOfWeek'] as num?)?.toInt() ?? DateTime.monday)
          .clamp(DateTime.monday, DateTime.saturday),
      subjectName: (json['subjectName'] as String?) ?? '',
      startMinutes: start,
      endMinutes: end,
      room: (json['room'] as String?) ?? '',
      faculty: (json['faculty'] as String?) ?? '',
      type: ClassType.fromRaw(json['type'] as String?),
      reminderEnabled: (json['reminderEnabled'] as bool?) ?? false,
    );
  }

  final String id;

  /// `1` (Monday) through `6` (Saturday).
  final int dayOfWeek;
  final String subjectName;

  /// Minutes since midnight (e.g., `570` = `9:30 AM`).
  final int startMinutes;
  final int endMinutes;
  final String room;
  final String faculty;
  final ClassType type;
  final bool reminderEnabled;

  String get startTimeLabel => formatMinutesOfDay(startMinutes);
  String get endTimeLabel => formatMinutesOfDay(endMinutes);
  String get timeRangeLabel => '$startTimeLabel – $endTimeLabel';

  /// Stable positive 31-bit integer ID for local notification scheduling.
  int get notificationId => id.hashCode & 0x7FFFFFFF;

  bool isOngoingAt({required int nowWeekday, required int nowMinutes}) {
    return nowWeekday == dayOfWeek &&
        nowMinutes >= startMinutes &&
        nowMinutes < endMinutes;
  }

  bool isUpcomingAt({required int nowWeekday, required int nowMinutes}) {
    return nowWeekday == dayOfWeek && nowMinutes < startMinutes;
  }

  TimetableSlot copyWith({
    String? id,
    int? dayOfWeek,
    String? subjectName,
    int? startMinutes,
    int? endMinutes,
    String? room,
    String? faculty,
    ClassType? type,
    bool? reminderEnabled,
  }) {
    return TimetableSlot(
      id: id ?? this.id,
      dayOfWeek: dayOfWeek ?? this.dayOfWeek,
      subjectName: subjectName ?? this.subjectName,
      startMinutes: startMinutes ?? this.startMinutes,
      endMinutes: endMinutes ?? this.endMinutes,
      room: room ?? this.room,
      faculty: faculty ?? this.faculty,
      type: type ?? this.type,
      reminderEnabled: reminderEnabled ?? this.reminderEnabled,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'dayOfWeek': dayOfWeek,
      'subjectName': subjectName,
      'startMinutes': startMinutes,
      'endMinutes': endMinutes,
      'room': room,
      'faculty': faculty,
      'type': type.name,
      'reminderEnabled': reminderEnabled,
    };
  }

  static String formatMinutesOfDay(int totalMinutes) {
    final safe = totalMinutes.clamp(0, 1439);
    final hour24 = safe ~/ 60;
    final minute = safe % 60;
    final period = hour24 >= 12 ? 'PM' : 'AM';
    final hour12 = hour24 == 0 ? 12 : (hour24 > 12 ? hour24 - 12 : hour24);
    final minuteText = minute.toString().padLeft(2, '0');
    return '$hour12:$minuteText $period';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is TimetableSlot &&
        other.id == id &&
        other.dayOfWeek == dayOfWeek &&
        other.subjectName == subjectName &&
        other.startMinutes == startMinutes &&
        other.endMinutes == endMinutes &&
        other.room == room &&
        other.faculty == faculty &&
        other.type == type &&
        other.reminderEnabled == reminderEnabled;
  }

  @override
  int get hashCode => Object.hash(
        id,
        dayOfWeek,
        subjectName,
        startMinutes,
        endMinutes,
        room,
        faculty,
        type,
        reminderEnabled,
      );
}
