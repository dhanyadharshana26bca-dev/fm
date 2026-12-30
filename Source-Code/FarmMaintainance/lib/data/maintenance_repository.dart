import 'package:sqflite/sqflite.dart';

import 'app_database.dart';
import 'models.dart';

class MaintenanceRepository {
  MaintenanceRepository(this._database);

  final AppDatabase _database;

  Future<List<Equipment>> getEquipment() async {
    final rows = await (await _database.database).query(
      'equipment',
      orderBy: 'name COLLATE NOCASE',
    );
    return rows.map(Equipment.fromMap).toList();
  }

  Future<void> saveEquipment(Equipment equipment) async {
    final db = await _database.database;
    final updated = await db.update(
      'equipment',
      equipment.toMap(),
      where: 'id = ?',
      whereArgs: [equipment.id],
    );
    if (updated == 0) {
      await db.insert('equipment', equipment.toMap());
    }
  }

  Future<void> deleteEquipment(String id) async {
    await (await _database.database).delete(
      'equipment',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<List<MaintenanceTask>> getTasks() async {
    final rows = await (await _database.database).query(
      'maintenance_tasks',
      orderBy: 'due_date ASC, created_at DESC',
    );
    return rows.map(MaintenanceTask.fromMap).toList();
  }

  Future<void> saveTask(MaintenanceTask task) async {
    await (await _database.database).insert(
      'maintenance_tasks',
      task.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteTask(String id) async {
    await (await _database.database).delete(
      'maintenance_tasks',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> setTaskCompleted(MaintenanceTask task, bool completed) async {
    final updated = MaintenanceTask(
      id: task.id,
      equipmentId: task.equipmentId,
      title: task.title,
      description: task.description,
      dueDate: task.dueDate,
      priority: task.priority,
      status: completed ? 'Completed' : 'Pending',
      notes: task.notes,
      createdAt: task.createdAt,
      completedAt: completed ? DateTime.now() : null,
    );
    await saveTask(updated);
  }
}
