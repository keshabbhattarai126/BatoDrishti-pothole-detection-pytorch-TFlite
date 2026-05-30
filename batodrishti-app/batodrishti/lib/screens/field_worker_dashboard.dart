import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/task_model.dart';
import '../services/auth_state.dart';
import '../services/firebase_service.dart';
import 'camera_session_screen.dart';

class FieldWorkerDashboard extends StatelessWidget {
  const FieldWorkerDashboard({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthState>();
    final firebase = context.read<FirebaseService>();
    final user = auth.user!;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Field Worker Dashboard'),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            onPressed: auth.signOut,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: StreamBuilder<List<TaskModel>>(
        stream: firebase.watchTasks(assignedTo: user.id),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final tasks = snapshot.data!;
          if (tasks.isEmpty) {
            return const Center(child: Text('No assigned tasks yet.'));
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: tasks.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final task = tasks[index];
              return Card(
                child: ListTile(
                  title: Text(task.description),
                  subtitle: Text('ID: ${task.id}\nRoute: ${task.routeName}'),
                  isThreeLine: true,
                  trailing: task.status == TaskStatus.completed
                      ? const Chip(label: Text('completed'))
                      : FilledButton.icon(
                          onPressed: () async {
                            await firebase.updateTaskStatus(
                              task.id,
                              TaskStatus.inProgress,
                            );
                            if (!context.mounted) return;
                            await Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => CameraSessionScreen(task: task),
                              ),
                            );
                          },
                          icon: const Icon(Icons.videocam),
                          label: Text(
                            task.status == TaskStatus.inProgress
                                ? 'Resume'
                                : 'Start',
                          ),
                        ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
