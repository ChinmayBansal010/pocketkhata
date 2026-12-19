class PersonalNote {
  final String id;
  final String title;
  final String content;
  final String category;
  final DateTime updatedAt;

  const PersonalNote({
    required this.id,
    required this.title,
    required this.content,
    required this.category,
    required this.updatedAt,
  });

  Map<String, dynamic> toMap() => {
    'title': title,
    'content': content,
    'category': category,
    'updatedAt': updatedAt.millisecondsSinceEpoch,
  };

  factory PersonalNote.fromMap(String id, Map<dynamic, dynamic> map) {
    return PersonalNote(
      id: id,
      title: map['title']?.toString() ?? '',
      content: map['content']?.toString() ?? '',
      category: map['category']?.toString() ?? 'Personal',
      updatedAt: DateTime.fromMillisecondsSinceEpoch(
        (map['updatedAt'] as num?)?.toInt() ?? 0,
      ),
    );
  }
}
