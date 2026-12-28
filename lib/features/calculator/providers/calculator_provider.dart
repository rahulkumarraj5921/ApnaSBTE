import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/providers/app_preferences_provider.dart';
import '../models/calculator_model.dart';

/// Persists SGPA/CGPA/Percentage calculation history offline in SharedPreferences.
class CalculatorHistoryNotifier extends Notifier<List<CalculationHistoryItem>> {
  static const int _maxItems = 40;

  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  @override
  List<CalculationHistoryItem> build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final raw = prefs.getString(AppConstants.prefCalculatorHistoryKey);
    if (raw == null || raw.trim().isEmpty) {
      return const <CalculationHistoryItem>[];
    }

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List<dynamic>) return const <CalculationHistoryItem>[];
      return List<CalculationHistoryItem>.unmodifiable(
        decoded
            .whereType<Map<String, dynamic>>()
            .map(CalculationHistoryItem.fromJson)
            .where((item) => item.id.isNotEmpty),
      );
    } catch (_) {
      return const <CalculationHistoryItem>[];
    }
  }

  Future<void> saveEntry({
    required String kind,
    required String title,
    required String resultLabel,
    required String detail,
  }) async {
    final entry = CalculationHistoryItem(
      id: 'calc_${DateTime.now().microsecondsSinceEpoch}',
      kind: kind,
      title: title,
      resultLabel: resultLabel,
      detail: detail,
      savedAtIso: DateTime.now().toIso8601String(),
    );
    final next = <CalculationHistoryItem>[entry, ...state];
    if (next.length > _maxItems) {
      next.removeRange(_maxItems, next.length);
    }
    await _save(List<CalculationHistoryItem>.unmodifiable(next));
  }

  Future<void> deleteEntry(String id) async {
    final next = state.where((item) => item.id != id).toList(growable: false);
    await _save(List<CalculationHistoryItem>.unmodifiable(next));
  }

  Future<void> clearAll() async {
    await _save(const <CalculationHistoryItem>[]);
  }

  Future<void> _save(List<CalculationHistoryItem> next) async {
    final previous = state;
    state = next;
    try {
      final encoded = jsonEncode(next.map((item) => item.toJson()).toList());
      await _prefs.setString(AppConstants.prefCalculatorHistoryKey, encoded);
    } catch (_) {
      state = previous;
      rethrow;
    }
  }
}

/// Global provider holding locally saved calculator history.
final calculatorHistoryProvider =
    NotifierProvider<CalculatorHistoryNotifier, List<CalculationHistoryItem>>(
  CalculatorHistoryNotifier.new,
);
