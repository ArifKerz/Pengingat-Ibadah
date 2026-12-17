class Activity {
  const Activity({
    this.id,
    this.serverId,
    required this.title,
    required this.category,
    required this.place,
    required this.startsAt,
    required this.zone,
    this.notes = '',
    this.offsetMinutes = 15,
    this.reminder = true,
    this.completed = false,
    this.origin = 'manual',
  });
  final int? id;

  /// ID assigned by the REST API. [id] remains the local SQLite row ID.
  final int? serverId;
  final String title, category, place, zone, notes, origin;
  final DateTime startsAt;
  final int offsetMinutes;
  final bool reminder, completed;

  Map<String, Object?> toMap() => {
    'title': title,
    'category': category,
    'place': place,
    'starts_at': startsAt.toUtc().millisecondsSinceEpoch,
    'timezone': zone,
    'notes': notes,
    'offset_minutes': offsetMinutes,
    'reminder': reminder ? 1 : 0,
    'completed': completed ? 1 : 0,
    'origin': origin,
    'server_id': serverId,
  };
  factory Activity.fromMap(Map<String, Object?> row) => Activity(
    id: row['id'] as int,
    serverId: row['server_id'] as int?,
    title: row['title'] as String,
    category: row['category'] as String,
    place: row['place'] as String,
    startsAt: DateTime.fromMillisecondsSinceEpoch(
      row['starts_at'] as int,
      isUtc: true,
    ),
    zone: row['timezone'] as String,
    notes: row['notes'] as String,
    offsetMinutes: row['offset_minutes'] as int,
    reminder: row['reminder'] == 1,
    completed: row['completed'] == 1,
    origin: row['origin'] as String,
  );

  factory Activity.fromApiJson(Map<String, dynamic> json) => Activity(
    serverId: (json['id'] as num).toInt(),
    title: json['title'] as String,
    category: json['category'] as String,
    place: json['place'] as String,
    startsAt: DateTime.fromMillisecondsSinceEpoch(
      (json['starts_at'] as num).toInt(),
      isUtc: true,
    ),
    zone: json['timezone'] as String,
    notes: json['notes'] as String? ?? '',
    offsetMinutes: (json['offset_minutes'] as num).toInt(),
    reminder: json['reminder'] as bool,
    completed: json['completed'] as bool,
    origin: json['origin'] as String,
  );

  Map<String, Object?> toApiJson() => {
    'title': title,
    'category': category,
    'place': place,
    'starts_at': startsAt.toUtc().millisecondsSinceEpoch,
    'timezone': zone,
    'notes': notes,
    'offset_minutes': offsetMinutes,
    'reminder': reminder,
    'completed': completed,
    'origin': origin,
  };

  Activity withCompleted(bool value) => Activity(
    id: id,
    serverId: serverId,
    title: title,
    category: category,
    place: place,
    startsAt: startsAt,
    zone: zone,
    notes: notes,
    offsetMinutes: offsetMinutes,
    reminder: reminder,
    completed: value,
    origin: origin,
  );
}
