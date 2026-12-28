import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/providers/app_preferences_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../models/pyq_model.dart';
import '../providers/pyq_provider.dart';
import 'pdf_viewer_screen.dart';

/// Displays previous year question papers with offline caching, search, and filters.
class PyqsScreen extends ConsumerStatefulWidget {
  const PyqsScreen({
    super.key,
    this.showBackButton = false,
    this.onChangeBranchSemester,
  });

  final bool showBackButton;
  final VoidCallback? onChangeBranchSemester;

  @override
  ConsumerState<PyqsScreen> createState() => _PyqsScreenState();
}

class _PyqsScreenState extends ConsumerState<PyqsScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  int? _selectedYear;
  String? _selectedSubject;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _clearFilters() {
    _searchController.clear();
    setState(() {
      _query = '';
      _selectedYear = null;
      _selectedSubject = null;
    });
  }

  List<PyqPaper> _applyFilters(List<PyqPaper> papers) {
    final normalized = _query.trim().toLowerCase();
    return papers.where((paper) {
      if (_selectedYear != null && paper.year != _selectedYear) return false;
      if (_selectedSubject != null && paper.subjectName != _selectedSubject) {
        return false;
      }
      if (normalized.isEmpty) return true;
      return paper.subjectName.toLowerCase().contains(normalized) ||
          paper.subjectCode.toLowerCase().contains(normalized) ||
          paper.examSession.toLowerCase().contains(normalized) ||
          paper.year.toString().contains(normalized);
    }).toList(growable: false);
  }

  Future<void> _downloadPaper(PyqPaper paper) async {
    try {
      await ref.read(pyqProvider.notifier).downloadPaper(paper);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('${paper.subjectName} saved offline'),
            duration: const Duration(seconds: 2),
          ),
        );
    } on PyqDownloadException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(e.message),
            action: SnackBarAction(
              label: 'Retry',
              onPressed: () => _downloadPaper(paper),
            ),
          ),
        );
    }
  }

  void _openPdf(PyqPaper paper, String localPath) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PdfViewerScreen(
          paper: paper,
          localPath: localPath,
        ),
      ),
    );
  }

  Future<void> _confirmDeletePaper(PyqPaper paper) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Offline PDF?'),
        content: Text(
          'Remove "${paper.subjectName} (${paper.yearSessionLabel})" from device storage? You can download it again anytime.',
        ),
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

    if (confirmed != true) return;
    await ref.read(pyqProvider.notifier).deletePaper(paper.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Deleted ${paper.subjectName} PDF'),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  Future<void> _confirmClearAll() async {
    final pyqState = ref.read(pyqProvider);
    if (pyqState.downloadedCount == 0) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Clear All Cached PDFs?'),
        content: Text(
          'This will delete ${pyqState.storageSummary} from offline storage.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Clear All'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    await ref.read(pyqProvider.notifier).clearAllCachedPdfs();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('All cached PDFs removed'),
          duration: Duration(seconds: 2),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final prefs = ref.watch(appPreferencesProvider);
    final allPapers = ref.watch(currentBranchPyqsProvider);
    final pyqState = ref.watch(pyqProvider);
    final downloadedEntries = pyqState.sortedDownloads;
    final downloadedPapers =
        downloadedEntries.map((entry) => entry.paper).toList(growable: false);

    final pillLabel = AppConstants.contextPillLabel(
      branch: prefs.selectedBranch,
      semester: prefs.selectedSemester,
    );

    final years = <int>{
      for (final p in allPapers) p.year,
      for (final p in downloadedPapers) p.year,
    }.toList()
      ..sort((a, b) => b.compareTo(a));

    final subjects = <String>{
      for (final p in allPapers) p.subjectName,
      for (final p in downloadedPapers) p.subjectName,
    }.toList()
      ..sort();

    final filteredAll = _applyFilters(allPapers);
    final filteredDownloaded = _applyFilters(downloadedPapers);
    final hasActiveFilters = _query.trim().isNotEmpty ||
        _selectedYear != null ||
        _selectedSubject != null;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: widget.showBackButton,
          title: const Text('Offline PYQs'),
          actions: [
            if (widget.onChangeBranchSemester != null)
              Padding(
                padding: const EdgeInsets.only(right: AppSpacing.sm),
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
          ],
          bottom: TabBar(
            labelColor: colorScheme.primary,
            unselectedLabelColor: colorScheme.onSurfaceVariant,
            indicatorColor: colorScheme.primary,
            indicatorWeight: 3,
            tabs: [
              _TabWithBadge(
                label: 'All Papers',
                count: allPapers.length,
              ),
              _TabWithBadge(
                label: 'Downloaded (Offline)',
                count: downloadedPapers.length,
              ),
            ],
          ),
        ),
        body: SafeArea(
          top: false,
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                children: [
                  // Shared search bar and filter chips.
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.md,
                      AppSpacing.lg,
                      AppSpacing.sm,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: _searchController,
                          onChanged: (value) => setState(() => _query = value),
                          textInputAction: TextInputAction.search,
                          decoration: InputDecoration(
                            hintText: 'Search by subject, code, or year...',
                            prefixIcon: const Icon(Icons.search_rounded),
                            suffixIcon: _query.isNotEmpty
                                ? IconButton(
                                    tooltip: 'Clear search',
                                    onPressed: () {
                                      _searchController.clear();
                                      setState(() => _query = '');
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
                              borderRadius: BorderRadius.circular(
                                AppSpacing.radiusMd,
                              ),
                              borderSide: BorderSide(
                                color: colorScheme.outlineVariant,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(
                                AppSpacing.radiusMd,
                              ),
                              borderSide: BorderSide(
                                color: colorScheme.outlineVariant,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(
                                AppSpacing.radiusMd,
                              ),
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
                              FilterChip(
                                label: const Text('All Years'),
                                selected: _selectedYear == null,
                                onSelected: (_) =>
                                    setState(() => _selectedYear = null),
                              ),
                              for (final year in years) ...[
                                const SizedBox(width: AppSpacing.xs),
                                FilterChip(
                                  label: Text('$year'),
                                  selected: _selectedYear == year,
                                  onSelected: (selected) => setState(
                                    () => _selectedYear = selected ? year : null,
                                  ),
                                ),
                              ],
                              const SizedBox(width: AppSpacing.md),
                              FilterChip(
                                label: const Text('All Subjects'),
                                selected: _selectedSubject == null,
                                onSelected: (_) =>
                                    setState(() => _selectedSubject = null),
                              ),
                              for (final subject in subjects) ...[
                                const SizedBox(width: AppSpacing.xs),
                                FilterChip(
                                  label: Text(subject),
                                  selected: _selectedSubject == subject,
                                  onSelected: (selected) => setState(
                                    () => _selectedSubject =
                                        selected ? subject : null,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(),
                  Expanded(
                    child: TabBarView(
                      children: [
                        _PapersListView(
                          papers: filteredAll,
                          pyqState: pyqState,
                          emptyIcon: hasActiveFilters
                              ? Icons.filter_alt_off_rounded
                              : Icons.description_outlined,
                          emptyMessage: hasActiveFilters
                              ? 'No papers match your current search or filters.'
                              : 'No question papers available for this semester yet.',
                          showClearFilters: hasActiveFilters,
                          onClearFilters: _clearFilters,
                          onDownload: _downloadPaper,
                          onOpen: _openPdf,
                          onDelete: _confirmDeletePaper,
                        ),
                        _PapersListView(
                          papers: filteredDownloaded,
                          pyqState: pyqState,
                          headerWidget: _StorageSummaryBanner(
                            summary: pyqState.storageSummary,
                            hasFiles: pyqState.downloadedCount > 0,
                            onClearAll: _confirmClearAll,
                          ),
                          emptyIcon: hasActiveFilters
                              ? Icons.filter_alt_off_rounded
                              : Icons.cloud_download_outlined,
                          emptyMessage: hasActiveFilters
                              ? 'No downloaded papers match your filters.'
                              : 'No offline PDFs saved yet. Download any paper from "All Papers" to read without internet.',
                          showClearFilters: hasActiveFilters,
                          onClearFilters: _clearFilters,
                          onDownload: _downloadPaper,
                          onOpen: _openPdf,
                          onDelete: _confirmDeletePaper,
                        ),
                      ],
                    ),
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

class _TabWithBadge extends StatelessWidget {
  const _TabWithBadge({
    required this.label,
    required this.count,
  });

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Tab(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              '$count',
              style: theme.textTheme.labelSmall?.copyWith(
                color: colorScheme.onPrimaryContainer,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StorageSummaryBanner extends StatelessWidget {
  const _StorageSummaryBanner({
    required this.summary,
    required this.hasFiles,
    required this.onClearAll,
  });

  final String summary;
  final bool hasFiles;
  final VoidCallback onClearAll;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Row(
        children: [
          Icon(
            Icons.storage_rounded,
            size: 18,
            color: colorScheme.secondary,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              'Offline Storage: $summary',
              style: theme.textTheme.labelMedium?.copyWith(
                color: colorScheme.onSurface,
              ),
            ),
          ),
          if (hasFiles)
            TextButton(
              onPressed: onClearAll,
              style: TextButton.styleFrom(
                foregroundColor: colorScheme.error,
              ),
              child: const Text('Clear All'),
            ),
        ],
      ),
    );
  }
}

class _PapersListView extends StatelessWidget {
  const _PapersListView({
    required this.papers,
    required this.pyqState,
    required this.emptyIcon,
    required this.emptyMessage,
    required this.showClearFilters,
    required this.onClearFilters,
    required this.onDownload,
    required this.onOpen,
    required this.onDelete,
    this.headerWidget,
  });

  final List<PyqPaper> papers;
  final PyqState pyqState;
  final Widget? headerWidget;
  final IconData emptyIcon;
  final String emptyMessage;
  final bool showClearFilters;
  final VoidCallback onClearFilters;
  final ValueChanged<PyqPaper> onDownload;
  final void Function(PyqPaper paper, String localPath) onOpen;
  final ValueChanged<PyqPaper> onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (papers.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          if (headerWidget != null) headerWidget!,
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    emptyIcon,
                    size: 40,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    emptyMessage,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (showClearFilters) ...[
                    const SizedBox(height: AppSpacing.md),
                    OutlinedButton.icon(
                      onPressed: onClearFilters,
                      icon: const Icon(Icons.close_rounded, size: 18),
                      label: const Text('Clear Filters'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.xxl,
      ),
      itemCount: papers.length + (headerWidget != null ? 1 : 0),
      itemBuilder: (context, index) {
        if (headerWidget != null && index == 0) {
          return headerWidget!;
        }
        final paper = papers[index - (headerWidget != null ? 1 : 0)];
        final downloadedEntry = pyqState.downloaded[paper.id];
        final isDownloading = pyqState.isDownloading(paper.id);
        final progress = pyqState.progressFor(paper.id);

        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: _PyqPaperCard(
            paper: paper,
            downloadedEntry: downloadedEntry,
            isDownloading: isDownloading,
            progress: progress,
            onDownload: () => onDownload(paper),
            onOpen: downloadedEntry == null
                ? null
                : () => onOpen(paper, downloadedEntry.localPath),
            onDelete: () => onDelete(paper),
          ),
        );
      },
    );
  }
}

class _PyqPaperCard extends StatelessWidget {
  const _PyqPaperCard({
    required this.paper,
    required this.downloadedEntry,
    required this.isDownloading,
    required this.progress,
    required this.onDownload,
    required this.onOpen,
    required this.onDelete,
  });

  final PyqPaper paper;
  final DownloadedPyqEntry? downloadedEntry;
  final bool isDownloading;
  final double? progress;
  final VoidCallback onDownload;
  final VoidCallback? onOpen;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDownloaded = downloadedEntry != null;
    final sizeText = downloadedEntry != null
        ? formatStorageBytes(downloadedEntry!.fileSizeBytes)
        : paper.fileSizeLabel;
    final percent = ((progress ?? 0) * 100).round();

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
                _InfoBadge(
                  label: paper.subjectCode,
                  backgroundColor: colorScheme.primaryContainer,
                  foregroundColor: colorScheme.onPrimaryContainer,
                ),
                _InfoBadge(
                  label: paper.yearSessionLabel,
                  backgroundColor: colorScheme.surfaceContainer,
                  foregroundColor: colorScheme.onSurface,
                ),
                _InfoBadge(
                  label: sizeText,
                  backgroundColor: colorScheme.surfaceContainer,
                  foregroundColor: colorScheme.onSurfaceVariant,
                ),
                if (isDownloaded)
                  _InfoBadge(
                    icon: Icons.offline_pin_rounded,
                    label: 'Offline Ready',
                    backgroundColor: colorScheme.secondaryContainer,
                    foregroundColor: colorScheme.onSecondaryContainer,
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              paper.subjectName,
              style: theme.textTheme.titleMedium?.copyWith(
                color: colorScheme.onSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${AppConstants.shortCodeForBranch(paper.branch)} · '
              '${AppConstants.semesterLabel(paper.semester)}',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.md),
            if (isDownloaded)
              Row(
                children: [
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: onOpen,
                      icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
                      label: const Text('Open PDF'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  IconButton.outlined(
                    tooltip: 'Delete offline PDF',
                    onPressed: onDelete,
                    style: IconButton.styleFrom(
                      foregroundColor: colorScheme.error,
                      side: BorderSide(color: colorScheme.outlineVariant),
                    ),
                    icon: const Icon(Icons.delete_outline_rounded, size: 20),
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
                      value: (progress != null && progress! > 0)
                          ? progress
                          : null,
                      strokeWidth: 2.5,
                      color: colorScheme.primary,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(
                      progress != null && progress! > 0
                          ? 'Downloading... $percent%'
                          : 'Starting download...',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: colorScheme.primary,
                      ),
                    ),
                  ),
                ],
              )
            else
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: onDownload,
                  icon: const Icon(Icons.download_rounded, size: 18),
                  label: const Text('Download for Offline'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _InfoBadge extends StatelessWidget {
  const _InfoBadge({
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
            Icon(icon, size: 14, color: foregroundColor),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: foregroundColor,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
      ),
    );
  }
}
