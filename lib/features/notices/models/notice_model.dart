import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

/// Standard categories displayed as filter chips on the Notice Board.
const List<String> kNoticeCategories = <String>[
  'All',
  'Exam',
  'Result',
  'Registration',
  'Holiday',
  'General',
];

const List<String> _kShortMonths = <String>[
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// Immutable SBTE Bihar notice item supporting Firestore and local JSON caching.
@immutable
class NoticeItem {
  const NoticeItem({
    required this.id,
    required this.title,
    required this.category,
    required this.date,
    required this.summary,
    this.pdfUrl,
    required this.sourceUrl,
    this.isImportant = false,
  });

  factory NoticeItem.fromJson(Map<String, dynamic> json) {
    final rawPdf = json['pdfUrl'] as String?;
    return NoticeItem(
      id: (json['id'] as String?) ?? '',
      title: (json['title'] as String?) ?? '',
      category: (json['category'] as String?) ?? 'General',
      date: _parseDate(json['date'] ?? json['created_at']),
      summary: (json['summary'] as String?) ?? '',
      pdfUrl: (rawPdf != null && rawPdf.trim().isNotEmpty) ? rawPdf.trim() : null,
      sourceUrl: (json['sourceUrl'] as String?) ??
          'https://sbte.bihar.gov.in/official-letters',
      isImportant: (json['isImportant'] as bool?) ?? false,
    );
  }

  factory NoticeItem.fromFirestore(
    String docId,
    Map<String, dynamic> data,
  ) {
    final rawPdf = (data['pdfUrl'] ?? data['pdf_url']) as String?;
    final rawSource = (data['sourceUrl'] ?? data['source_url']) as String?;
    return NoticeItem(
      id: docId,
      title: (data['title'] as String?) ?? 'SBTE Bihar Notice',
      category: (data['category'] as String?) ?? 'General',
      date: _parseDate(data['date'] ?? data['created_at']),
      summary: (data['summary'] as String?) ?? '',
      pdfUrl: (rawPdf != null && rawPdf.trim().isNotEmpty) ? rawPdf.trim() : null,
      sourceUrl: (rawSource != null && rawSource.trim().isNotEmpty)
          ? rawSource.trim()
          : 'https://sbte.bihar.gov.in/official-letters',
      isImportant: (data['isImportant'] ?? data['is_important']) as bool? ?? false,
    );
  }

  final String id;
  final String title;
  final String category;
  final DateTime date;
  final String summary;
  final String? pdfUrl;
  final String sourceUrl;
  final bool isImportant;

  bool get hasPdf => pdfUrl != null && pdfUrl!.trim().isNotEmpty;

  /// Marks notices published within the last 10 days with a `NEW` badge.
  bool get isNew {
    final diff = DateTime.now().difference(date).inDays;
    return diff >= -1 && diff <= 10;
  }

  String get formattedDate {
    final day = date.day.toString().padLeft(2, '0');
    final month = _kShortMonths[date.month - 1];
    return '$day $month ${date.year}';
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'title': title,
      'category': category,
      'date': date.toIso8601String(),
      'summary': summary,
      if (pdfUrl != null) 'pdfUrl': pdfUrl,
      'sourceUrl': sourceUrl,
      'isImportant': isImportant,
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
    return DateTime.now();
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is NoticeItem &&
        other.id == id &&
        other.title == title &&
        other.category == category &&
        other.date == date &&
        other.summary == summary &&
        other.pdfUrl == pdfUrl &&
        other.sourceUrl == sourceUrl &&
        other.isImportant == isImportant;
  }

  @override
  int get hashCode => Object.hash(
        id,
        title,
        category,
        date,
        summary,
        pdfUrl,
        sourceUrl,
        isImportant,
      );
}
