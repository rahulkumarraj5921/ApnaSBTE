import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/providers/app_preferences_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ask_ai_bottom_sheet.dart';
import '../../pyqs/providers/pyq_provider.dart';
import '../../pyqs/screens/pdf_viewer_screen.dart';
import '../data/official_syllabus_pdfs.dart';
import '../models/syllabus_models.dart';
import '../providers/syllabus_provider.dart';
import 'subject_detail_screen.dart';

/// Displays the SBTE Bihar subject list, search bar, and live semester progress.
class SyllabusScreen extends ConsumerStatefulWidget {
  const SyllabusScreen({
    super.key,
    this.showBackButton = false,
    this.onChangeBranchSemester,
  });

  final bool showBackButton;
  final VoidCallback? onChangeBranchSemester;

  @override
  ConsumerState<SyllabusScreen> createState() => _SyllabusScreenState();
}

class _SyllabusScreenState extends ConsumerState<SyllabusScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<SubjectModel> _filterSubjects(List<SubjectModel> subjects) {
    final normalized = _query.trim().toLowerCase();
    if (normalized.isEmpty) return subjects;

    return subjects.where((subject) {
      if (subject.name.toLowerCase().contains(normalized)) return true;
      if (subject.code.toLowerCase().contains(normalized)) return true;
      for (final unit in subject.units) {
        if (unit.title.toLowerCase().contains(normalized)) return true;
        for (final topic in unit.topics) {
          if (topic.title.toLowerCase().contains(normalized)) return true;
        }
      }
      return false;
    }).toList(growable: false);
  }

  void _openSubjectDetail(SubjectModel subject) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SubjectDetailScreen(subject: subject),
      ),
    );
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() => _query = '');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final prefs = ref.watch(appPreferencesProvider);
    final syllabusAsync = ref.watch(currentSyllabusProvider);
    final overallProgress = ref.watch(overallSyllabusProgressProvider);
    final pillLabel = AppConstants.contextPillLabel(
      branch: prefs.selectedBranch,
      semester: prefs.selectedSemester,
    );

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: widget.showBackButton,
        title: const Text('SBTE Syllabus'),
        actions: [
          if (widget.onChangeBranchSemester != null)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: ActionChip(
                onPressed: widget.onChangeBranchSemester,
                avatar: const Icon(Icons.swap_horiz_rounded, size: 16),
                label: Text(
                  pillLabel,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colorScheme.onPrimaryContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                backgroundColor: colorScheme.primaryContainer,
                side: BorderSide(color: colorScheme.outlineVariant),
                visualDensity: VisualDensity.compact,
              ),
            ),
          IconButton(
            tooltip: 'Ask AI Study Assistant',
            onPressed: () => showAskAiBottomSheet(context),
            icon: const Icon(Icons.auto_awesome_rounded),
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
            child: syllabusAsync.when(
              loading: () => const Center(
                child: CircularProgressIndicator(),
              ),
              error: (_, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        size: 40,
                        color: colorScheme.error,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'Could not load syllabus data.',
                        style: theme.textTheme.titleMedium,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      FilledButton.icon(
                        onPressed: () =>
                            ref.invalidate(currentSyllabusProvider),
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Try Again'),
                      ),
                    ],
                  ),
                ),
              ),
              data: (syllabus) {
                final filteredSubjects = _filterSubjects(syllabus.subjects);
                final isSearching = _query.trim().isNotEmpty;

                return ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.lg,
                    AppSpacing.lg,
                    AppSpacing.xxl,
                  ),
                  children: [
                    _OverallProgressHeaderCard(
                      branch: syllabus.branch,
                      semester: syllabus.semester,
                      subjectCount: syllabus.subjects.length,
                      progress: overallProgress,
                      isRemoteSource: syllabus.source == 'remote',
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    TextField(
                      controller: _searchController,
                      onChanged: (value) => setState(() => _query = value),
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: 'Search subjects or topics...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: isSearching
                            ? IconButton(
                                tooltip: 'Clear search',
                                onPressed: _clearSearch,
                                icon: const Icon(Icons.close_rounded),
                              )
                            : null,
                        filled: true,
                        fillColor: colorScheme.surfaceContainerLow,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.md,
                        ),
                        border: OutlineInputBorder(
                          borderRadius:
                              BorderRadius.circular(AppSpacing.radiusMd),
                          borderSide: BorderSide(
                            color: colorScheme.outlineVariant,
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius:
                              BorderRadius.circular(AppSpacing.radiusMd),
                          borderSide: BorderSide(
                            color: colorScheme.outlineVariant,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius:
                              BorderRadius.circular(AppSpacing.radiusMd),
                          borderSide: BorderSide(
                            color: colorScheme.primary,
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            isSearching
                                ? 'Matching Subjects (${filteredSubjects.length})'
                                : 'Subjects (${syllabus.subjects.length})',
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: colorScheme.onSurface,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (isSearching)
                          TextButton(
                            onPressed: _clearSearch,
                            child: const Text('Clear'),
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    if (filteredSubjects.isEmpty)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.xl),
                          child: Column(
                            children: [
                              Icon(
                                Icons.search_off_rounded,
                                size: 36,
                                color: colorScheme.onSurfaceVariant,
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              Text(
                                'No subjects or topics match "${_query.trim()}".',
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.md),
                              OutlinedButton.icon(
                                onPressed: _clearSearch,
                                icon: const Icon(Icons.close_rounded, size: 18),
                                label: const Text('Clear Search'),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      for (var i = 0; i < filteredSubjects.length; i++) ...[
                        _SubjectCard(
                          subject: filteredSubjects[i],
                          onTap: () => _openSubjectDetail(filteredSubjects[i]),
                        ),
                        if (i < filteredSubjects.length - 1)
                          const SizedBox(height: AppSpacing.md),
                      ],
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _OverallProgressHeaderCard extends StatelessWidget {
  const _OverallProgressHeaderCard({
    required this.branch,
    required this.semester,
    required this.subjectCount,
    required this.progress,
    required this.isRemoteSource,
  });

  final String branch;
  final int semester;
  final int subjectCount;
  final SyllabusProgress progress;
  final bool isRemoteSource;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        gradient: AppTheme.heroGradient(theme.brightness),
        borderRadius: BorderRadius.circular(AppSpacing.radiusXl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  AppConstants.semesterLabel(semester),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.90),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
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
                    Icon(
                      isRemoteSource
                          ? Icons.cloud_done_outlined
                          : Icons.wifi_off_rounded,
                      size: 13,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      isRemoteSource ? 'Synced' : 'Offline Ready',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            branch,
            style: theme.textTheme.titleLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              Expanded(
                child: Text(
                  progress.completedLabel,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                '${progress.completed}/${progress.total} topics',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: Colors.white.withValues(alpha: 0.92),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Semantics(
            label:
                'Overall syllabus progress: ${progress.completedLabel}, ${progress.completed} of ${progress.total} topics across $subjectCount subjects.',
            child: ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: progress.ratio,
                minHeight: 10,
                backgroundColor: Colors.white.withValues(alpha: 0.24),
                color: AppColors.newBadgeBackground,
              ),
            ),
          ),
          _OfficialSyllabusPdfAction(branch: branch, semester: semester),
        ],
      ),
    );
  }
}

class _OfficialSyllabusPdfAction extends ConsumerWidget {
  const _OfficialSyllabusPdfAction({
    required this.branch,
    required this.semester,
  });

  final String branch;
  final int semester;

  Future<void> _handleTap(
    BuildContext context,
    WidgetRef ref,
    OfficialSyllabusPdf official,
  ) async {
    final pyqState = ref.read(pyqProvider);
    final paper = official.toPyqPaper();
    final existing = pyqState.downloaded[official.id];

    if (existing != null) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PdfViewerScreen(
            paper: paper,
            localPath: existing.localPath,
          ),
        ),
      );
      return;
    }

    try {
      final saved = await ref.read(pyqProvider.notifier).downloadPaper(paper);
      if (!context.mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PdfViewerScreen(
            paper: paper,
            localPath: saved.localPath,
          ),
        ),
      );
    } on PyqDownloadException catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(e.message)),
        );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final official = findOfficialSyllabusPdf(
      branch: branch,
      semester: semester,
    );
    if (official == null) return const SizedBox.shrink();

    final pyqState = ref.watch(pyqProvider);
    final isDownloaded = pyqState.isDownloaded(official.id);
    final isDownloading = pyqState.isDownloading(official.id);
    final progress = pyqState.progressFor(official.id);
    final pct = ((progress ?? 0) * 100).round();

    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: OutlinedButton.icon(
        onPressed: isDownloading ? null : () => _handleTap(context, ref, official),
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.white,
          side: BorderSide(color: Colors.white.withValues(alpha: 0.5)),
          backgroundColor: Colors.white.withValues(alpha: 0.12),
          minimumSize: const Size(double.infinity, 42),
        ),
        icon: isDownloading
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : Icon(
                isDownloaded
                    ? Icons.picture_as_pdf_rounded
                    : Icons.download_rounded,
                size: 18,
              ),
        label: Text(
          isDownloading
              ? (progress != null && progress > 0
                  ? 'Downloading official syllabus... $pct%'
                  : 'Downloading official syllabus...')
              : isDownloaded
                  ? 'Open Official SBTE Syllabus PDF'
                  : 'Download Official SBTE Syllabus PDF (${official.fileSizeLabel})',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}

class _SubjectCard extends ConsumerWidget {
  const _SubjectCard({
    required this.subject,
    required this.onTap,
  });

  final SubjectModel subject;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final progress = ref.watch(subjectProgressProvider(subject));

    return Semantics(
      button: true,
      label:
          '${subject.name}, code ${subject.code}, ${subject.creditsLabel}, ${progress.completedLabel}',
      child: Card(
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.xs,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: colorScheme.primaryContainer,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              subject.code,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colorScheme.onPrimaryContainer,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: colorScheme.secondaryContainer,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              subject.creditsLabel,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colorScheme.onSecondaryContainer,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  subject.name,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: colorScheme.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${subject.totalUnits} Units • ${subject.totalTopics} Topics',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: progress.ratio,
                          minHeight: 8,
                          backgroundColor: colorScheme.surfaceContainerHigh,
                          color: progress.isComplete
                              ? colorScheme.secondary
                              : colorScheme.primary,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Text(
                      '${progress.percent}%',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: progress.isComplete
                            ? colorScheme.secondary
                            : colorScheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  progress.fractionLabel,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
