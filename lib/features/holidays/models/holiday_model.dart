import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

/// Filter categories for the Holidays Calendar.
const List<String> kHolidayCategories = <String>[
  'All',
  'Public',
  'Academic',
  'Festival',
];

const List<String> _kFullMonths = <String>[
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

const List<String> _kShortMonthsUpper = <String>[
  'JAN',
  'FEB',
  'MAR',
  'APR',
  'MAY',
  'JUN',
  'JUL',
  'AUG',
  'SEP',
  'OCT',
  'NOV',
  'DEC',
];

/// Immutable Bihar / academic holiday entry.
@immutable
class HolidayItem {
  const HolidayItem({
    required this.id,
    required this.title,
    required this.date,
    required this.category,
    this.description = '',
  });

  factory HolidayItem.fromJson(Map<String, dynamic> json) {
    return HolidayItem(
      id: (json['id'] as String?) ?? '',
      title: (json['title'] as String?) ?? '',
      date: _parseDate(json['date']),
      category: (json['category'] as String?) ?? 'Public',
      description: (json['description'] as String?) ?? '',
    );
  }

  factory HolidayItem.fromFirestore(
    String docId,
    Map<String, dynamic> data,
  ) {
    return HolidayItem(
      id: docId,
      title: (data['title'] as String?) ?? 'Holiday',
      date: _parseDate(data['date']),
      category: (data['category'] as String?) ?? 'Public',
      description: (data['description'] as String?) ?? '',
    );
  }

  final String id;
  final String title;
  final DateTime date;
  final String category;
  final String description;

  String get dayText => date.day.toString().padLeft(2, '0');

  String get shortMonthUpper => _kShortMonthsUpper[date.month - 1];

  String get monthYearLabel => '${_kFullMonths[date.month - 1]} ${date.year}';

  String get formattedDate => '$dayText ${shortMonthUpper[0]}${shortMonthUpper.substring(1).toLowerCase()} ${date.year}';

  int daysUntil(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(date.year, date.month, date.day);
    return target.difference(today).inDays;
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'title': title,
      'date': date.toIso8601String(),
      'category': category,
      'description': description,
    };
  }

  static DateTime _parseDate(Object? raw) {
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    if (raw is int) return DateTime.fromMillisecondsSinceEpoch(raw);
    if (raw is String) {
      final parsed = DateTime.tryParse(raw);
      if (parsed != null) return parsed;
    }
    return DateTime(2027, 1, 1);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is HolidayItem &&
        other.id == id &&
        other.title == title &&
        other.date == date &&
        other.category == category &&
        other.description == description;
  }

  @override
  int get hashCode => Object.hash(id, title, date, category, description);
}
