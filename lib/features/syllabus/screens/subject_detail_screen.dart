import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ask_ai_bottom_sheet.dart';
import '../models/syllabus_models.dart';
import '../providers/syllabus_provider.dart';

/// Displays expandable units and checkable topics with YouTube search and Ask AI.
class SubjectDetailScreen extends ConsumerWidget {
  const SubjectDetailScreen({
    super.key,
    required this.subject,
  });

  final SubjectModel subject;

  Future<void> _toggleTopic(
    BuildContext context,
    WidgetRef ref,
    String topicId,
  ) async {
    try {
      await ref.read(completedTopicIdsProvider.notifier).toggleTopic(topicId);
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Could not save topic progress on this device.'),
          ),
        );
    }
  }

  Future<void> _openYouTubeSearch(
    BuildContext context,
    String topicTitle,
  ) async {
    final query = '$topicTitle ${subject.name} SBTE Bihar diploma';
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
      if (context.mounted) {
        _showLaunchError(context);
      }
    }
  }

  void _showLaunchError(BuildContext context) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Could not open YouTube on this device.'),
        ),
      );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final progress = ref.watch(subjectProgressProvider(subject));
    final completedIds = ref.watch(completedTopicIdsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          subject.code,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            tooltip: 'Ask AI about ${subject.name}',
            onPressed: () => showAskAiBottomSheet(
              context,
              subject: subject.name,
            ),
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
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.xxl,
              ),
              children: [
                _SubjectProgressHeader(
                  subject: subject,
                  progress: progress,
                ),
                const SizedBox(height: AppSpacing.lg),
                for (var i = 0; i < subject.units.length; i++) ...[
                  _UnitExpansionCard(
                    unit: subject.units[i],
                    initiallyExpanded: i == 0,
                    completedIds: completedIds,
                    onToggleTopic: (topicId) =>
                        _toggleTopic(context, ref, topicId),
                    onOpenYouTube: (topicTitle) =>
                        _openYouTubeSearch(context, topicTitle),
                    onAskAi: (topicTitle) => showAskAiBottomSheet(
                      context,
                      subject: subject.name,
                      topic: topicTitle,
                    ),
                  ),
                  if (i < subject.units.length - 1)
                    const SizedBox(height: AppSpacing.md),
                ],
                const SizedBox(height: AppSpacing.lg),
                Text(
                  'Progress is stored locally on your device and works 100% offline.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SubjectProgressHeader extends StatelessWidget {
  const _SubjectProgressHeader({
    required this.subject,
    required this.progress,
  });

  final SubjectModel subject;
  final SyllabusProgress progress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                _MetadataBadge(
                  label: subject.code,
                  backgroundColor: colorScheme.primaryContainer,
                  foregroundColor: colorScheme.onPrimaryContainer,
                ),
                _MetadataBadge(
                  label: subject.creditsLabel,
                  backgroundColor: colorScheme.secondaryContainer,
                  foregroundColor: colorScheme.onSecondaryContainer,
                ),
                _MetadataBadge(
                  label: '${subject.totalUnits} Units',
                  backgroundColor: colorScheme.surfaceContainer,
                  foregroundColor: colorScheme.onSurfaceVariant,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              subject.name,
              style: theme.textTheme.titleLarge?.copyWith(
                color: colorScheme.onSurface,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                Expanded(
                  child: Text(
                    progress.completedLabel,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  progress.fractionLabel,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Semantics(
              label:
                  '${subject.name} progress: ${progress.completedLabel}, ${progress.fractionLabel}',
              child: ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: progress.ratio,
                  minHeight: 10,
                  backgroundColor: colorScheme.surfaceContainerHigh,
                  color: progress.isComplete
                      ? colorScheme.secondary
                      : colorScheme.primary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _UnitExpansionCard extends ConsumerWidget {
  const _UnitExpansionCard({
    required this.unit,
    required this.initiallyExpanded,
    required this.completedIds,
    required this.onToggleTopic,
    required this.onOpenYouTube,
    required this.onAskAi,
  });

  final UnitModel unit;
  final bool initiallyExpanded;
  final Set<String> completedIds;
  final ValueChanged<String> onToggleTopic;
  final ValueChanged<String> onOpenYouTube;
  final ValueChanged<String> onAskAi;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final unitProgress = ref.watch(unitProgressProvider(unit));
    final isDone = unitProgress.isComplete;

    return Card(
      child: ExpansionTile(
        initiallyExpanded: initiallyExpanded,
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
        leading: Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isDone
                ? colorScheme.secondaryContainer
                : colorScheme.primaryContainer,
            borderRadius: BorderRadius.circular(12),
          ),
          child: isDone
              ? Icon(
                  Icons.check_rounded,
                  size: 20,
                  color: colorScheme.onSecondaryContainer,
                )
              : Text(
                  'U${unit.unitNumber}',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: colorScheme.onPrimaryContainer,
                    fontWeight: FontWeight.w800,
                  ),
                ),
        ),
        title: Text(
          'Unit ${unit.unitNumber}: ${unit.title}',
          style: theme.textTheme.titleSmall?.copyWith(
            color: colorScheme.onSurface,
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text(
            unitProgress.fractionLabel,
            style: theme.textTheme.bodySmall?.copyWith(
              color: isDone
                  ? colorScheme.secondary
                  : colorScheme.onSurfaceVariant,
              fontWeight: isDone ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
        children: [
          const Divider(),
          for (var i = 0; i < unit.topics.length; i++) ...[
            _TopicTile(
              topic: unit.topics[i],
              isCompleted: completedIds.contains(unit.topics[i].id),
              onToggle: () => onToggleTopic(unit.topics[i].id),
              onOpenYouTube: () => onOpenYouTube(unit.topics[i].title),
              onAskAi: () => onAskAi(unit.topics[i].title),
            ),
            if (i < unit.topics.length - 1) const Divider(),
          ],
        ],
      ),
    );
  }
}

class _TopicTile extends StatelessWidget {
  const _TopicTile({
    required this.topic,
    required this.isCompleted,
    required this.onToggle,
    required this.onOpenYouTube,
    required this.onAskAi,
  });

  final TopicModel topic;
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
            child: Padding(
              padding: const EdgeInsets.only(right: AppSpacing.sm),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Checkbox(
                    value: isCompleted,
                    onChanged: (_) => onToggle(),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 12, bottom: 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            topic.title,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: isCompleted
                                  ? colorScheme.onSurfaceVariant
                                  : colorScheme.onSurface,
                              decoration: isCompleted
                                  ? TextDecoration.lineThrough
                                  : TextDecoration.none,
                              fontWeight: isCompleted
                                  ? FontWeight.w400
                                  : FontWeight.w600,
                            ),
                          ),
                          if (topic.summary != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              topic.summary!,
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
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
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: 8,
                    ),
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
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: 8,
                    ),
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

class _MetadataBadge extends StatelessWidget {
  const _MetadataBadge({
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
  });

  final String label;
  final Color backgroundColor;
  final Color foregroundColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: foregroundColor,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}
