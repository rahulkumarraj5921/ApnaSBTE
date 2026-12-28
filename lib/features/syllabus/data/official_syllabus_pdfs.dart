import 'package:flutter/foundation.dart';

import '../../pyqs/models/pyq_model.dart';

/// Official SBTE Bihar syllabus PDF metadata hosted by Govt. Polytechnic Kaimur.
@immutable
class OfficialSyllabusPdf {
  const OfficialSyllabusPdf({
    required this.branch,
    required this.semester,
    required this.pdfUrl,
    required this.fileSizeLabel,
  });

  final String branch;
  final int semester;
  final String pdfUrl;
  final String fileSizeLabel;

  String get id {
    final slug = branch.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_');
    return 'sbte_official_syl_${slug}_s$semester';
  }

  PyqPaper toPyqPaper() {
    return PyqPaper(
      id: id,
      branch: branch,
      semester: semester,
      subjectCode: 'SYL-S$semester',
      subjectName: '$branch — Sem $semester Syllabus',
      year: 2026,
      examSession: 'Official SBTE',
      pdfUrl: pdfUrl,
      fileSizeLabel: fileSizeLabel,
    );
  }
}

/// Verified official SBTE Bihar curriculum PDFs (https://gpkaimur.ac.in/syllabus.php).
const List<OfficialSyllabusPdf> kOfficialSyllabusPdfs = <OfficialSyllabusPdf>[
  OfficialSyllabusPdf(
    branch: 'Civil Engineering',
    semester: 1,
    pdfUrl: 'https://gpkaimur.ac.in/uploads/syllabus/Syllabus_1767085352.pdf',
    fileSizeLabel: '2.9 MB',
  ),
  OfficialSyllabusPdf(
    branch: 'Civil Engineering',
    semester: 2,
    pdfUrl: 'https://gpkaimur.ac.in/uploads/syllabus/Syllabus_1767085532.pdf',
    fileSizeLabel: '1.9 MB',
  ),
  OfficialSyllabusPdf(
    branch: 'Civil Engineering',
    semester: 3,
    pdfUrl: 'https://gpkaimur.ac.in/uploads/syllabus/Syllabus_1767085941.pdf',
    fileSizeLabel: '1.9 MB',
  ),
  OfficialSyllabusPdf(
    branch: 'Civil Engineering',
    semester: 4,
    pdfUrl: 'https://gpkaimur.ac.in/uploads/syllabus/Syllabus_1767086012.pdf',
    fileSizeLabel: '2.4 MB',
  ),
  OfficialSyllabusPdf(
    branch: 'Civil Engineering',
    semester: 5,
    pdfUrl: 'https://gpkaimur.ac.in/uploads/syllabus/Syllabus_1767086095.pdf',
    fileSizeLabel: '2.7 MB',
  ),
  OfficialSyllabusPdf(
    branch: 'Civil Engineering',
    semester: 6,
    pdfUrl: 'https://gpkaimur.ac.in/uploads/syllabus/Syllabus_1767086117.pdf',
    fileSizeLabel: '3.3 MB',
  ),
  OfficialSyllabusPdf(
    branch: 'Computer Science & Engineering',
    semester: 1,
    pdfUrl: 'https://gpkaimur.ac.in/uploads/syllabus/Syllabus_1767086614.pdf',
    fileSizeLabel: '1.9 MB',
  ),
  OfficialSyllabusPdf(
    branch: 'Computer Science & Engineering',
    semester: 2,
    pdfUrl: 'https://gpkaimur.ac.in/uploads/syllabus/Syllabus_1767086629.pdf',
    fileSizeLabel: '2.4 MB',
  ),
  OfficialSyllabusPdf(
    branch: 'Computer Science & Engineering',
    semester: 3,
    pdfUrl: 'https://gpkaimur.ac.in/uploads/syllabus/Syllabus_1767086650.pdf',
    fileSizeLabel: '2.4 MB',
  ),
  OfficialSyllabusPdf(
    branch: 'Computer Science & Engineering',
    semester: 5,
    pdfUrl: 'https://gpkaimur.ac.in/uploads/syllabus/Syllabus_1767086664.pdf',
    fileSizeLabel: '2.7 MB',
  ),
  OfficialSyllabusPdf(
    branch: 'Computer Science & Engineering',
    semester: 6,
    pdfUrl: 'https://gpkaimur.ac.in/uploads/syllabus/Syllabus_1767086680.pdf',
    fileSizeLabel: '2.6 MB',
  ),
  OfficialSyllabusPdf(
    branch: 'Electrical Engineering',
    semester: 1,
    pdfUrl: 'https://gpkaimur.ac.in/uploads/syllabus/Syllabus_1767086700.pdf',
    fileSizeLabel: '2.0 MB',
  ),
  OfficialSyllabusPdf(
    branch: 'Electrical Engineering',
    semester: 2,
    pdfUrl: 'https://gpkaimur.ac.in/uploads/syllabus/Syllabus_1767086730.pdf',
    fileSizeLabel: '2.2 MB',
  ),
  OfficialSyllabusPdf(
    branch: 'Electrical Engineering',
    semester: 3,
    pdfUrl: 'https://gpkaimur.ac.in/uploads/syllabus/Syllabus_1767086758.pdf',
    fileSizeLabel: '1.9 MB',
  ),
  OfficialSyllabusPdf(
    branch: 'Electrical Engineering',
    semester: 4,
    pdfUrl: 'https://gpkaimur.ac.in/uploads/syllabus/Syllabus_1767086783.pdf',
    fileSizeLabel: '2.5 MB',
  ),
  OfficialSyllabusPdf(
    branch: 'Electrical Engineering',
    semester: 5,
    pdfUrl: 'https://gpkaimur.ac.in/uploads/syllabus/Syllabus_1767086812.pdf',
    fileSizeLabel: '2.9 MB',
  ),
  OfficialSyllabusPdf(
    branch: 'Electrical Engineering',
    semester: 6,
    pdfUrl: 'https://gpkaimur.ac.in/uploads/syllabus/Syllabus_1767086864.pdf',
    fileSizeLabel: '3.2 MB',
  ),
  OfficialSyllabusPdf(
    branch: 'Electronics Engineering',
    semester: 1,
    pdfUrl: 'https://gpkaimur.ac.in/uploads/syllabus/Syllabus_1767087148.pdf',
    fileSizeLabel: '2.6 MB',
  ),
  OfficialSyllabusPdf(
    branch: 'Electronics Engineering',
    semester: 2,
    pdfUrl: 'https://gpkaimur.ac.in/uploads/syllabus/Syllabus_1767087180.pdf',
    fileSizeLabel: '2.3 MB',
  ),
  OfficialSyllabusPdf(
    branch: 'Electronics Engineering',
    semester: 3,
    pdfUrl: 'https://gpkaimur.ac.in/uploads/syllabus/Syllabus_1767087201.pdf',
    fileSizeLabel: '2.5 MB',
  ),
  OfficialSyllabusPdf(
    branch: 'Electronics Engineering',
    semester: 4,
    pdfUrl: 'https://gpkaimur.ac.in/uploads/syllabus/Syllabus_1767088310.pdf',
    fileSizeLabel: '2.5 MB',
  ),
  OfficialSyllabusPdf(
    branch: 'Electronics Engineering',
    semester: 5,
    pdfUrl: 'https://gpkaimur.ac.in/uploads/syllabus/Syllabus_1767088340.pdf',
    fileSizeLabel: '2.7 MB',
  ),
  OfficialSyllabusPdf(
    branch: 'Electronics Engineering',
    semester: 6,
    pdfUrl: 'https://gpkaimur.ac.in/uploads/syllabus/Syllabus_1767088359.pdf',
    fileSizeLabel: '3.2 MB',
  ),
  OfficialSyllabusPdf(
    branch: 'Mechanical Engineering',
    semester: 1,
    pdfUrl: 'https://gpkaimur.ac.in/uploads/syllabus/Syllabus_1767086893.pdf',
    fileSizeLabel: '2.1 MB',
  ),
  OfficialSyllabusPdf(
    branch: 'Mechanical Engineering',
    semester: 2,
    pdfUrl: 'https://gpkaimur.ac.in/uploads/syllabus/Syllabus_1767086973.pdf',
    fileSizeLabel: '2.0 MB',
  ),
  OfficialSyllabusPdf(
    branch: 'Mechanical Engineering',
    semester: 3,
    pdfUrl: 'https://gpkaimur.ac.in/uploads/syllabus/Syllabus_1767086992.pdf',
    fileSizeLabel: '2.3 MB',
  ),
  OfficialSyllabusPdf(
    branch: 'Mechanical Engineering',
    semester: 4,
    pdfUrl: 'https://gpkaimur.ac.in/uploads/syllabus/Syllabus_1767087019.pdf',
    fileSizeLabel: '2.2 MB',
  ),
  OfficialSyllabusPdf(
    branch: 'Mechanical Engineering',
    semester: 5,
    pdfUrl: 'https://gpkaimur.ac.in/uploads/syllabus/Syllabus_1767087040.pdf',
    fileSizeLabel: '3.0 MB',
  ),
  OfficialSyllabusPdf(
    branch: 'Mechanical Engineering',
    semester: 6,
    pdfUrl: 'https://gpkaimur.ac.in/uploads/syllabus/Syllabus_1767087062.pdf',
    fileSizeLabel: '3.9 MB',
  ),
];

/// Looks up the official SBTE Bihar syllabus PDF for [branch] and [semester].
/// Maps Automobile -> Mechanical and AI & ML -> CSE when a direct file is absent.
OfficialSyllabusPdf? findOfficialSyllabusPdf({
  required String branch,
  required int semester,
}) {
  final safeSem = semester.clamp(1, 6);
  for (final pdf in kOfficialSyllabusPdfs) {
    if (pdf.branch == branch && pdf.semester == safeSem) return pdf;
  }
  final relatedBranch = switch (branch) {
    'Automobile Engineering' => 'Mechanical Engineering',
    'Artificial Intelligence & ML' => 'Computer Science & Engineering',
    _ => null,
  };
  if (relatedBranch != null) {
    for (final pdf in kOfficialSyllabusPdfs) {
      if (pdf.branch == relatedBranch && pdf.semester == safeSem) return pdf;
    }
  }
  return null;
}
