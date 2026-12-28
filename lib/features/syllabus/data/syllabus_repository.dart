import 'package:dio/dio.dart';

import '../../../core/constants/app_constants.dart';
import '../models/syllabus_models.dart';

/// Repository loading SBTE Bihar diploma syllabus JSON (remote-ready + offline fallback).
class SyllabusRepository {
  SyllabusRepository({
    Dio? dio,
    this.remoteBaseUrl = AppConstants.syllabusRemoteBaseUrl,
  }) : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 8),
                receiveTimeout: const Duration(seconds: 12),
                headers: const <String, String>{'Accept': 'application/json'},
              ),
            );

  final Dio _dio;
  final String remoteBaseUrl;
  final Map<String, BranchSyllabus> _memoryCache = <String, BranchSyllabus>{};

  /// Loads syllabus for [branch] and [semester].
  ///
  /// Attempts remote JSON fetch first when [remoteBaseUrl] is configured, then
  /// seamlessly falls back to realistic bundled syllabus JSON for offline use.
  Future<BranchSyllabus> loadSyllabus({
    required String branch,
    required int semester,
  }) async {
    final safeSemester = semester.clamp(1, 6);
    final slug = _slugFor(branch: branch, semester: safeSemester);
    final cached = _memoryCache[slug];
    if (cached != null) return cached;

    final remoteSyllabus = await _tryFetchRemote(
      slug: slug,
      branch: branch,
      semester: safeSemester,
    );
    if (remoteSyllabus != null && remoteSyllabus.subjects.isNotEmpty) {
      _memoryCache[slug] = remoteSyllabus;
      return remoteSyllabus;
    }

    final bundledJson = _buildBundledJson(
      branch: branch,
      semester: safeSemester,
    );
    final bundled = BranchSyllabus.fromJson(bundledJson);
    _memoryCache[slug] = bundled;
    return bundled;
  }

  /// Clears cached syllabi (useful after refreshing remote JSON bundles).
  void clearCache() => _memoryCache.clear();

  Future<BranchSyllabus?> _tryFetchRemote({
    required String slug,
    required String branch,
    required int semester,
  }) async {
    final trimmedBase = remoteBaseUrl.trim();
    if (trimmedBase.isEmpty) return null;

    final normalizedBase = trimmedBase.endsWith('/')
        ? trimmedBase.substring(0, trimmedBase.length - 1)
        : trimmedBase;
    final url = '$normalizedBase/$slug.json';

    try {
      final response = await _dio.get<Map<String, dynamic>>(url);
      final data = response.data;
      if (data == null) return null;
      return BranchSyllabus.fromJson(<String, dynamic>{
        ...data,
        'branch': data['branch'] ?? branch,
        'semester': data['semester'] ?? semester,
        'source': 'remote',
      });
    } on DioException {
      return null;
    } on FormatException {
      return null;
    }
  }

  String _slugFor({required String branch, required int semester}) {
    final shortCode = AppConstants.shortCodeForBranch(branch)
        .toLowerCase()
        .replaceAll('&', 'and')
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_');
    return '${shortCode}_sem_$semester';
  }

  Map<String, dynamic> _buildBundledJson({
    required String branch,
    required int semester,
  }) {
    if (branch == 'Civil Engineering' && semester == 3) {
      return _civilSem3Json;
    }
    if (branch == 'Computer Science & Engineering' && semester == 3) {
      return _cseSem3Json;
    }
    return _buildStructuredFallbackJson(branch: branch, semester: semester);
  }

  Map<String, dynamic> _buildStructuredFallbackJson({
    required String branch,
    required int semester,
  }) {
    final shortCode = AppConstants.shortCodeForBranch(branch)
        .toLowerCase()
        .replaceAll('&', '')
        .replaceAll(RegExp(r'[^a-z0-9]+'), '');
    final prefix = '${shortCode}_s$semester';
    final codeBase = '${2000 + semester * 10}0';

    final templates = _templatesFor(branch: branch, semester: semester);
    final subjects = <Map<String, dynamic>>[];

    for (var sIdx = 0; sIdx < templates.length; sIdx++) {
      final tpl = templates[sIdx];
      final subjectId = '${prefix}_sub_${sIdx + 1}';
      final subjectCode = '$codeBase${sIdx + 1}';
      final units = <Map<String, dynamic>>[];

      for (var uIdx = 0; uIdx < tpl.units.length; uIdx++) {
        final unitTpl = tpl.units[uIdx];
        final topics = <Map<String, dynamic>>[];

        for (var tIdx = 0; tIdx < unitTpl.topics.length; tIdx++) {
          topics.add(<String, dynamic>{
            'id': '${subjectId}_u${uIdx + 1}_t${tIdx + 1}',
            'title': unitTpl.topics[tIdx],
          });
        }

        units.add(<String, dynamic>{
          'unit_number': uIdx + 1,
          'title': unitTpl.title,
          'topics': topics,
        });
      }

      subjects.add(<String, dynamic>{
        'id': subjectId,
        'code': subjectCode,
        'name': tpl.name,
        'credits': tpl.credits,
        'units': units,
      });
    }

    return <String, dynamic>{
      'branch': branch,
      'semester': semester,
      'version': 'sbte-offline-1.0',
      'source': 'bundled',
      'subjects': subjects,
    };
  }

  List<_SubjectTemplate> _templatesFor({
    required String branch,
    required int semester,
  }) {
    if (semester <= 2) {
      return _foundationSubjects(semester);
    }

    final shortCode = AppConstants.shortCodeForBranch(branch);
    return switch (shortCode) {
      'ME' => const <_SubjectTemplate>[
          _SubjectTemplate(
            name: 'Thermal Engineering',
            credits: 4,
            units: [
              _UnitTemplate('Fundamental Concepts & Zeroth Law', [
                'Thermodynamic systems, state, and processes',
                'Work, heat, and ideal gas equation',
                'Zeroth law and temperature measurement scales',
              ]),
              _UnitTemplate('First Law & Steam Properties', [
                'First law for closed and steady-flow systems',
                'Steam formation, dryness fraction, and enthalpy',
                'Use of steam tables and Mollier diagram',
              ]),
              _UnitTemplate('Air Standard Cycles', [
                'Carnot, Otto, and Diesel cycle efficiency',
                'Comparison of Otto and Diesel cycles',
                'Air compressors and multistage compression basics',
              ]),
            ],
          ),
          _SubjectTemplate(
            name: 'Strength of Materials',
            credits: 4,
            units: [
              _UnitTemplate('Simple Stress & Strain', [
                'Hooke’s law, Young’s modulus, and Poisson’s ratio',
                'Factor of safety and thermal stresses',
                'Elastic constants relationship',
              ]),
              _UnitTemplate('Shear Force & Bending Moment', [
                'Types of beams and standard loading',
                'SFD and BMD for simply supported beams',
                'Cantilever beam diagrams and point of contraflexure',
              ]),
              _UnitTemplate('Bending & Torsion', [
                'Pure bending equation and section modulus',
                'Torsion formula for circular shafts',
                'Power transmitted by rotating shafts',
              ]),
            ],
          ),
          _SubjectTemplate(
            name: 'Manufacturing Processes',
            credits: 3,
            units: [
              _UnitTemplate('Casting & Foundry Practice', [
                'Pattern allowances and moulding sand properties',
                'Gating system and casting defects',
                'Centrifugal and die casting overview',
              ]),
              _UnitTemplate('Welding & Joining', [
                'Arc welding and gas welding flames',
                'MIG, TIG, and resistance welding basics',
                'Common weld defects and inspection',
              ]),
              _UnitTemplate('Machining Operations', [
                'Lathe construction, taper turning, and threading',
                'Drilling, milling, and grinding operations',
                'Cutting tool materials and tool life',
              ]),
            ],
          ),
          _SubjectTemplate(
            name: 'Fluid Mechanics & Machinery',
            credits: 4,
            units: [
              _UnitTemplate('Fluid Properties & Statics', [
                'Viscosity, density, and surface tension',
                'Pascal’s law and manometers',
                'Hydrostatic pressure on immersed surfaces',
              ]),
              _UnitTemplate('Fluid Dynamics', [
                'Continuity equation and Bernoulli’s theorem',
                'Venturimeter and orifice meter discharge',
                'Major and minor head losses in pipes',
              ]),
              _UnitTemplate('Hydraulic Turbines & Pumps', [
                'Pelton, Francis, and Kaplan turbine overview',
                'Centrifugal pump working and priming',
                'Reciprocating pump components and efficiency',
              ]),
            ],
          ),
        ],
      'EE' => const <_SubjectTemplate>[
          _SubjectTemplate(
            name: 'Electric Circuits & Networks',
            credits: 4,
            units: [
              _UnitTemplate('DC Network Theorems', [
                'Kirchhoff’s laws, mesh, and nodal analysis',
                'Thevenin’s and Norton’s theorems',
                'Maximum power transfer and superposition',
              ]),
              _UnitTemplate('Single-Phase AC Circuits', [
                'Phasor representation, RMS, and average values',
                'Series RLC resonance and quality factor',
                'Active, reactive, apparent power, and power factor',
              ]),
              _UnitTemplate('Three-Phase Circuits', [
                'Star and delta connections',
                'Line and phase voltage/current relations',
                'Two-wattmeter method of power measurement',
              ]),
            ],
          ),
          _SubjectTemplate(
            name: 'Electrical Machines',
            credits: 4,
            units: [
              _UnitTemplate('Single-Phase Transformers', [
                'Construction, EMF equation, and phasor diagram',
                'Open-circuit and short-circuit tests',
                'Losses, efficiency, and voltage regulation',
              ]),
              _UnitTemplate('DC Motors & Generators', [
                'Armature reaction and commutation',
                'Torque-speed characteristics of DC motors',
                'Three-point starter and speed control methods',
              ]),
              _UnitTemplate('Induction Motors', [
                'Rotating magnetic field and slip concept',
                'Torque-slip characteristics and starting methods',
                'Industrial applications of 3-phase motors',
              ]),
            ],
          ),
          _SubjectTemplate(
            name: 'Electrical Measurements',
            credits: 3,
            units: [
              _UnitTemplate('Measuring Instruments', [
                'Moving-coil (PMMC) and moving-iron instruments',
                'Ammeter shunts and voltmeter multipliers',
                'Errors, accuracy, and calibration',
              ]),
              _UnitTemplate('Power & Energy Metering', [
                'Dynamometer-type wattmeter operation',
                'Single-phase induction energy meter',
                'Digital smart meter overview',
              ]),
              _UnitTemplate('Bridges & Transducers', [
                'Wheatstone and Kelvin double bridges',
                'Schering and Maxwell AC bridges',
                'LVDT, RTD, and thermocouple basics',
              ]),
            ],
          ),
          _SubjectTemplate(
            name: 'Power Generation & Transmission',
            credits: 4,
            units: [
              _UnitTemplate('Power Generation', [
                'Thermal, hydro, and solar power plant layout',
                'Load factor, diversity factor, and demand factor',
                'Economic comparison of generating stations',
              ]),
              _UnitTemplate('Overhead Transmission Lines', [
                'Line parameters: R, L, and C overview',
                'Insulators, string efficiency, and corona effect',
                'Underground cables and grading',
              ]),
              _UnitTemplate('Switchgear & Protection', [
                'HRC fuses, MCB, MCCB, and circuit breakers',
                'Protective relays and earthing systems',
                'Lightning arresters and substation layout',
              ]),
            ],
          ),
        ],
      'ECE' => const <_SubjectTemplate>[
          _SubjectTemplate(
            name: 'Analog Electronics',
            credits: 4,
            units: [
              _UnitTemplate('Diode Circuits', [
                'PN junction characteristics and Zener regulator',
                'Half-wave, full-wave, and bridge rectifiers',
                'Clipper, clamper, and filter circuits',
              ]),
              _UnitTemplate('BJT & FET Amplifiers', [
                'CE, CB, and CC configurations and biasing',
                'MOSFET switching and small-signal operation',
                'RC-coupled amplifier frequency response',
              ]),
              _UnitTemplate('Op-Amps & Oscillators', [
                'Ideal op-amp, inverting, and non-inverting modes',
                'Summing, integrator, and comparator circuits',
                'Barkhausen criterion and RC phase-shift oscillator',
              ]),
            ],
          ),
          _SubjectTemplate(
            name: 'Digital Electronics',
            credits: 4,
            units: [
              _UnitTemplate('Number Systems & Logic Gates', [
                'Binary, octal, hex conversions, and BCD codes',
                'Boolean algebra and De Morgan’s theorems',
                'SOP, POS, and Karnaugh map simplification',
              ]),
              _UnitTemplate('Combinational Circuits', [
                'Half/full adders and subtractors',
                'Multiplexers, demultiplexers, and decoders',
                'Magnitude comparators and encoders',
              ]),
              _UnitTemplate('Sequential Circuits', [
                'SR, JK, D, and T flip-flops',
                'Synchronous and asynchronous counters',
                'Shift registers and ring counters',
              ]),
            ],
          ),
          _SubjectTemplate(
            name: 'Communication Engineering',
            credits: 4,
            units: [
              _UnitTemplate('Amplitude & Angle Modulation', [
                'AM wave, modulation index, and bandwidth',
                'FM and PM fundamentals and comparison',
                'Superheterodyne radio receiver block diagram',
              ]),
              _UnitTemplate('Digital Communication', [
                'Sampling theorem and quantization noise',
                'PCM, ASK, FSK, and PSK overview',
                'Error detection: parity and CRC basics',
              ]),
              _UnitTemplate('Antennas & Optical Fiber', [
                'Antenna gain, directivity, and dipole basics',
                'Total internal reflection in optical fibers',
                'Satellite and cellular communication overview',
              ]),
            ],
          ),
          _SubjectTemplate(
            name: 'Microprocessors & Microcontrollers',
            credits: 4,
            units: [
              _UnitTemplate('8085/8086 Architecture', [
                'Internal register set, flags, and pin diagram',
                'Addressing modes and instruction cycle',
                'Basic assembly programming concepts',
              ]),
              _UnitTemplate('8051 Microcontroller', [
                'Memory organization and SFRs',
                'Timers, counters, and interrupt handling',
                'Serial communication using UART',
              ]),
              _UnitTemplate('Interfacing Basics', [
                'LED, switch, and LCD interfacing',
                'ADC/DAC interfacing for sensors',
                'Stepper and DC motor driver circuits',
              ]),
            ],
          ),
        ],
      'AE' => const <_SubjectTemplate>[
          _SubjectTemplate(
            name: 'Automotive Engines',
            credits: 4,
            units: [
              _UnitTemplate('Engine Construction', [
                'Two-stroke vs four-stroke SI and CI engines',
                'Valve timing diagrams and firing order',
                'Pistons, crankshafts, and camshaft assemblies',
              ]),
              _UnitTemplate('Fuel & Ignition Systems', [
                'MPFI and CRDI fuel injection systems',
                'Electronic ignition and spark plug ratings',
                'Turbochargers and intercoolers',
              ]),
              _UnitTemplate('Cooling, Lubrication & Emissions', [
                'Liquid cooling system and thermostat operation',
                'Pressurized lubrication and oil grades',
                'BS-VI emission norms and catalytic converters',
              ]),
            ],
          ),
          _SubjectTemplate(
            name: 'Chassis, Brakes & Transmission',
            credits: 4,
            units: [
              _UnitTemplate('Frames & Suspension', [
                'Ladder frame and monocoque body construction',
                'MacPherson strut and leaf spring suspensions',
                'Wheel alignment: camber, caster, and toe',
              ]),
              _UnitTemplate('Clutches & Gearboxes', [
                'Single-plate, diaphragm, and multi-plate clutches',
                'Synchromesh manual gearbox and gear ratios',
                'Automatic, CVT, and differential basics',
              ]),
              _UnitTemplate('Braking & Steering Systems', [
                'Hydraulic disc and drum brake circuits',
                'ABS, EBD, and regenerative braking overview',
                'Rack-and-pinion and electric power steering',
              ]),
            ],
          ),
          _SubjectTemplate(
            name: 'Automotive Electrical & EV Basics',
            credits: 3,
            units: [
              _UnitTemplate('Battery & Charging', [
                'Lead-acid and lithium-ion battery characteristics',
                'Alternator, rectifier, and voltage regulator',
                'Starter motor and solenoid engagement',
              ]),
              _UnitTemplate('Sensors & Lighting', [
                'Headlamp alignment, relays, and wiring harness',
                'O2, MAF, TPS, and crankshaft position sensors',
                'CAN bus communication overview',
              ]),
              _UnitTemplate('Electric & Hybrid Vehicles', [
                'BLDC and PMSM traction motor basics',
                'EV powertrain layout and BMS functions',
                'AC/DC charging standards and safety',
              ]),
            ],
          ),
        ],
      'AI & ML' => const <_SubjectTemplate>[
          _SubjectTemplate(
            name: 'Python for Data Science',
            credits: 4,
            units: [
              _UnitTemplate('Core Python Programming', [
                'Data types, control flow, and functions',
                'Lists, tuples, dictionaries, and comprehensions',
                'File handling, exceptions, and modules',
              ]),
              _UnitTemplate('NumPy & Pandas', [
                'Array indexing, broadcasting, and vectorization',
                'DataFrames, cleaning missing values, and groupby',
                'Merging datasets and exploratory data analysis',
              ]),
              _UnitTemplate('Data Visualization', [
                'Line, bar, scatter, and histogram plots in Matplotlib',
                'Correlation heatmaps and box plots',
                'Storytelling with clean chart labels',
              ]),
            ],
          ),
          _SubjectTemplate(
            name: 'Probability, Statistics & Linear Algebra',
            credits: 4,
            units: [
              _UnitTemplate('Vectors & Matrices', [
                'Matrix multiplication, rank, and inverse',
                'Eigenvalues, eigenvectors, and orthogonality',
                'Dot product and projection intuition in ML',
              ]),
              _UnitTemplate('Probability Fundamentals', [
                'Conditional probability and Bayes’ theorem',
                'Random variables, mean, and variance',
                'Normal, binomial, and Poisson distributions',
              ]),
              _UnitTemplate('Statistical Inference', [
                'Sampling, confidence intervals, and z/t-tests',
                'Correlation vs causation',
                'Hypothesis testing and p-values',
              ]),
            ],
          ),
          _SubjectTemplate(
            name: 'Machine Learning Foundations',
            credits: 4,
            units: [
              _UnitTemplate('Supervised Learning', [
                'Linear regression and gradient descent',
                'Logistic regression, k-NN, and decision trees',
                'Train/validation/test split and overfitting',
              ]),
              _UnitTemplate('Unsupervised Learning', [
                'K-means clustering and elbow method',
                'Hierarchical clustering overview',
                'PCA dimensionality reduction intuition',
              ]),
              _UnitTemplate('Model Evaluation & Ethics', [
                'Confusion matrix, precision, recall, and F1 score',
                'ROC-AUC and cross-validation techniques',
                'Dataset bias, privacy, and responsible AI',
              ]),
            ],
          ),
          _SubjectTemplate(
            name: 'Database & SQL for AI',
            credits: 3,
            units: [
              _UnitTemplate('Relational Modelling', [
                'Keys, ER diagrams, and normalization',
                'Designing feature and metadata tables',
                'Indexes and query performance basics',
              ]),
              _UnitTemplate('Analytical SQL', [
                'SELECT, WHERE, GROUP BY, and HAVING',
                'INNER, LEFT, and self joins',
                'Window functions and subqueries',
              ]),
              _UnitTemplate('Data Pipelines', [
                'CSV/JSON ingestion and schema validation',
                'ETL concepts and reproducible snapshots',
                'Handling unstructured text and image metadata',
              ]),
            ],
          ),
        ],
      _ => _genericCoreSubjects(branch: branch, semester: semester),
    };
  }

  List<_SubjectTemplate> _foundationSubjects(int semester) {
    final isFirst = semester == 1;
    return <_SubjectTemplate>[
      _SubjectTemplate(
        name: isFirst ? 'Engineering Mathematics I' : 'Engineering Mathematics II',
        credits: 4,
        units: [
          _UnitTemplate(
            isFirst ? 'Trigonometry & Complex Numbers' : 'Differential Calculus',
            isFirst
                ? const [
                    'Compound angles and trigonometric identities',
                    'Inverse trigonometric functions',
                    'Complex numbers, modulus, and De Moivre’s theorem',
                  ]
                : const [
                    'Limits, continuity, and standard derivatives',
                    'Chain rule, implicit, and logarithmic differentiation',
                    'Maxima, minima, and engineering applications',
                  ],
          ),
          _UnitTemplate(
            isFirst ? 'Algebra & Matrices' : 'Integral Calculus',
            isFirst
                ? const [
                    'Partial fractions and binomial theorem',
                    'Determinants and Cramer’s rule',
                    'Matrix inverse and linear system solutions',
                  ]
                : const [
                    'Integration by substitution and parts',
                    'Definite integrals and properties',
                    'Area under curves and volume of revolution',
                  ],
          ),
          _UnitTemplate(
            isFirst ? 'Coordinate Geometry' : 'Differential Equations',
            isFirst
                ? const [
                    'Straight line equations and slope form',
                    'Circle equations, tangents, and normals',
                    'Parabola and ellipse standard forms',
                  ]
                : const [
                    'Order, degree, and variable separable equations',
                    'First-order linear differential equations',
                    'Simple applications in circuits and mechanics',
                  ],
          ),
        ],
      ),
      _SubjectTemplate(
        name: isFirst ? 'Applied Physics I' : 'Applied Physics II',
        credits: 4,
        units: [
          _UnitTemplate(
            isFirst ? 'Units, Dimensions & Kinematics' : 'Wave Motion & Optics',
            isFirst
                ? const [
                    'SI units, dimensional analysis, and error limits',
                    'Scalars, vectors, and projectile motion',
                    'Circular motion and centripetal acceleration',
                  ]
                : const [
                    'Simple harmonic motion and resonance',
                    'Reflection, refraction, and total internal reflection',
                    'Optical fibers, lasers, and interference basics',
                  ],
          ),
          _UnitTemplate(
            isFirst ? 'Work, Power & Properties of Matter' : 'Electrostatics & Magnetism',
            isFirst
                ? const [
                    'Work-energy theorem and conservation laws',
                    'Elasticity, stress-strain curve, and moduli',
                    'Surface tension, capillarity, and viscosity',
                  ]
                : const [
                    'Coulomb’s law, electric field, and capacitors',
                    'Ohm’s law, Kirchhoff’s rules, and heating effect',
                    'Faraday’s laws and electromagnetic induction',
                  ],
          ),
          _UnitTemplate(
            isFirst ? 'Heat & Thermometry' : 'Semiconductor Physics',
            isFirst
                ? const [
                    'Temperature scales and thermal expansion',
                    'Conduction, convection, and radiation',
                    'Specific heat and isothermal/adiabatic processes',
                  ]
                : const [
                    'Intrinsic and extrinsic semiconductors',
                    'Energy band diagrams and PN junction basics',
                    'Solar cells, LEDs, and photodiode overview',
                  ],
          ),
        ],
      ),
      _SubjectTemplate(
        name: isFirst ? 'Applied Chemistry' : 'Engineering Mechanics',
        credits: 3,
        units: [
          _UnitTemplate(
            isFirst ? 'Atomic Structure & Water Treatment' : 'Force Systems & Equilibrium',
            isFirst
                ? const [
                    'Quantum numbers and chemical bonding',
                    'Hardness of water, EDTA, and softening methods',
                    'Boiler feed water troubles and remedies',
                  ]
                : const [
                    'Resolution of coplanar concurrent forces',
                    'Lami’s theorem and free-body diagrams',
                    'Moments, couples, and Varignon’s theorem',
                  ],
          ),
          _UnitTemplate(
            isFirst ? 'Corrosion & Electrochemistry' : 'Friction & Centroid',
            isFirst
                ? const [
                    'Types of corrosion and prevention techniques',
                    'Electrolysis, cells, and industrial batteries',
                    'pH scale, buffers, and indicators',
                  ]
                : const [
                    'Laws of dry friction and angle of repose',
                    'Equilibrium on inclined planes and ladder friction',
                    'Centroid and moment of inertia of standard shapes',
                  ],
          ),
          _UnitTemplate(
            isFirst ? 'Fuels, Lubricants & Polymers' : 'Simple Lifting Machines',
            isFirst
                ? const [
                    'Calorific value and classification of fuels',
                    'Properties and testing of industrial lubricants',
                    'Plastics, elastomers, and composite materials',
                  ]
                : const [
                    'Mechanical advantage, velocity ratio, and efficiency',
                    'Law of a machine and self-locking condition',
                    'Differential wheel-and-axle and pulley systems',
                  ],
          ),
        ],
      ),
      _SubjectTemplate(
        name: isFirst ? 'Communication Skills in English' : 'Introduction to IT Systems',
        credits: 3,
        units: [
          _UnitTemplate(
            isFirst ? 'Technical Reading & Grammar' : 'Computer Hardware & OS',
            isFirst
                ? const [
                    'Parts of speech, tenses, and active/passive voice',
                    'Vocabulary building and technical comprehension',
                    'Common sentence errors in formal writing',
                  ]
                : const [
                    'CPU, memory, storage, and peripheral architecture',
                    'Operating system basics and file management',
                    'Linux shell essentials for diploma students',
                  ],
          ),
          _UnitTemplate(
            isFirst ? 'Workplace Writing' : 'Networking & Web Fundamentals',
            isFirst
                ? const [
                    'Formal emails, applications, and notices',
                    'Resume structure and technical reports',
                    'Precis writing and meeting minutes',
                  ]
                : const [
                    'LAN, WAN, IP addresses, and DNS overview',
                    'HTML5 and basic CSS page structure',
                    'Cyber hygiene and safe browsing practices',
                  ],
          ),
          _UnitTemplate(
            isFirst ? 'Speaking & Presentations' : 'Office Productivity Tools',
            isFirst
                ? const [
                    'Body language, tone, and active listening',
                    'Group discussions and interview preparation',
                    'Slide design for technical presentations',
                  ]
                : const [
                    'Word formatting and technical documentation',
                    'Spreadsheet formulas, sorting, and charts',
                    'Collaborative cloud documents and PDFs',
                  ],
          ),
        ],
      ),
    ];
  }

  List<_SubjectTemplate> _genericCoreSubjects({
    required String branch,
    required int semester,
  }) {
    return <_SubjectTemplate>[
      _SubjectTemplate(
        name: '$branch Core I (Sem $semester)',
        credits: 4,
        units: const [
          _UnitTemplate('Core Principles & Fundamentals', [
            'Scope, terminology, and governing standards',
            'Classification of systems and components',
            'Basic numerical problems and unit checks',
          ]),
          _UnitTemplate('Design & Analysis Methods', [
            'Step-by-step analytical modeling',
            'Performance parameters and efficiency curves',
            'Safety factors and practical constraints',
          ]),
          _UnitTemplate('Testing & Applications', [
            'Laboratory testing procedure and instrumentation',
            'Industrial case studies and best practices',
            'Maintenance checks and troubleshooting guide',
          ]),
        ],
      ),
      _SubjectTemplate(
        name: '$branch Core II (Sem $semester)',
        credits: 4,
        units: const [
          _UnitTemplate('System Architecture', [
            'Block diagrams and functional workflow',
            'Material and component selection criteria',
            'Quality assurance benchmarks',
          ]),
          _UnitTemplate('Applied Calculations', [
            'Standard formulas and worked exam examples',
            'Tolerance, loss, and optimization calculations',
            'Interpretation of graphs and data sheets',
          ]),
          _UnitTemplate('Field Operations & Safety', [
            'Installation and commissioning checklist',
            'Fault diagnosis workflow',
            'Workplace safety codes and documentation',
          ]),
        ],
      ),
      const _SubjectTemplate(
        name: 'Engineering Economics & Project Skills',
        credits: 3,
        units: [
          _UnitTemplate('Project Planning & Estimation', [
            'Work breakdown structure and scheduling',
            'Cost estimation and bill of materials',
            'Team roles and milestone tracking',
          ]),
          _UnitTemplate('Quality & Standards', [
            'BIS/ISO standards overview for Indian industry',
            'Total quality management principles',
            'Environmental and sustainability compliance',
          ]),
          _UnitTemplate('Entrepreneurship & Ethics', [
            'Startup opportunities and MSME basics in Bihar',
            'Professional ethics and intellectual property',
            'Preparing concise project reports and vivas',
          ]),
        ],
      ),
    ];
  }
}

class _UnitTemplate {
  const _UnitTemplate(this.title, this.topics);

  final String title;
  final List<String> topics;
}

class _SubjectTemplate {
  const _SubjectTemplate({
    required this.name,
    required this.credits,
    required this.units,
  });

  final String name;
  final double credits;
  final List<_UnitTemplate> units;
}

// ---------------------------------------------------------------------------
// Realistic bundled SBTE Bihar syllabus JSON — Civil Engineering Semester 3
// ---------------------------------------------------------------------------
const Map<String, dynamic> _civilSem3Json = <String, dynamic>{
  'branch': 'Civil Engineering',
  'semester': 3,
  'version': '2025.1',
  'source': 'bundled',
  'subjects': <Map<String, dynamic>>[
    <String, dynamic>{
      'id': 'ce_s3_bc',
      'code': '2015301',
      'name': 'Building Construction',
      'credits': 4,
      'units': <Map<String, dynamic>>[
        <String, dynamic>{
          'unit_number': 1,
          'title': 'Foundations & Site Investigation',
          'topics': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'ce_s3_bc_u1_t1',
              'title': 'Components of a building and load transfer path',
              'summary': 'Substructure, superstructure, and dead/live loads.',
            },
            <String, dynamic>{
              'id': 'ce_s3_bc_u1_t2',
              'title': 'Bearing capacity of soil and shallow foundations',
            },
            <String, dynamic>{
              'id': 'ce_s3_bc_u1_t3',
              'title': 'Isolated, combined, strip, and raft footings',
            },
            <String, dynamic>{
              'id': 'ce_s3_bc_u1_t4',
              'title': 'Deep foundations: pile types and well foundation basics',
            },
            <String, dynamic>{
              'id': 'ce_s3_bc_u1_t5',
              'title': 'Layout marking, trenching, and dewatering methods',
            },
          ],
        },
        <String, dynamic>{
          'unit_number': 2,
          'title': 'Brick & Stone Masonry',
          'topics': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'ce_s3_bc_u2_t1',
              'title': 'Technical terms in brick masonry and mortar types',
            },
            <String, dynamic>{
              'id': 'ce_s3_bc_u2_t2',
              'title': 'English bond vs Flemish bond construction details',
            },
            <String, dynamic>{
              'id': 'ce_s3_bc_u2_t3',
              'title': 'Rubble and ashlar stone masonry joints',
            },
            <String, dynamic>{
              'id': 'ce_s3_bc_u2_t4',
              'title': 'Scaffolding, shoring, and underpinning practices',
            },
          ],
        },
        <String, dynamic>{
          'unit_number': 3,
          'title': 'Doors, Windows, Lintels & Stairs',
          'topics': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'ce_s3_bc_u3_t1',
              'title': 'Types of doors: panelled, flush, glazed, and rolling',
            },
            <String, dynamic>{
              'id': 'ce_s3_bc_u3_t2',
              'title': 'Window fixtures, ventilators, and placement rules',
            },
            <String, dynamic>{
              'id': 'ce_s3_bc_u3_t3',
              'title': 'Arches and RCC lintels over wall openings',
            },
            <String, dynamic>{
              'id': 'ce_s3_bc_u3_t4',
              'title': 'Staircase terminology, dog-legged, and spiral stairs',
            },
          ],
        },
        <String, dynamic>{
          'unit_number': 4,
          'title': 'Floors, Roofs, Damp Proofing & Finishing',
          'topics': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'ce_s3_bc_u4_t1',
              'title': 'Ground and upper floor types: RCC, mosaic, and tile',
            },
            <String, dynamic>{
              'id': 'ce_s3_bc_u4_t2',
              'title': 'Pitched roofs, king-post, and queen-post trusses',
            },
            <String, dynamic>{
              'id': 'ce_s3_bc_u4_t3',
              'title': 'Causes of dampness and DPC materials/treatment',
            },
            <String, dynamic>{
              'id': 'ce_s3_bc_u4_t4',
              'title': 'Plastering, pointing, distempering, and painting defects',
            },
          ],
        },
      ],
    },
    <String, dynamic>{
      'id': 'ce_s3_ct',
      'code': '2015302',
      'name': 'Concrete Technology',
      'credits': 4,
      'units': <Map<String, dynamic>>[
        <String, dynamic>{
          'unit_number': 1,
          'title': 'Cement & Aggregates',
          'topics': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'ce_s3_ct_u1_t1',
              'title': 'Composition of OPC (Bogue compounds) and hydration',
            },
            <String, dynamic>{
              'id': 'ce_s3_ct_u1_t2',
              'title': 'PPC, rapid hardening, and sulphate-resisting cement',
            },
            <String, dynamic>{
              'id': 'ce_s3_ct_u1_t3',
              'title': 'Field and lab tests on cement (fineness, setting, soundness)',
            },
            <String, dynamic>{
              'id': 'ce_s3_ct_u1_t4',
              'title': 'Aggregate grading, sieve analysis, and bulking of sand',
            },
          ],
        },
        <String, dynamic>{
          'unit_number': 2,
          'title': 'Water, Admixtures & Fresh Concrete',
          'topics': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'ce_s3_ct_u2_t1',
              'title': 'Quality of mixing water and water-cement ratio law',
            },
            <String, dynamic>{
              'id': 'ce_s3_ct_u2_t2',
              'title': 'Plasticizers, superplasticizers, retarders, and accelerators',
            },
            <String, dynamic>{
              'id': 'ce_s3_ct_u2_t3',
              'title': 'Workability tests: slump, compacting factor, and Vee-Bee',
            },
            <String, dynamic>{
              'id': 'ce_s3_ct_u2_t4',
              'title': 'Segregation, bleeding, batching, placing, and compaction',
            },
          ],
        },
        <String, dynamic>{
          'unit_number': 3,
          'title': 'Curing, Strength & Durability',
          'topics': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'ce_s3_ct_u3_t1',
              'title': 'Methods of curing and effect of curing period on strength',
            },
            <String, dynamic>{
              'id': 'ce_s3_ct_u3_t2',
              'title': 'Compressive, flexural, and split tensile strength tests',
            },
            <String, dynamic>{
              'id': 'ce_s3_ct_u3_t3',
              'title': 'Non-destructive testing: rebound hammer and UPV',
            },
            <String, dynamic>{
              'id': 'ce_s3_ct_u3_t4',
              'title': 'Creep, shrinkage, permeability, and durability factors',
            },
          ],
        },
        <String, dynamic>{
          'unit_number': 4,
          'title': 'Mix Design & Special Concretes',
          'topics': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'ce_s3_ct_u4_t1',
              'title': 'Nominal mix vs design mix (M15, M20, M25 grades)',
            },
            <String, dynamic>{
              'id': 'ce_s3_ct_u4_t2',
              'title': 'IS 10262 concrete mix design step-by-step method',
            },
            <String, dynamic>{
              'id': 'ce_s3_ct_u4_t3',
              'title': 'Ready-mix concrete (RMC) and self-compacting concrete',
            },
            <String, dynamic>{
              'id': 'ce_s3_ct_u4_t4',
              'title': 'Cold and hot weather concreting precautions',
            },
          ],
        },
      ],
    },
    <String, dynamic>{
      'id': 'ce_s3_mom',
      'code': '2015303',
      'name': 'Mechanics of Materials',
      'credits': 4,
      'units': <Map<String, dynamic>>[
        <String, dynamic>{
          'unit_number': 1,
          'title': 'Simple Stress, Strain & Elastic Constants',
          'topics': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'ce_s3_mom_u1_t1',
              'title': 'Stress-strain curve for mild steel and brittle materials',
            },
            <String, dynamic>{
              'id': 'ce_s3_mom_u1_t2',
              'title': 'Stepped bars, composite sections, and elongation',
            },
            <String, dynamic>{
              'id': 'ce_s3_mom_u1_t3',
              'title': 'Thermal stresses and strains in restrained bars',
            },
            <String, dynamic>{
              'id': 'ce_s3_mom_u1_t4',
              'title': 'Relations among E, G, K, and Poisson’s ratio',
            },
          ],
        },
        <String, dynamic>{
          'unit_number': 2,
          'title': 'Shear Force & Bending Moment Diagrams',
          'topics': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'ce_s3_mom_u2_t1',
              'title': 'Types of beams, supports, and point/UDL loads',
            },
            <String, dynamic>{
              'id': 'ce_s3_mom_u2_t2',
              'title': 'SFD and BMD for cantilever beams',
            },
            <String, dynamic>{
              'id': 'ce_s3_mom_u2_t3',
              'title': 'SFD and BMD for simply supported beams with UVL',
            },
            <String, dynamic>{
              'id': 'ce_s3_mom_u2_t4',
              'title': 'Overhanging beams and point of contraflexure',
            },
          ],
        },
        <String, dynamic>{
          'unit_number': 3,
          'title': 'Bending & Shear Stresses in Beams',
          'topics': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'ce_s3_mom_u3_t1',
              'title': 'Pure bending equation and neutral axis derivation',
            },
            <String, dynamic>{
              'id': 'ce_s3_mom_u3_t2',
              'title': 'Section modulus for rectangular, circular, and I-sections',
            },
            <String, dynamic>{
              'id': 'ce_s3_mom_u3_t3',
              'title': 'Shear stress distribution across beam cross-sections',
            },
            <String, dynamic>{
              'id': 'ce_s3_mom_u3_t4',
              'title': 'Combined direct and bending stress (middle-third rule)',
            },
          ],
        },
        <String, dynamic>{
          'unit_number': 4,
          'title': 'Deflection, Torsion & Columns',
          'topics': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'ce_s3_mom_u4_t1',
              'title': 'Slope and deflection using Macaulay’s method',
            },
            <String, dynamic>{
              'id': 'ce_s3_mom_u4_t2',
              'title': 'Torsion formula for solid and hollow circular shafts',
            },
            <String, dynamic>{
              'id': 'ce_s3_mom_u4_t3',
              'title': 'Euler’s buckling load for columns and end conditions',
            },
            <String, dynamic>{
              'id': 'ce_s3_mom_u4_t4',
              'title': 'Rankine’s formula and slenderness ratio',
            },
          ],
        },
      ],
    },
    <String, dynamic>{
      'id': 'ce_s3_sur',
      'code': '2015304',
      'name': 'Surveying',
      'credits': 4,
      'units': <Map<String, dynamic>>[
        <String, dynamic>{
          'unit_number': 1,
          'title': 'Chain & Compass Surveying',
          'topics': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'ce_s3_sur_u1_t1',
              'title': 'Principles of surveying and plane vs geodetic survey',
            },
            <String, dynamic>{
              'id': 'ce_s3_sur_u1_t2',
              'title': 'Ranging, chaining errors, and tape corrections',
            },
            <String, dynamic>{
              'id': 'ce_s3_sur_u1_t3',
              'title': 'Prismatic compass, WCB vs RB, and magnetic declination',
            },
            <String, dynamic>{
              'id': 'ce_s3_sur_u1_t4',
              'title': 'Local attraction detection and bearing correction',
            },
          ],
        },
        <String, dynamic>{
          'unit_number': 2,
          'title': 'Levelling & Contouring',
          'topics': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'ce_s3_sur_u2_t1',
              'title': 'Dumpy level temporary adjustments and levelling staff',
            },
            <String, dynamic>{
              'id': 'ce_s3_sur_u2_t2',
              'title': 'HI method vs Rise-and-Fall method with checks',
            },
            <String, dynamic>{
              'id': 'ce_s3_sur_u2_t3',
              'title': 'Curvature, refraction corrections, and reciprocal levelling',
            },
            <String, dynamic>{
              'id': 'ce_s3_sur_u2_t4',
              'title': 'Characteristics of contours and interpolation methods',
            },
          ],
        },
        <String, dynamic>{
          'unit_number': 3,
          'title': 'Theodolite & Traverse Surveying',
          'topics': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'ce_s3_sur_u3_t1',
              'title': 'Transit theodolite components and fundamental axes',
            },
            <String, dynamic>{
              'id': 'ce_s3_sur_u3_t2',
              'title': 'Horizontal angle measurement by repetition and reiteration',
            },
            <String, dynamic>{
              'id': 'ce_s3_sur_u3_t3',
              'title': 'Latitude, departure, and Bowditch closing error rule',
            },
            <String, dynamic>{
              'id': 'ce_s3_sur_u3_t4',
              'title': 'Tacheometry basics and stadia constants',
            },
          ],
        },
        <String, dynamic>{
          'unit_number': 4,
          'title': 'Plane Table & Modern Surveying',
          'topics': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'ce_s3_sur_u4_t1',
              'title': 'Radiation, intersection, traversing, and resection',
            },
            <String, dynamic>{
              'id': 'ce_s3_sur_u4_t2',
              'title': 'Total Station setup, functions, and field workflow',
            },
            <String, dynamic>{
              'id': 'ce_s3_sur_u4_t3',
              'title': 'GPS/GNSS positioning and DGPS overview',
            },
            <String, dynamic>{
              'id': 'ce_s3_sur_u4_t4',
              'title': 'Planimeter and Simpson’s/trapezoidal area rules',
            },
          ],
        },
      ],
    },
    <String, dynamic>{
      'id': 'ce_s3_hyd',
      'code': '2015305',
      'name': 'Hydraulics',
      'credits': 4,
      'units': <Map<String, dynamic>>[
        <String, dynamic>{
          'unit_number': 1,
          'title': 'Fluid Properties & Hydrostatic Pressure',
          'topics': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'ce_s3_hyd_u1_t1',
              'title': 'Density, specific weight, viscosity, and capillarity',
            },
            <String, dynamic>{
              'id': 'ce_s3_hyd_u1_t2',
              'title': 'Gauge, atmospheric, vacuum, and absolute pressure',
            },
            <String, dynamic>{
              'id': 'ce_s3_hyd_u1_t3',
              'title': 'Piezometer, U-tube, and differential manometers',
            },
            <String, dynamic>{
              'id': 'ce_s3_hyd_u1_t4',
              'title': 'Total pressure and center of pressure on gates',
            },
          ],
        },
        <String, dynamic>{
          'unit_number': 2,
          'title': 'Fluid Flow & Discharge Measurement',
          'topics': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'ce_s3_hyd_u2_t1',
              'title': 'Laminar vs turbulent flow and Reynolds number',
            },
            <String, dynamic>{
              'id': 'ce_s3_hyd_u2_t2',
              'title': 'Continuity equation and Bernoulli’s theorem',
            },
            <String, dynamic>{
              'id': 'ce_s3_hyd_u2_t3',
              'title': 'Venturimeter, orifice meter, and pitot tube',
            },
            <String, dynamic>{
              'id': 'ce_s3_hyd_u2_t4',
              'title': 'Discharge over rectangular and triangular notches',
            },
          ],
        },
        <String, dynamic>{
          'unit_number': 3,
          'title': 'Flow Through Pipes & Open Channels',
          'topics': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'ce_s3_hyd_u3_t1',
              'title': 'Darcy-Weisbach friction formula and minor losses',
            },
            <String, dynamic>{
              'id': 'ce_s3_hyd_u3_t2',
              'title': 'Hydraulic gradient line (HGL) and total energy line',
            },
            <String, dynamic>{
              'id': 'ce_s3_hyd_u3_t3',
              'title': 'Chezy’s and Manning’s formulas for open channels',
            },
            <String, dynamic>{
              'id': 'ce_s3_hyd_u3_t4',
              'title': 'Most economical rectangular and trapezoidal sections',
            },
          ],
        },
        <String, dynamic>{
          'unit_number': 4,
          'title': 'Hydraulic Machines',
          'topics': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'ce_s3_hyd_u4_t1',
              'title': 'Impulse vs reaction turbines (Pelton and Francis)',
            },
            <String, dynamic>{
              'id': 'ce_s3_hyd_u4_t2',
              'title': 'Centrifugal pump parts, priming, and cavitation',
            },
            <String, dynamic>{
              'id': 'ce_s3_hyd_u4_t3',
              'title': 'Reciprocating pump working and air vessels',
            },
            <String, dynamic>{
              'id': 'ce_s3_hyd_u4_t4',
              'title': 'Hydraulic jump fundamentals and energy dissipation',
            },
          ],
        },
      ],
    },
  ],
};

// ---------------------------------------------------------------------------
// Realistic bundled SBTE Bihar syllabus JSON — CSE Semester 3
// ---------------------------------------------------------------------------
const Map<String, dynamic> _cseSem3Json = <String, dynamic>{
  'branch': 'Computer Science & Engineering',
  'semester': 3,
  'version': '2025.1',
  'source': 'bundled',
  'subjects': <Map<String, dynamic>>[
    <String, dynamic>{
      'id': 'cse_s3_dsa',
      'code': '2018301',
      'name': 'Data Structures Using C',
      'credits': 4,
      'units': <Map<String, dynamic>>[
        <String, dynamic>{
          'unit_number': 1,
          'title': 'Algorithms, Complexity & Arrays',
          'topics': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'cse_s3_dsa_u1_t1',
              'title': 'Linear vs non-linear data structures and ADTs',
              'summary': 'Classification and practical selection criteria.',
            },
            <String, dynamic>{
              'id': 'cse_s3_dsa_u1_t2',
              'title': 'Time and space complexity (Big-O, Omega, Theta)',
            },
            <String, dynamic>{
              'id': 'cse_s3_dsa_u1_t3',
              'title': '1D/2D array memory addressing and sparse matrices',
            },
            <String, dynamic>{
              'id': 'cse_s3_dsa_u1_t4',
              'title': 'Linear search and binary search analysis',
            },
          ],
        },
        <String, dynamic>{
          'unit_number': 2,
          'title': 'Stacks & Queues',
          'topics': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'cse_s3_dsa_u2_t1',
              'title': 'Stack push/pop operations and overflow/underflow',
            },
            <String, dynamic>{
              'id': 'cse_s3_dsa_u2_t2',
              'title': 'Infix to postfix conversion and postfix evaluation',
            },
            <String, dynamic>{
              'id': 'cse_s3_dsa_u2_t3',
              'title': 'Recursion, call stack, and Tower of Hanoi',
            },
            <String, dynamic>{
              'id': 'cse_s3_dsa_u2_t4',
              'title': 'Simple, circular, deque, and priority queues',
            },
          ],
        },
        <String, dynamic>{
          'unit_number': 3,
          'title': 'Linked Lists',
          'topics': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'cse_s3_dsa_u3_t1',
              'title': 'Singly linked list insertion, deletion, and reversal',
            },
            <String, dynamic>{
              'id': 'cse_s3_dsa_u3_t2',
              'title': 'Doubly linked list operations and pointer updates',
            },
            <String, dynamic>{
              'id': 'cse_s3_dsa_u3_t3',
              'title': 'Circular linked list applications (round-robin)',
            },
            <String, dynamic>{
              'id': 'cse_s3_dsa_u3_t4',
              'title': 'Implementing stack and queue using linked lists',
            },
          ],
        },
        <String, dynamic>{
          'unit_number': 4,
          'title': 'Trees, Graphs & Sorting',
          'topics': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'cse_s3_dsa_u4_t1',
              'title': 'Binary tree traversals: preorder, inorder, postorder',
            },
            <String, dynamic>{
              'id': 'cse_s3_dsa_u4_t2',
              'title': 'Binary Search Tree (BST) search, insert, and delete',
            },
            <String, dynamic>{
              'id': 'cse_s3_dsa_u4_t3',
              'title': 'Graph representations, BFS, and DFS traversals',
            },
            <String, dynamic>{
              'id': 'cse_s3_dsa_u4_t4',
              'title': 'Bubble, selection, insertion, merge, and quick sort',
            },
          ],
        },
      ],
    },
    <String, dynamic>{
      'id': 'cse_s3_coa',
      'code': '2018302',
      'name': 'Computer Organization & Architecture',
      'credits': 4,
      'units': <Map<String, dynamic>>[
        <String, dynamic>{
          'unit_number': 1,
          'title': 'Digital Logic & Data Representation',
          'topics': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'cse_s3_coa_u1_t1',
              'title': 'Signed magnitude, 1’s and 2’s complement arithmetic',
            },
            <String, dynamic>{
              'id': 'cse_s3_coa_u1_t2',
              'title': 'Booth’s multiplication algorithm overview',
            },
            <String, dynamic>{
              'id': 'cse_s3_coa_u1_t3',
              'title': 'IEEE 754 floating-point number representation',
            },
            <String, dynamic>{
              'id': 'cse_s3_coa_u1_t4',
              'title': 'Register transfer language (RTL) and micro-operations',
            },
          ],
        },
        <String, dynamic>{
          'unit_number': 2,
          'title': 'CPU Organization & Instruction Cycle',
          'topics': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'cse_s3_coa_u2_t1',
              'title': 'Von Neumann vs Harvard architecture',
            },
            <String, dynamic>{
              'id': 'cse_s3_coa_u2_t2',
              'title': 'General register, stack, and accumulator CPU designs',
            },
            <String, dynamic>{
              'id': 'cse_s3_coa_u2_t3',
              'title': 'Addressing modes: immediate, direct, indirect, indexed',
            },
            <String, dynamic>{
              'id': 'cse_s3_coa_u2_t4',
              'title': 'Hardwired vs microprogrammed control unit and pipelining',
            },
          ],
        },
        <String, dynamic>{
          'unit_number': 3,
          'title': 'Memory Hierarchy & Cache',
          'topics': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'cse_s3_coa_u3_t1',
              'title': 'RAM, ROM, SRAM vs DRAM characteristics',
            },
            <String, dynamic>{
              'id': 'cse_s3_coa_u3_t2',
              'title': 'Cache mapping: direct, associative, set-associative',
            },
            <String, dynamic>{
              'id': 'cse_s3_coa_u3_t3',
              'title': 'Write-through vs write-back and cache hit ratio',
            },
            <String, dynamic>{
              'id': 'cse_s3_coa_u3_t4',
              'title': 'Virtual memory, paging, and TLB basics',
            },
          ],
        },
        <String, dynamic>{
          'unit_number': 4,
          'title': 'Input-Output Organization',
          'topics': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'cse_s3_coa_u4_t1',
              'title': 'Programmed I/O vs interrupt-driven I/O',
            },
            <String, dynamic>{
              'id': 'cse_s3_coa_u4_t2',
              'title': 'Direct Memory Access (DMA) controller workflow',
            },
            <String, dynamic>{
              'id': 'cse_s3_coa_u4_t3',
              'title': 'Interrupt priority and daisy chaining',
            },
            <String, dynamic>{
              'id': 'cse_s3_coa_u4_t4',
              'title': 'RISC vs CISC processors comparison',
            },
          ],
        },
      ],
    },
    <String, dynamic>{
      'id': 'cse_s3_dbms',
      'code': '2018303',
      'name': 'Database Management System',
      'credits': 4,
      'units': <Map<String, dynamic>>[
        <String, dynamic>{
          'unit_number': 1,
          'title': 'Database Concepts & ER Modeling',
          'topics': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'cse_s3_dbms_u1_t1',
              'title': 'File system drawbacks and three-schema architecture',
            },
            <String, dynamic>{
              'id': 'cse_s3_dbms_u1_t2',
              'title': 'Entities, attributes, cardinality, and ER diagrams',
            },
            <String, dynamic>{
              'id': 'cse_s3_dbms_u1_t3',
              'title': 'Primary, candidate, super, and foreign keys',
            },
            <String, dynamic>{
              'id': 'cse_s3_dbms_u1_t4',
              'title': 'Relational algebra operations (select, project, join)',
            },
          ],
        },
        <String, dynamic>{
          'unit_number': 2,
          'title': 'SQL & Relational Queries',
          'topics': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'cse_s3_dbms_u2_t1',
              'title': 'DDL, DML, DCL, and TCL commands with constraints',
            },
            <String, dynamic>{
              'id': 'cse_s3_dbms_u2_t2',
              'title': 'Aggregate functions, GROUP BY, HAVING, and ORDER BY',
            },
            <String, dynamic>{
              'id': 'cse_s3_dbms_u2_t3',
              'title': 'Inner, left, right, full, and self joins',
            },
            <String, dynamic>{
              'id': 'cse_s3_dbms_u2_t4',
              'title': 'Subqueries, views, and SQL triggers basics',
            },
          ],
        },
        <String, dynamic>{
          'unit_number': 3,
          'title': 'Functional Dependencies & Normalization',
          'topics': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'cse_s3_dbms_u3_t1',
              'title': 'Insertion, update, and deletion anomalies',
            },
            <String, dynamic>{
              'id': 'cse_s3_dbms_u3_t2',
              'title': 'Functional dependencies and attribute closure',
            },
            <String, dynamic>{
              'id': 'cse_s3_dbms_u3_t3',
              'title': '1NF, 2NF, 3NF, and BCNF decomposition',
            },
            <String, dynamic>{
              'id': 'cse_s3_dbms_u3_t4',
              'title': 'Lossless join and dependency preservation',
            },
          ],
        },
        <String, dynamic>{
          'unit_number': 4,
          'title': 'Transactions, Concurrency & Indexing',
          'topics': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'cse_s3_dbms_u4_t1',
              'title': 'ACID properties and transaction state diagram',
            },
            <String, dynamic>{
              'id': 'cse_s3_dbms_u4_t2',
              'title': 'Serializability, two-phase locking (2PL), and deadlock',
            },
            <String, dynamic>{
              'id': 'cse_s3_dbms_u4_t3',
              'title': 'Log-based recovery and checkpoints',
            },
            <String, dynamic>{
              'id': 'cse_s3_dbms_u4_t4',
              'title': 'B-Tree and B+ Tree indexing fundamentals',
            },
          ],
        },
      ],
    },
    <String, dynamic>{
      'id': 'cse_s3_oop',
      'code': '2018304',
      'name': 'Object-Oriented Programming Using C++',
      'credits': 4,
      'units': <Map<String, dynamic>>[
        <String, dynamic>{
          'unit_number': 1,
          'title': 'OOP Concepts, Classes & Objects',
          'topics': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'cse_s3_oop_u1_t1',
              'title': 'Procedural vs OOP, encapsulation, and abstraction',
            },
            <String, dynamic>{
              'id': 'cse_s3_oop_u1_t2',
              'title': 'Access specifiers, member functions, and inline code',
            },
            <String, dynamic>{
              'id': 'cse_s3_oop_u1_t3',
              'title': 'Static members, friend functions, and this pointer',
            },
            <String, dynamic>{
              'id': 'cse_s3_oop_u1_t4',
              'title': 'Constructors, copy constructor, and destructors',
            },
          ],
        },
        <String, dynamic>{
          'unit_number': 2,
          'title': 'Function & Operator Overloading',
          'topics': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'cse_s3_oop_u2_t1',
              'title': 'Function overloading and default arguments',
            },
            <String, dynamic>{
              'id': 'cse_s3_oop_u2_t2',
              'title': 'Unary and binary operator overloading',
            },
            <String, dynamic>{
              'id': 'cse_s3_oop_u2_t3',
              'title': 'Type conversion: basic-to-class and class-to-class',
            },
            <String, dynamic>{
              'id': 'cse_s3_oop_u2_t4',
              'title': 'Dynamic memory management using new and delete',
            },
          ],
        },
        <String, dynamic>{
          'unit_number': 3,
          'title': 'Inheritance & Polymorphism',
          'topics': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'cse_s3_oop_u3_t1',
              'title': 'Single, multilevel, multiple, and hybrid inheritance',
            },
            <String, dynamic>{
              'id': 'cse_s3_oop_u3_t2',
              'title': 'Diamond problem and virtual base classes',
            },
            <String, dynamic>{
              'id': 'cse_s3_oop_u3_t3',
              'title': 'Compile-time vs runtime polymorphism and virtual functions',
            },
            <String, dynamic>{
              'id': 'cse_s3_oop_u3_t4',
              'title': 'Pure virtual functions and abstract classes',
            },
          ],
        },
        <String, dynamic>{
          'unit_number': 4,
          'title': 'Templates, Exceptions & File I/O',
          'topics': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'cse_s3_oop_u4_t1',
              'title': 'Function templates and class templates',
            },
            <String, dynamic>{
              'id': 'cse_s3_oop_u4_t2',
              'title': 'Exception handling using try, throw, and catch',
            },
            <String, dynamic>{
              'id': 'cse_s3_oop_u4_t3',
              'title': 'File streams: ifstream, ofstream, and fstream modes',
            },
            <String, dynamic>{
              'id': 'cse_s3_oop_u4_t4',
              'title': 'STL overview: vector, list, stack, and map',
            },
          ],
        },
      ],
    },
    <String, dynamic>{
      'id': 'cse_s3_os',
      'code': '2018305',
      'name': 'Operating Systems',
      'credits': 4,
      'units': <Map<String, dynamic>>[
        <String, dynamic>{
          'unit_number': 1,
          'title': 'OS Structures & Process Management',
          'topics': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'cse_s3_os_u1_t1',
              'title': 'Batch, time-sharing, real-time, and distributed OS',
            },
            <String, dynamic>{
              'id': 'cse_s3_os_u1_t2',
              'title': 'System calls, kernel mode vs user mode',
            },
            <String, dynamic>{
              'id': 'cse_s3_os_u1_t3',
              'title': 'Process states, PCB, and context switching',
            },
            <String, dynamic>{
              'id': 'cse_s3_os_u1_t4',
              'title': 'Threads, multithreading models, and IPC basics',
            },
          ],
        },
        <String, dynamic>{
          'unit_number': 2,
          'title': 'CPU Scheduling & Synchronization',
          'topics': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'cse_s3_os_u2_t1',
              'title': 'FCFS, SJF, SRTF, priority, and Round-Robin scheduling',
            },
            <String, dynamic>{
              'id': 'cse_s3_os_u2_t2',
              'title': 'Critical section problem, race condition, and mutex',
            },
            <String, dynamic>{
              'id': 'cse_s3_os_u2_t3',
              'title': 'Semaphores and producer-consumer problem',
            },
            <String, dynamic>{
              'id': 'cse_s3_os_u2_t4',
              'title': 'Dining philosophers and readers-writers overview',
            },
          ],
        },
        <String, dynamic>{
          'unit_number': 3,
          'title': 'Deadlocks & Memory Management',
          'topics': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'cse_s3_os_u3_t1',
              'title': 'Coffman conditions for deadlock and RAG diagram',
            },
            <String, dynamic>{
              'id': 'cse_s3_os_u3_t2',
              'title': 'Banker’s algorithm for deadlock avoidance',
            },
            <String, dynamic>{
              'id': 'cse_s3_os_u3_t3',
              'title': 'Contiguous allocation, first/best/worst fit',
            },
            <String, dynamic>{
              'id': 'cse_s3_os_u3_t4',
              'title': 'Paging, segmentation, and fragmentation',
            },
          ],
        },
        <String, dynamic>{
          'unit_number': 4,
          'title': 'Virtual Memory, Disk & File Systems',
          'topics': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'cse_s3_os_u4_t1',
              'title': 'Demand paging, page faults, and thrashing',
            },
            <String, dynamic>{
              'id': 'cse_s3_os_u4_t2',
              'title': 'FIFO, LRU, and Optimal page replacement algorithms',
            },
            <String, dynamic>{
              'id': 'cse_s3_os_u4_t3',
              'title': 'Disk scheduling: FCFS, SSTF, SCAN, and C-SCAN',
            },
            <String, dynamic>{
              'id': 'cse_s3_os_u4_t4',
              'title': 'File allocation methods and directory structures',
            },
          ],
        },
      ],
    },
  ],
};
