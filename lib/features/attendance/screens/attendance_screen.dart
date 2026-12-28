import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../syllabus/providers/syllabus_provider.dart';
import '../models/attendance_model.dart';
import '../providers/attendance_provider.dart';

/// 100% offline subject-wise attendance tracker with smart 75% criteria math.
class AttendanceScreen extends ConsumerWidget {
  const AttendanceScreen({
    super.key,
    this.showBackButton = true,
  });

  final bool showBackButton;

  Future<void> _importFromSyllabus(BuildContext context, WidgetRef ref) async {
    try {
      final syllabus = await ref.read(currentSyllabusProvider.future);
      final addedCount = await ref
          .read(attendanceProvider.notifier)
          .importFromSyllabus(syllabus.subjects);
      if (!context.mounted) return;
      final message = addedCount == 0
          ? 'All syllabus subjects are already added.'
          : 'Imported $addedCount ${addedCount == 1 ? 'subject' : 'subjects'} from syllabus.';
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
        );
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Could not import syllabus subjects right now.'),
          ),
        );
    }
  }

  Future<void> _showTargetDialog(
    BuildContext context,
    WidgetRef ref,
    int currentTarget,
  ) async {
    var selected = currentTarget;
    final confirmed = await showDialog<int>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Set Target Attendance'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$selected%',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.w800,
                    ),
              ),
              Slider(
                value: selected.toDouble(),
                min: 50,
                max: 95,
                divisions: 45,
                label: '$selected%',
                onChanged: (value) {
                  setDialogState(() => selected = value.round());
                },
              ),
              Wrap(
                spacing: AppSpacing.xs,
                children: [
                  for (final preset in const <int>[65, 75, 80, 85])
                    ChoiceChip(
                      label: Text('$preset%'),
                      selected: selected == preset,
                      onSelected: (_) => setDialogState(() => selected = preset),
                    ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(selected),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != null) {
      await ref.read(attendanceProvider.notifier).setTargetPercent(confirmed);
    }
  }

  Future<void> _showSubjectDialog(
    BuildContext context,
    WidgetRef ref, {
    AttendanceSubject? existing,
  }) async {
    final nameController =
        TextEditingController(text: existing?.subjectName ?? '');
    final codeController =
        TextEditingController(text: existing?.subjectCode ?? '');
    final presentController = TextEditingController(
      text: existing == null ? '0' : '${existing.presentCount}',
    );
    final totalController = TextEditingController(
      text: existing == null ? '0' : '${existing.totalClasses}',
    );
    String? errorText;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'Add Subject' : 'Edit Subject'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Subject Name',
                    hintText: 'e.g., Data Structures Using C',
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: codeController,
                  decoration: const InputDecoration(
                    labelText: 'Subject Code (Optional)',
                    hintText: 'e.g., 2018301',
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: presentController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Present',
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: TextField(
                        controller: totalController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Total',
                        ),
                      ),
                    ),
                  ],
                ),
                if (errorText != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    errorText!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.error,
                        ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final name = nameController.text.trim();
                final present = int.tryParse(presentController.text.trim());
                final total = int.tryParse(totalController.text.trim());
                if (name.isEmpty) {
                  setDialogState(() => errorText = 'Enter a subject name.');
                  return;
                }
                if (present == null || total == null || present < 0 || total < 0) {
                  setDialogState(
                    () => errorText = 'Enter valid non-negative numbers.',
                  );
                  return;
                }
                if (present > total) {
                  setDialogState(
                    () => errorText = 'Present cannot exceed total classes.',
                  );
                  return;
                }
                Navigator.of(dialogContext).pop(true);
              },
              child: Text(existing == null ? 'Add' : 'Save'),
            ),
          ],
        ),
      ),
    );

    final name = nameController.text.trim();
    final code = codeController.text.trim();
    final present = int.tryParse(presentController.text.trim()) ?? 0;
    final total = int.tryParse(totalController.text.trim()) ?? 0;

    nameController.dispose();
    codeController.dispose();
    presentController.dispose();
    totalController.dispose();

    if (saved != true) return;
    final notifier = ref.read(attendanceProvider.notifier);
    if (existing == null) {
      await notifier.addSubject(
        name: name,
        code: code,
        initialPresent: present,
        initialTotal: total,
      );
    } else {
      await notifier.updateSubject(
        id: existing.id,
        name: name,
        code: code,
        presentCount: present,
        totalClasses: total,
      );
    }
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    AttendanceSubject subject,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Subject?'),
        content: Text('Remove "${subject.subjectName}" and its attendance log?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(attendanceProvider.notifier).deleteSubject(subject.id);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final attendance = ref.watch(attendanceProvider);

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: showBackButton,
        title: const Text('Attendance Tracker'),
        actions: [
          IconButton(
            tooltip: 'Set target percentage',
            onPressed: () =>
                _showTargetDialog(context, ref, attendance.targetPercent),
            icon: const Icon(Icons.tune_rounded),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.xxl,
              ),
              children: [
                _AttendanceSummaryCard(
                  state: attendance,
                  onEditTarget: () =>
                      _showTargetDialog(context, ref, attendance.targetPercent),
                ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    FilledButton.icon(
                      onPressed: () => _showSubjectDialog(context, ref),
                      icon: const Icon(Icons.add_rounded, size: 20),
                      label: const Text('+ Add Subject'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _importFromSyllabus(context, ref),
                      icon: const Icon(Icons.menu_book_rounded, size: 18),
                      label: const Text('Import from Syllabus'),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                if (attendance.subjects.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      child: Column(
                        children: [
                          Icon(
                            Icons.fact_check_outlined,
                            size: 42,
                            color: colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Text(
                            'No subjects added yet',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Tap "Import from Syllabus" to load your current semester subjects in one tap, or add them manually.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  for (var i = 0; i < attendance.subjects.length; i++) ...[
                    _AttendanceSubjectCard(
                      subject: attendance.subjects[i],
                      targetPercent: attendance.targetPercent,
                      onPresent: () => ref
                          .read(attendanceProvider.notifier)
                          .markPresent(attendance.subjects[i].id),
                      onAbsent: () => ref
                          .read(attendanceProvider.notifier)
                          .markAbsent(attendance.subjects[i].id),
                      onUndo: () => ref
                          .read(attendanceProvider.notifier)
                          .undoLast(attendance.subjects[i].id),
                      onEdit: () => _showSubjectDialog(
                        context,
                        ref,
                        existing: attendance.subjects[i],
                      ),
                      onDelete: () =>
                          _confirmDelete(context, ref, attendance.subjects[i]),
                    ),
                    if (i < attendance.subjects.length - 1)
                      const SizedBox(height: AppSpacing.md),
                  ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AttendanceSummaryCard extends StatelessWidget {
  const _AttendanceSummaryCard({
    required this.state,
    required this.onEditTarget,
  });

  final AttendanceState state;
  final VoidCallback onEditTarget;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pct = state.hasLoggedClasses
        ? '${state.overallPercentage.toStringAsFixed(1)}%'
        : '—';

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        gradient: AppTheme.heroGradient(theme.brightness),
        borderRadius: BorderRadius.circular(AppSpacing.radiusXl),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 78,
            height: 78,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox.expand(
                  child: CircularProgressIndicator(
                    value: state.overallRatio,
                    strokeWidth: 7,
                    backgroundColor: Colors.white.withValues(alpha: 0.22),
                    color: AppColors.newBadgeBackground,
                  ),
                ),
                Text(
                  state.hasLoggedClasses
                      ? '${state.overallPercentage.round()}%'
                      : '0%',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Overall Attendance',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.90),
                  ),
                ),
                Text(
                  pct,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  '${state.totalPresent} Present / ${state.totalClasses} Classes',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: Colors.white.withValues(alpha: 0.92),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                InkWell(
                  onTap: onEditTarget,
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.flag_outlined,
                          size: 14,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Target: ${state.targetPercent}% (Edit)',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AttendanceSubjectCard extends StatelessWidget {
  const _AttendanceSubjectCard({
    required this.subject,
    required this.targetPercent,
    required this.onPresent,
    required this.onAbsent,
    required this.onUndo,
    required this.onEdit,
    required this.onDelete,
  });

  final AttendanceSubject subject;
  final int targetPercent;
  final VoidCallback onPresent;
  final VoidCallback onAbsent;
  final VoidCallback onUndo;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final isSafe = subject.meetsTarget(targetPercent);

    final gaugeColor = subject.totalClasses == 0
        ? colorScheme.outline
        : isSafe
            ? (isDark ? const Color(0xFF66BB6A) : const Color(0xFF2E7D32))
            : (isDark ? const Color(0xFFFFA726) : const Color(0xFFD84315));

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 62,
                  height: 62,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox.expand(
                        child: CircularProgressIndicator(
                          value: subject.ratio,
                          strokeWidth: 6,
                          backgroundColor: colorScheme.surfaceContainerHigh,
                          color: gaugeColor,
                        ),
                      ),
                      Text(
                        '${subject.percentage.round()}%',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: gaugeColor,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (subject.subjectCode.isNotEmpty)
                        Text(
                          subject.subjectCode,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colorScheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      Text(
                        subject.subjectName,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: colorScheme.onSurface,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${subject.presentCount} / ${subject.totalClasses} classes attended',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Subject options',
                  onSelected: (value) {
                    if (value == 'edit') {
                      onEdit();
                    } else if (value == 'delete') {
                      onDelete();
                    }
                  },
                  itemBuilder: (_) => const <PopupMenuEntry<String>>[
                    PopupMenuItem<String>(
                      value: 'edit',
                      child: Row(
                        children: [
                          Icon(Icons.edit_outlined, size: 18),
                          SizedBox(width: 8),
                          Text('Edit'),
                        ],
                      ),
                    ),
                    PopupMenuItem<String>(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(Icons.delete_outline_rounded, size: 18),
                          SizedBox(width: 8),
                          Text('Delete'),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: gaugeColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              ),
              child: Row(
                children: [
                  Icon(
                    subject.totalClasses == 0
                        ? Icons.info_outline_rounded
                        : isSafe
                            ? Icons.check_circle_outline_rounded
                            : Icons.warning_amber_rounded,
                    size: 16,
                    color: gaugeColor,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      subject.statusMessage(targetPercent),
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: gaugeColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                FilledButton.tonalIcon(
                  onPressed: onPresent,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 42),
                  ),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('+ Present'),
                ),
                OutlinedButton.icon(
                  onPressed: onAbsent,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 42),
                    foregroundColor: colorScheme.error,
                    side: BorderSide(color: colorScheme.outlineVariant),
                  ),
                  icon: const Icon(Icons.remove_rounded, size: 18),
                  label: const Text('+ Absent'),
                ),
                TextButton.icon(
                  onPressed: subject.canUndo ? onUndo : null,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 42),
                  ),
                  icon: const Icon(Icons.undo_rounded, size: 18),
                  label: const Text('Undo'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
