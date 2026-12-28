import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/services/firebase_service.dart';
import '../models/notice_model.dart';

/// Origin of the loaded notices feed.
enum NoticeFeedSource {
  firestore,
  officialFeed,
  cached,
  archive;

  String get badgeLabel => switch (this) {
        NoticeFeedSource.firestore => 'Live · Firestore',
        NoticeFeedSource.officialFeed => 'Live · Official',
        NoticeFeedSource.cached => 'Saved Offline',
        NoticeFeedSource.archive => 'Official Archive',
      };

  bool get isLive =>
      this == NoticeFeedSource.firestore ||
      this == NoticeFeedSource.officialFeed;
}

/// Result wrapper identifying the origin of the notices list.
@immutable
class NoticeFetchResult {
  const NoticeFetchResult({
    required this.items,
    required this.source,
  });

  final List<NoticeItem> items;
  final NoticeFeedSource source;

  bool get isLive => source.isLive;
}

/// Loads real Bihar Polytechnic / SBTE notices from:
/// 1) Firestore `notices` (when Firebase is configured)
/// 2) Live official backend feed (`GET /api/notices`)
/// 3) SharedPreferences cache
/// 4) Verified 2026 official circulars from gpkaimur.ac.in
class NoticeRepository {
  NoticeRepository(this._prefs, {Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 8),
                receiveTimeout: const Duration(seconds: 12),
                headers: const <String, String>{'Accept': 'application/json'},
              ),
            );

  final SharedPreferences _prefs;
  final Dio _dio;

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
          return NoticeFetchResult(
            items: liveItems,
            source: NoticeFeedSource.firestore,
          );
        }
      } catch (error) {
        debugPrint('[NoticeRepository] Firestore fetch failed: $error');
      }
    }

    final officialItems = await _fetchLiveOfficialFeed();
    if (officialItems.isNotEmpty) {
      await _cacheNotices(officialItems);
      return NoticeFetchResult(
        items: officialItems,
        source: NoticeFeedSource.officialFeed,
      );
    }

    final cached = _readCachedNotices();
    if (cached.isNotEmpty) {
      return NoticeFetchResult(
        items: cached,
        source: NoticeFeedSource.cached,
      );
    }

    return NoticeFetchResult(
      items: _verifiedOfficialNotices2026(),
      source: NoticeFeedSource.archive,
    );
  }

  Future<List<NoticeItem>> _fetchLiveOfficialFeed() async {
    final base = AppConstants.aiBackendBaseUrl.trim();
    if (base.isEmpty) return const <NoticeItem>[];
    final normalized =
        base.endsWith('/') ? base.substring(0, base.length - 1) : base;

    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '$normalized/api/notices',
      );
      final rawItems = response.data?['items'];
      if (rawItems is! List<dynamic>) return const <NoticeItem>[];
      return rawItems
          .whereType<Map<String, dynamic>>()
          .map(NoticeItem.fromJson)
          .where((item) => item.id.isNotEmpty && item.title.isNotEmpty)
          .toList(growable: false);
    } catch (error) {
      debugPrint('[NoticeRepository] Official feed fetch skipped: $error');
      return const <NoticeItem>[];
    }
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

  List<NoticeItem> _verifiedOfficialNotices2026() {
    return <NoticeItem>[
      NoticeItem(
        id: 'gpk_update_1795437891_d41ffaff',
        title: 'Regarding Holiday',
        category: 'Holiday',
        date: DateTime(2026, 11, 23),
        summary: 'Official Bihar Polytechnic circular issued on 23 Nov 2026 via Government Polytechnic Kaimur (SBTE Bihar affiliated). Tap View PDF to read the signed circular.',
        pdfUrl: 'https://gpkaimur.ac.in/uploads/pdf/update_1795437891_d41ffaff.pdf',
        sourceUrl: 'https://gpkaimur.ac.in/notices.php',
        isImportant: false,
      ),
      NoticeItem(
        id: 'gpk_update_1794043781_ee6c0113',
        title: 'Regarding Holiday Dipawali Chath Puja',
        category: 'Holiday',
        date: DateTime(2026, 11, 7),
        summary: 'Official Bihar Polytechnic circular issued on 07 Nov 2026 via Government Polytechnic Kaimur (SBTE Bihar affiliated). Tap View PDF to read the signed circular.',
        pdfUrl: 'https://gpkaimur.ac.in/uploads/pdf/update_1794043781_ee6c0113.pdf',
        sourceUrl: 'https://gpkaimur.ac.in/notices.php',
        isImportant: false,
      ),
      NoticeItem(
        id: 'gpk_update_1793953826_20b9fe14',
        title: 'Regarding NFT Students',
        category: 'General',
        date: DateTime(2026, 11, 6),
        summary: 'Official Bihar Polytechnic circular issued on 06 Nov 2026 via Government Polytechnic Kaimur (SBTE Bihar affiliated). Tap View PDF to read the signed circular.',
        pdfUrl: 'https://gpkaimur.ac.in/uploads/pdf/update_1793953826_20b9fe14.pdf',
        sourceUrl: 'https://gpkaimur.ac.in/notices.php',
        isImportant: true,
      ),
      NoticeItem(
        id: 'gpk_update_1793847764_e2a5d8cb',
        title: 'Regarding National Start-Up',
        category: 'General',
        date: DateTime(2026, 11, 5),
        summary: 'Official Bihar Polytechnic circular issued on 05 Nov 2026 via Government Polytechnic Kaimur (SBTE Bihar affiliated). Tap View PDF to read the signed circular.',
        pdfUrl: 'https://gpkaimur.ac.in/uploads/pdf/update_1793847764_e2a5d8cb.pdf',
        sourceUrl: 'https://gpkaimur.ac.in/notices.php',
        isImportant: false,
      ),
      NoticeItem(
        id: 'gpk_update_1793847628_d572d542',
        title: 'Regarding Umang-2026-27',
        category: 'General',
        date: DateTime(2026, 11, 5),
        summary: 'Official Bihar Polytechnic circular issued on 05 Nov 2026 via Government Polytechnic Kaimur (SBTE Bihar affiliated). Tap View PDF to read the signed circular.',
        pdfUrl: 'https://gpkaimur.ac.in/uploads/pdf/update_1793847628_d572d542.pdf',
        sourceUrl: 'https://gpkaimur.ac.in/notices.php',
        isImportant: false,
      ),
      NoticeItem(
        id: 'gpk_update_1793847587_317542c3',
        title: 'Regarding Umang- 2026-27',
        category: 'General',
        date: DateTime(2026, 11, 5),
        summary: 'Official Bihar Polytechnic circular issued on 05 Nov 2026 via Government Polytechnic Kaimur (SBTE Bihar affiliated). Tap View PDF to read the signed circular.',
        pdfUrl: 'https://gpkaimur.ac.in/uploads/pdf/update_1793847587_317542c3.pdf',
        sourceUrl: 'https://gpkaimur.ac.in/notices.php',
        isImportant: false,
      ),
      NoticeItem(
        id: 'gpk_update_1793103315_c4023d98',
        title: 'Regarding Parents Teachers Meeting (PTM)',
        category: 'General',
        date: DateTime(2026, 10, 27),
        summary: 'Official Bihar Polytechnic circular issued on 27 Oct 2026 via Government Polytechnic Kaimur (SBTE Bihar affiliated). Tap View PDF to read the signed circular.',
        pdfUrl: 'https://gpkaimur.ac.in/uploads/pdf/update_1793103315_c4023d98.pdf',
        sourceUrl: 'https://gpkaimur.ac.in/notices.php',
        isImportant: false,
      ),
      NoticeItem(
        id: 'gpk_update_1792152617_df06479c',
        title: 'Regarding Holiday Durgapuja(Dasahra)',
        category: 'Holiday',
        date: DateTime(2026, 10, 16),
        summary: 'Official Bihar Polytechnic circular issued on 16 Oct 2026 via Government Polytechnic Kaimur (SBTE Bihar affiliated). Tap View PDF to read the signed circular.',
        pdfUrl: 'https://gpkaimur.ac.in/uploads/pdf/update_1792152617_df06479c.pdf',
        sourceUrl: 'https://gpkaimur.ac.in/notices.php',
        isImportant: false,
      ),
      NoticeItem(
        id: 'gpk_update_1790877451_e01eaab1',
        title: 'Regarding Holiday on the occasion of 2 October',
        category: 'Holiday',
        date: DateTime(2026, 10, 1),
        summary: 'Official Bihar Polytechnic circular issued on 01 Oct 2026 via Government Polytechnic Kaimur (SBTE Bihar affiliated). Tap View PDF to read the signed circular.',
        pdfUrl: 'https://gpkaimur.ac.in/uploads/pdf/update_1790877451_e01eaab1.pdf',
        sourceUrl: 'https://gpkaimur.ac.in/notices.php',
        isImportant: false,
      ),
      NoticeItem(
        id: 'gpk_update_1790877110_db4df25a',
        title: 'Regarding Short term Tender',
        category: 'General',
        date: DateTime(2026, 10, 1),
        summary: 'Official Bihar Polytechnic circular issued on 01 Oct 2026 via Government Polytechnic Kaimur (SBTE Bihar affiliated). Tap View PDF to read the signed circular.',
        pdfUrl: 'https://gpkaimur.ac.in/uploads/pdf/update_1790877110_db4df25a.pdf',
        sourceUrl: 'https://gpkaimur.ac.in/notices.php',
        isImportant: false,
      ),
      NoticeItem(
        id: 'gpk_update_1790768046_26e17e1b',
        title: 'Regarding NATS Walking Interview',
        category: 'General',
        date: DateTime(2026, 9, 30),
        summary: 'Official Bihar Polytechnic circular issued on 30 Sep 2026 via Government Polytechnic Kaimur (SBTE Bihar affiliated). Tap View PDF to read the signed circular.',
        pdfUrl: 'https://gpkaimur.ac.in/uploads/pdf/update_1790768046_26e17e1b.pdf',
        sourceUrl: 'https://gpkaimur.ac.in/notices.php',
        isImportant: false,
      ),
      NoticeItem(
        id: 'gpk_update_1789367476_b7c12e33',
        title: 'Regarding Student Cradit Card Form.',
        category: 'Registration',
        date: DateTime(2026, 9, 14),
        summary: 'Official Bihar Polytechnic circular issued on 14 Sep 2026 via Government Polytechnic Kaimur (SBTE Bihar affiliated). Tap View PDF to read the signed circular.',
        pdfUrl: 'https://gpkaimur.ac.in/uploads/pdf/update_1789367476_b7c12e33.pdf',
        sourceUrl: 'https://gpkaimur.ac.in/notices.php',
        isImportant: true,
      ),
    ];
  }
}
