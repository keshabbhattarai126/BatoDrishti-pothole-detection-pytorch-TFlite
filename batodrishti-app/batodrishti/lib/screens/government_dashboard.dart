import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/task_model.dart';
import '../services/auth_state.dart';
import '../services/firebase_service.dart';

class GovernmentDashboard extends StatefulWidget {
  const GovernmentDashboard({super.key});

  @override
  State<GovernmentDashboard> createState() => _GovernmentDashboardState();
}

class _GovernmentDashboardState extends State<GovernmentDashboard> {
  TaskStatus? _filter;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthState>();
    final firebase = context.read<FirebaseService>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Government Dashboard'),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            onPressed: auth.signOut,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showTaskSheet(context),
        icon: const Icon(Icons.assignment_add),
        label: const Text('New task'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _SectionHeader(
            title: 'Accounts',
            action: TextButton.icon(
              onPressed: () => _showUserSheet(context),
              icon: const Icon(Icons.person_add_alt_1),
              label: const Text('Create user'),
            ),
          ),
          StreamBuilder<List<AppUser>>(
            stream: firebase.watchUsers(),
            builder: (context, snapshot) {
              if (snapshot.hasError) return Text('Error: ${snapshot.error}');
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: snapshot.data!
                    .map(
                      (user) => _UserCard(
                        user: user,
                        onEdit: () => _showUserSheet(context, user: user),
                        onDelete: () => firebase.deleteUserProfile(user.id),
                      ),
                    )
                    .toList(),
              );
            },
          ),
          const SizedBox(height: 24),
          _SectionHeader(
            title: 'Tasks',
            action: DropdownButton<TaskStatus?>(
              value: _filter,
              hint: const Text('All status'),
              items: const [
                DropdownMenuItem(value: null, child: Text('All status')),
                DropdownMenuItem(
                  value: TaskStatus.assigned,
                  child: Text('Assigned'),
                ),
                DropdownMenuItem(
                  value: TaskStatus.inProgress,
                  child: Text('In progress'),
                ),
                DropdownMenuItem(
                  value: TaskStatus.completed,
                  child: Text('Completed'),
                ),
              ],
              onChanged: (value) => setState(() => _filter = value),
            ),
          ),
          StreamBuilder<List<TaskModel>>(
            stream: firebase.watchTasks(),
            builder: (context, snapshot) {
              if (snapshot.hasError) return Text('Error: ${snapshot.error}');
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final tasks = snapshot.data!
                  .where((task) => _filter == null || task.status == _filter)
                  .toList();
              if (tasks.isEmpty) {
                return const _EmptyState('No tasks match this filter.');
              }
              return Column(
                children: tasks
                    .map(
                      (task) => Card(
                        child: ListTile(
                          title: Text(task.description),
                          subtitle: Text(
                            '${task.routeName}\nAssigned to: ${task.assignedTo}',
                          ),
                          isThreeLine: true,
                          trailing: Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            children: [
                              Chip(label: Text(task.status.value)),
                              IconButton(
                                tooltip: 'Delete task',
                                onPressed: () => firebase.deleteTask(task.id),
                                icon: const Icon(Icons.delete_outline),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                    .toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  Future<void> _showUserSheet(BuildContext context, {AppUser? user}) async {
    final name = TextEditingController(text: user?.name ?? '');
    final email = TextEditingController(text: user?.email ?? '');
    final password = TextEditingController();
    var role = user?.role ?? UserRole.fieldWorker;
    var status = user?.status ?? AccountStatus.active;
    final firebase = context.read<FirebaseService>();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            MediaQuery.of(context).viewInsets.bottom + 16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                user == null ? 'Create account' : 'Update profile',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: name,
                decoration: const InputDecoration(labelText: 'Name'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: email,
                enabled: user == null,
                decoration: const InputDecoration(labelText: 'Email'),
              ),
              if (user == null) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: password,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Password'),
                ),
              ],
              const SizedBox(height: 12),
              DropdownButtonFormField<UserRole>(
                initialValue: role,
                decoration: const InputDecoration(labelText: 'Role'),
                items: const [
                  DropdownMenuItem(
                    value: UserRole.fieldWorker,
                    child: Text('Field worker'),
                  ),
                  DropdownMenuItem(
                    value: UserRole.governmentOfficer,
                    child: Text('Government officer'),
                  ),
                ],
                onChanged: (value) => setSheetState(() => role = value ?? role),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<AccountStatus>(
                initialValue: status,
                decoration: const InputDecoration(labelText: 'Status'),
                items: const [
                  DropdownMenuItem(
                    value: AccountStatus.active,
                    child: Text('Active'),
                  ),
                  DropdownMenuItem(
                    value: AccountStatus.disabled,
                    child: Text('Disabled'),
                  ),
                ],
                onChanged: (value) =>
                    setSheetState(() => status = value ?? status),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () async {
                  if (user == null) {
                    await firebase.createManagedUser(
                      email: email.text,
                      password: password.text,
                      name: name.text,
                      role: role,
                    );
                  } else {
                    await firebase.upsertUser(
                      AppUser(
                        id: user.id,
                        email: user.email,
                        name: name.text,
                        role: role,
                        createdAt: user.createdAt,
                        status: status,
                      ),
                    );
                  }
                  if (context.mounted) Navigator.pop(context);
                },
                child: Text(user == null ? 'Create' : 'Save'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showTaskSheet(BuildContext context) async {
    final description = TextEditingController();
    final route = TextEditingController();
    String? assignedTo;
    final firebase = context.read<FirebaseService>();
    final officerId = context.read<AuthState>().user!.id;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => StreamBuilder<List<AppUser>>(
        stream: firebase.watchFieldWorkers(),
        builder: (context, snapshot) {
          final workers = snapshot.data ?? const <AppUser>[];
          assignedTo ??= workers.isEmpty ? null : workers.first.id;
          return StatefulBuilder(
            builder: (context, setSheetState) => Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                16,
                16,
                MediaQuery.of(context).viewInsets.bottom + 16,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Create task',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: description,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'Description'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: route,
                    decoration: const InputDecoration(
                      labelText: 'Route name',
                      hintText: 'Koteshwor to Kalanki',
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: assignedTo,
                    decoration: const InputDecoration(labelText: 'Assign to'),
                    items: workers
                        .map(
                          (worker) => DropdownMenuItem(
                            value: worker.id,
                            child: Text(worker.name),
                          ),
                        )
                        .toList(),
                    onChanged: (value) =>
                        setSheetState(() => assignedTo = value),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: assignedTo == null
                        ? null
                        : () async {
                            await firebase.createTask(
                              createdBy: officerId,
                              assignedTo: assignedTo!,
                              description: description.text,
                              routeName: route.text,
                            );
                            if (context.mounted) Navigator.pop(context);
                          },
                    child: const Text('Assign task'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.action});

  final String title;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(title, style: Theme.of(context).textTheme.titleLarge),
        ),
        action,
      ],
    );
  }
}

class _UserCard extends StatelessWidget {
  const _UserCard({
    required this.user,
    required this.onEdit,
    required this.onDelete,
  });

  final AppUser user;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 320,
      child: Card(
        child: ListTile(
          leading: CircleAvatar(
            child: Text(user.name.isEmpty ? '?' : user.name[0]),
          ),
          title: Text(user.name),
          subtitle: Text(
            '${user.email}\n${user.role.value} • ${user.status.value}',
          ),
          isThreeLine: true,
          trailing: PopupMenuButton<String>(
            onSelected: (value) => value == 'edit' ? onEdit() : onDelete(),
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'edit', child: Text('Edit')),
              PopupMenuItem(value: 'delete', child: Text('Delete profile')),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Center(child: Text(message)),
    );
  }
}
