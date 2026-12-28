import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_constants.dart';
import '../../core/providers/app_preferences_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/feature_placeholder_screen.dart';
import '../attendance/providers/attendance_provider.dart';
import '../attendance/screens/attendance_screen.dart';
import '../calculator/screens/calculator_screen.dart';
import '../exam_prep/providers/exam_prep_provider.dart';
import '../exam_prep/screens/exam_prep_hub_screen.dart';
import '../holidays/screens/holidays_screen.dart';
import '../notices/models/notice_model.dart';
import '../notices/providers/notice_provider.dart';
import '../notices/screens/notice_board_screen.dart';
import '../onboarding/onboarding_screen.dart';
import '../pyqs/screens/pyqs_screen.dart';
import '../results/screens/sbte_result_screen.dart';
import '../syllabus/providers/syllabus_provider.dart';
import '../syllabus/screens/syllabus_screen.dart';
import '../timetable/screens/timetable_screen.dart';

/// Opens a quick Material 3 bottom sheet to switch Diploma branch and semester.
Future<void> showBranchSemesterSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const _BranchSemesterSheet(),
  );
}

class _BranchSemesterSheet extends ConsumerStatefulWidget {
  const _BranchSemesterSheet();

  @override
  ConsumerState<_BranchSemesterSheet> createState() =>
      _BranchSemesterSheetState();
}

class _BranchSemesterSheetState extends ConsumerState<_BranchSemesterSheet> {
  late String _branch;
  late int _semester;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final prefs = ref.read(appPreferencesProvider);
    _branch = prefs.selectedBranch;
    _semester = prefs.selectedSemester;
  }

  Future<void> _saveSelection() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);

    try {
      await ref.read(appPreferencesProvider.notifier).setBranchAndSemester(
            branch: _branch,
            semester: _semester,
          );
      if (!mounted) return;
      final summary = AppConstants.contextPillLabel(
        branch: _branch,
        semester: _semester,
      );
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Switched to $summary'),
            duration: const Duration(seconds: 2),
          ),
        );
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Failed to save changes. Please try again.'),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Switch Branch & Semester',
              style: theme.textTheme.titleLarge?.copyWith(
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Saved offline on this device for instant access.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Diploma Branch',
              style: theme.textTheme.titleSmall?.copyWith(
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            BranchSelector(
              selectedBranch: _branch,
              onSelected: (value) => setState(() => _branch = value),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Semester',
              style: theme.textTheme.titleSmall?.copyWith(
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            SemesterSelector(
              selectedSemester: _semester,
              onSelected: (value) => setState(() => _semester = value),
            ),
            const SizedBox(height: AppSpacing.xl),
            FilledButton.icon(
              onPressed: _isSaving ? null : _saveSelection,
              icon: _isSaving
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: colorScheme.onPrimary,
                      ),
                    )
                  : const Icon(Icons.check_rounded),
              label: Text(_isSaving ? 'Saving...' : 'Save Selection'),
            ),
          ],
        ),
      ),
    );
  }
}

@immutable
class _HomeFeatureItem {
  const _HomeFeatureItem({
    required this.title,
    required this.subtitle,
    required this.description,
    required this.icon,
    required this.useTealAccent,
    required this.highlights,
    this.officialUrl,
    this.officialUrlLabel,
  });

  final String title;
  final String subtitle;
  final String description;
  final IconData icon;
  final bool useTealAccent;
  final List<String> highlights;
  final String? officialUrl;
  final String? officialUrlLabel;
}

const _HomeFeatureItem _kNoticeBoardFeature = _HomeFeatureItem(
  title: 'Notice Board',
  subtitle: 'Live board updates',
  description:
      'Stay informed on SBTE Bihar exam schedules, registration forms, and official letters.',
  icon: Icons.campaign_rounded,
  useTealAccent: true,
  officialUrl: AppConstants.sbteOfficialLettersUrl,
  officialUrlLabel: 'Official Letters & Circulars',
  highlights: [
    'Chronological feed of exam and academic circulars',
    'Bookmark important dates and registration deadlines',
    'Direct reference links to official SBTE letters',
  ],
);

const List<_HomeFeatureItem> _kDashboardFeatures = <_HomeFeatureItem>[
  _HomeFeatureItem(
    title: 'SBTE Syllabus',
    subtitle: '0% completed',
    description:
        'Browse branch-wise and semester-wise SBTE Bihar syllabus topics with offline progress tracking.',
    icon: Icons.menu_book_rounded,
    useTealAccent: false,
    officialUrl: AppConstants.sbteCurriculumUrl,
    officialUrlLabel: 'Official SBTE Curriculum',
    highlights: [
      'Subject & unit checklists for Semesters 1 to 6',
      'Offline completion percentage synced to your dashboard',
      'Quick reference links to official curriculum PDFs',
    ],
  ),
  _HomeFeatureItem(
    title: 'Offline PYQs',
    subtitle: 'Previous year papers',
    description:
        'Access past semester question papers offline to revise important exam patterns anywhere.',
    icon: Icons.description_rounded,
    useTealAccent: true,
    highlights: [
      'Year-wise and subject-wise question paper archive',
      'Offline reading with bookmarks for important questions',
      'Low-data downloads tailored for mobile connections',
    ],
  ),
  _HomeFeatureItem(
    title: 'SBTE Results',
    subtitle: 'Official portal',
    description:
        'Quick guidance and direct reference to the official SBTE Bihar portal for checking semester results.',
    icon: Icons.workspace_premium_rounded,
    useTealAccent: false,
    officialUrl: AppConstants.sbteHomeUrl,
    officialUrlLabel: 'Official SBTE Bihar Portal',
    highlights: [
      'One-tap access to official SBTE Bihar result links',
      'Clear unofficial reminder before leaving the app',
      'Semester result checklist and GPA tracking integration',
    ],
  ),
  _kNoticeBoardFeature,
  _HomeFeatureItem(
    title: 'Attendance Tracker',
    subtitle: '75% criteria',
    description:
        'Track daily subject attendance offline and see how many classes you need to stay above 75%.',
    icon: Icons.fact_check_rounded,
    useTealAccent: false,
    highlights: [
      'One-tap Present / Absent / Cancelled logging',
      'Automatic 75% eligibility indicator per subject',
      'Safe-to-miss and required-to-attend class counter',
    ],
  ),
  _HomeFeatureItem(
    title: 'Class Time Table',
    subtitle: 'Daily schedule',
    description:
        'Keep your weekly diploma lecture and lab timetable organized for quick offline viewing.',
    icon: Icons.schedule_rounded,
    useTealAccent: true,
    highlights: [
      'Custom Monday-to-Saturday period entries',
      'Separate lab, room number, and faculty notes',
      'Today view highlighting the next upcoming class',
    ],
  ),
  _HomeFeatureItem(
    title: 'SGPA & % Calc',
    subtitle: 'Grade calculator',
    description:
        'Estimate your semester SGPA, CGPA, and equivalent percentage quickly without internet access.',
    icon: Icons.calculate_rounded,
    useTealAccent: false,
    highlights: [
      'Credit-weighted SGPA calculator for all semesters',
      'Cumulative CGPA history stored locally on device',
      'Instant percentage conversion preview',
    ],
  ),
  _HomeFeatureItem(
    title: 'JE / LE Exam Prep',
    subtitle: 'SSC JE, RRB JE, BCECE LE',
    description:
        'Structured preparation hub for diploma students targeting Junior Engineer and Lateral Entry exams.',
    icon: Icons.emoji_events_rounded,
    useTealAccent: true,
    highlights: [
      'Syllabus overview for SSC JE, RRB JE, and BCECE LE',
      'Formula sheets and core branch revision notes',
      'Offline practice tracker and exam milestones',
    ],
  ),
  _HomeFeatureItem(
    title: 'Holidays Calendar',
    subtitle: 'Academic holidays',
    description:
        'Plan semester revision and travel around upcoming Bihar academic holidays and key board events.',
    icon: Icons.event_note_rounded,
    useTealAccent: false,
    highlights: [
      'Month-wise academic holiday list available offline',
      'Countdown reminders for exams and semester breaks',
      'Custom personal reminders stored on your device',
    ],
  ),
];

/// Primary dashboard tab featuring quick context switching, notice hero, and 9-card grid.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({
    super.key,
    this.onOpenSyllabus,
    this.onOpenPyqs,
  });

  /// Optional callback invoked when the user taps the SBTE Syllabus card.
  final VoidCallback? onOpenSyllabus;

  /// Optional callback invoked when the user taps the Offline PYQs card.
  final VoidCallback? onOpenPyqs;

  void _openFeature(BuildContext context, _HomeFeatureItem item) {
    if (item.title == 'SBTE Syllabus') {
      if (onOpenSyllabus != null) {
        onOpenSyllabus!();
        return;
      }
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => SyllabusScreen(
            showBackButton: true,
            onChangeBranchSemester: () => showBranchSemesterSheet(context),
          ),
        ),
      );
      return;
    }

    if (item.title == 'Offline PYQs') {
      if (onOpenPyqs != null) {
        onOpenPyqs!();
        return;
      }
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PyqsScreen(
            showBackButton: true,
            onChangeBranchSemester: () => showBranchSemesterSheet(context),
          ),
        ),
      );
      return;
    }

    if (item.title == 'Attendance Tracker') {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const AttendanceScreen(),
        ),
      );
      return;
    }

    if (item.title == 'Class Time Table') {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const TimetableScreen(),
        ),
      );
      return;
    }

    if (item.title == 'SGPA & % Calc') {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const CalculatorScreen(),
        ),
      );
      return;
    }

    if (item.title == 'Notice Board') {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const NoticeBoardScreen(),
        ),
      );
      return;
    }

    if (item.title == 'SBTE Results') {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const SbteResultScreen(),
        ),
      );
      return;
    }

    if (item.title == 'Holidays Calendar') {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const HolidaysScreen(),
        ),
      );
      return;
    }

    if (item.title == 'JE / LE Exam Prep') {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const ExamPrepHubScreen(),
        ),
      );
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FeaturePlaceholderScreen(
          title: item.title,
          subtitle: item.subtitle,
          description: item.description,
          icon: item.icon,
          useTealAccent: item.useTealAccent,
          officialUrl: item.officialUrl,
          officialUrlLabel: item.officialUrlLabel,
          upcomingHighlights: item.highlights,
        ),
      ),
    );
  }

  void _openLatestNotice(BuildContext context) {
    _openFeature(context, _kNoticeBoardFeature);
  }

  Future<void> _toggleTheme(BuildContext context, WidgetRef ref) async {
    final brightness = Theme.of(context).brightness;
    try {
      await ref
          .read(appPreferencesProvider.notifier)
          .toggleTheme(currentBrightness: brightness);
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Could not update theme preference.'),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final prefs = ref.watch(appPreferencesProvider);
    final syllabusProgress = ref.watch(overallSyllabusProgressProvider);
    final attendanceSubtitle = ref.watch(attendanceProvider).homeSubtitle;
    final examPrepProgress = ref.watch(overallExamPrepProgressProvider);
    final examPrepSubtitle = examPrepProgress.completed > 0
        ? '${examPrepProgress.percent}% prep done'
        : 'SSC JE, RRB JE, BCECE LE';
    final latestNotice = ref.watch(latestNoticeProvider);
    final isDark = theme.brightness == Brightness.dark;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final pillLabel = AppConstants.contextPillLabel(
      branch: prefs.selectedBranch,
      semester: prefs.selectedSemester,
    );

    return Scaffold(
      appBar: AppBar(
        titleSpacing: AppSpacing.lg,
        title: const Text(
          AppConstants.appName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          _ContextPillChip(
            label: pillLabel,
            fullLabel:
                '${prefs.selectedBranch}, ${AppConstants.semesterLabel(prefs.selectedSemester)}',
            onTap: () => showBranchSemesterSheet(context),
          ),
          const SizedBox(width: 2),
          IconButton(
            tooltip: isDark ? 'Switch to light mode' : 'Switch to dark mode',
            onPressed: () => _toggleTheme(context, ref),
            icon: AnimatedSwitcher(
              duration: reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 200),
              child: Icon(
                isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                key: ValueKey<bool>(isDark),
              ),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.lg,
                    AppSpacing.lg,
                    AppSpacing.xl,
                  ),
                  sliver: SliverList.list(
                    children: [
                      _LatestNoticeBanner(
                        brightness: theme.brightness,
                        latestNotice: latestNotice,
                        onTap: () => _openLatestNotice(context),
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Explore Features',
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: colorScheme.onSurface,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Flexible(
                            child: Text(
                              AppConstants.semesterLabel(
                                prefs.selectedSemester,
                              ),
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: colorScheme.secondary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      _ResponsiveFeatureGrid(
                        features: _kDashboardFeatures,
                        syllabusSubtitle: syllabusProgress.shortCompletedLabel,
                        attendanceSubtitle: attendanceSubtitle,
                        examPrepSubtitle: examPrepSubtitle,
                        onFeatureTap: (item) => _openFeature(context, item),
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      const _UnofficialDisclaimerCard(),
                    ],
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

class _ContextPillChip extends StatelessWidget {
  const _ContextPillChip({
    required this.label,
    required this.fullLabel,
    required this.onTap,
  });

  final String label;
  final String fullLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Semantics(
      button: true,
      label: 'Change branch and semester, currently $fullLabel',
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 148),
        child: Material(
          color: colorScheme.primaryContainer,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
            side: BorderSide(color: colorScheme.outlineVariant),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      label,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: colorScheme.onPrimaryContainer,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 18,
                    color: colorScheme.onPrimaryContainer,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LatestNoticeBanner extends StatelessWidget {
  const _LatestNoticeBanner({
    required this.brightness,
    required this.latestNotice,
    required this.onTap,
  });

  final Brightness brightness;
  final NoticeItem? latestNotice;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final notice = latestNotice;
    final bannerTitle = notice?.title ?? 'Latest SBTE Notice';
    final bannerBody = notice?.summary ??
        'Check exam schedules, registration circulars, and official letters from SBTE Bihar.';
    final metaLine = notice == null
        ? 'Official Board Updates'
        : '${notice.category} · ${notice.formattedDate}';

    return Semantics(
      button: true,
      label: '$bannerTitle, new. Tap to open Notice Board.',
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: AppTheme.heroGradient(brightness),
          borderRadius: BorderRadius.circular(AppSpacing.radiusXl),
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(AppSpacing.radiusXl),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            splashColor: Colors.white.withValues(alpha: 0.14),
            highlightColor: Colors.white.withValues(alpha: 0.08),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.newBadgeBackground,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.campaign_rounded,
                              size: 14,
                              color: AppColors.newBadgeForeground,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'NEW',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: AppColors.newBadgeForeground,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          metaLine,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: Colors.white.withValues(alpha: 0.90),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    bannerTitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    bannerBody,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: Colors.white.withValues(alpha: 0.92),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'View Notice Board',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(
                        Icons.arrow_forward_rounded,
                        size: 18,
                        color: Colors.white,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ResponsiveFeatureGrid extends StatelessWidget {
  const _ResponsiveFeatureGrid({
    required this.features,
    required this.syllabusSubtitle,
    required this.attendanceSubtitle,
    required this.examPrepSubtitle,
    required this.onFeatureTap,
  });

  final List<_HomeFeatureItem> features;
  final String syllabusSubtitle;
  final String attendanceSubtitle;
  final String examPrepSubtitle;
  final ValueChanged<_HomeFeatureItem> onFeatureTap;

  String _subtitleFor(_HomeFeatureItem item) {
    if (item.title == 'SBTE Syllabus') {
      return syllabusSubtitle;
    }
    if (item.title == 'Attendance Tracker') {
      return attendanceSubtitle;
    }
    if (item.title == 'JE / LE Exam Prep') {
      return examPrepSubtitle;
    }
    return item.subtitle;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 600 ? 3 : 2;
        const gap = AppSpacing.md;
        final rows = <Widget>[];

        var index = 0;
        while (index < features.length) {
          final remaining = features.length - index;

          // On 2-column phones, render the final odd item as a balanced full-width card.
          if (columns == 2 && remaining == 1) {
            final item = features[index];
            rows.add(
              _FeatureGridCard(
                item: item,
                subtitleOverride: _subtitleFor(item),
                horizontalLayout: true,
                onTap: () => onFeatureTap(item),
              ),
            );
            break;
          }

          final countInRow = remaining < columns ? remaining : columns;
          final rowItems = features.sublist(index, index + countInRow);
          rows.add(
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var col = 0; col < columns; col++) ...[
                    if (col > 0) const SizedBox(width: gap),
                    Expanded(
                      child: col < rowItems.length
                          ? _FeatureGridCard(
                              item: rowItems[col],
                              subtitleOverride: _subtitleFor(rowItems[col]),
                              horizontalLayout: false,
                              onTap: () => onFeatureTap(rowItems[col]),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ),
          );

          index += countInRow;
          if (index < features.length) {
            rows.add(const SizedBox(height: gap));
          }
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: rows,
        );
      },
    );
  }
}

class _FeatureGridCard extends StatelessWidget {
  const _FeatureGridCard({
    required this.item,
    required this.subtitleOverride,
    required this.horizontalLayout,
    required this.onTap,
  });

  final _HomeFeatureItem item;
  final String subtitleOverride;
  final bool horizontalLayout;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final iconBgColor = item.useTealAccent
        ? colorScheme.secondaryContainer
        : colorScheme.primaryContainer;
    final iconColor = item.useTealAccent
        ? colorScheme.onSecondaryContainer
        : colorScheme.onPrimaryContainer;

    final iconBox = Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: iconBgColor,
        borderRadius: BorderRadius.circular(13),
      ),
      child: Icon(
        item.icon,
        size: 22,
        color: iconColor,
      ),
    );

    return Semantics(
      button: true,
      label: '${item.title}. $subtitleOverride',
      child: Card(
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: horizontalLayout
                ? Row(
                    children: [
                      iconBox,
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.title,
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: colorScheme.onSurface,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              subtitleOverride,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          iconBox,
                          const Spacer(),
                          Icon(
                            Icons.arrow_outward_rounded,
                            size: 16,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        item.title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: colorScheme.onSurface,
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitleOverride,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _UnofficialDisclaimerCard extends StatelessWidget {
  const _UnofficialDisclaimerCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => copyUrlWithFeedback(
            context,
            AppConstants.sbteHomeUrl,
            label: 'Official SBTE URL',
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 18,
                  color: colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppConstants.unofficialDisclaimer,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Tap to copy official URL',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Icon(
                  Icons.copy_rounded,
                  size: 16,
                  color: colorScheme.primary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
