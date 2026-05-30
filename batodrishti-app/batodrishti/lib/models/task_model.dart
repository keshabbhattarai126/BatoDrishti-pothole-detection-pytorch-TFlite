enum TaskStatus {
  assigned('assigned'),
  inProgress('in_progress'),
  completed('completed');

  const TaskStatus(this.value);
  final String value;

  static TaskStatus fromValue(String value) {
    return TaskStatus.values.firstWhere(
      (status) => status.value == value,
      orElse: () => TaskStatus.assigned,
    );
  }
}

class TaskModel {
  const TaskModel({
    required this.id,
    required this.createdBy,
    required this.assignedTo,
    required this.description,
    required this.routeName,
    required this.status,
    required this.createdAt,
  });

  final String id;
  final String createdBy;
  final String assignedTo;
  final String description;
  final String routeName;
  final TaskStatus status;
  final DateTime createdAt;

  factory TaskModel.fromMap(String id, Map<dynamic, dynamic> map) {
    return TaskModel(
      id: id,
      createdBy: '${map['created_by'] ?? ''}',
      assignedTo: '${map['assigned_to'] ?? ''}',
      description: '${map['description'] ?? ''}',
      routeName: '${map['route_name'] ?? ''}',
      status: TaskStatus.fromValue(
        '${map['status'] ?? TaskStatus.assigned.value}',
      ),
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        int.tryParse('${map['created_at'] ?? 0}') ?? 0,
      ),
    );
  }

  Map<String, Object?> toMap() {
    return {
      'created_by': createdBy,
      'assigned_to': assignedTo,
      'description': description,
      'route_name': routeName,
      'status': status.value,
      'created_at': createdAt.millisecondsSinceEpoch,
    };
  }
}
