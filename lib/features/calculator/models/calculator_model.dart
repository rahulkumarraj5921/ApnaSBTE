import 'package:flutter/foundation.dart';

/// Standard 10-point diploma grade entry.
@immutable
class GradeOption {
  const GradeOption(this.label, this.point);

  final String label;
  final int point;
}

/// 10-point SBTE Bihar grading scale (`O=10` down to `F=0`).
const List<GradeOption> kGradeScale = <GradeOption>[
  GradeOption('O', 10),
  GradeOption('A+', 9),
  GradeOption('A', 8),
  GradeOption('B+', 7),
  GradeOption('B', 6),
  GradeOption('C', 5),
  GradeOption('P', 4),
  GradeOption('F', 0),
];

/// Converts percentage marks (`0..100`) to a 10-point grade value.
GradeOption gradeFromMarks(double marks) {
  final safe = marks.clamp(0.0, 100.0);
  if (safe >= 90) return kGradeScale[0]; // O = 10
  if (safe >= 80) return kGradeScale[1]; // A+ = 9
  if (safe >= 70) return kGradeScale[2]; // A = 8
  if (safe >= 60) return kGradeScale[3]; // B+ = 7
  if (safe >= 50) return kGradeScale[4]; // B = 6
  if (safe >= 40) return kGradeScale[5]; // C = 5
  if (safe >= 35) return kGradeScale[6]; // P = 4
  return kGradeScale[7]; // F = 0
}

/// Formula options for converting SGPA/CGPA to approximate percentage.
enum PercentageFormula {
  minusHalf('(GPA − 0.5) × 10'),
  multiply95('GPA × 9.5');

  const PercentageFormula(this.label);
  final String label;

  double compute(double gpa) {
    final safeGpa = gpa.clamp(0.0, 10.0);
    final raw = switch (this) {
      PercentageFormula.minusHalf => (safeGpa - 0.5) * 10.0,
      PercentageFormula.multiply95 => safeGpa * 9.5,
    };
    return raw.clamp(0.0, 100.0);
  }
}

/// Persisted SGPA / CGPA / Percentage calculation history record.
@immutable
class CalculationHistoryItem {
  const CalculationHistoryItem({
    required this.id,
    required this.kind,
    required this.title,
    required this.resultLabel,
    required this.detail,
    required this.savedAtIso,
  });

  factory CalculationHistoryItem.fromJson(Map<String, dynamic> json) {
    return CalculationHistoryItem(
      id: (json['id'] as String?) ?? '',
      kind: (json['kind'] as String?) ?? 'SGPA',
      title: (json['title'] as String?) ?? '',
      resultLabel: (json['resultLabel'] as String?) ?? '',
      detail: (json['detail'] as String?) ?? '',
      savedAtIso: (json['savedAtIso'] as String?) ?? '',
    );
  }

  final String id;
  final String kind;
  final String title;
  final String resultLabel;
  final String detail;
  final String savedAtIso;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'kind': kind,
      'title': title,
      'resultLabel': resultLabel,
      'detail': detail,
      'savedAtIso': savedAtIso,
    };
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CalculationHistoryItem &&
        other.id == id &&
        other.kind == kind &&
        other.title == title &&
        other.resultLabel == resultLabel &&
        other.detail == detail &&
        other.savedAtIso == savedAtIso;
  }

  @override
  int get hashCode =>
      Object.hash(id, kind, title, resultLabel, detail, savedAtIso);
}
