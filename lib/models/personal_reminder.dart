class PersonalReminder {
  final String id;
  final String title;
  final String description;
  final String type;
  final DateTime eventDate;
  final int hour;
  final int minute;
  final List<int> alertDays;
  final String repeat;
  final bool completed;
  final DateTime createdAt;

  const PersonalReminder({
    required this.id,
    required this.title,
    required this.description,
    required this.type,
    required this.eventDate,
    required this.hour,
    required this.minute,
    required this.alertDays,
    required this.repeat,
    required this.completed,
    required this.createdAt,
  });

  bool get isYearly => type == 'Birthday' || type == 'Anniversary';

  Map<String, dynamic> toMap() => {
    'title': title,
    'description': description,
    'type': type,
    'eventDate': eventDate.millisecondsSinceEpoch,
    'hour': hour,
    'minute': minute,
    'alertDays': alertDays,
    'repeat': repeat,
    'completed': completed,
    'createdAt': createdAt.millisecondsSinceEpoch,
  };

  factory PersonalReminder.fromMap(String id, Map<dynamic, dynamic> map) {
    final rawAlerts = map['alertDays'];
    return PersonalReminder(
      id: id,
      title: map['title']?.toString() ?? '',
      description: map['description']?.toString() ?? '',
      type: map['type']?.toString() ?? 'Reminder',
      eventDate: DateTime.fromMillisecondsSinceEpoch(
        (map['eventDate'] as num?)?.toInt() ?? 0,
      ),
      hour: (map['hour'] as num?)?.toInt() ?? 9,
      minute: (map['minute'] as num?)?.toInt() ?? 0,
      alertDays:
          rawAlerts is List
              ? rawAlerts.map((value) => (value as num).toInt()).toList()
              : [0],
      repeat: map['repeat']?.toString() ?? 'Never',
      completed: map['completed'] == true,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (map['createdAt'] as num?)?.toInt() ?? 0,
      ),
    );
  }
}
