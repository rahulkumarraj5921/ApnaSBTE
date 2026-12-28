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
    return <HolidayItem>[
      HolidayItem(
        id: 'hol_2026_winter_break',
        title: 'Winter Vacation (Tentative)',
        date: DateTime(2026, 12, 26),
        category: 'Academic',
        description: 'Confirm institute-specific dates with your polytechnic.',
      ),
      HolidayItem(
        id: 'hol_2027_new_year',
        title: 'New Year Day',
        date: DateTime(2027, 1, 1),
        category: 'Public',
        description: 'General holiday.',
      ),
      HolidayItem(
        id: 'hol_2027_makar',
        title: 'Makar Sankranti',
        date: DateTime(2027, 1, 14),
        category: 'Festival',
        description: 'Regional harvest festival in Bihar.',
      ),
      HolidayItem(
        id: 'hol_2027_republic',
        title: 'Republic Day',
        date: DateTime(2027, 1, 26),
        category: 'Public',
        description: 'National holiday.',
      ),
      HolidayItem(
        id: 'hol_2027_vasant',
        title: 'Vasant Panchami / Saraswati Puja',
        date: DateTime(2027, 2, 11),
        category: 'Festival',
        description: 'Widely celebrated across polytechnic campuses in Bihar.',
      ),
      HolidayItem(
        id: 'hol_2027_shivratri',
        title: 'Maha Shivratri',
        date: DateTime(2027, 3, 6),
        category: 'Festival',
        description: 'Festival holiday.',
      ),
      HolidayItem(
        id: 'hol_2027_eid',
        title: 'Eid-ul-Fitr (Tentative)',
        date: DateTime(2027, 3, 10),
        category: 'Festival',
        description: 'Date subject to moon sighting.',
      ),
      HolidayItem(
        id: 'hol_2027_bihar_diwas',
        title: 'Bihar Diwas',
        date: DateTime(2027, 3, 22),
        category: 'Public',
        description: 'Statehood celebration across Bihar.',
      ),
      HolidayItem(
        id: 'hol_2027_holi',
        title: 'Holi',
        date: DateTime(2027, 3, 23),
        category: 'Festival',
        description: 'Festival of colours.',
      ),
      HolidayItem(
        id: 'hol_2027_ambedkar',
        title: 'Dr. B.R. Ambedkar Jayanti',
        date: DateTime(2027, 4, 14),
        category: 'Public',
        description: 'Public holiday in Bihar.',
      ),
      HolidayItem(
        id: 'hol_2027_ram_navami',
        title: 'Ram Navami',
        date: DateTime(2027, 4, 15),
        category: 'Festival',
        description: 'Festival holiday.',
      ),
      HolidayItem(
        id: 'hol_2027_midsem',
        title: 'Internal / Mid-Sem Review Window',
        date: DateTime(2027, 4, 26),
        category: 'Academic',
        description: 'Indicative academic milestone — verify institute notice.',
      ),
      HolidayItem(
        id: 'hol_2027_summer',
        title: 'Summer Break (Tentative)',
        date: DateTime(2027, 6, 1),
        category: 'Academic',
        description: 'Check official SBTE Bihar academic calendar for exact dates.',
      ),
      HolidayItem(
        id: 'hol_2027_independence',
        title: 'Independence Day',
        date: DateTime(2027, 8, 15),
        category: 'Public',
        description: 'National holiday.',
      ),
      HolidayItem(
        id: 'hol_2027_teachers',
        title: 'Teachers’ Day',
        date: DateTime(2027, 9, 5),
        category: 'Academic',
        description: 'Institute celebration (non-closed academic observance).',
      ),
      HolidayItem(
        id: 'hol_2027_gandhi',
        title: 'Gandhi Jayanti',
        date: DateTime(2027, 10, 2),
        category: 'Public',
        description: 'National holiday.',
      ),
      HolidayItem(
        id: 'hol_2027_durga_puja',
        title: 'Durga Puja / Vijayadashami',
        date: DateTime(2027, 10, 9),
        category: 'Festival',
        description: 'Major Bihar festival break.',
      ),
      HolidayItem(
        id: 'hol_2027_diwali',
        title: 'Diwali',
        date: DateTime(2027, 10, 29),
        category: 'Festival',
        description: 'Festival of lights.',
      ),
      HolidayItem(
        id: 'hol_2027_chhath',
        title: 'Chhath Puja',
        date: DateTime(2027, 11, 4),
        category: 'Festival',
        description: 'Major state festival of Bihar.',
      ),
    ];
  }
}
