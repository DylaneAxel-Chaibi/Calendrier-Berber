import 'package:flutter/material.dart';
import 'package:calendar/core/utils/kabyle_date.dart';
import 'package:calendar/services/calendar_sync_service.dart';

// Assumptions about existing classes:
//  - KabyleDate(int year, int month, int day), .monthName,
//    .fromGregorian(DateTime), .toGregorian() -> DateTime
//  - CalendarEvent({String? id, required String title, String? description,
//    required DateTime start, required DateTime end, bool allDay = false})
//    with matching public fields (allDay may be omitted if unsupported).
//  - CalendarSyncService.saveEvent(CalendarEvent) -> Future<void>
//    (a null/empty id means "create", otherwise "update").
//
// Wiring example for KabyleCalendarScreen.onAddEvent:
//   onAddEvent: (date) => EventFormSheet.show(
//     context,
//     syncService: syncService,
//     date: date,
//   ),

class EventFormSheet extends StatefulWidget {
  final CalendarSyncService syncService;
  final KabyleDate date;
  final CalendarEvent? event;

  const EventFormSheet({
    super.key,
    required this.syncService,
    required this.date,
    this.event,
  });

  /// Resolves to `true` if an event was saved.
  static Future<bool?> show(
    BuildContext context, {
    required CalendarSyncService syncService,
    required KabyleDate date,
    CalendarEvent? event,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => EventFormSheet(
        syncService: syncService,
        date: date,
        event: event,
      ),
    );
  }

  @override
  State<EventFormSheet> createState() => _EventFormSheetState();
}

class _EventFormSheetState extends State<EventFormSheet> {
  static const _gMonths = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleCtrl;
  late final TextEditingController _descCtrl;

  late KabyleDate _date;
  late bool _allDay;
  late TimeOfDay _start;
  late TimeOfDay _end;
  bool _saving = false;

  bool get _isEdit => widget.event != null;

  @override
  void initState() {
    super.initState();
    final e = widget.event;
    _titleCtrl = TextEditingController(text: e?.title ?? '');
    _descCtrl = TextEditingController(text: e?.description ?? '');

    if (e != null) {
      _date = KabyleDate.fromGregorian(e.start);
      _allDay = e.allDay;
      _start = TimeOfDay.fromDateTime(e.start);
      _end = TimeOfDay.fromDateTime(e.end);
    } else {
      _date = widget.date;
      _allDay = false;
      _start = const TimeOfDay(hour: 9, minute: 0);
      _end = const TimeOfDay(hour: 10, minute: 0);
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  // ---------- helpers ----------

  int _minutes(TimeOfDay t) => t.hour * 60 + t.minute;

  bool get _timeInvalid => !_allDay && _minutes(_end) <= _minutes(_start);

  String get _dateLabel {
    final k = KabyleDate(_date.year, _date.month, _date.day);
    final g = k.toGregorian();
    return '${_date.day} ${k.monthName} ${_date.year} '
        '(${g.day} ${_gMonths[g.month - 1]} ${g.year})';
  }

  Future<void> _pickTime({required bool isStart}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: isStart ? _start : _end,
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isStart) {
        final duration = _minutes(_end) - _minutes(_start);
        _start = picked;
        // Keep the existing duration when moving the start time forward.
        if (_minutes(_end) <= _minutes(_start)) {
          final newEnd = (_minutes(_start) + (duration > 0 ? duration : 60))
              .clamp(0, 23 * 60 + 59);
          _end = TimeOfDay(hour: newEnd ~/ 60, minute: newEnd % 60);
        }
      } else {
        _end = picked;
      }
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_timeInvalid) {
      setState(() {});
      return;
    }

    setState(() => _saving = true);

    final g = KabyleDate(_date.year, _date.month, _date.day).toGregorian();
    final DateTime start;
    final DateTime end;

    if (_allDay) {
      start = DateTime(g.year, g.month, g.day);
      end = DateTime(g.year, g.month, g.day).add(const Duration(days: 1));
    } else {
      start = DateTime(g.year, g.month, g.day, _start.hour, _start.minute);
      end = DateTime(g.year, g.month, g.day, _end.hour, _end.minute);
    }

    final desc = _descCtrl.text.trim();
    final event = CalendarEvent(
      id: widget.event?.id,
      title: _titleCtrl.text.trim(),
      description: desc.isEmpty ? null : desc,
      start: start,
      end: end,
      allDay: _allDay,
    );

    try {
      await widget.syncService.saveEvent(event);
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to save event')),
      );
    }
  }

  // ---------- build ----------

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_isEdit ? 'Edit event' : 'New event', style: tt.titleLarge),
              const SizedBox(height: 16),
              TextFormField(
                controller: _titleCtrl,
                autofocus: !_isEdit,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Title',
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Title is required' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descCtrl,
                minLines: 2,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Description',
                  alignLabelWithHint: true,
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: cs.secondaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(Icons.event, color: cs.onSecondaryContainer),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _dateLabel,
                        style: tt.titleSmall
                            ?.copyWith(color: cs.onSecondaryContainer),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('All day'),
                secondary: const Icon(Icons.wb_sunny_outlined),
                value: _allDay,
                onChanged: (v) => setState(() => _allDay = v),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeInOut,
                alignment: Alignment.topCenter,
                child: _allDay
                    ? const SizedBox(width: double.infinity)
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: _TimeField(
                                  label: 'Start',
                                  value: _start.format(context),
                                  onTap: () => _pickTime(isStart: true),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _TimeField(
                                  label: 'End',
                                  value: _end.format(context),
                                  hasError: _timeInvalid,
                                  onTap: () => _pickTime(isStart: false),
                                ),
                              ),
                            ],
                          ),
                          if (_timeInvalid)
                            Padding(
                              padding: const EdgeInsets.only(top: 6, left: 4),
                              child: Text(
                                'End time must be after start time',
                                style: tt.bodySmall?.copyWith(color: cs.error),
                              ),
                            ),
                        ],
                      ),
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed:
                        _saving ? null : () => Navigator.of(context).pop(false),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    child: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Save'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TimeField extends StatelessWidget {
  final String label;
  final String value;
  final bool hasError;
  final VoidCallback onTap;

  const _TimeField({
    required this.label,
    required this.value,
    required this.onTap,
    this.hasError = false,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(4),
      onTap: onTap,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          errorText: hasError ? '' : null,
          errorStyle: const TextStyle(height: 0, fontSize: 0),
          suffixIcon: Icon(
            Icons.access_time,
            color: hasError ? cs.error : null,
          ),
        ),
        child: Text(value),
      ),
    );
  }
}