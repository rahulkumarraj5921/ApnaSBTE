import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/services/firebase_service.dart';
import '../models/holiday_model.dart';

/// Result wrapper identifying whether holidays came live from Firestore.
@immutable
class HolidayFetchResult {
  const HolidayFetchResult({
    required this.items,
    required this.isLive,
  });

  final List<HolidayItem> items;
  final bool isLive;
}

/// Loads holidays from Firestore `holidays` with bundled 2026–2027 Bihar fallback.
class HolidaysRepository {
  HolidaysRepository(this._prefs);

  final SharedPreferences _prefs;

  Future<HolidayFetchResult> fetchHolidays() async {
    if (FirebaseService.isFirebaseReady) {
      try {
        final snapshot = await FirebaseFirestore.instance
            .collection('holidays')
            .orderBy('date')
            .get();

        final liveItems = snapshot.docs
            .map((doc) => HolidayItem.fromFirestore(doc.id, doc.data()))
            .toList(growable: false);

        if (liveItems.isNotEmpty) {
          await _cacheHolidays(liveItems);
          return HolidayFetchResult(items: liveItems, isLive: true);
        }
      } catch (error) {
        debugPrint('[HolidaysRepository] Firestore fetch failed: $error');
      }
    }

    final cached = _readCachedHolidays();
    if (cached.isNotEmpty) {
      return HolidayFetchResult(items: cached, isLive: false);
    }

    return HolidayFetchResult(items: _bundledHolidays2026_2027(), isLive: false);
  }

  Future<void> _cacheHolidays(List<HolidayItem> items) async {
    try {
      final encoded = jsonEncode(items.map((e) => e.toJson()).toList());
      await _prefs.setString(AppConstants.prefCachedHolidaysKey, encoded);
    } catch (_) {
      // Ignore cache write failures.
    }
  }

  List<HolidayItem> _readCachedHolidays() {
    final raw = _prefs.getString(AppConstants.prefCachedHolidaysKey);
    if (raw == null || raw.trim().isEmpty) return const <HolidayItem>[];

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List<dynamic>) return const <HolidayItem>[];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(HolidayItem.fromJson)
          .where((item) => item.id.isNotEmpty)
          .toList(growable: false);
    } catch (_) {
      return const <HolidayItem>[];
    }
  }

  List<HolidayItem> _bundledHolidays2026_2027() {
    // Official Bihar Govt. Holiday Calendar (General Administration Department,
    // Notification No. 3/H-01/2026-19063/SA dated 15 Oct 2026 — egazette.bihar.gov.in).
    return <HolidayItem>[
      HolidayItem(
        id: 'hol_2026_christmas',
        title: 'Christmas Day',
        date: DateTime(2026, 12, 25),
        category: 'Public',
        description: 'Official Bihar Govt. public holiday (2026 schedule).',
      ),
      HolidayItem(
        id: 'hol_2027_makar',
        title: 'Guru Gobind Singh Jayanti / Makar Sankranti',
        date: DateTime(2027, 1, 15),
        category: 'Festival',
        description: 'Bihar Govt. Notification No. 3/H-01/2026-19063/SA.',
      ),
      HolidayItem(
        id: 'hol_2027_republic',
        title: 'Republic Day',
        date: DateTime(2027, 1, 26),
        category: 'Public',
        description: 'National holiday (NI Act / General holiday).',
      ),
      HolidayItem(
        id: 'hol_2027_vasant',
        title: 'Vasant Panchami / Saraswati Puja',
        date: DateTime(2027, 2, 11),
        category: 'Festival',
        description: 'Bihar Govt. official holiday.',
      ),
      HolidayItem(
        id: 'hol_2027_ravidas',
        title: 'Sant Ravidas Jayanti',
        date: DateTime(2027, 2, 20),
        category: 'Festival',
        description: 'Bihar Govt. official holiday.',
      ),
      HolidayItem(
        id: 'hol_2027_shivratri',
        title: 'Maha Shivratri',
        date: DateTime(2027, 3, 6),
        category: 'Festival',
        description: 'Bihar Govt. official holiday.',
      ),
      HolidayItem(
        id: 'hol_2027_eid',
        title: 'Eid-ul-Fitr',
        date: DateTime(2027, 3, 10),
        category: 'Festival',
        description: 'Official holiday; subject to moon sighting.',
      ),
      HolidayItem(
        id: 'hol_2027_bihar_diwas',
        title: 'Bihar Diwas',
        date: DateTime(2027, 3, 22),
        category: 'Public',
        description: 'Statehood holiday across Bihar.',
      ),
      HolidayItem(
        id: 'hol_2027_holi_1',
        title: 'Holi (Day 1)',
        date: DateTime(2027, 3, 23),
        category: 'Festival',
        description: 'Bihar Govt. official holiday.',
      ),
      HolidayItem(
        id: 'hol_2027_holi_2',
        title: 'Holi (Day 2)',
        date: DateTime(2027, 3, 24),
        category: 'Festival',
        description: 'Bihar Govt. official holiday.',
      ),
      HolidayItem(
        id: 'hol_2027_good_friday',
        title: 'Good Friday',
        date: DateTime(2027, 3, 26),
        category: 'Public',
        description: 'Public holiday.',
      ),
      HolidayItem(
        id: 'hol_2027_ambedkar',
        title: 'Samrat Ashoka Ashtami / Dr. B.R. Ambedkar Jayanti',
        date: DateTime(2027, 4, 14),
        category: 'Public',
        description: 'Bihar Govt. official holiday.',
      ),
      HolidayItem(
        id: 'hol_2027_ram_navami',
        title: 'Ram Navami',
        date: DateTime(2027, 4, 15),
        category: 'Festival',
        description: 'Bihar Govt. official holiday.',
      ),
      HolidayItem(
        id: 'hol_2027_mahavir',
        title: 'Mahavir Jayanti',
        date: DateTime(2027, 4, 19),
        category: 'Festival',
        description: 'Bihar Govt. official holiday.',
      ),
      HolidayItem(
        id: 'hol_2027_kunwar_singh',
        title: 'Veer Kunwar Singh Jayanti',
        date: DateTime(2027, 4, 23),
        category: 'Public',
        description: 'Bihar Govt. official holiday.',
      ),
      HolidayItem(
        id: 'hol_2027_may_day',
        title: 'May Day (Labour Day)',
        date: DateTime(2027, 5, 1),
        category: 'Public',
        description: 'Bihar Govt. official holiday.',
      ),
      HolidayItem(
        id: 'hol_2027_janaki_navami',
        title: 'Janaki Navami',
        date: DateTime(2027, 5, 14),
        category: 'Festival',
        description: 'Bihar Govt. official holiday.',
      ),
      HolidayItem(
        id: 'hol_2027_bakrid',
        title: 'Eid-ul-Azha (Bakrid)',
        date: DateTime(2027, 5, 17),
        category: 'Festival',
        description: 'Official holiday; subject to moon sighting.',
      ),
      HolidayItem(
        id: 'hol_2027_buddha_purnima',
        title: 'Buddha Purnima',
        date: DateTime(2027, 5, 20),
        category: 'Festival',
        description: 'Bihar Govt. official holiday.',
      ),
      HolidayItem(
        id: 'hol_2027_muharram',
        title: 'Muharram',
        date: DateTime(2027, 6, 16),
        category: 'Festival',
        description: 'Official holiday; subject to moon sighting.',
      ),
      HolidayItem(
        id: 'hol_2027_independence',
        title: 'Independence Day',
        date: DateTime(2027, 8, 15),
        category: 'Public',
        description: 'National holiday.',
      ),
      HolidayItem(
        id: 'hol_2027_gandhi',
        title: 'Gandhi Jayanti',
        date: DateTime(2027, 10, 2),
        category: 'Public',
        description: 'National holiday.',
      ),
      HolidayItem(
        id: 'hol_2027_durga_puja_1',
        title: 'Durga Puja (Saptami to Dashami)',
        date: DateTime(2027, 10, 7),
        category: 'Festival',
        description: 'Official Bihar holiday window: 7–9 Oct 2027.',
      ),
      HolidayItem(
        id: 'hol_2027_durga_puja_dashami',
        title: 'Vijayadashami (Dussehra)',
        date: DateTime(2027, 10, 9),
        category: 'Festival',
        description: 'Bihar Govt. official holiday.',
      ),
      HolidayItem(
        id: 'hol_2027_diwali',
        title: 'Diwali (Deepawali)',
        date: DateTime(2027, 10, 29),
        category: 'Festival',
        description: 'Bihar Govt. official holiday.',
      ),
      HolidayItem(
        id: 'hol_2027_chhath_1',
        title: 'Chhath Puja (Day 1)',
        date: DateTime(2027, 11, 4),
        category: 'Festival',
        description: 'Official Bihar state holiday (4–5 Nov 2027).',
      ),
      HolidayItem(
        id: 'hol_2027_chhath_2',
        title: 'Chhath Puja (Day 2)',
        date: DateTime(2027, 11, 5),
        category: 'Festival',
        description: 'Official Bihar state holiday.',
      ),
      HolidayItem(
        id: 'hol_2027_christmas',
        title: 'Christmas Day',
        date: DateTime(2027, 12, 25),
        category: 'Public',
        description: 'Bihar Govt. official public holiday.',
      ),
    ];
  }
}
