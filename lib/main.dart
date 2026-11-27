import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:calendar/services/calendar_sync_service.dart';
import 'package:calendar/ui/screens/kabyle_calendar_screen.dart';
import 'package:calendar/ui/widgets/event_form_sheet.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Hive.initFlutter();
  await Hive.openBox('events');

  runApp(const KabyleCalendarApp());
}

class KabyleCalendarApp extends StatelessWidget {
  const KabyleCalendarApp({super.key});

  @override
  Widget build(BuildContext context) {
    final syncService = CalendarSyncService();

    return MaterialApp(
      title: 'Awitay - Kabyle Calendar',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.amber.shade800),
        useMaterial3: true,
      ),
      home: Builder(
        builder: (context) => KabyleCalendarScreen(
          syncService: syncService,
          onAddEvent: (date) => EventFormSheet.show(
            context,
            syncService: syncService,
            date: date,
          ),
        ),
      ),
    );
  }
}