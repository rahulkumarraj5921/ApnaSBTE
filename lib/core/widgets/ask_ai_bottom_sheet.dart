import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../constants/app_constants.dart';
import '../providers/app_preferences_provider.dart';
import '../theme/app_theme.dart';

/// Opens the reusable Ask AI modal bottom sheet from Syllabus, PYQs, or Exam Prep.
Future<void> showAskAiBottomSheet(
  BuildContext context, {
  String? subject,
  String? topic,
  String? initialQuestion,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => AskAiBottomSheet(
      subject: subject,
      topic: topic,
      initialQuestion: initialQuestion,
    ),
  );
}

enum _QuickAiAction {
  explainSimply('Explain Simply', 'simple'),
  examSixMark('Exam 6-Mark Answer', 'exam_6_mark'),
  importantFormulas('Important Formulas', 'formulas'),
  hinglish('Hinglish Explanation', 'hinglish');

  const _QuickAiAction(this.label, this.apiMode);
  final String label;
  final String apiMode;
}

/// Reusable modal sheet connected to a configurable `POST /api/ask-ai` backend.
///
/// Falls back cleanly to a structured Markdown demo response whenever
/// [AppConstants.aiBackendBaseUrl] is empty (not deployed yet).
class AskAiBottomSheet extends ConsumerStatefulWidget {
  const AskAiBottomSheet({
    super.key,
    this.subject,
    this.topic,
    this.initialQuestion,
  });

  final String? subject;
  final String? topic;
  final String? initialQuestion;

  @override
  ConsumerState<AskAiBottomSheet> createState() => _AskAiBottomSheetState();
}

class _AskAiBottomSheetState extends ConsumerState<AskAiBottomSheet> {
  late final TextEditingController _questionController;
  final FocusNode _focusNode = FocusNode();
  final Dio _dio = Dio(
    BaseOptions(
      // Covers cold starts and backend fallback waves comfortably.
      connectTimeout: const Duration(seconds: 20),
      receiveTimeout: const Duration(seconds: 55),
      headers: const <String, String>{
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
    ),
  );

  CancelToken? _cancelToken;
  Timer? _slowLoadingTimer;
  _QuickAiAction? _selectedAction;
  String? _answerMarkdown;
  String? _errorMessage;
  bool _isLoading = false;
  bool _isSlowLoading = false;
  bool _isDemoResponse = false;
  String? _lastSubmittedQuestion;
  String? _lastMode;

  bool get _hasConfiguredBackend =>
      AppConstants.aiBackendBaseUrl.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialQuestion?.trim();
    _questionController = TextEditingController(
      text: (initial != null && initial.isNotEmpty)
          ? initial
          : _buildDefaultPrompt(),
    );
    _questionController.addListener(_onInputChanged);
  }

  void _onInputChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _slowLoadingTimer?.cancel();
    _cancelToken?.cancel('Bottom sheet closed');
    _questionController
      ..removeListener(_onInputChanged)
      ..dispose();
    _focusNode.dispose();
    _dio.close(force: false);
    super.dispose();
  }

  String _buildDefaultPrompt() {
    if (widget.topic != null && widget.subject != null) {
      return 'Explain "${widget.topic}" in ${widget.subject}';
    }
    if (widget.topic != null) {
      return 'Explain "${widget.topic}"';
    }
    if (widget.subject != null) {
      return 'Key exam topics in ${widget.subject}';
    }
    return '';
  }

  String _promptForAction(_QuickAiAction action) {
    final subject = widget.subject;
    final topic = widget.topic;
    final target = switch ((topic, subject)) {
      (final String t, final String s) => '"$t" ($s)',
      (final String t, null) => '"$t"',
      (null, final String s) => s,
      (null, null) => 'this SBTE Bihar diploma concept',
    };

    return switch (action) {
      _QuickAiAction.explainSimply =>
        'Explain $target simply with a real-life example.',
      _QuickAiAction.examSixMark =>
        'Write a structured 6-mark SBTE Bihar exam answer on $target.',
      _QuickAiAction.importantFormulas =>
        'List the important formulas, units, and key terms for $target.',
      _QuickAiAction.hinglish =>
        'Explain $target in simple Hinglish for quick revision.',
    };
  }

  Future<void> _onActionChipTap(_QuickAiAction action) async {
    final prompt = _promptForAction(action);
    _questionController.value = TextEditingValue(
      text: prompt,
      selection: TextSelection.collapsed(offset: prompt.length),
    );
    setState(() => _selectedAction = action);
    await _submitQuestion(prompt, mode: action.label);
  }

  Future<void> _submitQuestion(String rawQuestion, {String? mode}) async {
    final question = rawQuestion.trim();
    if (question.isEmpty) return;
    if (question.length > 1200) {
      setState(() {
        _errorMessage =
            'Please keep your question under 1200 characters and try again.';
      });
      return;
    }

    _focusNode.unfocus();
    _slowLoadingTimer?.cancel();
    _cancelToken?.cancel('Superseded by new question');
    final token = CancelToken();
    _cancelToken = token;

    setState(() {
      _isLoading = true;
      _isSlowLoading = false;
      _errorMessage = null;
      _lastSubmittedQuestion = question;
      _lastMode = mode ?? _selectedAction?.label ?? 'Custom Question';
    });

    if (!_hasConfiguredBackend) {
      final reduceMotion = MediaQuery.disableAnimationsOf(context);
      if (!reduceMotion) {
        await Future<void>.delayed(const Duration(milliseconds: 300));
      }
      if (!mounted || token.isCancelled) return;
      setState(() {
        _isLoading = false;
        _isDemoResponse = true;
        _answerMarkdown = _buildDemoMarkdown(
          question: question,
          mode: _lastMode ?? 'Explain Simply',
        );
      });
      return;
    }

    _slowLoadingTimer = Timer(const Duration(seconds: 6), () {
      if (!mounted || token.isCancelled || !_isLoading) return;
      setState(() => _isSlowLoading = true);
    });

    final prefs = ref.read(appPreferencesProvider);
    final base = AppConstants.aiBackendBaseUrl.trim();
    final normalizedBase =
        base.endsWith('/') ? base.substring(0, base.length - 1) : base;
    final endpoint = '$normalizedBase${AppConstants.askAiPath}';

    final apiMode = _apiModeFor(_lastMode);
    final payload = <String, Object?>{
      'question': question,
      'subject': widget.subject,
      'topic': widget.topic,
      'branch': prefs.selectedBranch,
      'semester': prefs.selectedSemester,
      'mode': apiMode,
    };

    try {
      Response<Object?>? response;
      DioException? lastError;

      // Retry once automatically on transient network/socket hiccups.
      for (var attempt = 0; attempt < 2; attempt++) {
        try {
          response = await _dio.post<Object?>(
            endpoint,
            cancelToken: token,
            data: payload,
          );
          lastError = null;
          break;
        } on DioException catch (e) {
          if (CancelToken.isCancel(e) || token.isCancelled) rethrow;
          lastError = e;
          final isTransient = e.type == DioExceptionType.unknown ||
              e.type == DioExceptionType.connectionError ||
              e.type == DioExceptionType.connectionTimeout;
          if (!isTransient || attempt == 1) {
            rethrow;
          }
          await Future<void>.delayed(const Duration(milliseconds: 700));
          if (!mounted || token.isCancelled) return;
        }
      }

      if (response == null) {
        if (lastError != null) throw lastError;
        return;
      }

      if (!mounted || token.isCancelled) return;
      final markdown = _extractAnswer(response.data);
      if (markdown == null || markdown.trim().isEmpty) {
        setState(() {
          _isLoading = false;
          _isSlowLoading = false;
          _errorMessage = 'Received an empty response from the AI service.';
        });
        return;
      }

      setState(() {
        _isLoading = false;
        _isSlowLoading = false;
        _isDemoResponse = false;
        _answerMarkdown = markdown;
      });
    } on DioException catch (e) {
      if (CancelToken.isCancel(e) || !mounted) return;
      setState(() {
        _isLoading = false;
        _isSlowLoading = false;
        _errorMessage = _friendlyDioError(e);
      });
    } catch (_) {
      if (!mounted || token.isCancelled) return;
      setState(() {
        _isLoading = false;
        _isSlowLoading = false;
        _errorMessage = 'Something went wrong while fetching the AI response.';
      });
    } finally {
      _slowLoadingTimer?.cancel();
    }
  }

  String _apiModeFor(String? labelOrMode) {
    return switch (labelOrMode) {
      'Exam 6-Mark Answer' || 'exam_6_mark' => 'exam_6_mark',
      'Important Formulas' || 'formulas' => 'formulas',
      'Hinglish Explanation' || 'hinglish' => 'hinglish',
      _ => 'simple',
    };
  }

  String? _extractAnswer(Object? data) {
    if (data is String) return data;
    if (data is Map<Object?, Object?>) {
      final answer = data['answer'] ?? data['response'] ?? data['text'];
      if (answer is String) return answer;
    }
    return null;
  }

  String? _extractServerError(Object? data) {
    if (data is Map<Object?, Object?>) {
      final raw = data['error'];
      if (raw is String && raw.trim().isNotEmpty) {
        final msg = raw.trim();
        return msg.length > 220 ? '${msg.substring(0, 217)}...' : msg;
      }
    }
    return null;
  }

  String _friendlyDioError(DioException error) {
    final serverMessage = _extractServerError(error.response?.data);
    return switch (error.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout =>
        'Request timed out. The free AI tutor is busy — please tap Retry.',
      DioExceptionType.connectionError =>
        'Could not reach the AI backend. Please verify your internet connection.',
      DioExceptionType.badCertificate =>
        'Secure connection failed. Please check your device date/time and network.',
      DioExceptionType.badResponse =>
        serverMessage ??
            'AI server returned an error (${error.response?.statusCode ?? 'unknown'}).',
      _ =>
        serverMessage ??
            'Network connection was interrupted. Please check internet and tap Retry.',
    };
  }

  String _buildDemoMarkdown({
    required String question,
    required String mode,
  }) {
    final topicLabel = widget.topic ?? widget.subject ?? 'Your Selected Topic';
    final subjectLine = widget.subject ?? 'SBTE Bihar Diploma Syllabus';

    return switch (mode) {
      'Exam 6-Mark Answer' => '''
### $topicLabel *(Demo 6-Mark Structure)*

**Subject:** $subjectLine

1. **Definition (1 mark):**
   State the core concept clearly in 2–3 crisp lines using standard textbook terminology.

2. **Working Principle / Key Diagram (2 marks):**
   Draw a clean, labelled block diagram or schematic before explaining each component.

3. **Main Points / Derivation (2 marks):**
   - Present 3–4 bullet points in logical sequence.
   - Highlight governing conditions, assumptions, or step-by-step equations.

4. **Applications & Conclusion (1 mark):**
   Mention two practical diploma/industrial uses or limitations.

> *Demo preview for:* "$question"
''',
      'Important Formulas' => '''
### Key Formulas & Quick Revision — $topicLabel

**Subject:** $subjectLine

- **Primary Relation:** Write the standard governing equation and define every symbol.
- **SI Units Check:** Verify units on both sides of the equation before substituting values.
- **Boundary Conditions:** Note special cases commonly asked in SBTE MCQs and 2-mark questions.
- **Common Mistake:** Double-check sign conventions, unit conversions (mm vs m, kPa vs Pa), and rounding.

```text
Tip: Maintain a 1-page formula sheet per unit before semester exams.
```

> *Demo preview for:* "$question"
''',
      'Hinglish Explanation' => '''
### Easy Hinglish Samajh — $topicLabel

**Subject:** $subjectLine

- **Simple idea:** Is topic ko basic real-life example se samjho — pehle *input* kya hai, beech me *process* kaise hota hai, aur final *output* kya milta hai.
- **Exam me kaise likhein:** Answer ko hamesha **Definition -> Neat Diagram -> Key Points -> Application** format me likhne se marks achhe milte hain.
- **Revision tip:** 2 short keywords aur 1 diagram yaad rakho, pura concept exam hall me easily recall ho jayega.

> *Demo preview for:* "$question"
''',
      _ => '''
### Simple Explanation — $topicLabel

**Subject:** $subjectLine

- **What it means:** Break this topic into three small parts — *purpose*, *how it works*, and *where it is used*.
- **Why it matters:** Concepts in **$subjectLine** frequently connect across units and reappear in both semester exams and JE/LE preparation.
- **Quick study step:** Read the textbook definition once, sketch the diagram from memory, then check off the topic in your syllabus list.

> *Demo preview for:* "$question"
''',
    };
  }

  Future<void> _copyAnswer() async {
    final answer = _answerMarkdown;
    if (answer == null || answer.trim().isEmpty) return;

    await Clipboard.setData(ClipboardData(text: answer));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Answer copied to clipboard'),
          duration: Duration(seconds: 2),
        ),
      );
  }

  Future<void> _handleMarkdownLink(
    String text,
    String? href,
    String title,
  ) async {
    if (href == null || href.trim().isEmpty) return;
    final uri = Uri.tryParse(href.trim());
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Could not open link externally.')),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final viewInsetsBottom = MediaQuery.viewInsetsOf(context).bottom;
    final maxSheetHeight = MediaQuery.sizeOf(context).height * 0.88;
    final canSend = _questionController.text.trim().isNotEmpty && !_isLoading;

    final markdownStyle = MarkdownStyleSheet.fromTheme(theme).copyWith(
      p: theme.textTheme.bodyMedium?.copyWith(color: colorScheme.onSurface),
      h1: theme.textTheme.titleLarge?.copyWith(color: colorScheme.onSurface),
      h2: theme.textTheme.titleMedium?.copyWith(color: colorScheme.onSurface),
      h3: theme.textTheme.titleSmall?.copyWith(
        color: colorScheme.primary,
        fontWeight: FontWeight.w700,
      ),
      listBullet: theme.textTheme.bodyMedium?.copyWith(
        color: colorScheme.secondary,
        fontWeight: FontWeight.w700,
      ),
      blockquoteDecoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        border: Border(
          left: BorderSide(color: colorScheme.secondary, width: 3),
        ),
      ),
      blockquotePadding: const EdgeInsets.all(AppSpacing.md),
      code: theme.textTheme.bodySmall?.copyWith(
        color: colorScheme.onPrimaryContainer,
        backgroundColor: colorScheme.primaryContainer.withValues(alpha: 0.65),
        fontFamily: 'monospace',
      ),
      codeblockDecoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      codeblockPadding: const EdgeInsets.all(AppSpacing.md),
      a: theme.textTheme.bodyMedium?.copyWith(
        color: colorScheme.primary,
        decoration: TextDecoration.underline,
      ),
    );

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxSheetHeight),
      child: Padding(
        padding: EdgeInsets.only(bottom: viewInsetsBottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header row.
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                0,
                AppSpacing.sm,
                AppSpacing.sm,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.auto_awesome_rounded,
                      size: 20,
                      color: colorScheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Ask AI Study Assistant',
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: colorScheme.onSurface,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (widget.subject != null || widget.topic != null)
                          Text(
                            <String>[
                              if (widget.subject case final String s) s,
                              if (widget.topic case final String t) t,
                            ].join(' • '),
                            style: theme.textTheme.bodySmall,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          )
                        else
                          Text(
                            'Ask any SBTE Bihar diploma doubt.',
                            style: theme.textTheme.bodySmall,
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            const Divider(),
            // Scrollable actions + answer content.
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.lg,
                  AppSpacing.md,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: [
                        for (final action in _QuickAiAction.values)
                          ChoiceChip(
                            label: Text(action.label),
                            selected: _selectedAction == action,
                            onSelected: _isLoading
                                ? null
                                : (_) => _onActionChipTap(action),
                          ),
                      ],
                    ),
                    if (!_hasConfiguredBackend) ...[
                      const SizedBox(height: AppSpacing.md),
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: colorScheme.secondaryContainer.withValues(
                            alpha: 0.7,
                          ),
                          borderRadius:
                              BorderRadius.circular(AppSpacing.radiusMd),
                          border: Border.all(color: colorScheme.outlineVariant),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.info_outline_rounded,
                              size: 18,
                              color: colorScheme.onSecondaryContainer,
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Text(
                                'Connect your free OpenRouter AI backend to enable live AI answers.',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSecondaryContainer,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.md),
                    if (_isLoading)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.xl,
                        ),
                        child: Column(
                          children: [
                            const CircularProgressIndicator(),
                            const SizedBox(height: AppSpacing.md),
                            Text(
                              _isSlowLoading
                                  ? 'Still waiting for AI tutor (free model can take a few seconds)...'
                                  : 'Preparing explanation...',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      )
                    else if (_errorMessage != null)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.error_outline_rounded,
                                    color: colorScheme.error,
                                    size: 20,
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Expanded(
                                    child: Text(
                                      _errorMessage!,
                                      style:
                                          theme.textTheme.bodyMedium?.copyWith(
                                        color: colorScheme.onSurface,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (_lastSubmittedQuestion != null) ...[
                                const SizedBox(height: AppSpacing.md),
                                OutlinedButton.icon(
                                  onPressed: () => _submitQuestion(
                                    _lastSubmittedQuestion!,
                                    mode: _lastMode,
                                  ),
                                  icon: const Icon(
                                    Icons.refresh_rounded,
                                    size: 18,
                                  ),
                                  label: const Text('Retry'),
                                ),
                              ],
                            ],
                          ),
                        ),
                      )
                    else if (_answerMarkdown != null)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    _isDemoResponse
                                        ? Icons.preview_rounded
                                        : Icons.verified_outlined,
                                    size: 16,
                                    color: colorScheme.secondary,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      _isDemoResponse
                                          ? 'Demo Preview Answer'
                                          : 'AI Answer',
                                      style:
                                          theme.textTheme.labelMedium?.copyWith(
                                        color: colorScheme.secondary,
                                      ),
                                    ),
                                  ),
                                  TextButton.icon(
                                    onPressed: _copyAnswer,
                                    icon: const Icon(
                                      Icons.copy_rounded,
                                      size: 16,
                                    ),
                                    label: const Text('Copy Answer'),
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              const Divider(),
                              const SizedBox(height: AppSpacing.md),
                              MarkdownBody(
                                data: _answerMarkdown!,
                                selectable: true,
                                styleSheet: markdownStyle,
                                onTapLink: _handleMarkdownLink,
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        decoration: BoxDecoration(
                          color: colorScheme.surfaceContainer,
                          borderRadius:
                              BorderRadius.circular(AppSpacing.radiusLg),
                          border: Border.all(color: colorScheme.outlineVariant),
                        ),
                        child: Text(
                          'Tap any quick action chip above or ask your own question below.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            // Sticky question input bar.
            Container(
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerLow,
                border: Border(
                  top: BorderSide(color: colorScheme.outlineVariant),
                ),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.md,
                    AppSpacing.lg,
                    AppSpacing.md,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _questionController,
                          focusNode: _focusNode,
                          minLines: 1,
                          maxLines: 3,
                          textInputAction: TextInputAction.send,
                          onSubmitted: canSend
                              ? (value) => _submitQuestion(value)
                              : null,
                          decoration: InputDecoration(
                            hintText: 'Ask a custom doubt...',
                            filled: true,
                            fillColor: colorScheme.surface,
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
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      SizedBox(
                        width: 48,
                        height: 48,
                        child: IconButton.filled(
                          tooltip: 'Send question',
                          onPressed: canSend
                              ? () => _submitQuestion(_questionController.text)
                              : null,
                          icon: const Icon(Icons.send_rounded, size: 20),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
