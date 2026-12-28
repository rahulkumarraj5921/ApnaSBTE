import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../models/timetable_model.dart';
import '../providers/timetable_provider.dart';

/// Weekly offline class timetable with live ongoing/next-up highlights & reminders.
class TimetableScreen extends ConsumerStatefulWidget {
  const TimetableScreen({
    super.key,
    this.showBackButton = true,
  });

  final bool showBackButton;

  @override
  ConsumerState<TimetableScreen> createState() => _TimetableScreenState();
}

class _TimetableScreenState extends ConsumerState<TimetableScreen>
    with SingleTickerProviderStateMixin {
  static const List<({int weekday, String label})> _days =
      <({int weekday, String label})>[
    (weekday: DateTime.monday, label: 'Mon'),
    (weekday: DateTime.tuesday, label: 'Tue'),
    (weekday: DateTime.wednesday, label: 'Wed'),
    (weekday: DateTime.thursday, label: 'Thu'),
    (weekday: DateTime.friday, label: 'Fri'),
    (weekday: DateTime.saturday, label: 'Sat'),
  ];

  late final TabController _tabController;
  Timer? _clockTimer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    final todayWeekday = _now.weekday;
    final initialIndex = (todayWeekday >= DateTime.monday &&
            todayWeekday <= DateTime.saturday)
        ? todayWeekday - 1
        : 0;
    _tabController = TabController(
      length: _days.length,
      vsync: this,
      initialIndex: initialIndex,
    );
    _clockTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) {
        setState(() => _now = DateTime.now());
      }
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _showSlotDialog({
    required int defaultDay,
    TimetableSlot? existing,
  }) async {
    final subjectController =
        TextEditingController(text: existing?.subjectName ?? '');
    final roomController = TextEditingController(text: existing?.room ?? '');
    final facultyController =
        TextEditingController(text: existing?.faculty ?? '');
    var dayOfWeek = existing?.dayOfWeek ?? defaultDay;
    var startMinutes = existing?.startMinutes ?? 570; // 9:30 AM
    var endMinutes = existing?.endMinutes ?? 630; // 10:30 AM
    var classType = existing?.type ?? ClassType.theory;
    var reminderEnabled = existing?.reminderEnabled ?? false;
    String? errorText;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          Future<void> pickTime({required bool isStart}) async {
            final initialMin = isStart ? startMinutes : endMinutes;
            final picked = await showTimePicker(
              context: context,
              initialTime: TimeOfDay(
                hour: initialMin ~/ 60,
                minute: initialMin % 60,
              ),
            );
            if (picked == null) return;
            final minutes = picked.hour * 60 + picked.minute;
            setDialogState(() {
              if (isStart) {
                startMinutes = minutes;
                if (endMinutes <= startMinutes) {
                  endMinutes = (startMinutes + 60).clamp(1, 1439);
                }
              } else {
                endMinutes = minutes;
              }
              errorText = null;
            });
          }

          return AlertDialog(
            title: Text(existing == null ? 'Add Class Slot' : 'Edit Class Slot'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: subjectController,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Subject Name',
                      hintText: 'e.g., Operating Systems',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Day',
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: 4,
                      ),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<int>(
                        value: dayOfWeek,
                        isExpanded: true,
                        items: [
                          for (final day in _days)
                            DropdownMenuItem<int>(
                              value: day.weekday,
                              child: Text(day.label),
                            ),
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            setDialogState(() => dayOfWeek = value);
                          }
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => pickTime(isStart: true),
                          icon: const Icon(Icons.access_time_rounded, size: 16),
                          label: Text(
                            TimetableSlot.formatMinutesOfDay(startMinutes),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 6),
                        child: Text('to'),
                      ),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => pickTime(isStart: false),
                          icon: const Icon(Icons.access_time_filled, size: 16),
                          label: Text(
                            TimetableSlot.formatMinutesOfDay(endMinutes),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextField(
                    controller: roomController,
                    decoration: const InputDecoration(
                      labelText: 'Room / Lab No.',
                      hintText: 'e.g., Lab 2 / Room 204',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextField(
                    controller: facultyController,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Faculty Name (Optional)',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Wrap(
                    spacing: AppSpacing.sm,
                    children: [
                      for (final type in ClassType.values)
                        ChoiceChip(
                          label: Text(type.label),
                          selected: classType == type,
                          onSelected: (_) =>
                              setDialogState(() => classType = type),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('10 min reminder'),
                    subtitle: const Text('Weekly offline notification'),
                    value: reminderEnabled,
                    onChanged: (value) =>
                        setDialogState(() => reminderEnabled = value),
                  ),
                  if (errorText != null)
                    Text(
                      errorText!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.error,
                          ),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () {
                  if (subjectController.text.trim().isEmpty) {
                    setDialogState(() => errorText = 'Enter a subject name.');
                    return;
                  }
                  if (endMinutes <= startMinutes) {
                    setDialogState(
                      () => errorText = 'End time must be after start time.',
                    );
                    return;
                  }
                  Navigator.of(dialogContext).pop(true);
                },
                child: Text(existing == null ? 'Add' : 'Save'),
              ),
            ],
          );
        },
      ),
    );

    final subjectName = subjectController.text.trim();
    final room = roomController.text.trim();
    final faculty = facultyController.text.trim();

    subjectController.dispose();
    roomController.dispose();
    facultyController.dispose();

    if (saved != true) return;

    final notifier = ref.read(timetableProvider.notifier);
    if (existing == null) {
      await notifier.addSlot(
        dayOfWeek: dayOfWeek,
        subjectName: subjectName,
        startMinutes: startMinutes,
        endMinutes: endMinutes,
        room: room,
        faculty: faculty,
        type: classType,
        reminderEnabled: reminderEnabled,
      );
    } else {
      await notifier.updateSlot(
        existing.copyWith(
          dayOfWeek: dayOfWeek,
          subjectName: subjectName,
          startMinutes: startMinutes,
          endMinutes: endMinutes,
          room: room,
          faculty: faculty,
          type: classType,
          reminderEnabled: reminderEnabled,
        ),
      );
    }
    if (mounted) {
      _tabController.animateTo(dayOfWeek - 1);
    }
  }

  Future<void> _confirmDelete(TimetableSlot slot) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Class Slot?'),
        content: Text(
          'Remove "${slot.subjectName}" (${slot.timeRangeLabel}) from your timetable?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(timetableProvider.notifier).deleteSlot(slot);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final allSlots = ref.watch(timetableProvider);
    final isSunday = _now.weekday == DateTime.sunday;
    final nowMinutes = _now.hour * 60 + _now.minute;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: widget.showBackButton,
        title: const Text('Class Time Table'),
        bottom: TabBar(
          controller: _tabController,
          labelColor: colorScheme.primary,
          unselectedLabelColor: colorScheme.onSurfaceVariant,
          indicatorColor: colorScheme.primary,
          indicatorWeight: 3,
          tabs: [
            for (final day in _days) Tab(text: day.label),
          ],
        ),
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              children: [
                if (isSunday)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.md,
                      AppSpacing.lg,
                      0,
                    ),
                    child: Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: colorScheme.secondaryContainer,
                        borderRadius:
                            BorderRadius.circular(AppSpacing.radiusLg),
                        border: Border.all(color: colorScheme.outlineVariant),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.self_improvement_rounded,
                            color: colorScheme.onSecondaryContainer,
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Sunday — Rest & Self-Study Day',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    color: colorScheme.onSecondaryContainer,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  'No regular classes today. Use this time for revision or PYQ practice.',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colorScheme.onSecondaryContainer,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      for (final day in _days)
                        _DayScheduleList(
                          dayLabel: day.label,
                          slots: allSlots
                              .where((slot) => slot.dayOfWeek == day.weekday)
                              .toList(growable: false),
                          nowWeekday: _now.weekday,
                          nowMinutes: nowMinutes,
                          onEdit: (slot) => _showSlotDialog(
                            defaultDay: day.weekday,
                            existing: slot,
                          ),
                          onDelete: _confirmDelete,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showSlotDialog(
          defaultDay: _days[_tabController.index].weekday,
        ),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Class'),
      ),
    );
  }
}

class _DayScheduleList extends StatelessWidget {
  const _DayScheduleList({
    required this.dayLabel,
    required this.slots,
    required this.nowWeekday,
    required this.nowMinutes,
    required this.onEdit,
    required this.onDelete,
  });

  final String dayLabel;
  final List<TimetableSlot> slots;
  final int nowWeekday;
  final int nowMinutes;
  final ValueChanged<TimetableSlot> onEdit;
  final ValueChanged<TimetableSlot> onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (slots.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Column(
                children: [
                  Icon(
                    Icons.event_available_rounded,
                    size: 40,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'No classes scheduled for $dayLabel',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Tap "Add Class" below to build your offline weekly timetable.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    String? nextUpcomingId;
    for (final slot in slots) {
      if (slot.isOngoingAt(nowWeekday: nowWeekday, nowMinutes: nowMinutes)) {
        nextUpcomingId = null;
        break;
      }
      if (slot.isUpcomingAt(nowWeekday: nowWeekday, nowMinutes: nowMinutes)) {
        nextUpcomingId = slot.id;
        break;
      }
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        96,
      ),
      itemCount: slots.length,
      itemBuilder: (context, index) {
        final slot = slots[index];
        final isOngoing =
            slot.isOngoingAt(nowWeekday: nowWeekday, nowMinutes: nowMinutes);
        final isNextUp = slot.id == nextUpcomingId;

        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: Card(
            shape: (isOngoing || isNextUp)
                ? RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                    side: BorderSide(
                      color: isOngoing
                          ? colorScheme.secondary
                          : colorScheme.primary,
                      width: 1.8,
                    ),
                  )
                : null,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.xs,
                          children: [
                            _SlotBadge(
                              label: slot.type.label,
                              backgroundColor: slot.type == ClassType.practical
                                  ? colorScheme.secondaryContainer
                                  : colorScheme.primaryContainer,
                              foregroundColor: slot.type == ClassType.practical
                                  ? colorScheme.onSecondaryContainer
                                  : colorScheme.onPrimaryContainer,
                            ),
                            if (isOngoing)
                              _SlotBadge(
                                icon: Icons.play_arrow_rounded,
                                label: 'Ongoing',
                                backgroundColor: colorScheme.secondary,
                                foregroundColor: colorScheme.onSecondary,
                              )
                            else if (isNextUp)
                              _SlotBadge(
                                icon: Icons.schedule_rounded,
                                label: 'Next Upcoming',
                                backgroundColor: colorScheme.primary,
                                foregroundColor: colorScheme.onPrimary,
                              ),
                            if (slot.reminderEnabled)
                              _SlotBadge(
                                icon: Icons.notifications_active_outlined,
                                label: '10m',
                                backgroundColor: colorScheme.surfaceContainer,
                                foregroundColor: colorScheme.onSurfaceVariant,
                              ),
                          ],
                        ),
                      ),
                      PopupMenuButton<String>(
                        tooltip: 'Class options',
                        onSelected: (value) {
                          if (value == 'edit') {
                            onEdit(slot);
                          } else if (value == 'delete') {
                            onDelete(slot);
                          }
                        },
                        itemBuilder: (_) => const <PopupMenuEntry<String>>[
                          PopupMenuItem<String>(
                            value: 'edit',
                            child: Row(
                              children: [
                                Icon(Icons.edit_outlined, size: 18),
                                SizedBox(width: 8),
                                Text('Edit'),
                              ],
                            ),
                          ),
                          PopupMenuItem<String>(
                            value: 'delete',
                            child: Row(
                              children: [
                                Icon(Icons.delete_outline_rounded, size: 18),
                                SizedBox(width: 8),
                                Text('Delete'),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    slot.subjectName,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: colorScheme.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(
                        Icons.access_time_rounded,
                        size: 16,
                        color: colorScheme.primary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        slot.timeRangeLabel,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                  if (slot.room.isNotEmpty || slot.faculty.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      <String>[
                        if (slot.room.isNotEmpty) 'Room: ${slot.room}',
                        if (slot.faculty.isNotEmpty) slot.faculty,
                      ].join(' · '),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SlotBadge extends StatelessWidget {
  const _SlotBadge({
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
    this.icon,
  });

  final String label;
  final Color backgroundColor;
  final Color foregroundColor;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: foregroundColor),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: foregroundColor,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
      ),
    );
  }
}
