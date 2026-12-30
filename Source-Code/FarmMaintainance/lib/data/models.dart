class Equipment {
  const Equipment({
    required this.id,
    required this.name,
    required this.category,
    this.brand = '',
    this.model = '',
    this.serialNumber = '',
    this.purchaseDate,
    this.description = '',
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String category;
  final String brand;
  final String model;
  final String serialNumber;
  final DateTime? purchaseDate;
  final String description;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory Equipment.fromMap(Map<String, Object?> map) => Equipment(
    id: map['id']! as String,
    name: map['name']! as String,
    category: map['category']! as String,
    brand: map['brand'] as String? ?? '',
    model: map['model'] as String? ?? '',
    serialNumber: map['serial_number'] as String? ?? '',
    purchaseDate: map['purchase_date'] == null
        ? null
        : DateTime.parse(map['purchase_date']! as String),
    description: map['description'] as String? ?? '',
    createdAt: DateTime.parse(map['created_at']! as String),
    updatedAt: DateTime.parse(map['updated_at']! as String),
  );

  Map<String, Object?> toMap() => {
    'id': id,
    'name': name,
    'category': category,
    'brand': brand,
    'model': model,
    'serial_number': serialNumber,
    'purchase_date': purchaseDate?.toIso8601String(),
    'description': description,
    'created_at': createdAt.toIso8601String(),
    'updated_at': updatedAt.toIso8601String(),
  };
}

class MaintenanceTask {
  const MaintenanceTask({
    required this.id,
    required this.equipmentId,
    required this.title,
    this.description = '',
    required this.dueDate,
    this.priority = 'Medium',
    this.status = 'Pending',
    this.notes = '',
    required this.createdAt,
    this.completedAt,
  });

  final String id;
  final String equipmentId;
  final String title;
  final String description;
  final DateTime dueDate;
  final String priority;
  final String status;
  final String notes;
  final DateTime createdAt;
  final DateTime? completedAt;

  bool get isCompleted => status == 'Completed';

  bool isOverdueAt(DateTime now) =>
      !isCompleted &&
      DateTime(
        dueDate.year,
        dueDate.month,
        dueDate.day,
      ).isBefore(DateTime(now.year, now.month, now.day));

  int daysOverdueAt(DateTime now) {
    if (!isOverdueAt(now)) return 0;
    final due = DateTime(dueDate.year, dueDate.month, dueDate.day);
    final today = DateTime(now.year, now.month, now.day);
    return today.difference(due).inDays;
  }

  factory MaintenanceTask.fromMap(Map<String, Object?> map) => MaintenanceTask(
    id: map['id']! as String,
    equipmentId: map['equipment_id']! as String,
    title: map['title']! as String,
    description: map['description'] as String? ?? '',
    dueDate: DateTime.parse(map['due_date']! as String),
    priority: map['priority'] as String? ?? 'Medium',
    status: map['status'] as String? ?? 'Pending',
    notes: map['notes'] as String? ?? '',
    createdAt: DateTime.parse(map['created_at']! as String),
    completedAt: map['completed_at'] == null
        ? null
        : DateTime.parse(map['completed_at']! as String),
  );

  Map<String, Object?> toMap() => {
    'id': id,
    'equipment_id': equipmentId,
    'title': title,
    'description': description,
    'due_date': dueDate.toIso8601String(),
    'priority': priority,
    'status': status,
    'notes': notes,
    'created_at': createdAt.toIso8601String(),
    'completed_at': completedAt?.toIso8601String(),
  };
}
