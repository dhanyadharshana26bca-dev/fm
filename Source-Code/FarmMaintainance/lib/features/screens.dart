import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../data/app_database.dart';
import '../data/models.dart';
import '../data/providers.dart';
import '../services/notification_service.dart';

const _categories = [
  'Tractor',
  'Harvester',
  'Water Pump',
  'Sprayer',
  'Rotavator',
  'Tiller',
  'Cultivator',
  'Other',
];
const _priorities = ['Low', 'Medium', 'High'];
const _dateFormat = 'MMM d, yyyy';
final _uuid = const Uuid();

String _date(DateTime value) => DateFormat(_dateFormat).format(value);

void _message(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

Widget _loadingOrError<T>(AsyncValue<T> value, Widget Function(T) builder) =>
    value.when(
      data: builder,
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, stack) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text('Could not load local records: $error'),
        ),
      ),
    );

Widget _loadingOrError2<A, B>(
  AsyncValue<A> first,
  AsyncValue<B> second,
  Widget Function((A, B)) builder,
) {
  if (first.hasError) {
    return _loadError(first.error!);
  }
  if (second.hasError) {
    return _loadError(second.error!);
  }
  if (!first.hasValue || !second.hasValue) {
    return const Center(child: CircularProgressIndicator());
  }
  return builder((first.requireValue, second.requireValue));
}

Widget _loadError(Object error) => Center(
  child: Padding(
    padding: const EdgeInsets.all(24),
    child: Text('Could not load local records: $error'),
  ),
);

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final equipment = ref.watch(equipmentProvider);
    final tasks = ref.watch(tasksProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Farm Maintenance Planner'),
        actions: [
          IconButton(
            tooltip: 'Overdue tasks',
            onPressed: () => context.push('/overdue'),
            icon: const Icon(Icons.notifications_active_outlined),
          ),
        ],
      ),
      body: _loadingOrError2(equipment, tasks, (records) {
        final machines = records.$1;
        final allTasks = records.$2;
        final now = DateTime.now();
        final overdue = allTasks
            .where((task) => task.isOverdueAt(now))
            .toList();
        final pending = allTasks.where((task) => !task.isCompleted).length;
        final completed = allTasks.where((task) => task.isCompleted).length;
        final upcoming = allTasks
            .where(
              (task) =>
                  !task.isCompleted &&
                  !task.isOverdueAt(now) &&
                  task.dueDate.isBefore(now.add(const Duration(days: 8))),
            )
            .take(3)
            .toList();
        final recent = allTasks.where((task) => task.isCompleted).toList()
          ..sort(
            (a, b) => (b.completedAt ?? b.createdAt).compareTo(
              a.completedAt ?? a.createdAt,
            ),
          );
        return RefreshIndicator(
          onRefresh: () async => refreshRecords(ref),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            children: [
              Text(
                'Good day, farmer',
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                DateFormat('EEEE, MMMM d').format(now),
                style: TextStyle(color: Colors.grey.shade700),
              ),
              const SizedBox(height: 20),
              _DashboardStats(
                equipment: machines.length,
                total: allTasks.length,
                pending: pending,
                completed: completed,
                overdue: overdue.length,
                onEquipmentTap: () => context.go('/equipment'),
                onTasksTap: () => context.go('/tasks'),
                onOverdueTap: () => context.push('/overdue'),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: _QuickAction(
                      icon: Icons.add_circle_outline,
                      label: 'Add equipment',
                      onTap: () => context.go('/equipment'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _QuickAction(
                      icon: Icons.event_available_outlined,
                      label: 'Plan maintenance',
                      onTap: () => context.go('/tasks'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 26),
              _SectionHeading(
                title: 'Needs attention',
                action: overdue.isEmpty ? null : 'See all',
                onTap: () => context.push('/overdue'),
              ),
              if (overdue.isEmpty)
                const _EmptyCard(
                  icon: Icons.check_circle_outline,
                  message: 'You are all caught up. No overdue tasks.',
                )
              else
                ...overdue
                    .take(2)
                    .map(
                      (task) =>
                          _MaintenanceCard(task: task, equipment: machines),
                    ),
              const SizedBox(height: 22),
              const _SectionHeading(title: 'Coming up'),
              if (upcoming.isEmpty)
                const _EmptyCard(
                  icon: Icons.calendar_month_outlined,
                  message: 'No upcoming maintenance in the next 7 days.',
                )
              else
                ...upcoming.map(
                  (task) => _MaintenanceCard(task: task, equipment: machines),
                ),
              const SizedBox(height: 22),
              const _SectionHeading(title: 'Recently completed'),
              if (recent.isEmpty)
                const _EmptyCard(
                  icon: Icons.handyman_outlined,
                  message: 'Completed maintenance will appear here.',
                )
              else
                ...recent
                    .take(2)
                    .map(
                      (task) =>
                          _MaintenanceCard(task: task, equipment: machines),
                    ),
            ],
          ),
        );
      }),
    );
  }
}

class _DashboardStats extends StatelessWidget {
  const _DashboardStats({
    required this.equipment,
    required this.total,
    required this.pending,
    required this.completed,
    required this.overdue,
    required this.onEquipmentTap,
    required this.onTasksTap,
    required this.onOverdueTap,
  });

  final int equipment;
  final int total;
  final int pending;
  final int completed;
  final int overdue;
  final VoidCallback onEquipmentTap;
  final VoidCallback onTasksTap;
  final VoidCallback onOverdueTap;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Row(
        children: [
          Expanded(
            child: _StatCard(
              label: 'Equipment',
              value: equipment,
              icon: Icons.agriculture_outlined,
              color: const Color(0xFF276749),
              onTap: onEquipmentTap,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _StatCard(
              label: 'All tasks',
              value: total,
              icon: Icons.list_alt,
              color: const Color(0xFF3B72A4),
              onTap: onTasksTap,
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(
            child: _StatCard(
              label: 'Pending',
              value: pending,
              icon: Icons.pending_actions,
              color: const Color(0xFF3977A5),
              onTap: onTasksTap,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _StatCard(
              label: 'Completed',
              value: completed,
              icon: Icons.task_alt,
              color: const Color(0xFF4A8655),
              onTap: onTasksTap,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _StatCard(
              label: 'Overdue',
              value: overdue,
              icon: Icons.warning_amber_rounded,
              color: const Color(0xFFB34335),
              onTap: onOverdueTap,
            ),
          ),
        ],
      ),
    ],
  );
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String label;
  final int value;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color),
            const SizedBox(height: 10),
            Text(
              '$value',
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
            ),
          ],
        ),
      ),
    ),
  );
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Row(
          children: [
            Icon(icon, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, this.action, this.onTap});

  final String title;
  final String? action;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        if (action != null) TextButton(onPressed: onTap, child: Text(action!)),
      ],
    ),
  );
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          Icon(icon, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(child: Text(message)),
        ],
      ),
    ),
  );
}

class EquipmentScreen extends ConsumerStatefulWidget {
  const EquipmentScreen({super.key});

  @override
  ConsumerState<EquipmentScreen> createState() => _EquipmentScreenState();
}

class _EquipmentScreenState extends ConsumerState<EquipmentScreen> {
  final _search = TextEditingController();
  String _category = 'All';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Your equipment')),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: () => _editEquipment(context),
      icon: const Icon(Icons.add),
      label: const Text('Add equipment'),
    ),
    body: _loadingOrError(ref.watch(equipmentProvider), (equipment) {
      final query = _search.text.trim().toLowerCase();
      final filtered = equipment.where((item) {
        final matchesCategory =
            _category == 'All' || item.category == _category;
        final matchesSearch =
            query.isEmpty ||
            '${item.name} ${item.brand} ${item.model} ${item.category}'
                .toLowerCase()
                .contains(query);
        return matchesCategory && matchesSearch;
      }).toList();
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 4),
            child: TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                hintText: 'Search equipment',
                prefixIcon: Icon(Icons.search),
              ),
            ),
          ),
          SizedBox(
            height: 56,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              scrollDirection: Axis.horizontal,
              children: ['All', ..._categories].map((category) {
                return Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 8,
                  ),
                  child: ChoiceChip(
                    label: Text(category),
                    selected: _category == category,
                    onSelected: (_) => setState(() => _category = category),
                  ),
                );
              }).toList(),
            ),
          ),
          Expanded(
            child: filtered.isEmpty
                ? const Center(
                    child: _EmptyCard(
                      icon: Icons.agriculture_outlined,
                      message: 'No equipment found. Add your first machine.',
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final item = filtered[index];
                      return Card(
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 7,
                          ),
                          leading: CircleAvatar(
                            backgroundColor: const Color(0xFFE7F0E7),
                            child: Icon(
                              _equipmentIcon(item.category),
                              color: const Color(0xFF276749),
                            ),
                          ),
                          title: Text(
                            item.name,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            '${item.category}${item.brand.isEmpty ? '' : ' • ${item.brand}'}',
                          ),
                          onTap: () => _showEquipmentDetails(item),
                          trailing: PopupMenuButton<String>(
                            onSelected: (choice) async {
                              if (choice == 'edit') {
                                await _editEquipment(context, existing: item);
                              } else {
                                await _deleteEquipment(item);
                              }
                            },
                            itemBuilder: (context) => const [
                              PopupMenuItem(value: 'edit', child: Text('Edit')),
                              PopupMenuItem(
                                value: 'delete',
                                child: Text('Delete'),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      );
    }),
  );

  Future<void> _editEquipment(
    BuildContext context, {
    Equipment? existing,
  }) async {
    final saved = await showDialog<Equipment>(
      context: context,
      builder: (context) => _EquipmentForm(existing: existing),
    );
    if (saved == null) return;
    await ref.read(repositoryProvider).saveEquipment(saved);
    refreshRecords(ref);
    if (context.mounted) _message(context, 'Equipment saved.');
  }

  Future<void> _deleteEquipment(Equipment item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete equipment?'),
        content: Text(
          'Delete ${item.name} and its maintenance tasks? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final tasks = await ref.read(repositoryProvider).getTasks();
    for (final task in tasks.where((task) => task.equipmentId == item.id)) {
      await NotificationService.instance.cancelTask(task.id);
    }
    await ref.read(repositoryProvider).deleteEquipment(item.id);
    refreshRecords(ref);
  }

  Future<void> _showEquipmentDetails(Equipment item) async {
    final tasks = await ref.read(repositoryProvider).getTasks();
    if (!mounted) return;
    final linked = tasks.where((task) => task.equipmentId == item.id).toList();
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(item.name),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(item.category),
              if (item.brand.isNotEmpty) Text('Brand: ${item.brand}'),
              if (item.model.isNotEmpty) Text('Model: ${item.model}'),
              if (item.serialNumber.isNotEmpty)
                Text('Serial number: ${item.serialNumber}'),
              if (item.description.isNotEmpty) Text(item.description),
              const SizedBox(height: 16),
              Text(
                'Maintenance tasks (${linked.length})',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              ...linked.map(
                (task) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(task.title),
                  subtitle: Text('${_date(task.dueDate)} · ${task.status}'),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

IconData _equipmentIcon(String category) => switch (category) {
  'Tractor' => Icons.agriculture,
  'Harvester' => Icons.grass,
  'Water Pump' => Icons.water_drop_outlined,
  'Sprayer' => Icons.opacity,
  _ => Icons.handyman_outlined,
};

class _EquipmentForm extends StatefulWidget {
  const _EquipmentForm({this.existing});

  final Equipment? existing;

  @override
  State<_EquipmentForm> createState() => _EquipmentFormState();
}

class _EquipmentFormState extends State<_EquipmentForm> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.existing?.name);
  late final _brand = TextEditingController(text: widget.existing?.brand);
  late final _model = TextEditingController(text: widget.existing?.model);
  late final _serial = TextEditingController(
    text: widget.existing?.serialNumber,
  );
  late final _description = TextEditingController(
    text: widget.existing?.description,
  );
  late String _category = widget.existing?.category ?? _categories.first;
  late DateTime? _purchaseDate = widget.existing?.purchaseDate;

  @override
  void dispose() {
    _name.dispose();
    _brand.dispose();
    _model.dispose();
    _serial.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.existing == null ? 'Add equipment' : 'Edit equipment'),
    content: SizedBox(
      width: 440,
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(
                  labelText: 'Equipment name *',
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Enter a name'
                    : null,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _category,
                decoration: const InputDecoration(labelText: 'Category'),
                items: _categories
                    .map(
                      (value) =>
                          DropdownMenuItem(value: value, child: Text(value)),
                    )
                    .toList(),
                onChanged: (value) => setState(() => _category = value!),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _brand,
                decoration: const InputDecoration(labelText: 'Brand'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _model,
                decoration: const InputDecoration(labelText: 'Model'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _serial,
                decoration: const InputDecoration(labelText: 'Serial number'),
              ),
              const SizedBox(height: 12),
              InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () async {
                  final selected = await showDatePicker(
                    context: context,
                    initialDate: _purchaseDate ?? DateTime.now(),
                    firstDate: DateTime(1950),
                    lastDate: DateTime.now(),
                  );
                  if (selected != null) {
                    setState(() => _purchaseDate = selected);
                  }
                },
                child: InputDecorator(
                  decoration: const InputDecoration(labelText: 'Purchase date'),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _purchaseDate == null
                              ? 'Not set'
                              : _date(_purchaseDate!),
                        ),
                      ),
                      const Icon(Icons.calendar_today_outlined, size: 18),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _description,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Description'),
              ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          if (!_formKey.currentState!.validate()) return;
          final now = DateTime.now();
          final old = widget.existing;
          Navigator.pop(
            context,
            Equipment(
              id: old?.id ?? _uuid.v4(),
              name: _name.text.trim(),
              category: _category,
              brand: _brand.text.trim(),
              model: _model.text.trim(),
              serialNumber: _serial.text.trim(),
              purchaseDate: _purchaseDate,
              description: _description.text.trim(),
              createdAt: old?.createdAt ?? now,
              updatedAt: now,
            ),
          );
        },
        child: const Text('Save'),
      ),
    ],
  );
}

class TasksScreen extends ConsumerStatefulWidget {
  const TasksScreen({super.key});

  @override
  ConsumerState<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends ConsumerState<TasksScreen> {
  final _search = TextEditingController();
  String _filter = 'All';
  String _sort = 'Nearest due';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Maintenance tasks'),
      actions: [
        PopupMenuButton<String>(
          tooltip: 'Sort tasks',
          icon: const Icon(Icons.sort),
          onSelected: (value) => setState(() => _sort = value),
          itemBuilder: (context) => const [
            PopupMenuItem(value: 'Nearest due', child: Text('Nearest due')),
            PopupMenuItem(
              value: 'Highest priority',
              child: Text('Highest priority'),
            ),
            PopupMenuItem(
              value: 'Recently created',
              child: Text('Recently created'),
            ),
          ],
        ),
      ],
    ),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: () => _editTask(context),
      icon: const Icon(Icons.add),
      label: const Text('Add task'),
    ),
    body: _loadingOrError2(
      ref.watch(tasksProvider),
      ref.watch(equipmentProvider),
      (records) {
        final tasks = records.$1;
        final equipment = records.$2;
        final now = DateTime.now();
        final query = _search.text.trim().toLowerCase();
        final filtered = tasks.where((task) {
          final machine = equipment.where(
            (item) => item.id == task.equipmentId,
          );
          final machineName = machine.isEmpty ? '' : machine.first.name;
          final matchQuery =
              query.isEmpty ||
              '${task.title} $machineName'.toLowerCase().contains(query);
          final matchFilter = switch (_filter) {
            'Pending' => !task.isCompleted,
            'Completed' => task.isCompleted,
            'Overdue' => task.isOverdueAt(now),
            'Upcoming' =>
              !task.isCompleted &&
                  !task.isOverdueAt(now) &&
                  task.dueDate.isBefore(now.add(const Duration(days: 8))),
            _ => true,
          };
          return matchQuery && matchFilter;
        }).toList();
        filtered.sort((a, b) {
          if (_sort == 'Recently created') {
            return b.createdAt.compareTo(a.createdAt);
          }
          if (_sort == 'Highest priority') {
            const rank = {'High': 0, 'Medium': 1, 'Low': 2};
            final diff = (rank[a.priority] ?? 1).compareTo(
              rank[b.priority] ?? 1,
            );
            if (diff != 0) return diff;
          }
          return a.dueDate.compareTo(b.dueDate);
        });
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
              child: TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  hintText: 'Search tasks or equipment',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
            ),
            SizedBox(
              height: 52,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                children: ['All', 'Pending', 'Completed', 'Overdue', 'Upcoming']
                    .map(
                      (filter) => Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: ChoiceChip(
                          label: Text(filter),
                          selected: _filter == filter,
                          onSelected: (_) => setState(() => _filter = filter),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
            Expanded(
              child: filtered.isEmpty
                  ? const Center(
                      child: _EmptyCard(
                        icon: Icons.event_note_outlined,
                        message: 'No tasks match this view. Add a task to get started.',
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                      itemCount: filtered.length,
                      itemBuilder: (context, index) => _MaintenanceCard(
                        task: filtered[index],
                        equipment: equipment,
                        onEdit: () =>
                            _editTask(context, existing: filtered[index]),
                        onDelete: () => _deleteTask(filtered[index]),
                      ),
                    ),
            ),
          ],
        );
      },
    ),
  );

  Future<void> _editTask(
    BuildContext context, {
    MaintenanceTask? existing,
  }) async {
    final equipment = await ref.read(repositoryProvider).getEquipment();
    if (!context.mounted) return;
    if (equipment.isEmpty) {
      _message(context, 'Add equipment before creating a maintenance task.');
      return;
    }
    final task = await showDialog<MaintenanceTask>(
      context: context,
      builder: (context) => _TaskForm(equipment: equipment, existing: existing),
    );
    if (task == null || !mounted) return;
    await ref.read(repositoryProvider).saveTask(task);
    final machine = equipment.firstWhere((item) => item.id == task.equipmentId);
    await NotificationService.instance.scheduleTask(task, machine);
    refreshRecords(ref);
    if (context.mounted) _message(context, 'Maintenance task saved.');
  }

  Future<void> _deleteTask(MaintenanceTask task) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete task?'),
        content: Text('Delete "${task.title}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await NotificationService.instance.cancelTask(task.id);
    await ref.read(repositoryProvider).deleteTask(task.id);
    refreshRecords(ref);
  }
}

class OverdueScreen extends ConsumerWidget {
  const OverdueScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('Overdue maintenance')),
    body: _loadingOrError2(
      ref.watch(tasksProvider),
      ref.watch(equipmentProvider),
      (records) {
        final now = DateTime.now();
        final overdue =
            records.$1.where((task) => task.isOverdueAt(now)).toList()
              ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
        if (overdue.isEmpty) {
          return const Center(
            child: _EmptyCard(
              icon: Icons.check_circle_outline,
              message: 'No overdue tasks. Everything is on schedule.',
            ),
          );
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: overdue
              .map(
                (task) => _MaintenanceCard(task: task, equipment: records.$2),
              )
              .toList(),
        );
      },
    ),
  );
}

class _TaskForm extends StatefulWidget {
  const _TaskForm({required this.equipment, this.existing});

  final List<Equipment> equipment;
  final MaintenanceTask? existing;

  @override
  State<_TaskForm> createState() => _TaskFormState();
}

class _TaskFormState extends State<_TaskForm> {
  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.existing?.title);
  late final _description = TextEditingController(
    text: widget.existing?.description,
  );
  late final _notes = TextEditingController(text: widget.existing?.notes);
  late String _equipmentId =
      widget.existing?.equipmentId ?? widget.equipment.first.id;
  late String _priority = widget.existing?.priority ?? 'Medium';
  late DateTime _dueDate = widget.existing?.dueDate ?? DateTime.now();

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.existing == null ? 'Schedule maintenance' : 'Edit task'),
    content: SizedBox(
      width: 440,
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _title,
                decoration: const InputDecoration(labelText: 'Task title *'),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Enter a title'
                    : null,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _equipmentId,
                decoration: const InputDecoration(labelText: 'Equipment'),
                items: widget.equipment
                    .map(
                      (item) => DropdownMenuItem(
                        value: item.id,
                        child: Text(item.name, overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .toList(),
                onChanged: (value) => setState(() => _equipmentId = value!),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _description,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Description'),
              ),
              const SizedBox(height: 12),
              InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () async {
                  final selected = await showDatePicker(
                    context: context,
                    initialDate: _dueDate,
                    firstDate: DateTime(2000),
                    lastDate: DateTime(2100),
                  );
                  if (selected != null) setState(() => _dueDate = selected);
                },
                child: InputDecorator(
                  decoration: const InputDecoration(labelText: 'Due date'),
                  child: Row(
                    children: [
                      Expanded(child: Text(_date(_dueDate))),
                      const Icon(Icons.calendar_today_outlined, size: 18),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _priority,
                decoration: const InputDecoration(labelText: 'Priority'),
                items: _priorities
                    .map(
                      (value) =>
                          DropdownMenuItem(value: value, child: Text(value)),
                    )
                    .toList(),
                onChanged: (value) => setState(() => _priority = value!),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _notes,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Additional notes',
                ),
              ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          if (!_formKey.currentState!.validate()) return;
          final old = widget.existing;
          Navigator.pop(
            context,
            MaintenanceTask(
              id: old?.id ?? _uuid.v4(),
              equipmentId: _equipmentId,
              title: _title.text.trim(),
              description: _description.text.trim(),
              dueDate: DateTime(_dueDate.year, _dueDate.month, _dueDate.day),
              priority: _priority,
              status: old?.status ?? 'Pending',
              notes: _notes.text.trim(),
              createdAt: old?.createdAt ?? DateTime.now(),
              completedAt: old?.completedAt,
            ),
          );
        },
        child: const Text('Save'),
      ),
    ],
  );
}

class _MaintenanceCard extends ConsumerWidget {
  const _MaintenanceCard({
    required this.task,
    required this.equipment,
    this.onEdit,
    this.onDelete,
  });

  final MaintenanceTask task;
  final List<Equipment> equipment;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final matching = equipment.where((item) => item.id == task.equipmentId);
    final machineName = matching.isEmpty
        ? 'Equipment removed'
        : matching.first.name;
    final overdue = task.isOverdueAt(DateTime.now());
    final statusColor = task.isCompleted
        ? const Color(0xFF4A8655)
        : overdue
        ? const Color(0xFFB34335)
        : const Color(0xFF3977A5);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(15, 13, 6, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    task.title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                ),
                if (onEdit != null || onDelete != null)
                  PopupMenuButton<String>(
                    onSelected: (value) {
                      if (value == 'edit') onEdit?.call();
                      if (value == 'delete') onDelete?.call();
                    },
                    itemBuilder: (context) => const [
                      PopupMenuItem(value: 'edit', child: Text('Edit')),
                      PopupMenuItem(value: 'delete', child: Text('Delete')),
                    ],
                  ),
              ],
            ),
            Text(machineName, style: TextStyle(color: Colors.grey.shade700)),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _Badge(label: _date(task.dueDate), color: statusColor),
                _Badge(
                  label: '${task.priority} priority',
                  color: _priorityColor(task.priority),
                ),
                if (overdue)
                  _Badge(
                    label: '${task.daysOverdueAt(DateTime.now())}d overdue',
                    color: const Color(0xFFB34335),
                  )
                else
                  _Badge(label: task.status, color: statusColor),
              ],
            ),
            if (!task.isCompleted)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => _setCompleted(context, ref, true),
                  icon: const Icon(Icons.check_circle_outline),
                  label: const Text('Complete'),
                ),
              )
            else
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => _setCompleted(context, ref, false),
                  icon: const Icon(Icons.undo),
                  label: const Text('Reopen'),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _setCompleted(
    BuildContext context,
    WidgetRef ref,
    bool completed,
  ) async {
    if (completed) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Complete this task?'),
          content: Text('Mark "${task.title}" as completed?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Not yet'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Complete'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }
    if (!context.mounted) return;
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
    final repository = ref.read(repositoryProvider);
    await repository.saveTask(updated);
    if (completed) {
      await NotificationService.instance.cancelTask(task.id);
    } else {
      final machines = await repository.getEquipment();
      final match = machines.where((item) => item.id == task.equipmentId);
      if (match.isNotEmpty) {
        await NotificationService.instance.scheduleTask(updated, match.first);
      }
    }
    refreshRecords(ref);
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600),
    ),
  );
}

Color _priorityColor(String priority) => switch (priority) {
  'High' => const Color(0xFFB34335),
  'Low' => const Color(0xFF4A8655),
  _ => const Color(0xFFBE7426),
};

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('Settings')),
    body: _loadingOrError(ref.watch(preferencesProvider), (prefs) {
      final enabled = prefs.getBool('reminders_enabled') ?? false;
      final before = prefs.getBool('reminder_day_before') ?? true;
      final due = prefs.getBool('reminder_due_date') ?? true;
      final daily = prefs.getBool('daily_overdue_reminder') ?? false;
      final reminderTime = prefs.getString('reminder_time') ?? '08:00';
      return ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Maintenance reminders'),
                  subtitle: const Text('Allow scheduled local notifications'),
                  value: enabled,
                  onChanged: (value) => _setPreference(
                    context,
                    ref,
                    prefs,
                    'reminders_enabled',
                    value,
                  ),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('One day before'),
                  value: before,
                  onChanged: enabled
                      ? (value) => _setPreference(
                          context,
                          ref,
                          prefs,
                          'reminder_day_before',
                          value,
                        )
                      : null,
                ),
                SwitchListTile(
                  title: const Text('On the due date'),
                  value: due,
                  onChanged: enabled
                      ? (value) => _setPreference(
                          context,
                          ref,
                          prefs,
                          'reminder_due_date',
                          value,
                        )
                      : null,
                ),
                SwitchListTile(
                  title: const Text('Daily overdue reminder'),
                  value: daily,
                  onChanged: enabled
                      ? (value) => _setPreference(
                          context,
                          ref,
                          prefs,
                          'daily_overdue_reminder',
                          value,
                        )
                      : null,
                ),
                ListTile(
                  title: const Text('Reminder time'),
                  subtitle: Text(reminderTime),
                  trailing: const Icon(Icons.schedule),
                  enabled: enabled,
                  onTap: enabled
                      ? () async {
                          final selected = await showTimePicker(
                            context: context,
                            initialTime: TimeOfDay(
                              hour: int.parse(reminderTime.split(':')[0]),
                              minute: int.parse(reminderTime.split(':')[1]),
                            ),
                          );
                          if (selected == null) return;
                          await prefs.setString(
                            'reminder_time',
                            '${selected.hour.toString().padLeft(2, '0')}:${selected.minute.toString().padLeft(2, '0')}',
                          );
                          await _rescheduleAll(ref);
                          ref.invalidate(preferencesProvider);
                        }
                      : null,
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Card(
            child: Column(
              children: [
                const ListTile(
                  leading: Icon(Icons.info_outline),
                  title: Text('Farm Maintenance Planner'),
                  subtitle: Text(
                    'Offline equipment care, organized. Version 1.0.0',
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.storage_outlined),
                  title: const Text('Local data storage'),
                  subtitle: const Text(
                    'Equipment and task records stay on this device.',
                  ),
                  onTap: () => _message(
                    context,
                    'Your records are stored in the local app database.',
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(
                    Icons.delete_sweep_outlined,
                    color: Colors.red,
                  ),
                  title: const Text('Clear application data'),
                  textColor: Colors.red,
                  onTap: () => _clearData(context, ref),
                ),
              ],
            ),
          ),
        ],
      );
    }),
  );

  Future<void> _setPreference(
    BuildContext context,
    WidgetRef ref,
    SharedPreferences prefs,
    String key,
    bool value,
  ) async {
    if (key == 'reminders_enabled' && value) {
      final granted = await NotificationService.instance.requestPermission();
      if (!granted) {
        if (context.mounted) {
          _message(context, 'Notification permission was not granted.');
        }
        return;
      }
    }
    await prefs.setBool(key, value);
    if (!value && key == 'reminders_enabled') {
      await NotificationService.instance.cancelAll();
    } else {
      await _rescheduleAll(ref);
    }
    ref.invalidate(preferencesProvider);
  }

  Future<void> _rescheduleAll(WidgetRef ref) async {
    final repository = ref.read(repositoryProvider);
    final tasks = await repository.getTasks();
    final equipment = await repository.getEquipment();
    for (final task in tasks.where((task) => !task.isCompleted)) {
      final matches = equipment.where((item) => item.id == task.equipmentId);
      if (matches.isNotEmpty) {
        await NotificationService.instance.scheduleTask(task, matches.first);
      }
    }
    await NotificationService.instance.scheduleDailyOverdueReminder();
  }

  Future<void> _clearData(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear all app data?'),
        content: const Text(
          'This permanently deletes all equipment and maintenance history from this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clear data'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await NotificationService.instance.cancelAll();
    await AppDatabase.instance.clearAll();
    refreshRecords(ref);
    if (context.mounted) _message(context, 'Application records cleared.');
  }
}
