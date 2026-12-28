import 'package:flutter/foundation.dart';

/// Immutable syllabus topic item with a globally unique stable [id].
@immutable
class TopicModel {
  const TopicModel({
    required this.id,
    required this.title,
    this.summary,
  });

  factory TopicModel.fromJson(Map<String, dynamic> json) {
    final rawSummary = json['summary'];
    return TopicModel(
      id: (json['id'] as String?) ?? '',
      title: (json['title'] as String?) ?? '',
      summary: rawSummary is String && rawSummary.trim().isNotEmpty
          ? rawSummary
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
    return other is TopicModel &&
        other.id == id &&
        other.title == title &&
        other.summary == summary;
  }

  @override
  int get hashCode => Object.hash(id, title, summary);
}

/// Immutable syllabus unit containing ordered [topics].
@immutable
class UnitModel {
  const UnitModel({
    required this.unitNumber,
    required this.title,
    required this.topics,
  });

  factory UnitModel.fromJson(Map<String, dynamic> json) {
    final rawTopics = json['topics'] as List<dynamic>? ?? const <dynamic>[];
    return UnitModel(
      unitNumber: (json['unit_number'] as num?)?.toInt() ?? 1,
      title: (json['title'] as String?) ?? '',
      topics: List<TopicModel>.unmodifiable(
        rawTopics
            .whereType<Map<String, dynamic>>()
            .map(TopicModel.fromJson),
      ),
    );
  }

  final int unitNumber;
  final String title;
  final List<TopicModel> topics;

  int get totalTopics => topics.length;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'unit_number': unitNumber,
      'title': title,
      'topics': topics.map((topic) => topic.toJson()).toList(),
    };
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is UnitModel &&
        other.unitNumber == unitNumber &&
        other.title == title &&
        listEquals(other.topics, topics);
  }

  @override
  int get hashCode => Object.hash(
        unitNumber,
        title,
        Object.hashAll(topics),
      );
}

/// Immutable subject entry within a branch-semester syllabus.
@immutable
class SubjectModel {
  const SubjectModel({
    required this.id,
    required this.code,
    required this.name,
    required this.credits,
    required this.units,
  });

  factory SubjectModel.fromJson(Map<String, dynamic> json) {
    final rawUnits = json['units'] as List<dynamic>? ?? const <dynamic>[];
    return SubjectModel(
      id: (json['id'] as String?) ?? '',
      code: (json['code'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      credits: (json['credits'] as num?)?.toDouble() ?? 0.0,
      units: List<UnitModel>.unmodifiable(
        rawUnits
            .whereType<Map<String, dynamic>>()
            .map(UnitModel.fromJson),
      ),
    );
  }

  final String id;
  final String code;
  final String name;
  final double credits;
  final List<UnitModel> units;

  int get totalUnits => units.length;

  int get totalTopics =>
      units.fold<int>(0, (sum, unit) => sum + unit.totalTopics);

  String get creditsLabel {
    final value = credits % 1 == 0
        ? credits.toInt().toString()
        : credits.toStringAsFixed(1);
    return credits == 1 ? '$value Credit' : '$value Credits';
  }

  Iterable<String> get allTopicIds sync* {
    for (final unit in units) {
      for (final topic in unit.topics) {
        yield topic.id;
      }
    }
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'code': code,
      'name': name,
      'credits': credits,
      'units': units.map((unit) => unit.toJson()).toList(),
    };
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SubjectModel &&
        other.id == id &&
        other.code == code &&
        other.name == name &&
        other.credits == credits &&
        listEquals(other.units, units);
  }

  @override
  int get hashCode => Object.hash(
        id,
        code,
        name,
        credits,
        Object.hashAll(units),
      );
}

/// Complete syllabus bundle for a specific SBTE Bihar diploma branch & semester.
@immutable
class BranchSyllabus {
  const BranchSyllabus({
    required this.branch,
    required this.semester,
    required this.version,
    required this.subjects,
    this.source = 'bundled',
  });

  factory BranchSyllabus.fromJson(Map<String, dynamic> json) {
    final rawSubjects = json['subjects'] as List<dynamic>? ?? const <dynamic>[];
    return BranchSyllabus(
      branch: (json['branch'] as String?) ?? '',
      semester: (json['semester'] as num?)?.toInt() ?? 1,
      version: (json['version'] as String?) ?? '1.0',
      source: (json['source'] as String?) ?? 'bundled',
      subjects: List<SubjectModel>.unmodifiable(
        rawSubjects
            .whereType<Map<String, dynamic>>()
            .map(SubjectModel.fromJson),
      ),
    );
  }

  final String branch;
  final int semester;
  final String version;
  final String source;
  final List<SubjectModel> subjects;

  int get totalTopics =>
      subjects.fold<int>(0, (sum, subject) => sum + subject.totalTopics);

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'branch': branch,
      'semester': semester,
      'version': version,
      'source': source,
      'subjects': subjects.map((subject) => subject.toJson()).toList(),
    };
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is BranchSyllabus &&
        other.branch == branch &&
        other.semester == semester &&
        other.version == version &&
        other.source == source &&
        listEquals(other.subjects, subjects);
  }

  @override
  int get hashCode => Object.hash(
        branch,
        semester,
        version,
        source,
        Object.hashAll(subjects),
      );
}
