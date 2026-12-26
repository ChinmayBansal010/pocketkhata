import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import '../models/personal_note.dart';
import '../models/personal_reminder.dart';
import '../services/personal_workspace_service.dart';
import '../services/reminder_notification_service.dart';
import 'government_leaves_screen.dart';

class NotesRemindersScreen extends StatefulWidget {
  final String uid;

  const NotesRemindersScreen({super.key, required this.uid});

  @override
  State<NotesRemindersScreen> createState() => _NotesRemindersScreenState();
}

class _NotesRemindersScreenState extends State<NotesRemindersScreen>
    with SingleTickerProviderStateMixin {
  late final PersonalWorkspaceService _service;
  late final TabController _tabController;
  String _noteFilter = 'All';
  String _reminderFilter = 'All';
  String _noteSearch = '';
  final TextEditingController _searchController = TextEditingController();

  static const _teal = Color(0xFF008080);
  static const _ink = Color(0xFF0F172A);
  static const _muted = Color(0xFF64748B);
  static const _categories = ['Personal', 'Work', 'Ideas', 'Other'];
  static const _reminderTypes = [
    'Reminder',
    'Birthday',
    'Anniversary',
    'Bill Payment',
    'Appointment',
    'Meeting',
    'Deadline',
    'Travel',
    'Subscription Renewal',
    'Maintenance',
  ];

  @override
  void initState() {
    super.initState();
    _service = PersonalWorkspaceService(uid: widget.uid);
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (mounted) {
        setState(() {});
      }
    });
    _service.remindersStream.first.then(
      ReminderNotificationService.instance.rescheduleAll,
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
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
        title: const Text('Notes & Reminders'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.maybePop(context),
        ),
        bottom: TabBar(
          controller: _tabController,
          labelColor: _teal,
          unselectedLabelColor: _muted,
          indicatorColor: _teal,
          tabs: const [
            Tab(icon: Icon(Icons.sticky_note_2_outlined), text: 'Notes'),
            Tab(
              icon: Icon(Icons.notifications_active_outlined),
              text: 'Reminders',
            ),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [_buildNotesTab(), _buildRemindersTab()],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed:
            _tabController.index == 0 ? _showNoteEditor : _showReminderEditor,
        backgroundColor: _teal,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: Text(_tabController.index == 0 ? 'New Note' : 'New Reminder'),
      ),
    );
  }

  Widget _buildNotesTab() {
    return StreamBuilder<List<PersonalNote>>(
      stream: _service.notesStream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: _teal));
        }
        final notes =
            (snapshot.data ?? []).where((note) {
              final matchesFilter =
                  _noteFilter == 'All' || note.category == _noteFilter;
              final query = _noteSearch.toLowerCase();
              final matchesSearch =
                  query.isEmpty ||
                  note.title.toLowerCase().contains(query) ||
                  note.content.toLowerCase().contains(query);
              return matchesFilter && matchesSearch;
            }).toList();

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: TextField(
                controller: _searchController,
                onChanged: (value) => setState(() => _noteSearch = value),
                decoration: const InputDecoration(
                  hintText: 'Search notes...',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
              ),
            ),
            _buildChips(
              _categories,
              _noteFilter,
              (value) => setState(() => _noteFilter = value),
              includeAll: true,
            ),
            Expanded(
              child:
                  notes.isEmpty
                      ? _emptyState(
                        Icons.sticky_note_2_outlined,
                        'No notes found',
                        'Create a note to keep information handy.',
                      )
                      : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                        itemCount: notes.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder:
                            (context, index) => _noteCard(notes[index]),
                      ),
            ),
          ],
        );
      },
    );
  }

  Widget _noteCard(PersonalNote note) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _showNoteEditor(note: note),
        onLongPress: () => _confirmDeleteNote(note),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      note.title,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: _ink,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  _categoryBadge(note.category),
                ],
              ),
              if (note.content.trim().isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  note.content,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Color(0xFF475569), height: 1.4),
                ),
              ],
              const SizedBox(height: 10),
              Text(
                'Updated ${DateFormat('dd MMM yyyy, hh:mm a').format(note.updatedAt)}',
                style: const TextStyle(color: _muted, fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRemindersTab() {
    return StreamBuilder<List<PersonalReminder>>(
      stream: _service.remindersStream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: _teal));
        }
        final reminders = snapshot.data ?? [];
        final visible =
            reminders.where((reminder) {
              switch (_reminderFilter) {
                case 'Upcoming':
                  return !reminder.completed &&
                      _nextDate(reminder).isAfter(DateTime.now());
                case 'Today':
                  return !reminder.completed &&
                      DateUtils.isSameDay(_nextDate(reminder), DateTime.now());
                case 'Birthdays':
                  return reminder.type == 'Birthday';
                case 'Anniversaries':
                  return reminder.type == 'Anniversary';
                case 'Bill Payments':
                  return reminder.type == 'Bill Payment';
                case 'Appointments':
                  return reminder.type == 'Appointment';
                case 'Meetings':
                  return reminder.type == 'Meeting';
                case 'Deadlines':
                  return reminder.type == 'Deadline';
                case 'Travel':
                  return reminder.type == 'Travel';
                case 'Subscription Renewals':
                  return reminder.type == 'Subscription Renewal';
                case 'Maintenance':
                  return reminder.type == 'Maintenance';
                case 'Completed':
                  return reminder.completed;
                default:
                  return true;
              }
            }).toList();

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => GovernmentLeavesScreen(uid: widget.uid),
                      ),
                    );
                  },
                  icon: const Icon(Icons.calendar_month_rounded),
                  label: const Text('Delhi Government Leaves'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _teal,
                    side: const BorderSide(color: Color(0xFF99F6E4)),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: DropdownButtonFormField<String>(
                initialValue: _reminderFilter,
                decoration: InputDecoration(
                  labelText: 'Filter reminders',
                  prefixIcon: const Icon(Icons.filter_list_rounded),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                items: const [
                  'All',
                  'Today',
                  'Upcoming',
                  'Birthdays',
                  'Anniversaries',
                  'Bill Payments',
                  'Appointments',
                  'Meetings',
                  'Deadlines',
                  'Travel',
                  'Subscription Renewals',
                  'Maintenance',
                  'Completed',
                ].map(
                  (value) => DropdownMenuItem<String>(
                    value: value,
                    child: Text(value),
                  ),
                ).toList(),
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _reminderFilter = value);
                  }
                },
              ),
            ),
            Expanded(
              child:
                  visible.isEmpty
                      ? _emptyState(
                        Icons.notifications_none_rounded,
                        'Nothing here yet',
                        'Add a reminder, birthday or anniversary.',
                      )
                      : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                        itemCount: visible.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder:
                            (context, index) => _reminderCard(visible[index]),
                      ),
            ),
          ],
        );
      },
    );
  }

  DateTime _nextDate(PersonalReminder reminder) {
    if (!reminder.isYearly) {
      return DateTime(
        reminder.eventDate.year,
        reminder.eventDate.month,
        reminder.eventDate.day,
        reminder.hour,
        reminder.minute,
      );
    }
    final now = DateTime.now();
    var result = DateTime(
      now.year,
      reminder.eventDate.month,
      reminder.eventDate.day,
      reminder.hour,
      reminder.minute,
    );
    if (result.isBefore(now)) {
      result = DateTime(
        now.year + 1,
        reminder.eventDate.month,
        reminder.eventDate.day,
        reminder.hour,
        reminder.minute,
      );
    }
    return result;
  }

  Widget _reminderCard(PersonalReminder reminder) {
    final next = _nextDate(reminder);
    final color =
        reminder.type == 'Birthday'
            ? const Color(0xFF7C3AED)
            : reminder.type == 'Anniversary'
            ? const Color(0xFFDB2777)
            : _teal;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Checkbox(
              value: reminder.completed,
              activeColor: _teal,
              onChanged: (value) async {
                await _service.setReminderCompleted(reminder, value ?? false);
                if (value == true) {
                  await ReminderNotificationService.instance.cancel(
                    reminder.id,
                  );
                } else {
                  await ReminderNotificationService.instance.schedule(reminder);
                }
              },
            ),
            Expanded(
              child: InkWell(
                onTap: () => _showReminderEditor(reminder: reminder),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            reminder.title,
                            style: TextStyle(
                              color: reminder.completed ? _muted : _ink,
                              fontWeight: FontWeight.bold,
                              decoration:
                                  reminder.completed
                                      ? TextDecoration.lineThrough
                                      : null,
                            ),
                          ),
                        ),
                        _categoryBadge(reminder.type, color: color),
                      ],
                    ),
                    if (reminder.description.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Text(
                        reminder.description,
                        style: const TextStyle(color: _muted, fontSize: 12),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Text(
                      reminder.isYearly
                          ? 'Next: ${DateFormat('dd MMM').format(next)} • Every year'
                          : DateFormat('dd MMM yyyy • hh:mm a').format(next),
                      style: const TextStyle(
                        color: _muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Alerts: ${reminder.alertDays.map((day) => day == 0 ? 'On day' : '$day day${day == 1 ? '' : 's'} before').join(', ')}',
                      style: const TextStyle(color: _muted, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ),
            IconButton(
              tooltip: 'Delete reminder',
              onPressed: () => _confirmDeleteReminder(reminder),
              icon: const Icon(
                Icons.delete_outline_rounded,
                color: Color(0xFFDC2626),
                size: 20,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChips(
    List<String> values,
    String selected,
    ValueChanged<String> onSelected, {
    bool includeAll = false,
  }) {
    final items = includeAll ? ['All', ...values] : values;
    return SizedBox(
      height: 48,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final value = items[index];
          return ChoiceChip(
            label: Text(value),
            selected: selected == value,
            onSelected: (_) => onSelected(value),
            selectedColor: const Color(0xFFCCFBF1),
            labelStyle: TextStyle(
              color: selected == value ? _teal : _muted,
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
            side: BorderSide(
              color:
                  selected == value
                      ? const Color(0xFF99F6E4)
                      : const Color(0xFFE2E8F0),
            ),
          );
        },
      ),
    );
  }

  Widget _categoryBadge(String value, {Color color = _teal}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        value,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _emptyState(IconData icon, String title, String subtitle) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 52, color: const Color(0xFFCBD5E1)),
            const SizedBox(height: 12),
            Text(
              title,
              style: const TextStyle(
                color: _ink,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(color: _muted, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showNoteEditor({PersonalNote? note}) async {
    final titleController = TextEditingController(text: note?.title ?? '');
    final contentController = TextEditingController(text: note?.content ?? '');
    var category = note?.category ?? 'Personal';
    final saved = await showDialog<bool>(
      context: context,
      builder:
          (dialogContext) => StatefulBuilder(
            builder:
                (context, setDialogState) => AlertDialog(
                  title: Text(note == null ? 'New Note' : 'Edit Note'),
                  content: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextField(
                          controller: titleController,
                          autofocus: true,
                          decoration: const InputDecoration(labelText: 'Title'),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: contentController,
                          minLines: 4,
                          maxLines: 8,
                          decoration: const InputDecoration(
                            labelText: 'Write your note',
                          ),
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          initialValue: category,
                          decoration: const InputDecoration(
                            labelText: 'Category',
                          ),
                          items:
                              _categories
                                  .map(
                                    (value) => DropdownMenuItem(
                                      value: value,
                                      child: Text(value),
                                    ),
                                  )
                                  .toList(),
                          onChanged:
                              (value) => setDialogState(
                                () => category = value ?? category,
                              ),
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
                        if (titleController.text.trim().isEmpty) return;
                        Navigator.pop(dialogContext, true);
                      },
                      child: const Text('Save'),
                    ),
                  ],
                ),
          ),
    );
    if (saved == true) {
      final value = PersonalNote(
        id: note?.id ?? '',
        title: titleController.text.trim(),
        content: contentController.text.trim(),
        category: category,
        updatedAt: DateTime.now(),
      );
      await _service.saveNote(value);
    }
    titleController.dispose();
    contentController.dispose();
  }

  Future<void> _showReminderEditor({PersonalReminder? reminder}) async {
    final titleController = TextEditingController(text: reminder?.title ?? '');
    final descriptionController = TextEditingController(
      text: reminder?.description ?? '',
    );
    var type = reminder?.type ?? 'Reminder';
    var date =
        reminder?.eventDate ?? DateTime.now().add(const Duration(days: 1));
    var time = TimeOfDay(
      hour: reminder?.hour ?? 9,
      minute: reminder?.minute ?? 0,
    );
    var alertDays = List<int>.from(reminder?.alertDays ?? [7, 1, 0]);
    final saved = await showDialog<bool>(
      context: context,
      builder:
          (dialogContext) => StatefulBuilder(
            builder:
                (context, setDialogState) => AlertDialog(
                  title: Text(
                    reminder == null ? 'New Reminder' : 'Edit Reminder',
                  ),
                  content: SizedBox(
                    width: 440,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: (MediaQuery.of(context).size.height -
                                MediaQuery.of(context).viewInsets.bottom -
                                220)
                            .clamp(160.0, 520.0),
                      ),
                      child: SingleChildScrollView(
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextField(
                            controller: titleController,
                            autofocus: true,
                            decoration: const InputDecoration(
                              labelText: 'Title',
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: descriptionController,
                            minLines: 2,
                            maxLines: 4,
                            decoration: const InputDecoration(
                              labelText: 'Description (optional)',
                            ),
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            initialValue: type,
                            decoration: const InputDecoration(
                              labelText: 'Type',
                            ),
                            items:
                                _reminderTypes
                                    .map(
                                      (value) => DropdownMenuItem(
                                        value: value,
                                        child: Text(value),
                                      ),
                                    )
                                    .toList(),
                            onChanged:
                                (value) =>
                                    setDialogState(() => type = value ?? type),
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: () async {
                              final picked = await showDatePicker(
                                context: dialogContext,
                                initialDate: date,
                                firstDate: DateTime(1900),
                                lastDate: DateTime(2100),
                              );
                              if (picked != null) {
                                setDialogState(() => date = picked);
                              }
                            },
                            icon: const Icon(Icons.calendar_month_outlined),
                            label: Text(
                              type == 'Birthday' || type == 'Anniversary'
                                  ? DateFormat('dd MMMM').format(date)
                                  : DateFormat('dd MMM yyyy').format(date),
                            ),
                          ),
                          const SizedBox(height: 4),
                          if (type != 'Birthday' && type != 'Anniversary')
                            OutlinedButton.icon(
                              onPressed: () async {
                                final picked = await showTimePicker(
                                  context: dialogContext,
                                  initialTime: time,
                                );
                                if (picked != null) {
                                  setDialogState(() => time = picked);
                                }
                              },
                              icon: const Icon(Icons.schedule_rounded),
                              label: Text(time.format(dialogContext)),
                            ),
                          const SizedBox(height: 10),
                          const Text(
                            'Notify me',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: _ink,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              for (final option
                                  in const {
                                    0: 'On day',
                                    1: '1 day',
                                    3: '3 days',
                                    7: '7 days',
                                    14: '14 days',
                                    30: '30 days',
                                  }.entries)
                                FilterChip(
                                  label: Text(option.value),
                                  selected: alertDays.contains(option.key),
                                  onSelected:
                                      (selected) => setDialogState(() {
                                        if (selected) {
                                          alertDays.add(option.key);
                                        } else {
                                          alertDays.remove(option.key);
                                        }
                                      }),
                                ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Select multiple alerts if needed.',
                            style: TextStyle(color: _muted, fontSize: 11),
                          ),
                        ],
                        ),
                      ),
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext, false),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed: () {
                        if (titleController.text.trim().isEmpty ||
                            alertDays.isEmpty) {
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
      final value = PersonalReminder(
        id: reminder?.id ?? '',
        title: titleController.text.trim(),
        description: descriptionController.text.trim(),
        type: type,
        eventDate: date,
        hour: time.hour,
        minute: time.minute,
        alertDays: alertDays.toSet().toList()..sort((a, b) => b.compareTo(a)),
        repeat:
            type == 'Birthday' || type == 'Anniversary' ? 'Yearly' : 'Never',
        completed: reminder?.completed ?? false,
        createdAt: reminder?.createdAt ?? DateTime.now(),
      );
      final id = await _service.createReminder(value);
      final savedReminder = PersonalReminder(
        id: id,
        title: value.title,
        description: value.description,
        type: value.type,
        eventDate: value.eventDate,
        hour: value.hour,
        minute: value.minute,
        alertDays: value.alertDays,
        repeat: value.repeat,
        completed: value.completed,
        createdAt: value.createdAt,
      );
      await ReminderNotificationService.instance.schedule(savedReminder);
      _showMessage('Reminder saved');
    }
    titleController.dispose();
    descriptionController.dispose();
  }

  Future<void> _confirmDeleteNote(PersonalNote note) async {
    final confirmed = await _confirmDelete('Delete this note?');
    if (confirmed) {
      await _service.deleteNote(note.id);
    }
  }

  Future<void> _confirmDeleteReminder(PersonalReminder reminder) async {
    final confirmed = await _confirmDelete('Delete this reminder?');
    if (confirmed) {
      await ReminderNotificationService.instance.cancel(reminder.id);
      await _service.deleteReminder(reminder.id);
    }
  }

  Future<bool> _confirmDelete(String message) async {
    return await showDialog<bool>(
          context: context,
          builder:
              (context) => AlertDialog(
                title: const Text('Confirm deletion'),
                content: Text(message),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFDC2626),
                    ),
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Delete'),
                  ),
                ],
              ),
        ) ??
        false;
  }
}
