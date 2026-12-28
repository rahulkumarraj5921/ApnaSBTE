import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../providers/saved_rolls_provider.dart';

/// Embedded WebView result checker for SBTE Bihar with saved Roll/Reg quick-copy bar.
class SbteResultScreen extends ConsumerStatefulWidget {
  const SbteResultScreen({
    super.key,
    this.showBackButton = true,
  });

  final bool showBackButton;

  @override
  ConsumerState<SbteResultScreen> createState() => _SbteResultScreenState();
}

class _SbteResultScreenState extends ConsumerState<SbteResultScreen> {
  late final WebViewController _controller;
  int _progress = 0;
  bool _hasError = false;
  String? _errorDescription;
  bool _canGoBack = false;
  bool _canGoForward = false;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (progress) {
            if (!mounted) return;
            setState(() => _progress = progress);
          },
          onPageStarted: (_) {
            if (!mounted) return;
            setState(() {
              _hasError = false;
              _errorDescription = null;
            });
          },
          onPageFinished: (_) => _refreshNavState(),
          onWebResourceError: (WebResourceError error) {
            if (!mounted) return;
            if (error.isForMainFrame ?? true) {
              setState(() {
                _hasError = true;
                _errorDescription = error.description;
              });
            }
          },
        ),
      )
      ..loadRequest(Uri.parse(AppConstants.sbteHomeUrl));
  }

  Future<void> _refreshNavState() async {
    final canBack = await _controller.canGoBack();
    final canForward = await _controller.canGoForward();
    if (!mounted) return;
    setState(() {
      _canGoBack = canBack;
      _canGoForward = canForward;
    });
  }

  Future<void> _reload() async {
    setState(() {
      _hasError = false;
      _errorDescription = null;
      _progress = 0;
    });
    await _controller.loadRequest(Uri.parse(AppConstants.sbteHomeUrl));
  }

  Future<void> _openExternal() async {
    final uri = Uri.parse(AppConstants.sbteHomeUrl);
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Could not open external browser.'),
          ),
        );
    }
  }

  Future<void> _copyRoll(SavedRollEntry entry) async {
    await Clipboard.setData(ClipboardData(text: entry.rollNumber));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Copied ${entry.rollNumber} (${entry.label})'),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  Future<void> _showAddRollDialog() async {
    final labelController = TextEditingController();
    final rollController = TextEditingController();
    String? errorText;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Save Roll / Reg Number'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: labelController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Label',
                  hintText: 'e.g., My Roll, Friend, Sem 3',
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: rollController,
                decoration: const InputDecoration(
                  labelText: 'Roll / Registration Number',
                  hintText: 'Enter number to save offline',
                ),
              ),
              if (errorText != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  errorText!,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.error,
                      ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (rollController.text.trim().isEmpty) {
                  setDialogState(
                    () => errorText = 'Enter a roll or registration number.',
                  );
                  return;
                }
                Navigator.of(dialogContext).pop(true);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    final label = labelController.text.trim();
    final roll = rollController.text.trim();
    labelController.dispose();
    rollController.dispose();

    if (saved == true) {
      await ref
          .read(savedRollsProvider.notifier)
          .addRoll(label: label, rollNumber: roll);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final savedRolls = ref.watch(savedRollsProvider);

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: widget.showBackButton,
        title: const Text('SBTE Results'),
        actions: [
          IconButton(
            tooltip: 'Back',
            onPressed: _canGoBack ? () => _controller.goBack() : null,
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
          ),
          IconButton(
            tooltip: 'Forward',
            onPressed: _canGoForward ? () => _controller.goForward() : null,
            icon: const Icon(Icons.arrow_forward_ios_rounded, size: 18),
          ),
          IconButton(
            tooltip: 'Reload',
            onPressed: _reload,
            icon: const Icon(Icons.refresh_rounded),
          ),
          IconButton(
            tooltip: 'Open in External Browser',
            onPressed: _openExternal,
            icon: const Icon(Icons.open_in_browser_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          // Saved Roll Numbers quick-copy bar.
          Container(
            width: double.infinity,
            color: colorScheme.surfaceContainerLow,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ActionChip(
                    onPressed: _showAddRollDialog,
                    avatar: const Icon(Icons.add_rounded, size: 16),
                    label: const Text('Save Roll'),
                    visualDensity: VisualDensity.compact,
                  ),
                  for (final entry in savedRolls) ...[
                    const SizedBox(width: AppSpacing.xs),
                    InputChip(
                      avatar: const Icon(Icons.copy_rounded, size: 14),
                      label: Text('${entry.label}: ${entry.rollNumber}'),
                      onPressed: () => _copyRoll(entry),
                      onDeleted: () => ref
                          .read(savedRollsProvider.notifier)
                          .deleteRoll(entry.id),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (_progress > 0 && _progress < 100 && !_hasError)
            LinearProgressIndicator(
              value: _progress / 100.0,
              minHeight: 3,
            ),
          Expanded(
            child: _hasError
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.wifi_off_rounded,
                            size: 46,
                            color: colorScheme.error,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Text(
                            'Unable to load official SBTE portal',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            _errorDescription?.isNotEmpty == true
                                ? _errorDescription!
                                : 'Check your internet connection and retry.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodySmall,
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.sm,
                            alignment: WrapAlignment.center,
                            children: [
                              FilledButton.icon(
                                onPressed: _reload,
                                icon: const Icon(Icons.refresh_rounded),
                                label: const Text('Retry'),
                              ),
                              OutlinedButton.icon(
                                onPressed: _openExternal,
                                icon: const Icon(Icons.open_in_browser_rounded),
                                label: const Text('Open Browser'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  )
                : WebViewWidget(controller: _controller),
          ),
          // Bottom unofficial attribution strip.
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainer,
              border: Border(top: BorderSide(color: colorScheme.outlineVariant)),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                child: Text(
                  'Unofficial app — Results loaded directly from https://sbte.bihar.gov.in/.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
