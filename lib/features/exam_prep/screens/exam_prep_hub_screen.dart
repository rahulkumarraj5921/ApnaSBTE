import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/providers/app_preferences_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../models/exam_prep_model.dart';
import '../providers/exam_prep_provider.dart';
import 'exam_track_detail_screen.dart';

/// Hub screen for After-Diploma & Govt. Exam Prep (`SSC JE`, `RRB JE`, `BCECE LE`).
class ExamPrepHubScreen extends ConsumerWidget {
  const ExamPrepHubScreen({
    super.key,
    this.showBackButton = true,
  });

  final bool showBackButton;

  Future<void> _openBoardLink(BuildContext context, String rawUrl) async {
    final uri = Uri.tryParse(rawUrl);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Could not open official website.')),
        );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tracks = ref.watch(examTracksProvider);
    final overall = ref.watch(overallExamPrepProgressProvider);
    final selectedBranch = ref.watch(
      appPreferencesProvider.select((p) => p.selectedBranch),
    );
    final shortBranch = AppConstants.shortCodeForBranch(selectedBranch);

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: showBackButton,
        title: const Text('JE / LE Exam Prep'),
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
                _ExamPrepHeaderCard(
                  progress: overall,
                  selectedBranch: selectedBranch,
                ),
                const SizedBox(height: AppSpacing.xl),
                Text(
                  'Choose Exam Track',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: colorScheme.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                for (var i = 0; i < tracks.length; i++) ...[
                  _ExamTrackCard(
                    track: tracks[i],
                    branchShortCode: shortBranch,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => ExamTrackDetailScreen(track: tracks[i]),
                      ),
                    ),
                  ),
                  if (i < tracks.length - 1)
                    const SizedBox(height: AppSpacing.md),
                ],
                const SizedBox(height: AppSpacing.xl),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.verified_user_outlined,
                              size: 18,
                              color: colorScheme.secondary,
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Text(
                                'Verify with Official Exam Boards',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Exam patterns, eligibility, and dates change per notification. Always verify final details on the official SSC, RRB, or BCECEB websites.',
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.xs,
                          children: [
                            for (final track in tracks)
                              ActionChip(
                                avatar: const Icon(
                                  Icons.open_in_new_rounded,
                                  size: 14,
                                ),
                                label: Text(track.shortName),
                                onPressed: () =>
                                    _openBoardLink(context, track.officialUrl),
                              ),
                          ],
                        ),
                      ],
                    ),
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

class _ExamPrepHeaderCard extends StatelessWidget {
  const _ExamPrepHeaderCard({
    required this.progress,
    required this.selectedBranch,
  });

  final ExamPrepProgress progress;
  final String selectedBranch;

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
              const Icon(
                Icons.emoji_events_rounded,
                size: 20,
                color: AppColors.newBadgeBackground,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Tailored for $selectedBranch',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.90),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'After Diploma & Govt. Exam Prep',
            style: theme.textTheme.titleLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Overall Prep: ${progress.doneLabel}',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                progress.fractionLabel,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: Colors.white.withValues(alpha: 0.92),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: progress.ratio,
              minHeight: 10,
              backgroundColor: Colors.white.withValues(alpha: 0.24),
              color: AppColors.newBadgeBackground,
            ),
          ),
        ],
      ),
    );
  }
}

class _ExamTrackCard extends ConsumerWidget {
  const _ExamTrackCard({
    required this.track,
    required this.branchShortCode,
    required this.onTap,
  });

  final ExamTrack track;
  final String branchShortCode;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final progress = ref.watch(examTrackProgressProvider(track));
    final hasMatchingBranch = track.sections.any(
      (section) => section.branchTag == branchShortCode,
    );

    final iconData = switch (track.id) {
      'ssc_je' => Icons.account_balance_rounded,
      'rrb_je' => Icons.train_rounded,
      _ => Icons.school_rounded,
    };

    return Card(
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
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: track.id == 'rrb_je'
                          ? colorScheme.secondaryContainer
                          : colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      iconData,
                      size: 24,
                      color: track.id == 'rrb_je'
                          ? colorScheme.onSecondaryContainer
                          : colorScheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xs,
                          children: [
                            _TrackBadge(
                              label: track.focusBadge,
                              backgroundColor: colorScheme.secondaryContainer,
                              foregroundColor:
                                  colorScheme.onSecondaryContainer,
                            ),
                            if (hasMatchingBranch)
                              _TrackBadge(
                                label: '$branchShortCode Highlighted',
                                backgroundColor: colorScheme.primaryContainer,
                                foregroundColor:
                                    colorScheme.onPrimaryContainer,
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          track.name,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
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
              const SizedBox(height: AppSpacing.sm),
              Text(
                track.overview,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${track.totalSections} Subjects · ${track.totalTopics} Topics · ${track.pdfs.length} PDFs',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Text(
                    progress.doneLabel,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: progress.ratio,
                  minHeight: 8,
                  backgroundColor: colorScheme.surfaceContainerHigh,
                  color: progress.completed > 0 &&
                          progress.completed >= progress.total
                      ? colorScheme.secondary
                      : colorScheme.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TrackBadge extends StatelessWidget {
  const _TrackBadge({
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
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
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
