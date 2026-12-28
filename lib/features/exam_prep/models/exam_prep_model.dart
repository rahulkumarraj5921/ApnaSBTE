import 'package:flutter/foundation.dart';

import '../../pyqs/models/pyq_model.dart';

/// Immutable topic entry inside an exam preparation syllabus section.
@immutable
class ExamTopic {
  const ExamTopic({
    required this.id,
    required this.title,
    this.summary,
  });

  factory ExamTopic.fromJson(Map<String, dynamic> json) {
    final rawSummary = json['summary'] as String?;
    return ExamTopic(
      id: (json['id'] as String?) ?? '',
      title: (json['title'] as String?) ?? '',
      summary: (rawSummary != null && rawSummary.trim().isNotEmpty)
          ? rawSummary.trim()
          : null,
    );
  }

  final String id;
  final String title;
  final String? summary;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'title': title,
      if (summary != null) 'summary': summary,
    };
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ExamTopic &&
        other.id == id &&
        other.title == title &&
        other.summary == summary;
  }

  @override
  int get hashCode => Object.hash(id, title, summary);
}

/// Subject/unit accordion group inside an [ExamTrack].
@immutable
class ExamSection {
  const ExamSection({
    required this.id,
    required this.title,
    required this.topics,
    this.branchTag,
  });

  factory ExamSection.fromJson(Map<String, dynamic> json) {
    final rawTopics = json['topics'] as List<dynamic>? ?? const <dynamic>[];
    final rawTag = json['branchTag'] as String?;
    return ExamSection(
      id: (json['id'] as String?) ?? '',
      title: (json['title'] as String?) ?? '',
      branchTag:
          (rawTag != null && rawTag.trim().isNotEmpty) ? rawTag.trim() : null,
      topics: List<ExamTopic>.unmodifiable(
        rawTopics
            .whereType<Map<String, dynamic>>()
            .map(ExamTopic.fromJson),
      ),
    );
  }

  final String id;
  final String title;
  final String? branchTag;
  final List<ExamTopic> topics;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'title': title,
      if (branchTag != null) 'branchTag': branchTag,
      'topics': topics.map((t) => t.toJson()).toList(),
    };
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ExamSection &&
        other.id == id &&
        other.title == title &&
        other.branchTag == branchTag &&
        listEquals(other.topics, topics);
  }

  @override
  int get hashCode => Object.hash(id, title, branchTag, Object.hashAll(topics));
}

/// Marks, questions, duration, and weightage breakdown for an exam stage section.
@immutable
class ExamPatternSection {
  const ExamPatternSection({
    required this.stage,
    required this.subject,
    required this.questions,
    required this.marks,
    required this.durationLabel,
    required this.weightagePercent,
  });

  factory ExamPatternSection.fromJson(Map<String, dynamic> json) {
    return ExamPatternSection(
      stage: (json['stage'] as String?) ?? '',
      subject: (json['subject'] as String?) ?? '',
      questions: (json['questions'] as num?)?.toInt() ?? 0,
      marks: (json['marks'] as num?)?.toInt() ?? 0,
      durationLabel: (json['durationLabel'] as String?) ?? '',
      weightagePercent:
          ((json['weightagePercent'] as num?)?.toDouble() ?? 0.0)
              .clamp(0.0, 100.0),
    );
  }

  final String stage;
  final String subject;
  final int questions;
  final int marks;
  final String durationLabel;
  final double weightagePercent;

  double get weightageRatio => (weightagePercent / 100.0).clamp(0.0, 1.0);

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'stage': stage,
      'subject': subject,
      'questions': questions,
      'marks': marks,
      'durationLabel': durationLabel,
      'weightagePercent': weightagePercent,
    };
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ExamPatternSection &&
        other.stage == stage &&
        other.subject == subject &&
        other.questions == questions &&
        other.marks == marks &&
        other.durationLabel == durationLabel &&
        other.weightagePercent == weightagePercent;
  }

  @override
  int get hashCode => Object.hash(
        stage,
        subject,
        questions,
        marks,
        durationLabel,
        weightagePercent,
      );
}

/// Downloadable reference PDF / PYQ linked to an [ExamTrack].
@immutable
class ExamReferencePdf {
  const ExamReferencePdf({
    required this.id,
    required this.title,
    required this.category,
    required this.pdfUrl,
    required this.fileSizeLabel,
    this.year = 2025,
  });

  factory ExamReferencePdf.fromJson(Map<String, dynamic> json) {
    return ExamReferencePdf(
      id: (json['id'] as String?) ?? '',
      title: (json['title'] as String?) ?? '',
      category: (json['category'] as String?) ?? 'Reference',
      pdfUrl: (json['pdfUrl'] as String?) ?? '',
      fileSizeLabel: (json['fileSizeLabel'] as String?) ?? '',
      year: (json['year'] as num?)?.toInt() ?? 2025,
    );
  }

  final String id;
  final String title;
  final String category;
  final String pdfUrl;
  final String fileSizeLabel;
  final int year;

  /// Adapts this exam reference PDF for the shared offline `pyqProvider` & `PdfViewerScreen`.
  PyqPaper toPyqPaper(ExamTrack track) {
    return PyqPaper(
      id: id,
      branch: track.name,
      semester: 6,
      subjectCode: track.shortName,
      subjectName: title,
      year: year,
      examSession: category,
      pdfUrl: pdfUrl,
      fileSizeLabel: fileSizeLabel,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'title': title,
      'category': category,
      'pdfUrl': pdfUrl,
      'fileSizeLabel': fileSizeLabel,
      'year': year,
    };
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ExamReferencePdf &&
        other.id == id &&
        other.title == title &&
        other.category == category &&
        other.pdfUrl == pdfUrl &&
        other.fileSizeLabel == fileSizeLabel &&
        other.year == year;
  }

  @override
  int get hashCode =>
      Object.hash(id, title, category, pdfUrl, fileSizeLabel, year);
}

/// Complete exam preparation track model (`SSC JE`, `RRB JE`, `BCECE LE`).
@immutable
class ExamTrack {
  const ExamTrack({
    required this.id,
    required this.name,
    required this.shortName,
    required this.focusBadge,
    required this.overview,
    required this.officialBoardName,
    required this.officialUrl,
    required this.sections,
    required this.pattern,
    required this.pdfs,
  });

  factory ExamTrack.fromJson(Map<String, dynamic> json) {
    final rawSections = json['sections'] as List<dynamic>? ?? const <dynamic>[];
    final rawPattern = json['pattern'] as List<dynamic>? ?? const <dynamic>[];
    final rawPdfs = json['pdfs'] as List<dynamic>? ?? const <dynamic>[];

    return ExamTrack(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      shortName: (json['shortName'] as String?) ?? '',
      focusBadge: (json['focusBadge'] as String?) ?? '',
      overview: (json['overview'] as String?) ?? '',
      officialBoardName: (json['officialBoardName'] as String?) ?? '',
      officialUrl: (json['officialUrl'] as String?) ?? '',
      sections: List<ExamSection>.unmodifiable(
        rawSections
            .whereType<Map<String, dynamic>>()
            .map(ExamSection.fromJson),
      ),
      pattern: List<ExamPatternSection>.unmodifiable(
        rawPattern
            .whereType<Map<String, dynamic>>()
            .map(ExamPatternSection.fromJson),
      ),
      pdfs: List<ExamReferencePdf>.unmodifiable(
        rawPdfs
            .whereType<Map<String, dynamic>>()
            .map(ExamReferencePdf.fromJson),
      ),
    );
  }

  final String id;
  final String name;
  final String shortName;
  final String focusBadge;
  final String overview;
  final String officialBoardName;
  final String officialUrl;
  final List<ExamSection> sections;
  final List<ExamPatternSection> pattern;
  final List<ExamReferencePdf> pdfs;

  int get totalSections => sections.length;

  int get totalTopics =>
      sections.fold<int>(0, (sum, sec) => sum + sec.topics.length);

  Iterable<String> get allTopicIds sync* {
    for (final section in sections) {
      for (final topic in section.topics) {
        yield topic.id;
      }
    }
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'shortName': shortName,
      'focusBadge': focusBadge,
      'overview': overview,
      'officialBoardName': officialBoardName,
      'officialUrl': officialUrl,
      'sections': sections.map((s) => s.toJson()).toList(),
      'pattern': pattern.map((p) => p.toJson()).toList(),
      'pdfs': pdfs.map((f) => f.toJson()).toList(),
    };
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ExamTrack &&
        other.id == id &&
        other.name == name &&
        other.shortName == shortName &&
        other.focusBadge == focusBadge &&
        other.overview == overview &&
        other.officialBoardName == officialBoardName &&
        other.officialUrl == officialUrl &&
        listEquals(other.sections, sections) &&
        listEquals(other.pattern, pattern) &&
        listEquals(other.pdfs, pdfs);
  }

  @override
  int get hashCode => Object.hash(
        id,
        name,
        shortName,
        focusBadge,
        overview,
        officialBoardName,
        officialUrl,
        Object.hashAll(sections),
        Object.hashAll(pattern),
        Object.hashAll(pdfs),
      );
}
