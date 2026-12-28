import '../../../core/constants/app_constants.dart';
import '../models/pyq_model.dart';

/// Repository supplying branch- and semester-wise SBTE Bihar PYQ entries.
///
/// Uses verified public sample PDF URLs so download, offline caching, and
/// in-app PDF viewing work immediately during Phase 3 testing.
class PyqRepository {
  const PyqRepository();

  static const String _multiPagePaperUrl =
      'https://mozilla.github.io/pdf.js/web/compressed.tracemonkey-pldi-09.pdf';
  static const String _fourPagePdfUrl =
      'https://raw.githubusercontent.com/py-pdf/sample-files/main/004-pdflatex-4-pages/pdflatex-4-pages.pdf';
  static const String _orimiSampleUrl = 'https://www.orimi.com/pdf-test.pdf';
  static const String _pdfObjectSampleUrl = 'https://pdfobject.com/pdf/sample.pdf';
  static const String _minimalPdfUrl =
      'https://raw.githubusercontent.com/py-pdf/sample-files/main/001-trivial/minimal-document.pdf';
  static const String _w3DummyPdfUrl =
      'https://www.w3.org/WAI/ER/tests/xhtml/testfiles/resources/pdf/dummy.pdf';

  /// Returns PYQ papers for the given [branch] and [semester].
  List<PyqPaper> getPapersFor({
    required String branch,
    required int semester,
  }) {
    final safeSemester = semester.clamp(1, 6);
    if (branch == 'Civil Engineering' && safeSemester == 3) {
      return _civilSem3Papers;
    }
    if (branch == 'Computer Science & Engineering' && safeSemester == 3) {
      return _cseSem3Papers;
    }
    return _fallbackPapersFor(branch: branch, semester: safeSemester);
  }

  List<PyqPaper> _fallbackPapersFor({
    required String branch,
    required int semester,
  }) {
    final shortCode = AppConstants.shortCodeForBranch(branch);
    final slug = shortCode
        .toLowerCase()
        .replaceAll('&', '')
        .replaceAll(RegExp(r'[^a-z0-9]+'), '');
    final codePrefix = '200$semester';

    final subjectNames = semester <= 2
        ? (semester == 1
            ? const <String>[
                'Engineering Mathematics I',
                'Applied Physics I',
                'Applied Chemistry',
                'Communication Skills in English',
              ]
            : const <String>[
                'Engineering Mathematics II',
                'Applied Physics II',
                'Engineering Mechanics',
                'Introduction to IT Systems',
              ])
        : switch (shortCode) {
            'ME' => const <String>[
                'Thermal Engineering',
                'Strength of Materials',
                'Manufacturing Processes',
                'Fluid Mechanics & Machinery',
              ],
            'EE' => const <String>[
                'Electric Circuits & Networks',
                'Electrical Machines',
                'Electrical Measurements',
                'Power Generation & Transmission',
              ],
            'ECE' => const <String>[
                'Analog Electronics',
                'Digital Electronics',
                'Communication Engineering',
                'Microprocessors & Microcontrollers',
              ],
            'AE' => const <String>[
                'Automotive Engines',
                'Chassis, Brakes & Transmission',
                'Automotive Electrical & EV Basics',
                'Applied Thermodynamics',
              ],
            'AI & ML' => const <String>[
                'Python for Data Science',
                'Probability & Linear Algebra',
                'Machine Learning Foundations',
                'Database & SQL for AI',
              ],
            _ => <String>[
                '$shortCode Core Paper I',
                '$shortCode Core Paper II',
                '$shortCode Applied Lab Theory',
                'Engineering Economics & Ethics',
              ],
          };

    const samples = <({int year, String session, String url, String size})>[
      (
        year: 2025,
        session: 'Odd Sem',
        url: _fourPagePdfUrl,
        size: '24 KB',
      ),
      (
        year: 2024,
        session: 'Winter',
        url: _pdfObjectSampleUrl,
        size: '18 KB',
      ),
      (
        year: 2024,
        session: 'Even Sem',
        url: _orimiSampleUrl,
        size: '20 KB',
      ),
      (
        year: 2023,
        session: 'Winter',
        url: _w3DummyPdfUrl,
        size: '13 KB',
      ),
    ];

    return List<PyqPaper>.generate(subjectNames.length, (index) {
      final sample = samples[index % samples.length];
      final subjectCode = '${codePrefix}00${index + 1}';
      return PyqPaper(
        id: 'pyq_${slug}_s${semester}_${subjectCode}_${sample.year}',
        branch: branch,
        semester: semester,
        subjectCode: subjectCode,
        subjectName: subjectNames[index],
        year: sample.year,
        examSession: sample.session,
        pdfUrl: sample.url,
        fileSizeLabel: sample.size,
      );
    }, growable: false);
  }

  static const List<PyqPaper> _civilSem3Papers = <PyqPaper>[
    PyqPaper(
      id: 'pyq_ce_s3_2015301_2025_odd',
      branch: 'Civil Engineering',
      semester: 3,
      subjectCode: '2015301',
      subjectName: 'Building Construction',
      year: 2025,
      examSession: 'Odd Sem',
      pdfUrl: _multiPagePaperUrl,
      fileSizeLabel: '1.0 MB',
    ),
    PyqPaper(
      id: 'pyq_ce_s3_2015301_2024_even',
      branch: 'Civil Engineering',
      semester: 3,
      subjectCode: '2015301',
      subjectName: 'Building Construction',
      year: 2024,
      examSession: 'Even Sem',
      pdfUrl: _fourPagePdfUrl,
      fileSizeLabel: '24 KB',
    ),
    PyqPaper(
      id: 'pyq_ce_s3_2015302_2024_winter',
      branch: 'Civil Engineering',
      semester: 3,
      subjectCode: '2015302',
      subjectName: 'Concrete Technology',
      year: 2024,
      examSession: 'Winter',
      pdfUrl: _orimiSampleUrl,
      fileSizeLabel: '20 KB',
    ),
    PyqPaper(
      id: 'pyq_ce_s3_2015303_2024_winter',
      branch: 'Civil Engineering',
      semester: 3,
      subjectCode: '2015303',
      subjectName: 'Mechanics of Materials',
      year: 2024,
      examSession: 'Winter',
      pdfUrl: _pdfObjectSampleUrl,
      fileSizeLabel: '18 KB',
    ),
    PyqPaper(
      id: 'pyq_ce_s3_2015304_2023_winter',
      branch: 'Civil Engineering',
      semester: 3,
      subjectCode: '2015304',
      subjectName: 'Surveying',
      year: 2023,
      examSession: 'Winter',
      pdfUrl: _minimalPdfUrl,
      fileSizeLabel: '17 KB',
    ),
    PyqPaper(
      id: 'pyq_ce_s3_2015305_2022_odd',
      branch: 'Civil Engineering',
      semester: 3,
      subjectCode: '2015305',
      subjectName: 'Hydraulics',
      year: 2022,
      examSession: 'Odd Sem',
      pdfUrl: _w3DummyPdfUrl,
      fileSizeLabel: '13 KB',
    ),
  ];

  static const List<PyqPaper> _cseSem3Papers = <PyqPaper>[
    PyqPaper(
      id: 'pyq_cse_s3_2018301_2025_odd',
      branch: 'Computer Science & Engineering',
      semester: 3,
      subjectCode: '2018301',
      subjectName: 'Data Structures Using C',
      year: 2025,
      examSession: 'Odd Sem',
      pdfUrl: _multiPagePaperUrl,
      fileSizeLabel: '1.0 MB',
    ),
    PyqPaper(
      id: 'pyq_cse_s3_2018301_2024_even',
      branch: 'Computer Science & Engineering',
      semester: 3,
      subjectCode: '2018301',
      subjectName: 'Data Structures Using C',
      year: 2024,
      examSession: 'Even Sem',
      pdfUrl: _fourPagePdfUrl,
      fileSizeLabel: '24 KB',
    ),
    PyqPaper(
      id: 'pyq_cse_s3_2018302_2024_winter',
      branch: 'Computer Science & Engineering',
      semester: 3,
      subjectCode: '2018302',
      subjectName: 'Computer Organization & Architecture',
      year: 2024,
      examSession: 'Winter',
      pdfUrl: _orimiSampleUrl,
      fileSizeLabel: '20 KB',
    ),
    PyqPaper(
      id: 'pyq_cse_s3_2018303_2024_winter',
      branch: 'Computer Science & Engineering',
      semester: 3,
      subjectCode: '2018303',
      subjectName: 'Database Management System',
      year: 2024,
      examSession: 'Winter',
      pdfUrl: _pdfObjectSampleUrl,
      fileSizeLabel: '18 KB',
    ),
    PyqPaper(
      id: 'pyq_cse_s3_2018304_2023_winter',
      branch: 'Computer Science & Engineering',
      semester: 3,
      subjectCode: '2018304',
      subjectName: 'Object-Oriented Programming Using C++',
      year: 2023,
      examSession: 'Winter',
      pdfUrl: _minimalPdfUrl,
      fileSizeLabel: '17 KB',
    ),
    PyqPaper(
      id: 'pyq_cse_s3_2018305_2022_odd',
      branch: 'Computer Science & Engineering',
      semester: 3,
      subjectCode: '2018305',
      subjectName: 'Operating Systems',
      year: 2022,
      examSession: 'Odd Sem',
      pdfUrl: _w3DummyPdfUrl,
      fileSizeLabel: '13 KB',
    ),
  ];
}
