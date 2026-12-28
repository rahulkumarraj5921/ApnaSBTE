import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../models/calculator_model.dart';
import '../providers/calculator_provider.dart';

/// Offline SGPA, CGPA, and Percentage calculator with persistent local history.
class CalculatorScreen extends StatelessWidget {
  const CalculatorScreen({
    super.key,
    this.showBackButton = true,
  });

  final bool showBackButton;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: showBackButton,
          title: const Text('SGPA & % Calc'),
          bottom: TabBar(
            labelColor: colorScheme.primary,
            unselectedLabelColor: colorScheme.onSurfaceVariant,
            indicatorColor: colorScheme.primary,
            indicatorWeight: 3,
            tabs: const [
              Tab(text: 'SGPA'),
              Tab(text: 'CGPA'),
              Tab(text: '% Converter'),
            ],
          ),
        ),
        body: SafeArea(
          top: false,
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: const TabBarView(
                children: [
                  _SgpaTab(),
                  _CgpaTab(),
                  _PercentageConverterTab(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SgpaRowData {
  _SgpaRowData({
    required this.nameController,
    required this.creditsController,
    required this.marksController,
    this.gradePoint = 8,
  });

  final TextEditingController nameController;
  final TextEditingController creditsController;
  final TextEditingController marksController;
  int gradePoint;

  void dispose() {
    nameController.dispose();
    creditsController.dispose();
    marksController.dispose();
  }
}

class _SgpaTab extends ConsumerStatefulWidget {
  const _SgpaTab();

  @override
  ConsumerState<_SgpaTab> createState() => _SgpaTabState();
}

class _SgpaTabState extends ConsumerState<_SgpaTab> {
  final List<_SgpaRowData> _rows = <_SgpaRowData>[];
  bool _useMarksMode = false;

  @override
  void initState() {
    super.initState();
    for (var i = 1; i <= 5; i++) {
      _rows.add(_newRow('Subject $i'));
    }
  }

  _SgpaRowData _newRow(String label) {
    return _SgpaRowData(
      nameController: TextEditingController(text: label),
      creditsController: TextEditingController(text: '4'),
      marksController: TextEditingController(),
    );
  }

  @override
  void dispose() {
    for (final row in _rows) {
      row.dispose();
    }
    super.dispose();
  }

  ({double sgpa, double totalCredits}) _compute() {
    var weightedSum = 0.0;
    var creditSum = 0.0;
    for (final row in _rows) {
      final credits = double.tryParse(row.creditsController.text.trim()) ?? 0.0;
      if (credits <= 0) continue;
      final point = _useMarksMode
          ? (double.tryParse(row.marksController.text.trim()) != null
              ? gradeFromMarks(
                  double.parse(row.marksController.text.trim()),
                ).point
              : 0)
          : row.gradePoint;
      weightedSum += credits * point;
      creditSum += credits;
    }
    final sgpa = creditSum <= 0 ? 0.0 : (weightedSum / creditSum);
    return (sgpa: sgpa, totalCredits: creditSum);
  }

  Future<void> _saveToHistory() async {
    final result = _compute();
    if (result.totalCredits <= 0) return;

    await ref.read(calculatorHistoryProvider.notifier).saveEntry(
          kind: 'SGPA',
          title: 'Semester SGPA (${_rows.length} subjects)',
          resultLabel: result.sgpa.toStringAsFixed(2),
          detail:
              'Total Credits: ${result.totalCredits.toStringAsFixed(result.totalCredits % 1 == 0 ? 0 : 1)}',
        );
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('SGPA saved to history'),
          duration: Duration(seconds: 2),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final result = _compute();

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.xxl,
      ),
      children: [
        _ResultBanner(
          title: 'Live Semester SGPA',
          primaryValue: result.sgpa.toStringAsFixed(2),
          subtitle:
              'Total Credits: ${result.totalCredits.toStringAsFixed(result.totalCredits % 1 == 0 ? 0 : 1)}',
          onSave: result.totalCredits > 0 ? _saveToHistory : null,
        ),
        const SizedBox(height: AppSpacing.md),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment<bool>(
              value: false,
              icon: Icon(Icons.grade_outlined, size: 16),
              label: Text('By Grade'),
            ),
            ButtonSegment<bool>(
              value: true,
              icon: Icon(Icons.pin_outlined, size: 16),
              label: Text('By Marks'),
            ),
          ],
          selected: <bool>{_useMarksMode},
          onSelectionChanged: (selection) {
            if (selection.isEmpty) return;
            setState(() => _useMarksMode = selection.first);
          },
        ),
        const SizedBox(height: AppSpacing.md),
        for (var i = 0; i < _rows.length; i++) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _rows[i].nameController,
                          decoration: const InputDecoration(
                            labelText: 'Subject',
                            isDense: true,
                          ),
                        ),
                      ),
                      if (_rows.length > 1)
                        IconButton(
                          tooltip: 'Remove subject',
                          onPressed: () {
                            setState(() {
                              final removed = _rows.removeAt(i);
                              removed.dispose();
                            });
                          },
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            color: colorScheme.error,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: _rows[i].creditsController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Credits',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        flex: 3,
                        child: _useMarksMode
                            ? TextField(
                                controller: _rows[i].marksController,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                onChanged: (_) => setState(() {}),
                                decoration: InputDecoration(
                                  labelText: 'Marks (0-100)',
                                  isDense: true,
                                  suffixText: double.tryParse(
                                            _rows[i]
                                                .marksController
                                                .text
                                                .trim(),
                                          ) !=
                                          null
                                      ? gradeFromMarks(
                                          double.parse(
                                            _rows[i]
                                                .marksController
                                                .text
                                                .trim(),
                                          ),
                                        ).label
                                      : null,
                                ),
                              )
                            : InputDecorator(
                                decoration: const InputDecoration(
                                  labelText: 'Grade',
                                  isDense: true,
                                  contentPadding: EdgeInsets.symmetric(
                                    horizontal: AppSpacing.sm,
                                    vertical: 4,
                                  ),
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<int>(
                                    value: _rows[i].gradePoint,
                                    isDense: true,
                                    isExpanded: true,
                                    items: [
                                      for (final grade in kGradeScale)
                                        DropdownMenuItem<int>(
                                          value: grade.point,
                                          child: Text(
                                            '${grade.label} (${grade.point})',
                                          ),
                                        ),
                                    ],
                                    onChanged: (value) {
                                      if (value != null) {
                                        setState(
                                          () => _rows[i].gradePoint = value,
                                        );
                                      }
                                    },
                                  ),
                                ),
                              ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        OutlinedButton.icon(
          onPressed: () {
            setState(() => _rows.add(_newRow('Subject ${_rows.length + 1}')));
          },
          icon: const Icon(Icons.add_rounded),
          label: const Text('Add Subject Row'),
        ),
        const SizedBox(height: AppSpacing.xl),
        const _HistorySection(),
      ],
    );
  }
}

class _CgpaTab extends ConsumerStatefulWidget {
  const _CgpaTab();

  @override
  ConsumerState<_CgpaTab> createState() => _CgpaTabState();
}

class _CgpaTabState extends ConsumerState<_CgpaTab> {
  late final List<TextEditingController> _sgpaControllers;
  late final List<TextEditingController> _creditControllers;

  @override
  void initState() {
    super.initState();
    _sgpaControllers = List<TextEditingController>.generate(
      6,
      (_) => TextEditingController(),
    );
    _creditControllers = List<TextEditingController>.generate(
      6,
      (_) => TextEditingController(text: '20'),
    );
  }

  @override
  void dispose() {
    for (final c in _sgpaControllers) {
      c.dispose();
    }
    for (final c in _creditControllers) {
      c.dispose();
    }
    super.dispose();
  }

  ({double cgpa, double totalCredits, int semCount}) _compute() {
    var weighted = 0.0;
    var credits = 0.0;
    var count = 0;

    for (var i = 0; i < 6; i++) {
      final sgpa = double.tryParse(_sgpaControllers[i].text.trim());
      final cr = double.tryParse(_creditControllers[i].text.trim()) ?? 0.0;
      if (sgpa == null || sgpa <= 0 || cr <= 0) continue;
      weighted += sgpa.clamp(0.0, 10.0) * cr;
      credits += cr;
      count++;
    }
    return (
      cgpa: credits <= 0 ? 0.0 : weighted / credits,
      totalCredits: credits,
      semCount: count,
    );
  }

  Future<void> _saveToHistory() async {
    final result = _compute();
    if (result.semCount == 0) return;
    await ref.read(calculatorHistoryProvider.notifier).saveEntry(
          kind: 'CGPA',
          title: 'Cumulative CGPA (${result.semCount} sem)',
          resultLabel: result.cgpa.toStringAsFixed(2),
          detail: 'Total Credits: ${result.totalCredits.toStringAsFixed(0)}',
        );
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('CGPA saved to history'),
          duration: Duration(seconds: 2),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final result = _compute();

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.xxl,
      ),
      children: [
        _ResultBanner(
          title: 'Weighted CGPA',
          primaryValue: result.cgpa.toStringAsFixed(2),
          subtitle:
              '${result.semCount} Semesters · ${result.totalCredits.toStringAsFixed(0)} Credits',
          onSave: result.semCount > 0 ? _saveToHistory : null,
        ),
        const SizedBox(height: AppSpacing.md),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              children: [
                for (var i = 0; i < 6; i++) ...[
                  Row(
                    children: [
                      SizedBox(
                        width: 58,
                        child: Text(
                          'Sem ${i + 1}',
                          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ),
                      Expanded(
                        child: TextField(
                          controller: _sgpaControllers[i],
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'SGPA',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: TextField(
                          controller: _creditControllers[i],
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Credits',
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (i < 5) const SizedBox(height: AppSpacing.md),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        const _HistorySection(),
      ],
    );
  }
}

class _PercentageConverterTab extends ConsumerStatefulWidget {
  const _PercentageConverterTab();

  @override
  ConsumerState<_PercentageConverterTab> createState() =>
      _PercentageConverterTabState();
}

class _PercentageConverterTabState
    extends ConsumerState<_PercentageConverterTab> {
  final TextEditingController _gpaController =
      TextEditingController(text: '7.5');
  PercentageFormula _formula = PercentageFormula.minusHalf;

  @override
  void dispose() {
    _gpaController.dispose();
    super.dispose();
  }

  Future<void> _saveToHistory(double gpa, double percent) async {
    await ref.read(calculatorHistoryProvider.notifier).saveEntry(
          kind: '%',
          title: 'GPA ${gpa.toStringAsFixed(2)} to Percentage',
          resultLabel: '${percent.toStringAsFixed(2)}%',
          detail: 'Formula: ${_formula.label}',
        );
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Conversion saved to history'),
          duration: Duration(seconds: 2),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final gpa = (double.tryParse(_gpaController.text.trim()) ?? 0.0).clamp(0.0, 10.0);
    final hasValidInput = double.tryParse(_gpaController.text.trim()) != null;
    final percent = _formula.compute(gpa);

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.xxl,
      ),
      children: [
        _ResultBanner(
          title: 'Approximate Percentage',
          primaryValue: hasValidInput ? '${percent.toStringAsFixed(2)}%' : '—',
          subtitle: 'Formula: ${_formula.label}',
          onSave: hasValidInput ? () => _saveToHistory(gpa, percent) : null,
        ),
        const SizedBox(height: AppSpacing.md),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _gpaController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Enter SGPA / CGPA (0 – 10)',
                    prefixIcon: Icon(Icons.calculate_outlined),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                SegmentedButton<PercentageFormula>(
                  segments: [
                    for (final formula in PercentageFormula.values)
                      ButtonSegment<PercentageFormula>(
                        value: formula,
                        label: Text(formula.label),
                      ),
                  ],
                  selected: <PercentageFormula>{_formula},
                  onSelectionChanged: (selection) {
                    if (selection.isEmpty) return;
                    setState(() => _formula = selection.first);
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainer,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    border: Border.all(color: colorScheme.outlineVariant),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        size: 18,
                        color: colorScheme.secondary,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          'Verify final conversion with the latest official SBTE Bihar rules.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        const _HistorySection(),
      ],
    );
  }
}

class _ResultBanner extends StatelessWidget {
  const _ResultBanner({
    required this.title,
    required this.primaryValue,
    required this.subtitle,
    required this.onSave,
  });

  final String title;
  final String primaryValue;
  final String subtitle;
  final VoidCallback? onSave;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        gradient: AppTheme.heroGradient(theme.brightness),
        borderRadius: BorderRadius.circular(AppSpacing.radiusXl),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.90),
                  ),
                ),
                Text(
                  primaryValue,
                  style: theme.textTheme.headlineMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  subtitle,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: Colors.white.withValues(alpha: 0.92),
                  ),
                ),
              ],
            ),
          ),
          FilledButton.icon(
            onPressed: onSave,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.newBadgeBackground,
              foregroundColor: AppColors.newBadgeForeground,
              minimumSize: const Size(0, 44),
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            ),
            icon: const Icon(Icons.bookmark_add_outlined, size: 18),
            label: const Text('Save'),
          ),
        ],
      ),
    );
  }
}

class _HistorySection extends ConsumerWidget {
  const _HistorySection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final history = ref.watch(calculatorHistoryProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Saved History (${history.length})',
                style: theme.textTheme.titleSmall?.copyWith(
                  color: colorScheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (history.isNotEmpty)
              TextButton(
                onPressed: () =>
                    ref.read(calculatorHistoryProvider.notifier).clearAll(),
                child: const Text('Clear All'),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        if (history.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Text(
                'Tap "Save" on any calculation to keep it offline for quick reference.',
                style: theme.textTheme.bodySmall,
              ),
            ),
          )
        else
          Card(
            child: Column(
              children: [
                for (var i = 0; i < history.length; i++) ...[
                  ListTile(
                    leading: CircleAvatar(
                      backgroundColor: colorScheme.primaryContainer,
                      foregroundColor: colorScheme.onPrimaryContainer,
                      child: Text(
                        history[i].kind,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.onPrimaryContainer,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    title: Text(
                      '${history[i].title} — ${history[i].resultLabel}',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(history[i].detail),
                    trailing: IconButton(
                      tooltip: 'Delete entry',
                      onPressed: () => ref
                          .read(calculatorHistoryProvider.notifier)
                          .deleteEntry(history[i].id),
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        color: colorScheme.error,
                      ),
                    ),
                  ),
                  if (i < history.length - 1) const Divider(),
                ],
              ],
            ),
          ),
      ],
    );
  }
}
