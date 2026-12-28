import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../../core/constants/app_constants.dart';
import '../../../core/providers/app_preferences_provider.dart';
import '../models/timetable_model.dart';

/// Offline weekly class reminder helper backed by `flutter_local_notifications`.
class ClassReminderService {
  ClassReminderService();

  static const String _channelId = 'apna_sbte_class_reminders';
  static const String _channelName = 'Class Reminders';
  static const String _channelDescription =
      'Notifications 10 minutes before your scheduled diploma classes.';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<bool> _ensureInitialized() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    if (_initialized) return true;

    try {
      tz_data.initializeTimeZones();
      tz.setLocalLocation(tz.getLocation('Asia/Kolkata'));
    } catch (_) {
      tz.setLocalLocation(tz.UTC);
    }

    try {
      const settings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      );
      await _plugin.initialize(settings: settings);
      await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
      _initialized = true;
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> syncSlotReminder(TimetableSlot slot) async {
    if (!slot.reminderEnabled) {
      await cancelSlotReminder(slot.notificationId);
      return;
    }
    final ready = await _ensureInitialized();
    if (!ready) return;

    try {
      final scheduledDate = _nextWeeklyInstance(
        dayOfWeek: slot.dayOfWeek,
        minutesBeforeMidnight: (slot.startMinutes - 10).clamp(0, 1439),
      );
      final roomSuffix =
          slot.room.trim().isEmpty ? '' : ' · Room ${slot.room.trim()}';

      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription: _channelDescription,
          importance: Importance.high,
          priority: Priority.high,
        ),
      );

      await _plugin.zonedSchedule(
        id: slot.notificationId,
        title: 'Class in 10 mins: ${slot.subjectName}',
        body: '${slot.timeRangeLabel}$roomSuffix',
        scheduledDate: scheduledDate,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
      );
    } catch (_) {
      // Fail gracefully if device/OS blocks scheduling permissions.
    }
  }

  Future<void> cancelSlotReminder(int notificationId) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _plugin.cancel(id: notificationId);
    } catch (_) {
      // Ignore cancellation failures when plugin is uninitialized.
    }
  }

  tz.TZDateTime _nextWeeklyInstance({
    required int dayOfWeek,
    required int minutesBeforeMidnight,
  }) {
    final now = tz.TZDateTime.now(tz.local);
    final hour = minutesBeforeMidnight ~/ 60;
    final minute = minutesBeforeMidnight % 60;
    var scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );

    final daysDelta = (dayOfWeek - scheduled.weekday + 7) % 7;
    scheduled = scheduled.add(Duration(days: daysDelta));
    if (!scheduled.isAfter(now)) {
      scheduled = scheduled.add(const Duration(days: 7));
    }
    return scheduled;
  }
}

/// Shared reminder service provider.
final classReminderServiceProvider = Provider<ClassReminderService>((ref) {
  return ClassReminderService();
});

/// Manages chronological offline timetable slots and optional 10-min reminders.
class TimetableNotifier extends Notifier<List<TimetableSlot>> {
  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);
  ClassReminderService get _reminders => ref.read(classReminderServiceProvider);

  @override
  List<TimetableSlot> build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final raw = prefs.getString(AppConstants.prefTimetableKey);
    if (raw == null || raw.trim().isEmpty) {
      return const <TimetableSlot>[];
    }

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List<dynamic>) return const <TimetableSlot>[];
      final slots = decoded
          .whereType<Map<String, dynamic>>()
          .map(TimetableSlot.fromJson)
          .where((slot) => slot.id.isNotEmpty && slot.subjectName.isNotEmpty)
          .toList();
      return _sorted(slots);
    } catch (_) {
      return const <TimetableSlot>[];
    }
  }

  Future<void> addSlot({
    required int dayOfWeek,
    required String subjectName,
    required int startMinutes,
    required int endMinutes,
    String room = '',
    String faculty = '',
    ClassType type = ClassType.theory,
    bool reminderEnabled = false,
  }) async {
    final slot = TimetableSlot(
      id: 'tt_${DateTime.now().microsecondsSinceEpoch}',
      dayOfWeek: dayOfWeek.clamp(DateTime.monday, DateTime.saturday),
      subjectName: subjectName.trim(),
      startMinutes: startMinutes,
      endMinutes: endMinutes,
      room: room.trim(),
      faculty: faculty.trim(),
      type: type,
      reminderEnabled: reminderEnabled,
    );
    await _save(_sorted(<TimetableSlot>[...state, slot]));
    await _reminders.syncSlotReminder(slot);
  }

  Future<void> updateSlot(TimetableSlot updatedSlot) async {
    final sanitized = updatedSlot.copyWith(
      subjectName: updatedSlot.subjectName.trim(),
      room: updatedSlot.room.trim(),
      faculty: updatedSlot.faculty.trim(),
    );
    final next = state
        .map((slot) => slot.id == sanitized.id ? sanitized : slot)
        .toList();
    await _save(_sorted(next));
    await _reminders.syncSlotReminder(sanitized);
  }

  Future<void> deleteSlot(TimetableSlot slot) async {
    final next = state.where((item) => item.id != slot.id).toList();
    await _save(_sorted(next));
    await _reminders.cancelSlotReminder(slot.notificationId);
  }

  List<TimetableSlot> _sorted(List<TimetableSlot> slots) {
    final copy = List<TimetableSlot>.from(slots);
    copy.sort((a, b) {
      final dayCmp = a.dayOfWeek.compareTo(b.dayOfWeek);
      if (dayCmp != 0) return dayCmp;
      final startCmp = a.startMinutes.compareTo(b.startMinutes);
      if (startCmp != 0) return startCmp;
      return a.endMinutes.compareTo(b.endMinutes);
    });
    return List<TimetableSlot>.unmodifiable(copy);
  }

  Future<void> _save(List<TimetableSlot> next) async {
    final previous = state;
    state = next;
    try {
      final encoded = jsonEncode(next.map((slot) => slot.toJson()).toList());
      await _prefs.setString(AppConstants.prefTimetableKey, encoded);
    } catch (_) {
      state = previous;
      rethrow;
    }
  }
}

/// Global Riverpod provider holding all sorted timetable slots.
final timetableProvider =
    NotifierProvider<TimetableNotifier, List<TimetableSlot>>(
  TimetableNotifier.new,
);
