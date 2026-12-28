import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/feature_placeholder_screen.dart';
import '../attendance/providers/attendance_provider.dart';
import '../attendance/screens/attendance_screen.dart';
import '../calculator/providers/calculator_provider.dart';
import '../calculator/screens/calculator_screen.dart';
import '../holidays/screens/holidays_screen.dart';
import '../notices/screens/notice_board_screen.dart';
import '../results/screens/sbte_result_screen.dart';
import '../timetable/providers/timetable_provider.dart';
import '../timetable/screens/timetable_screen.dart';

/// Hub screen for all 100% offline academic utilities and upcoming Phase 5/6 shortcuts.
class ToolsHubScreen extends ConsumerWidget {
  const ToolsHubScreen({super.key});

  void _push(BuildContext context, Widget page) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => page),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final attendance = ref.watch(attendanceProvider);
    final slots = ref.watch(timetableProvider);
    final historyCount = ref.watch(calculatorHistoryProvider).length;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Student Tools'),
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
                Text(
                  'Offline Academic Utilities',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: colorScheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                _ToolCard(
                  icon: Icons.fact_check_rounded,
                  title: 'Attendance Tracker',
                  subtitle: attendance.subjects.isEmpty
                      ? '75% criteria · Tap to add subjects'
                      : '${attendance.homeSubtitle} · ${attendance.subjects.length} subjects',
                  badgeLabel: 'Offline',
                  useTealAccent: false,
                  onTap: () => _push(context, const AttendanceScreen()),
                ),
                const SizedBox(height: AppSpacing.md),
                _ToolCard(
                  icon: Icons.schedule_rounded,
                  title: 'Class Time Table',
                  subtitle: slots.isEmpty
                      ? 'Daily Mon–Sat schedule with 10m reminders'
                      : '${slots.length} scheduled ${slots.length == 1 ? 'class' : 'classes'}',
                  badgeLabel: 'Offline',
                  useTealAccent: true,
                  onTap: () => _push(context, const TimetableScreen()),
                ),
                const SizedBox(height: AppSpacing.md),
                _ToolCard(
                  icon: Icons.calculate_rounded,
                  title: 'SGPA / CGPA / % Calc',
                  subtitle: historyCount == 0
                      ? '10-point scale & percentage converter'
                      : '$historyCount saved ${historyCount == 1 ? 'calculation' : 'calculations'}',
                  badgeLabel: 'Offline',
                  useTealAccent: false,
                  onTap: () => _push(context, const CalculatorScreen()),
                ),
                const SizedBox(height: AppSpacing.xl),
                Text(
                  'SBTE Updates & Upcoming Modules',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: colorScheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Card(
                  child: Column(
                    children: [
                      _UpcomingTile(
                        icon: Icons.campaign_rounded,
                        title: 'Notice Board',
                        subtitle: 'Real-time circulars & offline cache',
                        onTap: () => _push(context, const NoticeBoardScreen()),
                      ),
                      const Divider(),
                      _UpcomingTile(
                        icon: Icons.workspace_premium_rounded,
                        title: 'SBTE Results',
                        subtitle: 'Official portal WebView & saved roll numbers',
                        onTap: () => _push(context, const SbteResultScreen()),
                      ),
                      const Divider(),
                      _UpcomingTile(
                        icon: Icons.event_note_rounded,
                        title: 'Holidays Calendar',
                        subtitle: '2026–2027 Bihar & academic holidays',
                        onTap: () => _push(context, const HolidaysScreen()),
                      ),
                      const Divider(),
                      _UpcomingTile(
                        icon: Icons.emoji_events_rounded,
                        title: 'JE / LE Exam Prep',
                        subtitle: 'SSC JE, RRB JE, and BCECE LE (Phase 6)',
                        onTap: () => _push(
                          context,
                          const FeaturePlaceholderScreen(
                            title: 'JE / LE Exam Prep',
                            subtitle: 'SSC JE, RRB JE, BCECE LE',
                            description:
                                'Structured revision hub for diploma students targeting Junior Engineer and Lateral Entry exams.',
                            icon: Icons.emoji_events_rounded,
                            useTealAccent: true,
                            upcomingHighlights: [
                              'Syllabus overview for SSC JE, RRB JE, and BCECE LE',
                              'Formula sheets and core branch revision notes',
                            ],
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
      ),
    );
  }
}

class _ToolCard extends StatelessWidget {
  const _ToolCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.badgeLabel,
    required this.useTealAccent,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String badgeLabel;
  final bool useTealAccent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final bg = useTealAccent
        ? colorScheme.secondaryContainer
        : colorScheme.primaryContainer;
    final fg = useTealAccent
        ? colorScheme.onSecondaryContainer
        : colorScheme.onPrimaryContainer;

    return Card(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, size: 24, color: fg),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: colorScheme.secondaryContainer,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            badgeLabel,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colorScheme.onSecondaryContainer,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Icon(
                Icons.chevron_right_rounded,
                color: colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _UpcomingTile extends StatelessWidget {
  const _UpcomingTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return ListTile(
      leading: Icon(icon, color: colorScheme.primary),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: onTap,
    );
  }
}
