import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_theme.dart';
import '../data/notice_repository.dart';
import '../models/notice_model.dart';
import '../providers/notice_provider.dart';

/// Real-time Notice Board backed by Firestore `notices` with offline caching.
class NoticeBoardScreen extends ConsumerStatefulWidget {
  const NoticeBoardScreen({
    super.key,
    this.showBackButton = true,
  });

  final bool showBackButton;

  @override
  ConsumerState<NoticeBoardScreen> createState() => _NoticeBoardScreenState();
}

class _NoticeBoardScreenState extends ConsumerState<NoticeBoardScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openDetailSheet(NoticeItem notice) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _NoticeDetailSheet(notice: notice),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final noticesAsync = ref.watch(noticeProvider);

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: widget.showBackButton,
        title: const Text('Notice Board'),
        actions: [
          if (noticesAsync.value case final NoticeFeedState feed)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.md),
              child: _StatusPill(source: feed.source),
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: noticesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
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
                      const Text('Could not load notices right now.'),
                      const SizedBox(height: AppSpacing.md),
                      FilledButton.icon(
                        onPressed: () => ref.invalidate(noticeProvider),
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              ),
              data: (feed) {
                final filtered = feed.filteredItems;
                final hasFilters = feed.selectedCategory != 'All' ||
                    feed.searchQuery.trim().isNotEmpty;

                return RefreshIndicator(
                  onRefresh: () => ref.read(noticeProvider.notifier).refresh(),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.md,
                      AppSpacing.lg,
                      AppSpacing.xxl,
                    ),
                    children: [
                      TextField(
                        controller: _searchController,
                        onChanged: (value) => ref
                            .read(noticeProvider.notifier)
                            .setSearchQuery(value),
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          hintText: 'Search notices, exams, or circulars...',
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: feed.searchQuery.isNotEmpty
                              ? IconButton(
                                  tooltip: 'Clear search',
                                  onPressed: () {
                                    _searchController.clear();
                                    ref
                                        .read(noticeProvider.notifier)
                                        .setSearchQuery('');
                                  },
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
                      const SizedBox(height: AppSpacing.sm),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (var i = 0; i < kNoticeCategories.length; i++) ...[
                              if (i > 0) const SizedBox(width: AppSpacing.xs),
                              ChoiceChip(
                                label: Text(kNoticeCategories[i]),
                                selected:
                                    feed.selectedCategory == kNoticeCategories[i],
                                onSelected: (_) => ref
                                    .read(noticeProvider.notifier)
                                    .setCategory(kNoticeCategories[i]),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      if (filtered.isEmpty)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.xl),
                            child: Column(
                              children: [
                                Icon(
                                  Icons.notifications_off_outlined,
                                  size: 40,
                                  color: colorScheme.onSurfaceVariant,
                                ),
                                const SizedBox(height: AppSpacing.md),
                                Text(
                                  'No notices match your current filter.',
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                                if (hasFilters) ...[
                                  const SizedBox(height: AppSpacing.md),
                                  OutlinedButton.icon(
                                    onPressed: () {
                                      _searchController.clear();
                                      ref
                                          .read(noticeProvider.notifier)
                                          .clearFilters();
                                    },
                                    icon: const Icon(Icons.close_rounded, size: 18),
                                    label: const Text('Clear Filters'),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        )
                      else
                        for (var i = 0; i < filtered.length; i++) ...[
                          _NoticeCard(
                            notice: filtered[i],
                            onTap: () => _openDetailSheet(filtered[i]),
                          ),
                          if (i < filtered.length - 1)
                            const SizedBox(height: AppSpacing.md),
                        ],
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.source});

  final NoticeFeedSource source;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isLive = source.isLive;
    final bg =
        isLive ? colorScheme.secondaryContainer : colorScheme.surfaceContainer;
    final fg =
        isLive ? colorScheme.onSecondaryContainer : colorScheme.onSurfaceVariant;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isLive ? Icons.cloud_done_outlined : Icons.verified_outlined,
            size: 14,
            color: fg,
          ),
          const SizedBox(width: 4),
          Text(
            source.badgeLabel,
            style: theme.textTheme.labelSmall?.copyWith(
              color: fg,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({
    required this.notice,
    required this.onTap,
  });

  final NoticeItem notice;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
      shape: notice.isImportant
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
              side: BorderSide(
                color: colorScheme.error.withValues(alpha: 0.72),
                width: 1.6,
              ),
            )
          : null,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  if (notice.isNew)
                    const _BadgeChip(
                      label: 'NEW',
                      backgroundColor: AppColors.newBadgeBackground,
                      foregroundColor: AppColors.newBadgeForeground,
                    ),
                  if (notice.isImportant)
                    _BadgeChip(
                      icon: Icons.priority_high_rounded,
                      label: 'IMPORTANT',
                      backgroundColor: colorScheme.error.withValues(alpha: 0.14),
                      foregroundColor: colorScheme.error,
                    ),
                  _BadgeChip(
                    label: notice.category,
                    backgroundColor: colorScheme.primaryContainer,
                    foregroundColor: colorScheme.onPrimaryContainer,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                notice.title,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: colorScheme.onSurface,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                notice.summary,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Icon(
                    Icons.calendar_today_outlined,
                    size: 14,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      notice.formattedDate,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  if (notice.hasPdf)
                    Icon(
                      Icons.picture_as_pdf_outlined,
                      size: 16,
                      color: colorScheme.secondary,
                    ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NoticeDetailSheet extends StatelessWidget {
  const _NoticeDetailSheet({required this.notice});

  final NoticeItem notice;

  Future<void> _launchExternal(BuildContext context, String rawUrl) async {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) return;
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched && context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(content: Text('Could not open link externally.')),
          );
      }
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Could not open link externally.')),
        );
    }
  }

  Future<void> _shareNotice() async {
    final pdfLine = notice.hasPdf ? '\nPDF: ${notice.pdfUrl}' : '';
    final text = '${notice.title}\n'
        'Category: ${notice.category} · ${notice.formattedDate}\n\n'
        '${notice.summary}\n\n'
        'Official Link: ${notice.sourceUrl}$pdfLine\n'
        '— Shared via Apna SBTE';
    await SharePlus.instance.share(
      ShareParams(
        title: notice.title,
        text: text,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final pdfUrl = notice.pdfUrl;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.xl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              if (notice.isNew)
                const _BadgeChip(
                  label: 'NEW',
                  backgroundColor: AppColors.newBadgeBackground,
                  foregroundColor: AppColors.newBadgeForeground,
                ),
              if (notice.isImportant)
                _BadgeChip(
                  icon: Icons.priority_high_rounded,
                  label: 'IMPORTANT',
                  backgroundColor: colorScheme.error.withValues(alpha: 0.14),
                  foregroundColor: colorScheme.error,
                ),
              _BadgeChip(
                label: notice.category,
                backgroundColor: colorScheme.primaryContainer,
                foregroundColor: colorScheme.onPrimaryContainer,
              ),
              _BadgeChip(
                label: notice.formattedDate,
                backgroundColor: colorScheme.surfaceContainer,
                foregroundColor: colorScheme.onSurfaceVariant,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            notice.title,
            style: theme.textTheme.titleLarge?.copyWith(
              color: colorScheme.onSurface,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            notice.summary,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          FilledButton.icon(
            onPressed: () => _launchExternal(context, notice.sourceUrl),
            icon: const Icon(Icons.open_in_browser_rounded, size: 20),
            label: const Text('Open Official Link'),
          ),
          if (pdfUrl != null) ...[
            const SizedBox(height: AppSpacing.sm),
            FilledButton.tonalIcon(
              onPressed: () => _launchExternal(context, pdfUrl),
              icon: const Icon(Icons.picture_as_pdf_rounded, size: 20),
              label: const Text('View PDF'),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          OutlinedButton.icon(
            onPressed: _shareNotice,
            icon: const Icon(Icons.share_rounded, size: 18),
            label: const Text('Share Notice'),
          ),
        ],
      ),
    );
  }
}

class _BadgeChip extends StatelessWidget {
  const _BadgeChip({
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
    this.icon,
  });

  final String label;
  final Color backgroundColor;
  final Color foregroundColor;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: foregroundColor),
            const SizedBox(width: 2),
          ],
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: foregroundColor,
                  fontWeight: FontWeight.w800,
                ),
          ),
        ],
      ),
    );
  }
}
