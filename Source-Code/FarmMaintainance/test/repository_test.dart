import 'package:farm_maintenance_planner/data/app_database.dart';
import 'package:farm_maintenance_planner/data/maintenance_repository.dart';
import 'package:farm_maintenance_planner/data/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test(
    'equipment edits preserve linked tasks and deletion cascades safely',
    () async {
      final repository = MaintenanceRepository(AppDatabase.instance);
      await AppDatabase.instance.clearAll();
      final now = DateTime(2026, 12, 29);
      final equipment = Equipment(
        id: 'tractor-1',
        name: 'Field tractor',
        category: 'Tractor',
        brand: 'Green Acres',
        createdAt: now,
        updatedAt: now,
      );
      await repository.saveEquipment(equipment);
      await repository.saveTask(
        MaintenanceTask(
          id: 'task-1',
          equipmentId: equipment.id,
          title: 'Oil change',
          dueDate: now,
          createdAt: now,
        ),
      );

      await repository.saveEquipment(
        Equipment(
          id: equipment.id,
          name: equipment.name,
          category: equipment.category,
          brand: 'Updated brand',
          createdAt: now,
          updatedAt: now.add(const Duration(days: 1)),
        ),
      );
      expect(await repository.getTasks(), hasLength(1));
      expect((await repository.getEquipment()).single.brand, 'Updated brand');

      await repository.deleteEquipment(equipment.id);
      expect(await repository.getTasks(), isEmpty);
      await AppDatabase.instance.clearAll();
    },
  );
}
