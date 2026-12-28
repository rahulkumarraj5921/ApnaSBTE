import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/providers/app_preferences_provider.dart';
import '../data/pyq_repository.dart';
import '../models/pyq_model.dart';

/// User-facing exception thrown when a PYQ PDF download fails.
class PyqDownloadException implements Exception {
  const PyqDownloadException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Persisted metadata for an offline-downloaded PYQ PDF.
@immutable
class DownloadedPyqEntry {
  const DownloadedPyqEntry({
    required this.paper,
    required this.localPath,
    required this.fileSizeBytes,
  });

  factory DownloadedPyqEntry.fromJson(Map<String, dynamic> json) {
    final paperRaw = json['paper'] as Map<String, dynamic>? ?? const <String, dynamic>{};
    return DownloadedPyqEntry(
      paper: PyqPaper.fromJson(paperRaw),
      localPath: (json['localPath'] as String?) ?? '',
      fileSizeBytes: (json['fileSizeBytes'] as num?)?.toInt() ?? 0,
    );
  }

  final PyqPaper paper;
  final String localPath;
  final int fileSizeBytes;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'paper': paper.toJson(),
      'localPath': localPath,
      'fileSizeBytes': fileSizeBytes,
    };
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is DownloadedPyqEntry &&
        other.paper == paper &&
        other.localPath == localPath &&
        other.fileSizeBytes == fileSizeBytes;
  }

  @override
  int get hashCode => Object.hash(paper, localPath, fileSizeBytes);
}

/// Formats byte sizes cleanly for storage summaries (e.g., `24.0 KB`, `1.42 MB`).
String formatStorageBytes(int bytes) {
  if (bytes <= 0) return '0 KB';
  if (bytes < 1024) return '$bytes B';
  final kb = bytes / 1024;
  if (kb < 1024) return '${kb.toStringAsFixed(1)} KB';
  final mb = kb / 1024;
  return '${mb.toStringAsFixed(2)} MB';
}

/// Immutable state holding downloaded PDFs and active download progress.
@immutable
class PyqState {
  const PyqState({
    required this.downloaded,
    required this.downloadProgress,
    required this.downloadingIds,
  });

  final Map<String, DownloadedPyqEntry> downloaded;
  final Map<String, double> downloadProgress;
  final Set<String> downloadingIds;

  int get downloadedCount => downloaded.length;

  int get totalBytes =>
      downloaded.values.fold<int>(0, (sum, entry) => sum + entry.fileSizeBytes);

  String get formattedTotalSize => formatStorageBytes(totalBytes);

  String get storageSummary {
    final unitLabel = downloadedCount == 1 ? 'paper' : 'papers';
    return '$downloadedCount $unitLabel · $formattedTotalSize';
  }

  bool isDownloaded(String paperId) => downloaded.containsKey(paperId);

  bool isDownloading(String paperId) => downloadingIds.contains(paperId);

  double? progressFor(String paperId) => downloadProgress[paperId];

  String? localPathFor(String paperId) => downloaded[paperId]?.localPath;

  List<DownloadedPyqEntry> get sortedDownloads {
    final list = downloaded.values.toList();
    list.sort((a, b) {
      final yearCompare = b.paper.year.compareTo(a.paper.year);
      if (yearCompare != 0) return yearCompare;
      return a.paper.subjectName.compareTo(b.paper.subjectName);
    });
    return list;
  }

  PyqState copyWith({
    Map<String, DownloadedPyqEntry>? downloaded,
    Map<String, double>? downloadProgress,
    Set<String>? downloadingIds,
  }) {
    return PyqState(
      downloaded: downloaded ?? this.downloaded,
      downloadProgress: downloadProgress ?? this.downloadProgress,
      downloadingIds: downloadingIds ?? this.downloadingIds,
    );
  }
}

/// Shared [PyqRepository] provider.
final pyqRepositoryProvider = Provider<PyqRepository>((ref) {
  return const PyqRepository();
});

/// Returns the PYQ list for the currently selected branch and semester.
final currentBranchPyqsProvider = Provider<List<PyqPaper>>((ref) {
  final selection = ref.watch(
    appPreferencesProvider.select(
      (prefs) => (branch: prefs.selectedBranch, semester: prefs.selectedSemester),
    ),
  );
  return ref.watch(pyqRepositoryProvider).getPapersFor(
        branch: selection.branch,
        semester: selection.semester,
      );
});

/// Manages offline PDF downloads, progress tracking, persistence, and cache cleanup.
class PyqNotifier extends Notifier<PyqState> {
  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 60),
      followRedirects: true,
    ),
  );
  final Map<String, CancelToken> _activeTokens = <String, CancelToken>{};

  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  @override
  PyqState build() {
    ref.onDispose(() {
      for (final token in _activeTokens.values) {
        token.cancel('Notifier disposed');
      }
      _activeTokens.clear();
      _dio.close(force: false);
    });

    final prefs = ref.watch(sharedPreferencesProvider);
    final raw = prefs.getString(AppConstants.prefDownloadedPyqsKey);
    final loaded = _decodeDownloadedEntries(raw);

    return PyqState(
      downloaded: Map<String, DownloadedPyqEntry>.unmodifiable(loaded),
      downloadProgress: const <String, double>{},
      downloadingIds: const <String>{},
    );
  }

  Map<String, DownloadedPyqEntry> _decodeDownloadedEntries(String? rawJson) {
    if (rawJson == null || rawJson.trim().isEmpty) {
      return <String, DownloadedPyqEntry>{};
    }

    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! Map<String, dynamic>) {
        return <String, DownloadedPyqEntry>{};
      }

      final result = <String, DownloadedPyqEntry>{};
      for (final entry in decoded.entries) {
        final value = entry.value;
        if (value is! Map<String, dynamic>) continue;
        final parsed = DownloadedPyqEntry.fromJson(value);
        if (parsed.paper.id.isEmpty || parsed.localPath.isEmpty) continue;
        final file = File(parsed.localPath);
        if (!file.existsSync()) continue;
        final realSize = file.lengthSync();
        result[entry.key] = DownloadedPyqEntry(
          paper: parsed.paper,
          localPath: parsed.localPath,
          fileSizeBytes: realSize,
        );
      }
      return result;
    } catch (_) {
      return <String, DownloadedPyqEntry>{};
    }
  }

  Future<Directory> _ensurePyqDirectory() async {
    final docsDir = await getApplicationDocumentsDirectory();
    final pyqDir = Directory('${docsDir.path}${Platform.pathSeparator}pyqs');
    if (!pyqDir.existsSync()) {
      await pyqDir.create(recursive: true);
    }
    return pyqDir;
  }

  /// Downloads [paper] into `getApplicationDocumentsDirectory()/pyqs/`.
  Future<DownloadedPyqEntry> downloadPaper(PyqPaper paper) async {
    if (state.isDownloading(paper.id)) {
      throw const PyqDownloadException('Download is already in progress.');
    }

    final existing = state.downloaded[paper.id];
    if (existing != null && File(existing.localPath).existsSync()) {
      return existing;
    }

    final token = CancelToken();
    _activeTokens[paper.id] = token;

    final nextDownloading = Set<String>.from(state.downloadingIds)..add(paper.id);
    final nextProgress = Map<String, double>.from(state.downloadProgress)
      ..[paper.id] = 0.0;
    state = state.copyWith(
      downloadingIds: Set<String>.unmodifiable(nextDownloading),
      downloadProgress: Map<String, double>.unmodifiable(nextProgress),
    );

    File? tempFile;
    try {
      final pyqDir = await _ensurePyqDirectory();
      final finalPath = '${pyqDir.path}${Platform.pathSeparator}${paper.localFileName}';
      final partPath = '$finalPath.part';
      tempFile = File(partPath);
      if (tempFile.existsSync()) {
        await tempFile.delete();
      }

      var lastReported = 0.0;
      await _dio.download(
        paper.pdfUrl,
        partPath,
        cancelToken: token,
        onReceiveProgress: (received, total) {
          if (token.isCancelled || total <= 0) return;
          final fraction = (received / total).clamp(0.0, 1.0);
          if ((fraction - lastReported).abs() < 0.02 && fraction < 1.0) {
            return;
          }
          lastReported = fraction;
          final updatedProgress = Map<String, double>.from(state.downloadProgress)
            ..[paper.id] = fraction;
          state = state.copyWith(
            downloadProgress: Map<String, double>.unmodifiable(updatedProgress),
          );
        },
      );

      if (!tempFile.existsSync()) {
        throw const PyqDownloadException('Downloaded file could not be saved.');
      }
      final fileSize = await tempFile.length();
      if (fileSize <= 0) {
        throw const PyqDownloadException('Downloaded PDF file was empty.');
      }

      final targetFile = File(finalPath);
      if (targetFile.existsSync()) {
        await targetFile.delete();
      }
      await tempFile.rename(finalPath);

      final savedEntry = DownloadedPyqEntry(
        paper: paper,
        localPath: finalPath,
        fileSizeBytes: fileSize,
      );

      final updatedDownloads = Map<String, DownloadedPyqEntry>.from(state.downloaded)
        ..[paper.id] = savedEntry;
      await _persistDownloads(updatedDownloads);

      final doneIds = Set<String>.from(state.downloadingIds)..remove(paper.id);
      final doneProgress = Map<String, double>.from(state.downloadProgress)
        ..remove(paper.id);
      state = state.copyWith(
        downloaded: Map<String, DownloadedPyqEntry>.unmodifiable(updatedDownloads),
        downloadingIds: Set<String>.unmodifiable(doneIds),
        downloadProgress: Map<String, double>.unmodifiable(doneProgress),
      );
      return savedEntry;
    } on DioException catch (e) {
      await _cleanupTempFile(tempFile);
      _clearDownloadFlags(paper.id);
      if (CancelToken.isCancel(e)) {
        throw const PyqDownloadException('Download cancelled.');
      }
      throw PyqDownloadException(_friendlyDioError(e));
    } on PyqDownloadException {
      await _cleanupTempFile(tempFile);
      _clearDownloadFlags(paper.id);
      rethrow;
    } catch (_) {
      await _cleanupTempFile(tempFile);
      _clearDownloadFlags(paper.id);
      throw const PyqDownloadException(
        'Could not save the PDF offline. Please try again.',
      );
    } finally {
      _activeTokens.remove(paper.id);
    }
  }

  /// Deletes a single cached PDF and updates offline storage metrics.
  Future<void> deletePaper(String paperId) async {
    final entry = state.downloaded[paperId];
    if (entry != null) {
      final file = File(entry.localPath);
      if (file.existsSync()) {
        await file.delete();
      }
    }

    final updated = Map<String, DownloadedPyqEntry>.from(state.downloaded)
      ..remove(paperId);
    await _persistDownloads(updated);
    state = state.copyWith(
      downloaded: Map<String, DownloadedPyqEntry>.unmodifiable(updated),
    );
  }

  /// Cancels any active downloads and deletes every cached PYQ PDF on disk.
  Future<void> clearAllCachedPdfs() async {
    for (final token in _activeTokens.values) {
      token.cancel('Cache cleared');
    }
    _activeTokens.clear();

    for (final entry in state.downloaded.values) {
      final file = File(entry.localPath);
      if (file.existsSync()) {
        await file.delete();
      }
    }

    final docsDir = await getApplicationDocumentsDirectory();
    final pyqDir = Directory('${docsDir.path}${Platform.pathSeparator}pyqs');
    if (pyqDir.existsSync()) {
      await pyqDir.delete(recursive: true);
    }

    await _prefs.remove(AppConstants.prefDownloadedPyqsKey);
    state = const PyqState(
      downloaded: <String, DownloadedPyqEntry>{},
      downloadProgress: <String, double>{},
      downloadingIds: <String>{},
    );
  }

  Future<void> _persistDownloads(
    Map<String, DownloadedPyqEntry> entries,
  ) async {
    final encoded = jsonEncode(
      entries.map((key, value) => MapEntry<String, dynamic>(key, value.toJson())),
    );
    await _prefs.setString(AppConstants.prefDownloadedPyqsKey, encoded);
  }

  Future<void> _cleanupTempFile(File? tempFile) async {
    try {
      if (tempFile != null && tempFile.existsSync()) {
        await tempFile.delete();
      }
    } catch (_) {
      // Ignore cleanup failures after a download error.
    }
  }

  void _clearDownloadFlags(String paperId) {
    final doneIds = Set<String>.from(state.downloadingIds)..remove(paperId);
    final doneProgress = Map<String, double>.from(state.downloadProgress)
      ..remove(paperId);
    state = state.copyWith(
      downloadingIds: Set<String>.unmodifiable(doneIds),
      downloadProgress: Map<String, double>.unmodifiable(doneProgress),
    );
  }

  String _friendlyDioError(DioException error) {
    return switch (error.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout =>
        'Download timed out. Check your internet connection and retry.',
      DioExceptionType.connectionError =>
        'No internet connection. Connect online once to download this PDF.',
      DioExceptionType.badResponse =>
        'Server returned error (${error.response?.statusCode ?? 'unknown'}).',
      _ => 'Download failed. Please check your connection and try again.',
    };
  }
}

/// Global Riverpod provider managing offline PYQ downloads and storage metrics.
final pyqProvider = NotifierProvider<PyqNotifier, PyqState>(PyqNotifier.new);
