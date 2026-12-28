import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/providers/app_preferences_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ask_ai_bottom_sheet.dart';
import '../../pyqs/providers/pyq_provider.dart';
import '../../pyqs/screens/pdf_viewer_screen.dart';
import '../models/exam_prep_model.dart';
import '../providers/exam_prep_provider.dart';

/// 3-tab detail screen for an exam track: Syllabus, Pattern & Weightage, PDFs & PYQs.
class ExamTrackDetailScreen extends ConsumerWidget {
  const ExamTrackDetailScreen({
    super.key,
    required this.track,
  });

  final ExamTrack track;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    final progress = ref.watch(examTrackProgressProvider(track));

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(track.name),
              Text(
                '${progress.doneLabel} · ${progress.fractionLabel}',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: colorScheme.secondary,
                    ),
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'Ask AI about ${track.name}',
              onPressed: () => showAskAiBottomSheet(
                context,
                subject: track.name,
              ),
              icon: const Icon(Icons.auto_awesome_rounded),
            ),
            const SizedBox(width: 4),
          ],
          bottom: TabBar(
            labelColor: colorScheme.primary,
            unselectedLabelColor: colorScheme.onSurfaceVariant,
            indicatorColor: colorScheme.primary,
            indicatorWeight: 3,
            tabs: const [
              Tab(text: 'Syllabus'),
              Tab(text: 'Pattern'),
              Tab(text: 'PDFs & PYQs'),
            ],
          ),
        ),
        body: SafeArea(
          top: false,
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: TabBarView(
                children: [
                  _SyllabusTab(track: track),
                  _PatternTab(track: track),
                  _ReferencePdfsTab(track: track),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SyllabusTab extends ConsumerWidget {
  const _SyllabusTab({required this.track});

  final ExamTrack track;

  Future<void> _toggleTopic(
    BuildContext context,
    WidgetRef ref,
    String topicId,
  ) async {
    try {
      await ref.read(examPrepCompletedProvider.notifier).toggleTopic(
            trackId: track.id,
            topicId: topicId,
          );
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Could not save topic progress.'),
          ),
        );
    }
  }

  Future<void> _openYouTube(
    BuildContext context,
    String sectionTitle,
    String topicTitle,
  ) async {
    final query = '$topicTitle ${track.name} $sectionTitle exam preparation';
    final uri = Uri.https(
      'www.youtube.com',
      '/results',
      <String, String>{'search_query': query},
    );
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched && context.mounted) {
        _showLaunchError(context);
      }
    } catch (_) {
      if (context.mounted) _showLaunchError(context);
    }
  }

  void _showLaunchError(BuildContext context) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('Could not open YouTube externally.')),
      );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final completedSet =
        ref.watch(examPrepCompletedProvider)[track.id] ?? const <String>{};
    final selectedBranch = ref.watch(
      appPreferencesProvider.select((p) => p.selectedBranch),
    );
    final shortBranch = AppConstants.shortCodeForBranch(selectedBranch);

    final matchingBranchIndex = track.sections.indexWhere(
      (sec) => sec.branchTag == shortBranch,
    );
    final defaultExpandedIndex =
        matchingBranchIndex >= 0 ? matchingBranchIndex : 0;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.xxl,
      ),
      children: [
        for (var i = 0; i < track.sections.length; i++) ...[
          Builder(
            builder: (context) {
              final section = track.sections[i];
              final doneCount = section.topics
                  .where((t) => completedSet.contains(t.id))
                  .length;
              final isYourBranch = section.branchTag == shortBranch;
              final allDone =
                  section.topics.isNotEmpty && doneCount == section.topics.length;

              return Card(
                shape: isYourBranch
                    ? RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                        side: BorderSide(
                          color: colorScheme.primary,
                          width: 1.5,
                        ),
                      )
                    : null,
                child: ExpansionTile(
                  initiallyExpanded: i == defaultExpandedIndex,
                  shape: const Border(),
                  collapsedShape: const Border(),
                  tilePadding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.xs,
                  ),
                  childrenPadding: const EdgeInsets.fromLTRB(
                    AppSpacing.sm,
                    0,
                    AppSpacing.sm,
                    AppSpacing.sm,
                  ),
                  title: Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        section.title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (isYourBranch)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'Your Branch',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colorScheme.onPrimaryContainer,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                  subtitle: Text(
                    '$doneCount/${section.topics.length} done',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: allDone
                          ? colorScheme.secondary
                          : colorScheme.onSurfaceVariant,
                      fontWeight: allDone ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                  children: [
                    const Divider(),
                    for (var j = 0; j < section.topics.length; j++) ...[
                      _ExamTopicRow(
                        topic: section.topics[j],
                        isCompleted: completedSet.contains(section.topics[j].id),
                        onToggle: () => _toggleTopic(
                          context,
                          ref,
                          section.topics[j].id,
                        ),
                        onOpenYouTube: () => _openYouTube(
                          context,
                          section.title,
                          section.topics[j].title,
                        ),
                        onAskAi: () => showAskAiBottomSheet(
                          context,
                          subject: '${track.name} — ${section.title}',
                          topic: section.topics[j].title,
                        ),
                      ),
                      if (j < section.topics.length - 1) const Divider(),
                    ],
                  ],
                ),
              );
            },
          ),
          if (i < track.sections.length - 1)
            const SizedBox(height: AppSpacing.md),
        ],
      ],
    );
  }
}

class _ExamTopicRow extends StatelessWidget {
  const _ExamTopicRow({
    required this.topic,
    required this.isCompleted,
    required this.onToggle,
    required this.onOpenYouTube,
    required this.onAskAi,
  });

  final ExamTopic topic;
  final bool isCompleted;
  final VoidCallback onToggle;
  final VoidCallback onOpenYouTube;
  final VoidCallback onAskAi;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: onToggle,
            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Checkbox(
                  value: isCompleted,
                  onChanged: (_) => onToggle(),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(
                      top: 12,
                      right: AppSpacing.sm,
                      bottom: 4,
                    ),
                    child: Text(
                      topic.title,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: isCompleted
                            ? colorScheme.onSurfaceVariant
                            : colorScheme.onSurface,
                        decoration: isCompleted
                            ? TextDecoration.lineThrough
                            : TextDecoration.none,
                        fontWeight:
                            isCompleted ? FontWeight.w400 : FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(
              left: 48,
              right: AppSpacing.sm,
              bottom: AppSpacing.xs,
            ),
            child: Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                TextButton.icon(
                  onPressed: onOpenYouTube,
                  style: TextButton.styleFrom(
                    foregroundColor: colorScheme.secondary,
                    backgroundColor:
                        colorScheme.secondaryContainer.withValues(alpha: 0.55),
                    minimumSize: const Size(0, 40),
                    tapTargetSize: MaterialTapTargetSize.padded,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    ),
                  ),
                  icon: const Icon(Icons.play_circle_outline_rounded, size: 18),
                  label: const Text('YouTube'),
                ),
                TextButton.icon(
                  onPressed: onAskAi,
                  style: TextButton.styleFrom(
                    foregroundColor: colorScheme.primary,
                    backgroundColor:
                        colorScheme.primaryContainer.withValues(alpha: 0.65),
                    minimumSize: const Size(0, 40),
                    tapTargetSize: MaterialTapTargetSize.padded,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    ),
                  ),
                  icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                  label: const Text('Ask AI'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PatternTab extends StatelessWidget {
  const _PatternTab({required this.track});

  final ExamTrack track;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final grouped = <String, List<ExamPatternSection>>{};
    for (final item in track.pattern) {
      grouped.putIfAbsent(item.stage, () => <ExamPatternSection>[]).add(item);
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.xxl,
      ),
      children: [
        for (final entry in grouped.entries) ...[
          Text(
            entry.key,
            style: theme.textTheme.titleSmall?.copyWith(
              color: colorScheme.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                children: [
                  for (var i = 0; i < entry.value.length; i++) ...[
                    Builder(
                      builder: (context) {
                        final section = entry.value[i];
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    section.subject,
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Text(
                                  '${section.weightagePercent.toStringAsFixed(section.weightagePercent % 1 == 0 ? 0 : 1)}%',
                                  style: theme.textTheme.labelLarge?.copyWith(
                                    color: colorScheme.primary,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${section.questions} Questions · ${section.marks} Marks · ${section.durationLabel}',
                              style: theme.textTheme.bodySmall,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(999),
                              child: LinearProgressIndicator(
                                value: section.weightageRatio,
                                minHeight: 8,
                                backgroundColor:
                                    colorScheme.surfaceContainerHigh,
                                color: i.isEven
                                    ? colorScheme.primary
                                    : colorScheme.secondary,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                    if (i < entry.value.length - 1) ...[
                      const SizedBox(height: AppSpacing.md),
                      const Divider(),
                      const SizedBox(height: AppSpacing.md),
                    ],
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        Text(
          'Pattern & marks are indicative summaries. Always confirm with the latest official ${track.officialBoardName} notification.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}

class _ReferencePdfsTab extends ConsumerWidget {
  const _ReferencePdfsTab({required this.track});

  final ExamTrack track;

  Future<void> _download(
    BuildContext context,
    WidgetRef ref,
    ExamReferencePdf pdf,
  ) async {
    try {
      await ref.read(pyqProvider.notifier).downloadPaper(pdf.toPyqPaper(track));
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('${pdf.title} saved offline'),
            duration: const Duration(seconds: 2),
          ),
        );
    } on PyqDownloadException catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(e.message),
            action: SnackBarAction(
              label: 'Retry',
              onPressed: () => _download(context, ref, pdf),
            ),
          ),
        );
    }
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    ExamReferencePdf pdf,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Offline PDF?'),
        content: Text('Remove "${pdf.title}" from offline storage?'),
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
      await ref.read(pyqProvider.notifier).deletePaper(pdf.id);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final pyqState = ref.watch(pyqProvider);

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.xxl,
      ),
      itemCount: track.pdfs.length,
      itemBuilder: (context, index) {
        final pdf = track.pdfs[index];
        final downloaded = pyqState.downloaded[pdf.id];
        final isDownloading = pyqState.isDownloading(pdf.id);
        final progress = pyqState.progressFor(pdf.id);
        final paper = pdf.toPyqPaper(track);
        final percent = ((progress ?? 0) * 100).round();

        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: [
                      _PillTag(
                        label: pdf.category,
                        bg: colorScheme.primaryContainer,
                        fg: colorScheme.onPrimaryContainer,
                      ),
                      _PillTag(
                        label: downloaded != null
                            ? formatStorageBytes(downloaded.fileSizeBytes)
                            : pdf.fileSizeLabel,
                        bg: colorScheme.surfaceContainer,
                        fg: colorScheme.onSurfaceVariant,
                      ),
                      if (downloaded != null)
                        _PillTag(
                          icon: Icons.offline_pin_rounded,
                          label: 'Offline Ready',
                          bg: colorScheme.secondaryContainer,
                          fg: colorScheme.onSecondaryContainer,
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    pdf.title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (downloaded != null)
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.tonalIcon(
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => PdfViewerScreen(
                                  paper: paper,
                                  localPath: downloaded.localPath,
                                ),
                              ),
                            ),
                            icon: const Icon(
                              Icons.picture_as_pdf_rounded,
                              size: 18,
                            ),
                            label: const Text('Open PDF'),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        IconButton.outlined(
                          tooltip: 'Delete offline PDF',
                          onPressed: () => _confirmDelete(context, ref, pdf),
                          style: IconButton.styleFrom(
                            foregroundColor: colorScheme.error,
                            side: BorderSide(color: colorScheme.outlineVariant),
                          ),
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 20,
                          ),
                        ),
                      ],
                    )
                  else if (isDownloading)
                    Row(
                      children: [
                        SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                            value: (progress != null && progress > 0)
                                ? progress
                                : null,
                            strokeWidth: 2.5,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Text(
                          progress != null && progress > 0
                              ? 'Downloading... $percent%'
                              : 'Starting download...',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: colorScheme.primary,
                          ),
                        ),
                      ],
                    )
                  else
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () => _download(context, ref, pdf),
                        icon: const Icon(Icons.download_rounded, size: 18),
                        label: const Text('Download for Offline'),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PillTag extends StatelessWidget {
  const _PillTag({
    required this.label,
    required this.bg,
    required this.fg,
    this.icon,
  });

  final String label;
  final Color bg;
  final Color fg;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: fg,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
      ),
    );
  }
}
