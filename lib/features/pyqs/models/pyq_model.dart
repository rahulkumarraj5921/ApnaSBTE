import 'package:flutter/foundation.dart';

/// Immutable metadata model for a previous year SBTE Bihar question paper.
@immutable
class PyqPaper {
  const PyqPaper({
    required this.id,
    required this.branch,
    required this.semester,
    required this.subjectCode,
    required this.subjectName,
    required this.year,
    required this.examSession,
    required this.pdfUrl,
    required this.fileSizeLabel,
  });

  factory PyqPaper.fromJson(Map<String, dynamic> json) {
    return PyqPaper(
      id: (json['id'] as String?) ?? '',
      branch: (json['branch'] as String?) ?? '',
      semester: (json['semester'] as num?)?.toInt() ?? 1,
      subjectCode: (json['subjectCode'] as String?) ?? '',
      subjectName: (json['subjectName'] as String?) ?? '',
      year: (json['year'] as num?)?.toInt() ?? 2024,
      examSession: (json['examSession'] as String?) ?? '',
      pdfUrl: (json['pdfUrl'] as String?) ?? '',
      fileSizeLabel: (json['fileSizeLabel'] as String?) ?? '',
    );
  }

  final String id;
  final String branch;
  final int semester;
  final String subjectCode;
  final String subjectName;
  final int year;
  final String examSession;
  final String pdfUrl;
  final String fileSizeLabel;

  String get localFileName =>
      '${id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')}.pdf';

  String get yearSessionLabel =>
      examSession.trim().isEmpty ? '$year' : '$examSession $year';

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'branch': branch,
      'semester': semester,
      'subjectCode': subjectCode,
      'subjectName': subjectName,
      'year': year,
      'examSession': examSession,
      'pdfUrl': pdfUrl,
      'fileSizeLabel': fileSizeLabel,
    };
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is PyqPaper &&
        other.id == id &&
        other.branch == branch &&
        other.semester == semester &&
        other.subjectCode == subjectCode &&
        other.subjectName == subjectName &&
        other.year == year &&
        other.examSession == examSession &&
        other.pdfUrl == pdfUrl &&
        other.fileSizeLabel == fileSizeLabel;
  }

  @override
  int get hashCode => Object.hash(
        id,
        branch,
        semester,
        subjectCode,
        subjectName,
        year,
        examSession,
        pdfUrl,
        fileSizeLabel,
      );
}
