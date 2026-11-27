import 'package:flutter/material.dart';
import 'package:calendar/core/utils/kabyle_date.dart';
import 'package:calendar/services/calendar_sync_service.dart';
import 'package:calendar/ui/widgets/event_form_sheet.dart';

// Assumptions about existing classes:
//  - KabyleDate(int year, int month, int day) positional constructor
//  - KabyleDate.fromGregorian(DateTime) -> KabyleDate, .toGregorian() -> DateTime
//  - KabyleDate.daysInMonth() is an instance method
//  - CalendarEvent exposes `String title` and `DateTime start`
//    (optional: `DateTime? end`, `String? description`)

class KabyleCalendarScreen extends StatefulWidget {
  final CalendarSyncService syncService;

  /// Called when the FAB is pressed. Should present your add-event UI and
  /// persist the event; the screen reloads the month afterwards.
  final Future<void> Function(KabyleDate date)? onAddEvent;

  const KabyleCalendarScreen({
    super.key,
    required this.syncService,
    this.onAddEvent,
  });

  @override
  State<KabyleCalendarScreen> createState() => _KabyleCalendarScreenState();
}

class _KabyleCalendarScreenState extends State<KabyleCalendarScreen> {
  // Week starts on Saturday.
  static const _weekdayShort = ['Sed', 'Acer', 'Arim', 'Aram', 'Ahad', 'Amhad', 'Sem'];
  static const _weekdayFull = [
    'Sed', 'Acer', 'Aram', 'Arim', 'Ahad', 'Amhad', 'Sem'
  ];
  static const _gMonths = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];

  late KabyleDate _today;
  late int _year;
  late int _month;
  late KabyleDate _selected;

  Map<int, List<CalendarEvent>> _events = {};
  bool _loading = false;
  int _loadToken = 0;

  bool _showGregorian = true;

  @override
  void initState() {
    super.initState();
    _today = KabyleDate.fromGregorian(DateTime.now());
    _year = _today.year;
    _month = _today.month;
    _selected = _today;
    _load();
  }

  Future<void> _load() async {
    final token = ++_loadToken;
    setState(() => _loading = true);
    try {
      final list =
          await widget.syncService.getEventsForKabyleMonth(_year, _month);
      if (!mounted || token != _loadToken) return;
      final grouped = <int, List<CalendarEvent>>{};
      for (final e in list) {
        final d = KabyleDate.fromGregorian(e.start);
        if (d.year == _year && d.month == _month) {
          grouped.putIfAbsent(d.day, () => []).add(e);
        }
      }
      for (final l in grouped.values) {
        l.sort((a, b) => a.start.compareTo(b.start));
      }
      setState(() {
        _events = grouped;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || token != _loadToken) return;
      setState(() {
        _events = {};
        _loading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to load events')),
      );
    }
  }

  void _shiftMonth(int delta) {
    var m = _month + delta;
    var y = _year;
    while (m > 12) {
      m -= 12;
      y++;
    }
    while (m < 1) {
      m += 12;
      y--;
    }
    setState(() {
      _year = y;
      _month = m;
      _selected = (y == _today.year && m == _today.month)
          ? _today
          : KabyleDate(y, m, 1);
      _events = {};
    });
    _load();
  }

  void _goToday() {
    final changed = _year != _today.year || _month != _today.month;
    setState(() {
      _year = _today.year;
      _month = _today.month;
      _selected = _today;
      if (changed) _events = {};
    });
    if (changed) _load();
  }

  Future<void> _addEvent() async {
    final cb = widget.onAddEvent;
    if (cb == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No add-event handler provided')),
      );
      return;
    }
    await cb(_selected);
    if (mounted) _load();
  }

  // Saturday = 0 ... Friday = 6
  int _satIndex(DateTime d) => (d.weekday + 1) % 7;

  String _gregRange() {
    final first = KabyleDate(_year, _month, 1).toGregorian();
    final last =
        KabyleDate(_year, _month, KabyleDate(_year, _month, 1).daysInMonth())
            .toGregorian();
    final fy = first.year != last.year ? ' ${first.year}' : '';
    return '${first.day} ${_gMonths[first.month - 1]}$fy – '
        '${last.day} ${_gMonths[last.month - 1]} ${last.year}';
  }

  String _two(int n) => n.toString().padLeft(2, '0');

  bool _isToday(int day) =>
      _year == _today.year && _month == _today.month && day == _today.day;

  bool _isSelected(int day) =>
      _year == _selected.year && _month == _selected.month && day == _selected.day;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final monthName = KabyleDate(_year, _month, 1).monthName;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$monthName $_year', style: tt.titleLarge),
            Text(
              _gregRange(),
              style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: _showGregorian
                ? 'Hide Gregorian dates'
                : 'Show Gregorian dates',
            isSelected: _showGregorian,
            icon: const Icon(Icons.calendar_month_outlined),
            selectedIcon: const Icon(Icons.calendar_month),
            onPressed: () => setState(() => _showGregorian = !_showGregorian),
          ),
          IconButton(
            tooltip: 'Previous month',
            icon: const Icon(Icons.chevron_left),
            onPressed: () => _shiftMonth(-1),
          ),
          IconButton(
            tooltip: 'Next month',
            icon: const Icon(Icons.chevron_right),
            onPressed: () => _shiftMonth(1),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: OutlinedButton.icon(
              onPressed: _goToday,
              icon: const Icon(Icons.today, size: 18),
              label: const Text('Assa'),
            ),
          ),
        ],
        bottom: _loading
            ? const PreferredSize(
                preferredSize: Size.fromHeight(2),
                child: LinearProgressIndicator(minHeight: 2),
              )
            : null,
      ),
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragEnd: (d) {
          final v = d.primaryVelocity ?? 0;
          if (v < -300) _shiftMonth(1);
          if (v > 300) _shiftMonth(-1);
        },
        child: Column(
          children: [
            _buildWeekdayHeader(cs, tt),
            Expanded(flex: 5, child: _buildGrid(cs, tt)),
            const Divider(height: 1),
            _buildSelectedHeader(cs, tt),
            Expanded(flex: 4, child: _buildEventList(cs, tt)),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _addEvent,
        tooltip: 'Add event',
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildWeekdayHeader(ColorScheme cs, TextTheme tt) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Row(
        children: [
          for (final w in _weekdayShort)
            Expanded(
              child: Center(
                child: Text(
                  w,
                  style: tt.labelMedium?.copyWith(color: cs.onSurfaceVariant),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildGrid(ColorScheme cs, TextTheme tt) {
    final daysInMonth = KabyleDate(_year, _month, 1).daysInMonth();
    final offset = _satIndex(KabyleDate(_year, _month, 1).toGregorian());
    final rows = ((offset + daysInMonth) / 7).ceil();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Column(
        children: [
          for (var r = 0; r < rows; r++)
            Expanded(
              child: Row(
                children: [
                  for (var c = 0; c < 7; c++)
                    Expanded(
                      child: _buildCell(
                        r * 7 + c - offset + 1,
                        daysInMonth,
                        cs,
                        tt,
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCell(int day, int daysInMonth, ColorScheme cs, TextTheme tt) {
    if (day < 1 || day > daysInMonth) return const SizedBox.shrink();

    final today = _isToday(day);
    final selected = _isSelected(day);
    final count = _events[day]?.length ?? 0;

    final numberBg = today ? cs.primary : Colors.transparent;
    final numberFg = today ? cs.onPrimary : cs.onSurface;

    String? gLabel;
    if (_showGregorian) {
      final g = KabyleDate(_year, _month, day).toGregorian();
      gLabel = g.day == 1 ? '1 ${_gMonths[g.month - 1]}' : '${g.day}';
    }

    return Padding(
      padding: const EdgeInsets.all(2),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => setState(() => _selected = KabyleDate(_year, _month, day)),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: selected ? cs.secondaryContainer : null,
            border: selected && !today
                ? Border.all(color: cs.primary, width: 1.5)
                : null,
          ),
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Container(
                      width: 30,
                      height: 30,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: numberBg,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '$day',
                        style: tt.bodyMedium?.copyWith(
                          color: numberFg,
                          fontWeight: today ? FontWeight.bold : FontWeight.normal,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(
                height: 6,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < count.clamp(0, 3); i++)
                      Container(
                        width: 5,
                        height: 5,
                        margin: const EdgeInsets.symmetric(horizontal: 1.5),
                        decoration: BoxDecoration(
                          color: cs.tertiary,
                          shape: BoxShape.circle,
                        ),
                      ),
                  ],
                ),
              ),
              if (gLabel != null)
                Align(
                  alignment: Alignment.bottomRight,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 4, top: 1),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        gLabel,
                        maxLines: 1,
                        style: tt.labelSmall?.copyWith(
                          color: selected
                              ? cs.onSecondaryContainer
                              : cs.onSurfaceVariant,
                          fontSize: 9,
                          height: 1.1,
                        ),
                      ),
                    ),
                  ),
                )
              else
                const SizedBox(height: 2),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSelectedHeader(ColorScheme cs, TextTheme tt) {
    final g = _selected.toGregorian();
    final wd = _weekdayFull[_satIndex(g)];
    final kabyle = KabyleDate(_selected.year, _selected.month, _selected.day);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$wd, ${_selected.day} ${kabyle.monthName} ${_selected.year}',
                  style: tt.titleMedium,
                ),
                Text(
                  '${g.day} ${_gMonths[g.month - 1]} ${g.year}',
                  style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
          if (_isSelected(_today.day) && _year == _today.year && _month == _today.month)
            Chip(
              label: const Text('Assa'),
              visualDensity: VisualDensity.compact,
              backgroundColor: cs.primaryContainer,
              side: BorderSide.none,
            ),
        ],
      ),
    );
  }

    Widget _buildEventList(ColorScheme cs, TextTheme tt) {
    final events = _events[_selected.day] ?? const <CalendarEvent>[];

    if (events.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.event_available, size: 36, color: cs.outline),
            const SizedBox(height: 8),
            Text(
              'No events',
              style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 88),
      itemCount: events.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, i) {
        final e = events[i];
        final t = e.start;

        return Dismissible(
          key: ValueKey('event_${e.id ?? '${e.start.microsecondsSinceEpoch}_${e.title}'}'),
          direction: DismissDirection.endToStart,
          background: Container(
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 24),
            decoration: BoxDecoration(
              color: Colors.red,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.delete, color: Colors.white),
          ),
          confirmDismiss: (_) async {
            if (e.id == null || e.id!.isEmpty) return false;
            try {
              await widget.syncService.deleteEvent(e.id!);
              return true;
            } catch (_) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Failed to delete event')),
                );
              }
              return false;
            }
          },
          onDismissed: (_) {
            // Remove locally right away so the dismissed widget leaves the tree,
            // then refresh from the service.
            setState(() {
              _events[_selected.day]?.remove(e);
            });
            _load();
          },
          child: Card(
            margin: EdgeInsets.zero,
            elevation: 0,
            color: cs.surfaceContainerHighest,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: IntrinsicHeight(
              child: Row(
                children: [
                  Container(width: 5, color: cs.tertiary),
                  Expanded(
                    child: ListTile(
                      title: Text(
                        e.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text('${_two(t.hour)}:${_two(t.minute)}'),
                      onTap: () async {
                        final saved = await EventFormSheet.show(
                          context,
                          syncService: widget.syncService,
                          date: _selected,
                          event: e,
                        );
                        if (saved == true && mounted) _load();
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}