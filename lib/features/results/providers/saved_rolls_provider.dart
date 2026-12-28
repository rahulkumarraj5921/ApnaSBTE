import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/providers/app_preferences_provider.dart';

/// Immutable locally saved roll or registration number entry.
@immutable
class SavedRollEntry {
  const SavedRollEntry({
    required this.id,
    required this.label,
    required this.rollNumber,
  });

  factory SavedRollEntry.fromJson(Map<String, dynamic> json) {
    return SavedRollEntry(
      id: (json['id'] as String?) ?? '',
      label: (json['label'] as String?) ?? '',
      rollNumber: (json['rollNumber'] as String?) ?? '',
    );
  }

  final String id;
  final String label;
  final String rollNumber;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'label': label,
      'rollNumber': rollNumber,
    };
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SavedRollEntry &&
        other.id == id &&
        other.label == label &&
        other.rollNumber == rollNumber;
  }

  @override
  int get hashCode => Object.hash(id, label, rollNumber);
}

/// Manages locally saved Roll / Registration numbers inside SharedPreferences.
class SavedRollsNotifier extends Notifier<List<SavedRollEntry>> {
  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  @override
  List<SavedRollEntry> build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final raw = prefs.getString(AppConstants.prefSavedRollsKey);
    if (raw == null || raw.trim().isEmpty) return const <SavedRollEntry>[];

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List<dynamic>) return const <SavedRollEntry>[];
      return List<SavedRollEntry>.unmodifiable(
        decoded
            .whereType<Map<String, dynamic>>()
            .map(SavedRollEntry.fromJson)
            .where((e) => e.id.isNotEmpty && e.rollNumber.isNotEmpty),
      );
    } catch (_) {
      return const <SavedRollEntry>[];
    }
  }

  Future<void> addRoll({
    required String label,
    required String rollNumber,
  }) async {
    final cleanRoll = rollNumber.trim();
    if (cleanRoll.isEmpty) return;
    final cleanLabel = label.trim().isEmpty ? 'Roll' : label.trim();

    final entry = SavedRollEntry(
      id: 'roll_${DateTime.now().microsecondsSinceEpoch}',
      label: cleanLabel,
      rollNumber: cleanRoll,
    );
    await _save(
      List<SavedRollEntry>.unmodifiable(<SavedRollEntry>[entry, ...state]),
    );
  }

  Future<void> deleteRoll(String id) async {
    final next = state.where((entry) => entry.id != id).toList(growable: false);
    await _save(List<SavedRollEntry>.unmodifiable(next));
  }

  Future<void> _save(List<SavedRollEntry> next) async {
    final previous = state;
    state = next;
    try {
      final encoded = jsonEncode(next.map((e) => e.toJson()).toList());
      await _prefs.setString(AppConstants.prefSavedRollsKey, encoded);
    } catch (_) {
      state = previous;
      rethrow;
    }
  }
}

/// Global Riverpod provider holding saved Roll / Registration numbers.
final savedRollsProvider =
    NotifierProvider<SavedRollsNotifier, List<SavedRollEntry>>(
  SavedRollsNotifier.new,
);
