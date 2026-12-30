import 'package:farm_maintenance_planner/data/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final today = DateTime(2026, 12, 29, 13);

  MaintenanceTask task({
    required DateTime dueDate,
    String status = 'Pending',
  }) => MaintenanceTask(
    id: 'a1b2c3-task',
    equipmentId: 'equipment-1',
    title: 'Oil change',
    dueDate: dueDate,
    status: status,
    createdAt: DateTime(2026, 12, 1),
  );

  test('a task due today is not overdue', () {
    expect(task(dueDate: DateTime(2026, 12, 29)).isOverdueAt(today), isFalse);
  });

  test('pending task reports calendar days overdue', () {
    final overdueTask = task(dueDate: DateTime(2026, 12, 26));
    expect(overdueTask.isOverdueAt(today), isTrue);
    expect(overdueTask.daysOverdueAt(today), 3);
  });

  test('completed tasks are never overdue', () {
    final completed = task(
      dueDate: DateTime(2026, 12, 20),
      status: 'Completed',
    );
    expect(completed.isOverdueAt(today), isFalse);
    expect(completed.daysOverdueAt(today), 0);
  });
}
