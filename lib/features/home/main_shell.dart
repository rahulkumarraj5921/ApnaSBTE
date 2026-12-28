import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_constants.dart';
import '../../core/providers/app_preferences_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/feature_placeholder_screen.dart';
import '../onboarding/onboarding_screen.dart';
import '../syllabus/screens/syllabus_screen.dart';
import 'home_screen.dart';

/// Main bottom-navigation shell preserving tab state via [IndexedStack].
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _selectedIndex = 0;
  late final List<Widget> _pages;

  @override
  void initState() {
    super.initState();
    _pages = <Widget>[
      HomeScreen(
        onOpenSyllabus: () => _onDestinationSelected(1),
      ),
      SyllabusScreen(
        showBackButton: false,
        onChangeBranchSemester: () => showBranchSemesterSheet(context),
      ),
      const FeaturePlaceholderScreen(
        title: 'Offline PYQs',
        subtitle: 'Previous year papers',
        description:
            'Previous year diploma question papers organized by branch, semester, and subject will appear here.',
        icon: Icons.description_rounded,
        useTealAccent: true,
        showBackButton: false,
        upcomingHighlights: [
          'Fast offline viewing once papers are saved',
          'Year-wise filters and subject search',
          'Bookmark frequently repeated exam questions',
        ],
      ),
      const FeaturePlaceholderScreen(
        title: 'Student Tools',
        subtitle: 'Attendance, timetable & calculators',
        description:
            'Your everyday offline diploma utilities—Attendance Tracker, Class Time Table, SGPA Calculator, and Holidays Calendar—will be grouped here.',
        icon: Icons.calculate_rounded,
        useTealAccent: false,
        showBackButton: false,
        upcomingHighlights: [
          '75% attendance calculator with safe-bunk counter',
          'Custom weekly lecture and lab timetable',
          'Credit-weighted SGPA, CGPA, and percentage converter',
        ],
      ),
      const _SettingsTab(),
    ];
  }

  void _onDestinationSelected(int index) {
    if (_selectedIndex == index) return;
    setState(() => _selectedIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return PopScope(
      canPop: _selectedIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _selectedIndex != 0) {
          setState(() => _selectedIndex = 0);
        }
      },
      child: Scaffold(
        body: IndexedStack(
          index: _selectedIndex,
          children: _pages,
        ),
        bottomNavigationBar: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: colorScheme.outlineVariant),
            ),
          ),
          child: NavigationBar(
            selectedIndex: _selectedIndex,
            onDestinationSelected: _onDestinationSelected,
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home_rounded),
                label: 'Home',
              ),
              NavigationDestination(
                icon: Icon(Icons.menu_book_outlined),
                selectedIcon: Icon(Icons.menu_book_rounded),
                label: 'Syllabus',
              ),
              NavigationDestination(
                icon: Icon(Icons.description_outlined),
                selectedIcon: Icon(Icons.description_rounded),
                label: 'PYQs',
              ),
              NavigationDestination(
                icon: Icon(Icons.calculate_outlined),
                selectedIcon: Icon(Icons.calculate_rounded),
                label: 'Tools',
              ),
              NavigationDestination(
                icon: Icon(Icons.settings_outlined),
                selectedIcon: Icon(Icons.settings_rounded),
                label: 'Settings',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SettingsTab extends ConsumerWidget {
  const _SettingsTab();

  Future<void> _updateSemester(
    BuildContext context,
    WidgetRef ref,
    int semester,
  ) async {
    try {
      await ref.read(appPreferencesProvider.notifier).setSemester(semester);
    } catch (_) {
      if (!context.mounted) return;
      _showSaveError(context);
    }
  }

  Future<void> _updateThemeMode(
    BuildContext context,
    WidgetRef ref,
    ThemeMode mode,
  ) async {
    try {
      await ref.read(appPreferencesProvider.notifier).setThemeMode(mode);
    } catch (_) {
      if (!context.mounted) return;
      _showSaveError(context);
    }
  }

  void _showSaveError(BuildContext context) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Could not save setting on this device.'),
        ),
      );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final prefs = ref.watch(appPreferencesProvider);
    final branchInfo = AppConstants.branchByName(prefs.selectedBranch);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.xxl,
              ),
              children: [
                const _SectionHeading(title: 'Academic Profile'),
                const SizedBox(height: AppSpacing.sm),
                Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ListTile(
                        leading: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            branchInfo.icon,
                            size: 20,
                            color: colorScheme.onPrimaryContainer,
                          ),
                        ),
                        title: const Text('Diploma Branch'),
                        subtitle: Text(prefs.selectedBranch),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => showBranchSemesterSheet(context),
                      ),
                      const Divider(),
                      Padding(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Current Semester',
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: colorScheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Selected: ${AppConstants.semesterLabel(prefs.selectedSemester)}',
                              style: theme.textTheme.bodySmall,
                            ),
                            const SizedBox(height: AppSpacing.md),
                            SemesterSelector(
                              selectedSemester: prefs.selectedSemester,
                              onSelected: (semester) => _updateSemester(
                                context,
                                ref,
                                semester,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                const _SectionHeading(title: 'Appearance'),
                const SizedBox(height: AppSpacing.sm),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'App Theme',
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Saved offline and applied immediately across all screens.',
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        SegmentedButton<ThemeMode>(
                          segments: const [
                            ButtonSegment<ThemeMode>(
                              value: ThemeMode.system,
                              icon: Icon(Icons.brightness_auto_rounded, size: 18),
                              label: Text('System'),
                            ),
                            ButtonSegment<ThemeMode>(
                              value: ThemeMode.light,
                              icon: Icon(Icons.light_mode_outlined, size: 18),
                              label: Text('Light'),
                            ),
                            ButtonSegment<ThemeMode>(
                              value: ThemeMode.dark,
                              icon: Icon(Icons.dark_mode_outlined, size: 18),
                              label: Text('Dark'),
                            ),
                          ],
                          selected: <ThemeMode>{prefs.themeMode},
                          onSelectionChanged: (selection) {
                            if (selection.isEmpty) return;
                            _updateThemeMode(context, ref, selection.first);
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                const _SectionHeading(title: 'Official SBTE Bihar Links'),
                const SizedBox(height: AppSpacing.sm),
                Card(
                  child: Column(
                    children: [
                      for (int i = 0; i < AppConstants.officialLinks.length; i++) ...[
                        _OfficialLinkTile(link: AppConstants.officialLinks[i]),
                        if (i < AppConstants.officialLinks.length - 1)
                          const Divider(),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                const _SectionHeading(title: 'Official Disclaimer'),
                const SizedBox(height: AppSpacing.sm),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.info_outline_rounded,
                              size: 20,
                              color: colorScheme.secondary,
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Text(
                                AppConstants.unofficialDisclaimer,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: colorScheme.onSurface,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.md),
                        const Divider(),
                        const SizedBox(height: AppSpacing.md),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${AppConstants.appName} • v${AppConstants.appVersion}',
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                            Text(
                              '${AppConstants.phaseLabel} • Offline',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colorScheme.secondary,
                              ),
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

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      title,
      style: theme.textTheme.titleSmall?.copyWith(
        color: theme.colorScheme.primary,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

class _OfficialLinkTile extends StatelessWidget {
  const _OfficialLinkTile({required this.link});

  final OfficialPortalLink link;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return ListTile(
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: colorScheme.secondaryContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(
          link.icon,
          size: 20,
          color: colorScheme.onSecondaryContainer,
        ),
      ),
      title: Text(link.title),
      subtitle: Text(
        link.url,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: IconButton(
        tooltip: 'Copy ${link.title} link',
        onPressed: () => copyUrlWithFeedback(
          context,
          link.url,
          label: link.title,
        ),
        icon: const Icon(Icons.copy_rounded, size: 20),
      ),
      onTap: () => copyUrlWithFeedback(
        context,
        link.url,
        label: link.title,
      ),
    );
  }
}
