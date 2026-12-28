import '../models/exam_prep_model.dart';

/// Offline repository providing SSC JE, RRB JE, and BCECE (LE) preparation tracks.
class ExamPrepRepository {
  const ExamPrepRepository();

  static const String _multiPagePdf =
      'https://mozilla.github.io/pdf.js/web/compressed.tracemonkey-pldi-09.pdf';
  static const String _fourPagePdf =
      'https://raw.githubusercontent.com/py-pdf/sample-files/main/004-pdflatex-4-pages/pdflatex-4-pages.pdf';
  static const String _pdfObjectSample = 'https://pdfobject.com/pdf/sample.pdf';
  static const String _orimiPdf = 'https://www.orimi.com/pdf-test.pdf';
  static const String _minimalPdf =
      'https://raw.githubusercontent.com/py-pdf/sample-files/main/001-trivial/minimal-document.pdf';

  List<ExamTrack> getTracks() => _tracks;

  static const List<ExamTrack> _tracks = <ExamTrack>[
    _sscJeTrack,
    _rrbJeTrack,
    _bceceLeTrack,
  ];

  // ---------------------------------------------------------------------------
  // 1. SSC JE (Staff Selection Commission — Junior Engineer)
  // ---------------------------------------------------------------------------
  static const ExamTrack _sscJeTrack = ExamTrack(
    id: 'ssc_je',
    name: 'SSC JE',
    shortName: 'SSC JE',
    focusBadge: 'Central Govt. JE',
    overview:
        'Junior Engineer recruitment across CPWD, MES, BRO, CWC, and other central ministries. Two objective CBT stages (Paper-I & Paper-II) with branch-specific technical questions.',
    officialBoardName: 'Staff Selection Commission (SSC)',
    officialUrl: 'https://ssc.gov.in/',
    pattern: <ExamPatternSection>[
      ExamPatternSection(
        stage: 'Paper-I (CBT Objective · 2 Hours)',
        subject: 'General Intelligence & Reasoning',
        questions: 50,
        marks: 50,
        durationLabel: 'Combined 120 min',
        weightagePercent: 25,
      ),
      ExamPatternSection(
        stage: 'Paper-I (CBT Objective · 2 Hours)',
        subject: 'General Awareness',
        questions: 50,
        marks: 50,
        durationLabel: 'Combined 120 min',
        weightagePercent: 25,
      ),
      ExamPatternSection(
        stage: 'Paper-I (CBT Objective · 2 Hours)',
        subject: 'General Engineering (Civil / Mech / Electrical)',
        questions: 100,
        marks: 100,
        durationLabel: 'Combined 120 min',
        weightagePercent: 50,
      ),
      ExamPatternSection(
        stage: 'Paper-II (CBT Objective · 2 Hours)',
        subject: 'Technical Engineering (Branch Specific)',
        questions: 100,
        marks: 300,
        durationLabel: '120 min',
        weightagePercent: 100,
      ),
    ],
    sections: <ExamSection>[
      ExamSection(
        id: 'ssc_gi',
        title: 'General Intelligence & Reasoning',
        topics: <ExamTopic>[
          ExamTopic(
            id: 'ssc_gi_1',
            title: 'Analogies, similarities, differences & classification',
          ),
          ExamTopic(
            id: 'ssc_gi_2',
            title: 'Number series, coding-decoding & alphabetical order',
          ),
          ExamTopic(
            id: 'ssc_gi_3',
            title: 'Syllogism, blood relations & direction sense',
          ),
          ExamTopic(
            id: 'ssc_gi_4',
            title: 'Spatial visualization, paper folding & mirror images',
          ),
          ExamTopic(
            id: 'ssc_gi_5',
            title: 'Arithmetical reasoning & Venn diagrams',
          ),
        ],
      ),
      ExamSection(
        id: 'ssc_ga',
        title: 'General Awareness',
        topics: <ExamTopic>[
          ExamTopic(
            id: 'ssc_ga_1',
            title: 'Indian Constitution, Parliament & Polity basics',
          ),
          ExamTopic(
            id: 'ssc_ga_2',
            title: 'Modern Indian History & Bihar freedom movement highlights',
          ),
          ExamTopic(
            id: 'ssc_ga_3',
            title: 'Indian Geography, rivers, dams & infrastructure projects',
          ),
          ExamTopic(
            id: 'ssc_ga_4',
            title: 'Everyday Physics, Chemistry, Biology & Scientific Research',
          ),
          ExamTopic(
            id: 'ssc_ga_5',
            title: 'Current affairs, economy & national schemes',
          ),
        ],
      ),
      ExamSection(
        id: 'ssc_ce',
        title: 'Civil Engineering (Part A)',
        branchTag: 'CE',
        topics: <ExamTopic>[
          ExamTopic(
            id: 'ssc_ce_1',
            title: 'Building Materials & Concrete Technology (IS 456, IS 10262)',
          ),
          ExamTopic(
            id: 'ssc_ce_2',
            title: 'Surveying: chain, compass, levelling, theodolite & contours',
          ),
          ExamTopic(
            id: 'ssc_ce_3',
            title: 'Soil Mechanics: index properties, permeability & shear strength',
          ),
          ExamTopic(
            id: 'ssc_ce_4',
            title: 'Hydraulics, Open Channel Flow & Irrigation Engineering',
          ),
          ExamTopic(
            id: 'ssc_ce_5',
            title: 'RCC Design, Steel Design & Estimating/Costing',
          ),
          ExamTopic(
            id: 'ssc_ce_6',
            title: 'Transportation & Environmental Engineering essentials',
          ),
        ],
      ),
      ExamSection(
        id: 'ssc_me',
        title: 'Mechanical Engineering (Part B)',
        branchTag: 'ME',
        topics: <ExamTopic>[
          ExamTopic(
            id: 'ssc_me_1',
            title: 'Thermodynamics laws, entropy, steam tables & boilers',
          ),
          ExamTopic(
            id: 'ssc_me_2',
            title: 'IC Engines: Otto, Diesel, dual cycles & refrigeration',
          ),
          ExamTopic(
            id: 'ssc_me_3',
            title: 'Fluid Mechanics, Bernoulli equation, turbines & pumps',
          ),
          ExamTopic(
            id: 'ssc_me_4',
            title: 'Strength of Materials: SFD/BMD, bending & torsion',
          ),
          ExamTopic(
            id: 'ssc_me_5',
            title: 'Theory of Machines, Production, Casting & Welding',
          ),
        ],
      ),
      ExamSection(
        id: 'ssc_ee',
        title: 'Electrical Engineering (Part C)',
        branchTag: 'EE',
        topics: <ExamTopic>[
          ExamTopic(
            id: 'ssc_ee_1',
            title: 'Basic concepts, circuit law & AC fundamentals',
          ),
          ExamTopic(
            id: 'ssc_ee_2',
            title: 'Magnetic circuits, transformers & DC machines',
          ),
          ExamTopic(
            id: 'ssc_ee_3',
            title: 'Synchronous machines & 3-phase induction motors',
          ),
          ExamTopic(
            id: 'ssc_ee_4',
            title: 'Generation, transmission, distribution & switchgear',
          ),
          ExamTopic(
            id: 'ssc_ee_5',
            title: 'Measurement instruments, estimation & basic electronics',
          ),
        ],
      ),
    ],
    pdfs: <ExamReferencePdf>[
      ExamReferencePdf(
        id: 'exam_ssc_je_syllabus_pdf',
        title: 'SSC JE Official Syllabus Guide (Sample)',
        category: 'Syllabus',
        pdfUrl: _fourPagePdf,
        fileSizeLabel: '24 KB',
        year: 2025,
      ),
      ExamReferencePdf(
        id: 'exam_ssc_je_pyq_paper1',
        title: 'SSC JE Paper-I Revision Paper (Sample)',
        category: 'PYQ',
        pdfUrl: _multiPagePdf,
        fileSizeLabel: '1.0 MB',
        year: 2024,
      ),
      ExamReferencePdf(
        id: 'exam_ssc_je_formula_sheet',
        title: 'Quick Technical Formula Handbook (Sample)',
        category: 'Formula Sheet',
        pdfUrl: _pdfObjectSample,
        fileSizeLabel: '18 KB',
        year: 2025,
      ),
    ],
  );

  // ---------------------------------------------------------------------------
  // 2. RRB JE (Railway Recruitment Boards — Junior Engineer)
  // ---------------------------------------------------------------------------
  static const ExamTrack _rrbJeTrack = ExamTrack(
    id: 'rrb_je',
    name: 'RRB JE',
    shortName: 'RRB JE',
    focusBadge: 'Indian Railways',
    overview:
        'Junior Engineer recruitment for Indian Railways across Civil, Mechanical, Electrical, Electronics, and IT/CS streams. Two CBT stages (CBT-1 screening & CBT-2 merit).',
    officialBoardName: 'Railway Recruitment Boards (RRB)',
    officialUrl: 'https://indianrailways.gov.in/',
    pattern: <ExamPatternSection>[
      ExamPatternSection(
        stage: 'CBT-1 (90 Minutes · 100 Marks)',
        subject: 'Mathematics',
        questions: 30,
        marks: 30,
        durationLabel: 'Combined 90 min',
        weightagePercent: 30,
      ),
      ExamPatternSection(
        stage: 'CBT-1 (90 Minutes · 100 Marks)',
        subject: 'General Intelligence & Reasoning',
        questions: 25,
        marks: 25,
        durationLabel: 'Combined 90 min',
        weightagePercent: 25,
      ),
      ExamPatternSection(
        stage: 'CBT-1 (90 Minutes · 100 Marks)',
        subject: 'General Awareness',
        questions: 15,
        marks: 15,
        durationLabel: 'Combined 90 min',
        weightagePercent: 15,
      ),
      ExamPatternSection(
        stage: 'CBT-1 (90 Minutes · 100 Marks)',
        subject: 'General Science (NCERT 9–10)',
        questions: 30,
        marks: 30,
        durationLabel: 'Combined 90 min',
        weightagePercent: 30,
      ),
      ExamPatternSection(
        stage: 'CBT-2 (120 Minutes · 150 Marks)',
        subject: 'General Awareness',
        questions: 15,
        marks: 15,
        durationLabel: 'Combined 120 min',
        weightagePercent: 10,
      ),
      ExamPatternSection(
        stage: 'CBT-2 (120 Minutes · 150 Marks)',
        subject: 'Physics & Chemistry',
        questions: 15,
        marks: 15,
        durationLabel: 'Combined 120 min',
        weightagePercent: 10,
      ),
      ExamPatternSection(
        stage: 'CBT-2 (120 Minutes · 150 Marks)',
        subject: 'Basics of Computers & Environment',
        questions: 20,
        marks: 20,
        durationLabel: 'Combined 120 min',
        weightagePercent: 13.3,
      ),
      ExamPatternSection(
        stage: 'CBT-2 (120 Minutes · 150 Marks)',
        subject: 'Technical Abilities (Branch Core)',
        questions: 100,
        marks: 100,
        durationLabel: 'Combined 120 min',
        weightagePercent: 66.7,
      ),
    ],
    sections: <ExamSection>[
      ExamSection(
        id: 'rrb_math',
        title: 'Mathematics (CBT-1)',
        topics: <ExamTopic>[
          ExamTopic(
            id: 'rrb_math_1',
            title: 'Number system, BODMAS, decimals, fractions, LCM & HCF',
          ),
          ExamTopic(
            id: 'rrb_math_2',
            title: 'Ratio & proportion, percentages, profit-loss & SI/CI',
          ),
          ExamTopic(
            id: 'rrb_math_3',
            title: 'Time & work, pipes & cisterns, time-speed-distance',
          ),
          ExamTopic(
            id: 'rrb_math_4',
            title: 'Algebra, geometry, trigonometry & mensuration',
          ),
          ExamTopic(
            id: 'rrb_math_5',
            title: 'Elementary statistics, square roots & calendar/clock',
          ),
        ],
      ),
      ExamSection(
        id: 'rrb_reas',
        title: 'General Intelligence & Reasoning',
        topics: <ExamTopic>[
          ExamTopic(
            id: 'rrb_reas_1',
            title: 'Analogies, coding-decoding & mathematical operations',
          ),
          ExamTopic(
            id: 'rrb_reas_2',
            title: 'Syllogism, jumbling & Venn diagrams',
          ),
          ExamTopic(
            id: 'rrb_reas_3',
            title: 'Data interpretation, sufficiency & conclusions',
          ),
          ExamTopic(
            id: 'rrb_reas_4',
            title: 'Directions, seating arrangement & statement-arguments',
          ),
        ],
      ),
      ExamSection(
        id: 'rrb_sci',
        title: 'General Science (Physics, Chemistry & Life Science)',
        topics: <ExamTopic>[
          ExamTopic(
            id: 'rrb_sci_1',
            title: 'Laws of motion, work-energy-power, electricity & magnetism',
          ),
          ExamTopic(
            id: 'rrb_sci_2',
            title: 'Optics, sound waves, heat & pressure',
          ),
          ExamTopic(
            id: 'rrb_sci_3',
            title: 'Periodic table, acids-bases-salts, metals & carbon compounds',
          ),
          ExamTopic(
            id: 'rrb_sci_4',
            title: 'Human body systems, nutrition, diseases & ecology',
          ),
        ],
      ),
      ExamSection(
        id: 'rrb_comp_env',
        title: 'Computers & Environment (CBT-2)',
        topics: <ExamTopic>[
          ExamTopic(
            id: 'rrb_ce_1',
            title: 'Computer architecture, input/output devices & MS Office',
          ),
          ExamTopic(
            id: 'rrb_ce_2',
            title: 'Networking basics, internet, email & cybersecurity hygiene',
          ),
          ExamTopic(
            id: 'rrb_ce_3',
            title: 'Air/water/noise pollution control & waste management',
          ),
          ExamTopic(
            id: 'rrb_ce_4',
            title: 'Global warming, ozone depletion & acid rain',
          ),
        ],
      ),
      ExamSection(
        id: 'rrb_tech',
        title: 'Technical Abilities (Diploma Core Stream)',
        branchTag: 'CSE',
        topics: <ExamTopic>[
          ExamTopic(
            id: 'rrb_tech_1',
            title: 'Data structures, DBMS, SQL & Operating Systems basics',
          ),
          ExamTopic(
            id: 'rrb_tech_2',
            title: 'Branch core drawing, measurements & safety standards',
          ),
          ExamTopic(
            id: 'rrb_tech_3',
            title: 'Applied engineering mechanics, materials & testing',
          ),
          ExamTopic(
            id: 'rrb_tech_4',
            title: 'Previous 5-year railway technical MCQ revision',
          ),
        ],
      ),
    ],
    pdfs: <ExamReferencePdf>[
      ExamReferencePdf(
        id: 'exam_rrb_je_cbt1_guide',
        title: 'RRB JE CBT-1 Strategy & Syllabus (Sample)',
        category: 'Syllabus',
        pdfUrl: _fourPagePdf,
        fileSizeLabel: '24 KB',
        year: 2025,
      ),
      ExamReferencePdf(
        id: 'exam_rrb_je_cbt2_pyq',
        title: 'RRB JE CBT-2 Practice Set (Sample)',
        category: 'PYQ',
        pdfUrl: _orimiPdf,
        fileSizeLabel: '20 KB',
        year: 2024,
      ),
      ExamReferencePdf(
        id: 'exam_rrb_je_science_notes',
        title: 'General Science One-Liner Notes (Sample)',
        category: 'Notes',
        pdfUrl: _minimalPdf,
        fileSizeLabel: '17 KB',
        year: 2025,
      ),
    ],
  );

  // ---------------------------------------------------------------------------
  // 3. BCECE (LE) — Bihar Lateral Entry to B.Tech (2nd Year)
  // ---------------------------------------------------------------------------
  static const ExamTrack _bceceLeTrack = ExamTrack(
    id: 'bcece_le',
    name: 'BCECE (LE)',
    shortName: 'BCECE LE',
    focusBadge: 'Bihar B.Tech LE',
    overview:
        'Direct 2nd-year B.Tech admission across Bihar government engineering colleges (MIT Muzaffarpur, BCE Bhagalpur, Bakhtiyarpur, etc.) for SBTE Bihar diploma holders. Technical English is qualifying (30%).',
    officialBoardName: 'BCECE Board, Bihar',
    officialUrl: 'https://bceceboard.bihar.gov.in/',
    pattern: <ExamPatternSection>[
      ExamPatternSection(
        stage: 'Single Combined Exam (2h 15m · 600 Marks)',
        subject: 'Engineering Mathematics',
        questions: 50,
        marks: 200,
        durationLabel: 'Combined 135 min',
        weightagePercent: 33.3,
      ),
      ExamPatternSection(
        stage: 'Single Combined Exam (2h 15m · 600 Marks)',
        subject: 'Engineering Mechanics',
        questions: 50,
        marks: 200,
        durationLabel: 'Combined 135 min',
        weightagePercent: 33.3,
      ),
      ExamPatternSection(
        stage: 'Single Combined Exam (Qualifying · Min 30%)',
        subject: 'Technical English',
        questions: 50,
        marks: 200,
        durationLabel: 'Combined 135 min',
        weightagePercent: 33.4,
      ),
    ],
    sections: <ExamSection>[
      ExamSection(
        id: 'le_math',
        title: 'Engineering Mathematics',
        topics: <ExamTopic>[
          ExamTopic(
            id: 'le_math_1',
            title: 'Solid geometry, vectors, dot/cross product & direction cosines',
          ),
          ExamTopic(
            id: 'le_math_2',
            title: 'Matrices, determinants, rank, eigenvalues & Cayley-Hamilton',
          ),
          ExamTopic(
            id: 'le_math_3',
            title: 'Differential & integral calculus, partial derivatives & Taylor series',
          ),
          ExamTopic(
            id: 'le_math_4',
            title: 'Ordinary differential equations (1st & 2nd order linear)',
          ),
          ExamTopic(
            id: 'le_math_5',
            title: 'Fourier series & Laplace transform essentials',
          ),
        ],
      ),
      ExamSection(
        id: 'le_mech',
        title: 'Engineering Mechanics',
        topics: <ExamTopic>[
          ExamTopic(
            id: 'le_mech_1',
            title: 'Statics, force resolution, Lami theorem & equilibrium',
          ),
          ExamTopic(
            id: 'le_mech_2',
            title: 'Friction: inclined planes, wedges & ladder problems',
          ),
          ExamTopic(
            id: 'le_mech_3',
            title: 'Centroid, center of gravity & moment of inertia',
          ),
          ExamTopic(
            id: 'le_mech_4',
            title: 'Trusses: method of joints & method of sections',
          ),
          ExamTopic(
            id: 'le_mech_5',
            title: 'Kinematics, work-energy principle, impulse & momentum',
          ),
        ],
      ),
      ExamSection(
        id: 'le_eng',
        title: 'Technical English (Qualifying — 30%)',
        topics: <ExamTopic>[
          ExamTopic(
            id: 'le_eng_1',
            title: 'Grammar, subject-verb agreement & error spotting',
          ),
          ExamTopic(
            id: 'le_eng_2',
            title: 'Synonyms, antonyms, idioms, phrases & collective nouns',
          ),
          ExamTopic(
            id: 'le_eng_3',
            title: 'Phonetics, silent letters, syllables & adjective forms',
          ),
          ExamTopic(
            id: 'le_eng_4',
            title: 'Similes, foreign expressions & one-word substitutions',
          ),
          ExamTopic(
            id: 'le_eng_5',
            title: 'Reading comprehension & sentence rearrangement',
          ),
        ],
      ),
    ],
    pdfs: <ExamReferencePdf>[
      ExamReferencePdf(
        id: 'exam_bcece_le_syllabus',
        title: 'BCECE LE Full Syllabus & Pattern (Sample)',
        category: 'Syllabus',
        pdfUrl: _fourPagePdf,
        fileSizeLabel: '24 KB',
        year: 2025,
      ),
      ExamReferencePdf(
        id: 'exam_bcece_le_maths_pyq',
        title: 'BCECE LE Maths & Mechanics Practice (Sample)',
        category: 'PYQ',
        pdfUrl: _multiPagePdf,
        fileSizeLabel: '1.0 MB',
        year: 2024,
      ),
      ExamReferencePdf(
        id: 'exam_bcece_le_english_notes',
        title: 'Technical English Quick Sheet (Sample)',
        category: 'Notes',
        pdfUrl: _pdfObjectSample,
        fileSizeLabel: '18 KB',
        year: 2025,
      ),
    ],
  );
}
