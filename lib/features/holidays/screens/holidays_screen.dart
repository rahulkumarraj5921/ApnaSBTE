import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_preferences_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../data/holidays_repository.dart';
import '../models/holiday_model.dart';

final _holidaysRepositoryProvider = Provider<HolidaysRepository>((ref) {
  return HolidaysRepository(ref.watch(sharedPreferencesProvider));
});

final _holidaysFeedProvider = FutureProvider<HolidayFetchResult>((ref) async {
  return ref.watch(_holidaysRepositoryProvider).fetchHolidays();
});

/// 2026–2027 Bihar & Academic Holidays calendar with upcoming countdown.
class HolidaysScreen extends ConsumerStatefulWidget {
  const HolidaysScreen({
    super.key,
    this.showBackButton = true,
  });

  final bool showBackButton;

  @override
  ConsumerState<HolidaysScreen> createState() => _HolidaysScreenState();
}

class _HolidaysScreenState extends ConsumerState<HolidaysScreen> {
  String _selectedCategory = 'All';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final holidaysAsync = ref.watch(_holidaysFeedProvider);
    final now = DateTime.now();

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: widget.showBackButton,
        title: const Text('Holidays Calendar'),
        actions: [
          if (holidaysAsync.value case final HolidayFetchResult result)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.md),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: result.isLive
                      ? colorScheme.secondaryContainer
                      : colorScheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: colorScheme.outlineVariant),
                ),
                child: Text(
                  result.isLive ? 'Live · Firestore' : 'Offline Calendar',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: result.isLive
                        ? colorScheme.onSecondaryContainer
                        : colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: holidaysAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => Center(
                child: FilledButton.icon(
                  onPressed: () => ref.invalidate(_holidaysFeedProvider),
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Retry'),
                ),
              ),
              data: (result) {
                final upcomingCandidates = result.items
                    .where((item) => item.daysUntil(now) >= 0)
                    .toList()
                  ..sort((a, b) => a.date.compareTo(b.date));
                final nextHoliday = upcomingCandidates.isEmpty
                    ? null
                    : upcomingCandidates.first;

                final filtered = result.items.where((item) {
                  if (_selectedCategory == 'All') return true;
                  return item.category.toLowerCase() ==
                      _selectedCategory.toLowerCase();
                }).toList()
                  ..sort((a, b) => a.date.compareTo(b.date));

                final grouped = <String, List<HolidayItem>>{};
                for (final item in filtered) {
                  grouped
                      .putIfAbsent(item.monthYearLabel, () => <HolidayItem>[])
                      .add(item);
                }

                return ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.lg,
                    AppSpacing.lg,
                    AppSpacing.xxl,
                  ),
                  children: [
                    if (nextHoliday != null) ...[
                      _UpcomingCountdownCard(
                        holiday: nextHoliday,
                        daysLeft: nextHoliday.daysUntil(now),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                    ],
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (var i = 0; i < kHolidayCategories.length; i++) ...[
                            if (i > 0) const SizedBox(width: AppSpacing.xs),
                            ChoiceChip(
                              label: Text(kHolidayCategories[i]),
                              selected:
                                  _selectedCategory == kHolidayCategories[i],
                              onSelected: (_) => setState(
                                () => _selectedCategory = kHolidayCategories[i],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    if (grouped.isEmpty)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.xl),
                          child: Text(
                            'No holidays found for "$_selectedCategory".',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      )
                    else
                      for (final entry in grouped.entries) ...[
                        Padding(
                          padding: const EdgeInsets.only(
                            bottom: AppSpacing.sm,
                            top: AppSpacing.xs,
                          ),
                          child: Text(
                            entry.key,
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: colorScheme.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Card(
                          child: Column(
                            children: [
                              for (var i = 0; i < entry.value.length; i++) ...[
                                _HolidayRowTile(
                                  holiday: entry.value[i],
                                  daysLeft: entry.value[i].daysUntil(now),
                                ),
                                if (i < entry.value.length - 1) const Divider(),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                      ],
                    Text(
                      'Source: Bihar Govt. Notification No. 3/H-01/2026-19063/SA (egazette.bihar.gov.in). Muslim festival dates are subject to moon sighting.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall,
                    ),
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

class _UpcomingCountdownCard extends StatelessWidget {
  const _UpcomingCountdownCard({
    required this.holiday,
    required this.daysLeft,
  });

  final HolidayItem holiday;
  final int daysLeft;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final countdownLabel = switch (daysLeft) {
      0 => 'Today!',
      1 => 'Tomorrow',
      _ => '$daysLeft days left',
    };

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
                  'UPCOMING HOLIDAY',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: Colors.white.withValues(alpha: 0.90),
                    letterSpacing: 0.6,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  holiday.title,
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${holiday.formattedDate} · ${holiday.category}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: Colors.white.withValues(alpha: 0.92),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: AppColors.newBadgeBackground,
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            ),
            child: Text(
              countdownLabel,
              style: theme.textTheme.labelLarge?.copyWith(
                color: AppColors.newBadgeForeground,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HolidayRowTile extends StatelessWidget {
  const _HolidayRowTile({
    required this.holiday,
    required this.daysLeft,
  });

  final HolidayItem holiday;
  final int daysLeft;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isPast = daysLeft < 0;

    return ListTile(
      leading: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: isPast
              ? colorScheme.surfaceContainer
              : colorScheme.primaryContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              holiday.dayText,
              style: theme.textTheme.titleSmall?.copyWith(
                color: isPast
                    ? colorScheme.onSurfaceVariant
                    : colorScheme.onPrimaryContainer,
                fontWeight: FontWeight.w800,
                height: 1.0,
              ),
            ),
            Text(
              holiday.shortMonthUpper,
              style: theme.textTheme.labelSmall?.copyWith(
                color: isPast
                    ? colorScheme.onSurfaceVariant
                    : colorScheme.onPrimaryContainer,
                fontSize: 10,
                height: 1.1,
              ),
            ),
          ],
        ),
      ),
      title: Text(
        holiday.title,
        style: theme.textTheme.titleSmall?.copyWith(
          color: isPast ? colorScheme.onSurfaceVariant : colorScheme.onSurface,
          fontWeight: FontWeight.w700,
        ),
      ),
      subtitle: holiday.description.isNotEmpty
          ? Text(holiday.description, maxLines: 2, overflow: TextOverflow.ellipsis)
          : Text(holiday.formattedDate),
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: colorScheme.secondaryContainer,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          holiday.category,
          style: theme.textTheme.labelSmall?.copyWith(
            color: colorScheme.onSecondaryContainer,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
