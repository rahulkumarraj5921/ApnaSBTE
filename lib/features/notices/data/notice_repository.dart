import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/services/firebase_service.dart';
import '../models/notice_model.dart';

/// Result wrapper identifying whether notices came live from Firestore.
@immutable
class NoticeFetchResult {
  const NoticeFetchResult({
    required this.items,
    required this.isLive,
  });

  final List<NoticeItem> items;
  final bool isLive;
}

/// Loads notices from Firestore `notices` with SharedPreferences caching & fallback.
class NoticeRepository {
  NoticeRepository(this._prefs);

  final SharedPreferences _prefs;

  Future<NoticeFetchResult> fetchNotices() async {
    if (FirebaseService.isFirebaseReady) {
      try {
        final snapshot = await FirebaseFirestore.instance
            .collection('notices')
            .orderBy('created_at', descending: true)
            .limit(40)
            .get();

        final liveItems = snapshot.docs
            .map((doc) => NoticeItem.fromFirestore(doc.id, doc.data()))
            .toList(growable: false);

        if (liveItems.isNotEmpty) {
          await _cacheNotices(liveItems);
          return NoticeFetchResult(items: liveItems, isLive: true);
        }
      } catch (error) {
        debugPrint('[NoticeRepository] Firestore fetch failed: $error');
      }
    }

    final cached = _readCachedNotices();
    if (cached.isNotEmpty) {
      return NoticeFetchResult(items: cached, isLive: false);
    }

    return NoticeFetchResult(items: _sampleNotices(), isLive: false);
  }

  Future<void> _cacheNotices(List<NoticeItem> notices) async {
    try {
      final encoded = jsonEncode(notices.map((n) => n.toJson()).toList());
      await _prefs.setString(AppConstants.prefCachedNoticesKey, encoded);
    } catch (_) {
      // Ignore cache write failures.
    }
  }

  List<NoticeItem> _readCachedNotices() {
    final raw = _prefs.getString(AppConstants.prefCachedNoticesKey);
    if (raw == null || raw.trim().isEmpty) return const <NoticeItem>[];

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List<dynamic>) return const <NoticeItem>[];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(NoticeItem.fromJson)
          .where((item) => item.id.isNotEmpty && item.title.isNotEmpty)
          .toList(growable: false);
    } catch (_) {
      return const <NoticeItem>[];
    }
  }

  List<NoticeItem> _sampleNotices() {
    final now = DateTime.now();
    return <NoticeItem>[
      NoticeItem(
        id: 'sample_exam_form_2026',
        title: 'Odd Semester Exam Form & Schedule Circular',
        category: 'Exam',
        date: now.subtract(const Duration(days: 1)),
        summary:
            'Sample notice preview: Diploma Semester 1, 3, and 5 students should verify exam form submission deadlines and practical schedules on the official SBTE Bihar portal.',
        pdfUrl: 'https://raw.githubusercontent.com/py-pdf/sample-files/main/004-pdflatex-4-pages/pdflatex-4-pages.pdf',
        sourceUrl: AppConstants.sbteOfficialLettersUrl,
        isImportant: true,
      ),
      NoticeItem(
        id: 'sample_result_portal_2026',
        title: 'Semester Examination Result Update & Scrutiny Info',
        category: 'Result',
        date: now.subtract(const Duration(days: 4)),
        summary:
            'Check official semester results and scrutiny guidelines directly on sbte.bihar.gov.in using your registration or roll number.',
        sourceUrl: AppConstants.sbteHomeUrl,
        isImportant: true,
      ),
      NoticeItem(
        id: 'sample_reg_2026',
        title: 'Registration Verification & Correction Window',
        category: 'Registration',
        date: now.subtract(const Duration(days: 9)),
        summary:
            'New diploma entrants are advised to confirm name, branch, and parent details with their polytechnic institute before the final board cut-off.',
        pdfUrl: 'https://pdfobject.com/pdf/sample.pdf',
        sourceUrl: AppConstants.sbteOfficialLettersUrl,
      ),
      NoticeItem(
        id: 'sample_holiday_winter',
        title: 'Academic Calendar & Winter Vacation Advisory',
        category: 'Holiday',
        date: now.subtract(const Duration(days: 16)),
        summary:
            'Review scheduled institute holidays and upcoming theory exam dates in the Holidays Calendar to plan semester revision early.',
        sourceUrl: AppConstants.sbteOfficialLettersUrl,
      ),
      NoticeItem(
        id: 'sample_curriculum_letter',
        title: 'Revised Diploma Curriculum & Practical Lab Guidelines',
        category: 'General',
        date: now.subtract(const Duration(days: 28)),
        summary:
            'Official curriculum documents and board letters are published on sbte.bihar.gov.in/curriculum and sbte.bihar.gov.in/official-letters.',
        pdfUrl: 'https://www.orimi.com/pdf-test.pdf',
        sourceUrl: AppConstants.sbteCurriculumUrl,
      ),
    ];
  }
}
