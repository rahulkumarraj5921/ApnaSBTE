import 'dart:io';

import 'package:flutter/material.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ask_ai_bottom_sheet.dart';
import '../models/pyq_model.dart';

/// Offline in-app PDF viewer with live page counter, night reading mode, and Ask AI.
class PdfViewerScreen extends StatefulWidget {
  const PdfViewerScreen({
    super.key,
    required this.paper,
    required this.localPath,
  });

  final PyqPaper paper;
  final String localPath;

  @override
  State<PdfViewerScreen> createState() => _PdfViewerScreenState();
}

class _PdfViewerScreenState extends State<PdfViewerScreen> {
  final PdfViewerController _pdfController = PdfViewerController();

  // Subtle warm color-inversion matrix for comfortable low-glare night reading.
  static const ColorFilter _nightModeFilter = ColorFilter.matrix(<double>[
    -0.85, 0, 0, 0, 235,
    0, -0.85, 0, 0, 235,
    0, 0, -0.82, 0, 226,
    0, 0, 0, 1, 0,
  ]);

  int _currentPage = 0;
  int _totalPages = 0;
  bool _nightMode = false;
  String? _loadError;

  @override
  void dispose() {
    _pdfController.dispose();
    super.dispose();
  }

  void _openAskAi() {
    showAskAiBottomSheet(
      context,
      subject: widget.paper.subjectName,
      initialQuestion:
          'Solve a question from ${widget.paper.subjectName} '
          '(${widget.paper.yearSessionLabel}): ',
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final file = File(widget.localPath);
    final fileExists = file.existsSync();

    final pageCounter = _totalPages > 0
        ? 'Page $_currentPage / $_totalPages'
        : (fileExists ? 'Loading PDF...' : 'File unavailable');

    Widget body;
    if (!fileExists) {
      body = _PdfErrorView(
        message:
            'This PDF file is no longer available on device. Please re-download it from Offline PYQs.',
        colorScheme: colorScheme,
        textTheme: theme.textTheme,
      );
    } else if (_loadError != null) {
      body = _PdfErrorView(
        message: _loadError!,
        colorScheme: colorScheme,
        textTheme: theme.textTheme,
      );
    } else {
      final pdfWidget = SfPdfViewer.file(
        file,
        controller: _pdfController,
        canShowScrollHead: true,
        canShowScrollStatus: true,
        canShowPaginationDialog: true,
        enableDoubleTapZooming: true,
        enableTextSelection: true,
        onDocumentLoaded: (PdfDocumentLoadedDetails details) {
          if (!mounted) return;
          setState(() {
            _totalPages = details.document.pages.count;
            _currentPage = _pdfController.pageNumber > 0
                ? _pdfController.pageNumber
                : (_totalPages > 0 ? 1 : 0);
            _loadError = null;
          });
        },
        onPageChanged: (PdfPageChangedDetails details) {
          if (!mounted) return;
          setState(() => _currentPage = details.newPageNumber);
        },
        onDocumentLoadFailed: (PdfDocumentLoadFailedDetails details) {
          if (!mounted) return;
          setState(() {
            _loadError =
                'Could not render this PDF (${details.error}). Try deleting and re-downloading it.';
          });
        },
      );

      body = _nightMode
          ? ColorFiltered(
              colorFilter: _nightModeFilter,
              child: pdfWidget,
            )
          : pdfWidget;
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.paper.subjectName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                color: colorScheme.onSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              '$pageCounter · ${widget.paper.yearSessionLabel}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: colorScheme.secondary,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: _nightMode
                ? 'Disable night reading mode'
                : 'Enable night reading mode',
            isSelected: _nightMode,
            onPressed: () => setState(() => _nightMode = !_nightMode),
            style: _nightMode
                ? IconButton.styleFrom(
                    backgroundColor: colorScheme.primaryContainer,
                    foregroundColor: colorScheme.onPrimaryContainer,
                  )
                : null,
            icon: Icon(
              _nightMode ? Icons.bedtime_rounded : Icons.bedtime_outlined,
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: body,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAskAi,
        icon: const Icon(Icons.auto_awesome_rounded),
        label: const Text('Ask AI'),
      ),
    );
  }
}

class _PdfErrorView extends StatelessWidget {
  const _PdfErrorView({
    required this.message,
    required this.colorScheme,
    required this.textTheme,
  });

  final String message;
  final ColorScheme colorScheme;
  final TextTheme textTheme;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.picture_as_pdf_outlined,
              size: 48,
              color: colorScheme.error,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              message,
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton.icon(
              onPressed: () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.arrow_back_rounded),
              label: const Text('Back to PYQs'),
            ),
          ],
        ),
      ),
    );
  }
}
