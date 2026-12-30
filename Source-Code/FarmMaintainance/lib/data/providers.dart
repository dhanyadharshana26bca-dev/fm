import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_database.dart';
import 'maintenance_repository.dart';
import 'models.dart';

final repositoryProvider = Provider<MaintenanceRepository>(
  (ref) => MaintenanceRepository(AppDatabase.instance),
);

final equipmentProvider = FutureProvider<List<Equipment>>(
  (ref) => ref.watch(repositoryProvider).getEquipment(),
);

final tasksProvider = FutureProvider<List<MaintenanceTask>>(
  (ref) => ref.watch(repositoryProvider).getTasks(),
);

final preferencesProvider = FutureProvider<SharedPreferences>(
  (ref) => SharedPreferences.getInstance(),
);

void refreshRecords(WidgetRef ref) {
  ref.invalidate(equipmentProvider);
  ref.invalidate(tasksProvider);
}
