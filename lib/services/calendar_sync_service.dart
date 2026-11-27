import 'package:hive_flutter/hive_flutter.dart';
import 'package:calendar/core/utils/kabyle_date.dart';

class CalendarEvent {
  final String id;
  final String title;
  final String? description;
  final DateTime start;
  final DateTime end;
  final bool allDay;

  CalendarEvent({
    String? id,
    required this.title,
    this.description,
    required this.start,
    required this.end,
    this.allDay = false,
  }) : id = (id == null || id.isEmpty)
            ? DateTime.now().microsecondsSinceEpoch.toString()
            : id;

  KabyleDate get kabyleStartDate => KabyleDate.fromGregorian(start);

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'description': description,
        'start': start.toIso8601String(),
        'end': end.toIso8601String(),
        'allDay': allDay,
      };

  factory CalendarEvent.fromMap(Map<dynamic, dynamic> map) => CalendarEvent(
        id: map['id'],
        title: map['title'],
        description: map['description'],
        start: DateTime.parse(map['start']),
        end: DateTime.parse(map['end']),
        allDay: map['allDay'] ?? false,
      );
}

class CalendarSyncService {
  final Box _box = Hive.box('events');

  Future<void> saveEvent(CalendarEvent event) async {
    await _box.put(event.id, event.toMap());
  }

  Future<void> deleteEvent(String id) async {
    await _box.delete(id);
  }

  List<CalendarEvent> getAllEvents() {
    return _box.values
        .map((e) => CalendarEvent.fromMap(Map<dynamic, dynamic>.from(e)))
        .toList();
  }

  Future<List<CalendarEvent>> getEventsForKabyleMonth(int year, int month) async {
    return getAllEvents().where((event) {
      final kDate = event.kabyleStartDate;
      return kDate.year == year && kDate.month == month;
    }).toList();
  }
}