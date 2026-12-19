class GovernmentHoliday {
  final String id;
  final String title;
  final DateTime date;
  final String category;
  final String status;
  final String notificationReference;
  final String sourceUrl;
  final String createdBy;
  final String updatedBy;
  final int createdAt;
  final int updatedAt;

  const GovernmentHoliday({
    required this.id,
    required this.title,
    required this.date,
    required this.category,
    required this.status,
    required this.notificationReference,
    required this.sourceUrl,
    required this.createdBy,
    required this.updatedBy,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isCancelled => status == 'cancelled';

  GovernmentHoliday copyWith({
    String? id,
    String? title,
    DateTime? date,
    String? category,
    String? status,
    String? notificationReference,
    String? sourceUrl,
    String? createdBy,
    String? updatedBy,
    int? createdAt,
    int? updatedAt,
  }) {
    return GovernmentHoliday(
      id: id ?? this.id,
      title: title ?? this.title,
      date: date ?? this.date,
      category: category ?? this.category,
      status: status ?? this.status,
      notificationReference:
          notificationReference ?? this.notificationReference,
      sourceUrl: sourceUrl ?? this.sourceUrl,
      createdBy: createdBy ?? this.createdBy,
      updatedBy: updatedBy ?? this.updatedBy,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'title': title,
    'date': '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}',
    'category': category,
    'status': status,
    'notificationReference': notificationReference,
    'sourceUrl': sourceUrl,
    'createdBy': createdBy,
    'updatedBy': updatedBy,
    'createdAt': createdAt,
    'updatedAt': updatedAt,
  };

  factory GovernmentHoliday.fromMap(
    String id,
    Map<dynamic, dynamic> map,
  ) {
    final rawDate = map['date'];
    final date =
        rawDate is String
            ? DateTime.parse(rawDate)
            : DateTime.fromMillisecondsSinceEpoch(
              (rawDate as num?)?.toInt() ?? 0,
            );

    return GovernmentHoliday(
      id: id,
      title: map['title']?.toString() ?? '',
      date: DateTime(date.year, date.month, date.day),
      category: map['category']?.toString() ?? 'Gazetted',
      status: map['status']?.toString() ?? 'active',
      notificationReference:
          map['notificationReference']?.toString() ?? '',
      sourceUrl: map['sourceUrl']?.toString() ?? '',
      createdBy: map['createdBy']?.toString() ?? '',
      updatedBy: map['updatedBy']?.toString() ?? '',
      createdAt: (map['createdAt'] as num?)?.toInt() ?? 0,
      updatedAt: (map['updatedAt'] as num?)?.toInt() ?? 0,
    );
  }
}
