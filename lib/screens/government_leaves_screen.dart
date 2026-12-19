import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import '../models/government_holiday.dart';
import '../services/government_holiday_service.dart';
import '../services/reminder_notification_service.dart';

class GovernmentLeavesScreen extends StatefulWidget {
  final String uid;

  const GovernmentLeavesScreen({super.key, required this.uid});

  @override
  State<GovernmentLeavesScreen> createState() => _GovernmentLeavesScreenState();
}

class _GovernmentLeavesScreenState extends State<GovernmentLeavesScreen> {
  static const _teal = Color(0xFF008080);
  static const _ink = Color(0xFF0F172A);
  static const _muted = Color(0xFF64748B);

  late final GovernmentHolidayService _service;
  late final Future<void> _seedFuture;
  late final StreamSubscription<List<GovernmentHoliday>> _holidaySubscription;
  late final StreamSubscription<List<Map<String, dynamic>>>
  _historySubscription;
  final Map<String, int> _knownUpdateTimes = {};
  final Set<String> _knownHistoryIds = {};
  bool _historyInitialized = false;
  int _selectedYear = DateTime.now().year < 2027 ? 2027 : DateTime.now().year;
  int _selectedMonth = DateTime.now().month;
  DateTime _selectedDay = DateTime.now();
  String _categoryFilter = 'All';
  bool _calendarView = false;

  @override
  void initState() {
    super.initState();
    _service = GovernmentHolidayService();
    _seedFuture = _service.ensureSeeded();
    _selectedDay = DateTime(_selectedYear, _selectedMonth, 1);
    _holidaySubscription = _service.holidaysStream.listen((holidays) async {
      for (final holiday in holidays) {
        if (_knownUpdateTimes[holiday.id] == holiday.updatedAt) continue;
        _knownUpdateTimes[holiday.id] = holiday.updatedAt;
        await ReminderNotificationService.instance.scheduleGovernmentHoliday(
          holiday,
        );
      }
    });
    _historySubscription = _service.allHistoryStream.listen((entries) {
      if (!_historyInitialized) {
        _knownHistoryIds.addAll(entries.map((entry) => entry['id'].toString()));
        _historyInitialized = true;
        return;
      }
      for (final entry in entries) {
        final id = entry['id']?.toString() ?? '';
        if (id.isEmpty || !_knownHistoryIds.add(id)) continue;
        if (entry['changedBy']?.toString() == widget.uid) continue;
        final value =
            entry['newValue'] is Map
                ? Map<String, dynamic>.from(entry['newValue'] as Map)
                : <String, dynamic>{};
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Holiday calendar updated: ${value['title'] ?? 'Government holiday'}',
              ),
            ),
          );
        }
      }
    });
  }

  @override
  void dispose() {
    _holidaySubscription.cancel();
    _historySubscription.cancel();
    super.dispose();
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text('Delhi Government Leaves'),
        actions: [
          IconButton(
            tooltip: 'Holiday update history',
            onPressed: _showAllHistory,
            icon: const Icon(Icons.history_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showHolidayEditor(),
        backgroundColor: _teal,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Holiday'),
      ),
      body: FutureBuilder<void>(
        future: _seedFuture,
        builder: (context, seedSnapshot) {
          if (seedSnapshot.hasError) {
            return _messageState(
              'Could not load holiday calendar',
              'Check your internet connection and Firebase access.',
            );
          }
          if (seedSnapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: _teal));
          }
          return StreamBuilder<List<GovernmentHoliday>>(
            stream: _service.holidaysStream,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return _messageState(
                  'Unable to load holidays',
                  'Check the shared holiday database permissions.',
                );
              }
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: CircularProgressIndicator(color: _teal),
                );
              }

              final allHolidays = snapshot.data ?? [];
              final yearHolidays =
                  allHolidays
                      .where((holiday) => holiday.date.year == _selectedYear)
                      .toList()
                    ..sort((a, b) => a.date.compareTo(b.date));
              final visible =
                  yearHolidays.where((holiday) {
                    if (_categoryFilter == 'Cancelled') {
                      return holiday.isCancelled;
                    }
                    if (_categoryFilter == 'All') return true;
                    return !holiday.isCancelled &&
                        holiday.category == _categoryFilter;
                  }).toList();
              final now = DateTime.now();
              final upcoming =
                  yearHolidays
                      .where(
                        (holiday) =>
                            !holiday.isCancelled &&
                            !DateUtils.dateOnly(
                              holiday.date,
                            ).isBefore(DateUtils.dateOnly(now)),
                      )
                      .length;
              final gazetted =
                  yearHolidays
                      .where(
                        (holiday) =>
                            holiday.category == 'Gazetted' &&
                            !holiday.isCancelled,
                      )
                      .length;
              final restricted =
                  yearHolidays
                      .where(
                        (holiday) =>
                            holiday.category == 'Restricted' &&
                            !holiday.isCancelled,
                      )
                      .length;

              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1440),
                  child: Column(
                    children: [
                  _buildYearSelector(),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: _summaryCard(
                            'Upcoming',
                            upcoming.toString(),
                            Icons.event_available_outlined,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _summaryCard(
                            'Gazetted',
                            gazetted.toString(),
                            Icons.event_busy_outlined,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _summaryCard(
                            'Restricted',
                            restricted.toString(),
                            Icons.event_note_outlined,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _buildFilters(),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${visible.length} holidays in $_selectedYear',
                            style: const TextStyle(
                              color: _muted,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        SegmentedButton<bool>(
                          segments: const [
                            ButtonSegment(
                              value: true,
                              icon: Icon(Icons.calendar_month_rounded),
                              label: Text('Calendar'),
                            ),
                            ButtonSegment(
                              value: false,
                              icon: Icon(Icons.view_list_rounded),
                              label: Text('List'),
                            ),
                          ],
                          selected: {_calendarView},
                          showSelectedIcon: false,
                          onSelectionChanged: (values) {
                            setState(() => _calendarView = values.first);
                          },
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child:
                        _calendarView
                            ? _buildCalendarView(visible)
                            : _buildHolidayList(visible),
                  ),
                  const SizedBox(height: 76),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildYearSelector() {
    final years = List<int>.generate(21, (index) => 2020 + index);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      child: Row(
        children: [
          const Expanded(
            child: Text(
              'Holiday calendar',
              style: TextStyle(
                color: _ink,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ),
          DropdownButton<int>(
            value: _selectedYear,
            underline: const SizedBox.shrink(),
            borderRadius: BorderRadius.circular(12),
            items:
                years
                    .map(
                      (year) => DropdownMenuItem(
                        value: year,
                        child: Text(year.toString()),
                      ),
                    )
                    .toList(),
            onChanged: (year) {
              if (year == null) return;
              setState(() {
                _selectedYear = year;
                _selectedDay = DateTime(year, _selectedMonth, 1);
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _summaryCard(String label, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: _teal, size: 18),
          const SizedBox(height: 7),
          Text(
            value,
            style: const TextStyle(
              color: _ink,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: _muted, fontSize: 10),
          ),
        ],
      ),
    );
  }

  Widget _buildFilters() {
    const filters = ['All', 'Gazetted', 'Restricted', 'Cancelled'];
    return SizedBox(
      height: 48,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        scrollDirection: Axis.horizontal,
        itemCount: filters.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final value = filters[index];
          return ChoiceChip(
            label: Text(value),
            selected: _categoryFilter == value,
            onSelected: (_) => setState(() => _categoryFilter = value),
            selectedColor: const Color(0xFFCCFBF1),
            labelStyle: TextStyle(
              color: _categoryFilter == value ? _teal : _muted,
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
            side: BorderSide(
              color:
                  _categoryFilter == value
                      ? const Color(0xFF99F6E4)
                      : const Color(0xFFE2E8F0),
            ),
          );
        },
      ),
    );
  }

  Widget _buildCalendarView(List<GovernmentHoliday> holidays) {
    final firstWeekday = DateTime(_selectedYear, _selectedMonth, 1).weekday;
    final daysInMonth = DateUtils.getDaysInMonth(_selectedYear, _selectedMonth);
    final cells = firstWeekday - 1 + daysInMonth;
    final selectedHolidays =
        holidays
            .where((holiday) => DateUtils.isSameDay(holiday.date, _selectedDay))
            .toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Row(
            children: [
              IconButton(
                onPressed: () {
                  setState(() {
                    _selectedMonth--;
                    if (_selectedMonth < 1) {
                      _selectedMonth = 12;
                      _selectedYear--;
                    }
                    _selectedDay = DateTime(_selectedYear, _selectedMonth, 1);
                  });
                },
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Expanded(
                child: Text(
                  DateFormat(
                    'MMMM yyyy',
                  ).format(DateTime(_selectedYear, _selectedMonth)),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: _ink,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
              ),
              IconButton(
                onPressed: () {
                  setState(() {
                    _selectedMonth++;
                    if (_selectedMonth > 12) {
                      _selectedMonth = 1;
                      _selectedYear++;
                    }
                    _selectedDay = DateTime(_selectedYear, _selectedMonth, 1);
                  });
                },
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            final calendarWidth =
                constraints.maxWidth < 600 ? constraints.maxWidth : 980.0;
            final cellAspectRatio =
                constraints.maxWidth < 600 ? 1.05 : 1.8;

            return Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: calendarWidth),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          for (final day in [
                            'Mon',
                            'Tue',
                            'Wed',
                            'Thu',
                            'Fri',
                            'Sat',
                            'Sun',
                          ])
                            Expanded(
                              child: Center(
                                child: Text(
                                  day,
                                  style: const TextStyle(
                                    color: _muted,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: cells,
                        gridDelegate:
                            SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 7,
                              mainAxisSpacing: 6,
                              crossAxisSpacing: 6,
                              childAspectRatio: cellAspectRatio,
                            ),
                        itemBuilder: (context, index) {
                          final day = index - firstWeekday + 2;
                          if (day < 1 || day > daysInMonth) {
                            return const SizedBox.shrink();
                          }
                          final date = DateTime(
                            _selectedYear,
                            _selectedMonth,
                            day,
                          );
                          final dayHolidays =
                              holidays
                                  .where(
                                    (holiday) =>
                                        DateUtils.isSameDay(
                                          holiday.date,
                                          date,
                                        ),
                                  )
                                  .toList();
                          final selected = DateUtils.isSameDay(
                            date,
                            _selectedDay,
                          );

                          return InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () => setState(() => _selectedDay = date),
                            child: Container(
                              decoration: BoxDecoration(
                                color:
                                    selected
                                        ? const Color(0xFFCCFBF1)
                                        : Colors.transparent,
                                borderRadius: BorderRadius.circular(10),
                                border:
                                    selected
                                        ? Border.all(color: _teal)
                                        : null,
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    day.toString(),
                                    style: TextStyle(
                                      color:
                                          selected
                                              ? _teal
                                              : const Color(0xFF334155),
                                      fontWeight:
                                          selected
                                              ? FontWeight.bold
                                              : FontWeight.w500,
                                      fontSize: 12,
                                    ),
                                  ),
                                  if (dayHolidays.isNotEmpty)
                                    Container(
                                      width: 5,
                                      height: 5,
                                      margin: const EdgeInsets.only(top: 3),
                                      decoration: BoxDecoration(
                                        color:
                                            dayHolidays.any(
                                                  (holiday) =>
                                                      holiday.isCancelled,
                                                )
                                                ? const Color(0xFFDC2626)
                                                : _teal,
                                        shape: BoxShape.circle,
                                      ),
                                    )
                                  else
                                    const SizedBox(height: 8),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
        const Divider(height: 18, color: Color(0xFFE2E8F0)),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  DateFormat('EEEE, dd MMMM yyyy').format(_selectedDay),
                  style: const TextStyle(
                    color: _ink,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
              Text(
                '${selectedHolidays.length} events',
                style: const TextStyle(color: _muted, fontSize: 11),
              ),
            ],
          ),
        ),
        SizedBox(
          height: selectedHolidays.isEmpty ? 132 : 190,
          child:
              selectedHolidays.isEmpty
                  ? _messageState(
                    'No government holiday',
                    'Select another date or add an officially notified holiday.',
                  )
                  : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    children: selectedHolidays.map(_holidayCard).toList(),
                  ),
        ),
      ],
    );
  }

  Widget _buildHolidayList(List<GovernmentHoliday> holidays) {
    if (holidays.isEmpty) {
      return _messageState(
        'No holidays for this selection',
        'Choose another category or add an officially notified holiday.',
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: holidays.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) => _holidayCard(holidays[index]),
    );
  }

  Widget _holidayCard(GovernmentHoliday holiday) {
    final categoryColor =
        holiday.category == 'Gazetted' ? _teal : const Color(0xFF7C3AED);
    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        onTap: () => _showHolidayEditor(holiday: holiday),
        contentPadding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
        leading: Container(
          width: 48,
          decoration: BoxDecoration(
            color: const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                DateFormat('dd').format(holiday.date),
                style: const TextStyle(
                  color: _ink,
                  fontWeight: FontWeight.bold,
                  fontSize: 17,
                ),
              ),
              Text(
                DateFormat('MMM').format(holiday.date),
                style: const TextStyle(color: _muted, fontSize: 10),
              ),
            ],
          ),
        ),
        title: Text(
          holiday.title,
          style: TextStyle(
            color: holiday.isCancelled ? _muted : _ink,
            fontWeight: FontWeight.bold,
            fontSize: 13,
            decoration: holiday.isCancelled ? TextDecoration.lineThrough : null,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                DateFormat('EEEE').format(holiday.date),
                style: const TextStyle(color: _muted, fontSize: 11),
              ),
              _tag(
                holiday.category,
                holiday.isCancelled ? _muted : categoryColor,
              ),
              if (holiday.isCancelled)
                _tag('Cancelled', const Color(0xFFDC2626)),
              if (holiday.notificationReference.isNotEmpty)
                Text(
                  'Order: ${holiday.notificationReference}',
                  style: const TextStyle(color: _muted, fontSize: 10),
                ),
            ],
          ),
        ),
        trailing: PopupMenuButton<String>(
          onSelected: (value) {
            if (value == 'edit') {
              _showHolidayEditor(holiday: holiday);
            } else if (value == 'history') {
              _showHolidayHistory(holiday);
            } else {
              _confirmStatusChange(holiday, cancel: value == 'cancel');
            }
          },
          itemBuilder:
              (context) => [
                const PopupMenuItem(value: 'edit', child: Text('Edit holiday')),
                PopupMenuItem(
                  value: holiday.isCancelled ? 'restore' : 'cancel',
                  child: Text(
                    holiday.isCancelled ? 'Restore holiday' : 'Mark cancelled',
                  ),
                ),
                const PopupMenuItem(
                  value: 'history',
                  child: Text('View change history'),
                ),
              ],
        ),
      ),
    );
  }

  Widget _tag(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 9,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _messageState(String title, String subtitle) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.event_busy_outlined,
              size: 42,
              color: Color(0xFFCBD5E1),
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: const TextStyle(color: _ink, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 5),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(color: _muted, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showHolidayEditor({GovernmentHoliday? holiday}) async {
    final titleController = TextEditingController(text: holiday?.title ?? '');
    final referenceController = TextEditingController(
      text:
          holiday?.notificationReference ??
          GovernmentHolidayService.officialNotificationReference,
    );
    var date = holiday?.date ?? DateTime(_selectedYear, _selectedMonth, 1);
    var category = holiday?.category ?? 'Gazetted';

    final saved = await showDialog<bool>(
      context: context,
      builder:
          (dialogContext) => StatefulBuilder(
            builder:
                (context, setDialogState) => AlertDialog(
                  title: Text(
                    holiday == null
                        ? 'Add Government Holiday'
                        : 'Edit Government Holiday',
                  ),
                  content: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextField(
                          controller: titleController,
                          autofocus: true,
                          decoration: const InputDecoration(
                            labelText: 'Official holiday name',
                          ),
                        ),
                        const SizedBox(height: 12),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Holiday date'),
                          subtitle: Text(
                            DateFormat('EEEE, dd MMMM yyyy').format(date),
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.calendar_month_rounded),
                            onPressed: () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: date,
                                firstDate: DateTime(2020),
                                lastDate: DateTime(2040),
                              );
                              if (picked != null) {
                                setDialogState(() {
                                  date = DateTime(
                                    picked.year,
                                    picked.month,
                                    picked.day,
                                  );
                                });
                              }
                            },
                          ),
                        ),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<String>(
                          initialValue: category,
                          decoration: const InputDecoration(
                            labelText: 'Government holiday category',
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 'Gazetted',
                              child: Text('Gazetted'),
                            ),
                            DropdownMenuItem(
                              value: 'Restricted',
                              child: Text('Restricted'),
                            ),
                          ],
                          onChanged: (value) {
                            if (value != null) {
                              setDialogState(() => category = value);
                            }
                          },
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: referenceController,
                          decoration: const InputDecoration(
                            labelText:
                                'Government order / notification reference',
                            hintText: 'Enter circular or order number',
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Only officially notified Delhi Government holidays should be added.',
                          style: TextStyle(color: _muted, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext, false),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed: () {
                        if (titleController.text.trim().isEmpty) {
                          return;
                        }
                        Navigator.pop(dialogContext, true);
                      },
                      child: const Text('Save'),
                    ),
                  ],
                ),
          ),
    );

    if (saved == true) {
      try {
        final now = DateTime.now().millisecondsSinceEpoch;
        final value = GovernmentHoliday(
          id: holiday?.id ?? '',
          title: titleController.text.trim(),
          date: date,
          category: category,
          status: holiday?.status ?? 'active',
          notificationReference: referenceController.text.trim(),
          sourceUrl:
              holiday?.sourceUrl ?? GovernmentHolidayService.officialSourceUrl,
          createdBy: holiday?.createdBy ?? widget.uid,
          updatedBy: widget.uid,
          createdAt: holiday?.createdAt ?? now,
          updatedAt: now,
        );
        final result = await _service.saveHoliday(
          holiday: value,
          uid: widget.uid,
        );
        await ReminderNotificationService.instance.scheduleGovernmentHoliday(
          result,
        );
        if (mounted) {
          setState(() {
            _selectedYear = date.year;
            _selectedMonth = date.month;
            _selectedDay = date;
          });
        }
        _showMessage(
          holiday == null ? 'Government holiday added' : 'Holiday updated',
        );
      } catch (error) {
        _showMessage('Could not save holiday: $error');
      }
    }

    titleController.dispose();
    referenceController.dispose();
  }

  Future<void> _confirmStatusChange(
    GovernmentHoliday holiday, {
    required bool cancel,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            title: Text(
              cancel ? 'Cancel this holiday?' : 'Restore this holiday?',
            ),
            content: Text(
              cancel
                  ? 'This holiday will remain in the history but be marked as cancelled for every user.'
                  : 'This holiday will become active again for every user.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Back'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: Text(cancel ? 'Mark cancelled' : 'Restore'),
              ),
            ],
          ),
    );
    if (confirmed != true) return;

    try {
      await _service.setCancelled(
        holiday: holiday,
        cancelled: cancel,
        uid: widget.uid,
      );
      if (cancel) {
        await ReminderNotificationService.instance.cancel(
          'government-holiday-${holiday.id}',
        );
      } else {
        await ReminderNotificationService.instance.scheduleGovernmentHoliday(
          holiday.copyWith(status: 'active'),
        );
      }
      _showMessage(cancel ? 'Holiday marked as cancelled' : 'Holiday restored');
    } catch (error) {
      _showMessage('Could not update holiday: $error');
    }
  }

  Future<void> _showHolidayHistory(GovernmentHoliday holiday) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder:
          (context) => SafeArea(
            child: SizedBox(
              height: MediaQuery.sizeOf(context).height * 0.65,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                    child: Text(
                      'History: ${holiday.title}',
                      style: const TextStyle(
                        color: _ink,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  Expanded(
                    child: StreamBuilder<List<Map<String, dynamic>>>(
                      stream: _service.historyStream(holiday.id),
                      builder: (context, snapshot) {
                        final entries = snapshot.data ?? [];
                        if (entries.isEmpty) {
                          return const Center(
                            child: Text('No changes recorded yet.'),
                          );
                        }
                        return ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: entries.length,
                          separatorBuilder: (_, _) => const Divider(),
                          itemBuilder: (context, index) {
                            final entry = entries[index];
                            final changedAt =
                                DateTime.fromMillisecondsSinceEpoch(
                                  (entry['changedAt'] as num?)?.toInt() ?? 0,
                                );
                            final newValue =
                                entry['newValue'] is Map
                                    ? Map<String, dynamic>.from(
                                      entry['newValue'] as Map,
                                    )
                                    : <String, dynamic>{};
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                (entry['action'] ?? 'updated')
                                    .toString()
                                    .toUpperCase(),
                                style: const TextStyle(
                                  color: _ink,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                              subtitle: Text(
                                '${newValue['title'] ?? holiday.title}\n'
                                '${newValue['date'] ?? ''} • ${newValue['category'] ?? ''}\n'
                                'Order: ${newValue['notificationReference'] ?? 'Not provided'}\n'
                                'By: ${entry['changedBy'] ?? 'Unknown'}',
                                style: const TextStyle(
                                  color: _muted,
                                  fontSize: 11,
                                  height: 1.5,
                                ),
                              ),
                              trailing: Text(
                                DateFormat('dd MMM\nhh:mm a').format(changedAt),
                                textAlign: TextAlign.end,
                                style: const TextStyle(
                                  color: _muted,
                                  fontSize: 10,
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
    );
  }

  Future<void> _showAllHistory() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder:
          (context) => SafeArea(
            child: SizedBox(
              height: MediaQuery.sizeOf(context).height * 0.7,
              child: Column(
                children: [
                  const Padding(
                    padding: EdgeInsets.fromLTRB(20, 4, 20, 14),
                    child: Text(
                      'All holiday updates',
                      style: TextStyle(
                        color: _ink,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  Expanded(
                    child: StreamBuilder<List<Map<String, dynamic>>>(
                      stream: _service.allHistoryStream,
                      builder: (context, snapshot) {
                        final entries = snapshot.data ?? [];
                        if (entries.isEmpty) {
                          return const Center(
                            child: Text('No holiday changes recorded yet.'),
                          );
                        }
                        return ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: entries.length,
                          separatorBuilder: (_, _) => const Divider(),
                          itemBuilder: (context, index) {
                            final entry = entries[index];
                            final changedAt =
                                DateTime.fromMillisecondsSinceEpoch(
                                  (entry['changedAt'] as num?)?.toInt() ?? 0,
                                );
                            final newValue =
                                entry['newValue'] is Map
                                    ? Map<String, dynamic>.from(
                                      entry['newValue'] as Map,
                                    )
                                    : <String, dynamic>{};
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                '${newValue['title'] ?? 'Government holiday'} • '
                                '${(entry['action'] ?? 'updated').toString()}',
                                style: const TextStyle(
                                  color: _ink,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                              subtitle: Text(
                                '${newValue['date'] ?? ''} • '
                                '${newValue['category'] ?? ''}\n'
                                'Order: ${newValue['notificationReference'] ?? 'Not provided'}\n'
                                'By: ${entry['changedBy'] ?? 'Unknown'}',
                                style: const TextStyle(
                                  color: _muted,
                                  fontSize: 11,
                                  height: 1.5,
                                ),
                              ),
                              trailing: Text(
                                DateFormat('dd MMM\nhh:mm a').format(changedAt),
                                textAlign: TextAlign.end,
                                style: const TextStyle(
                                  color: _muted,
                                  fontSize: 10,
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
    );
  }
}
