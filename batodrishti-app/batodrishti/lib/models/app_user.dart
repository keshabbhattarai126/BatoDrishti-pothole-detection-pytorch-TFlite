enum UserRole {
  governmentOfficer('government_officer'),
  fieldWorker('field_worker');

  const UserRole(this.value);
  final String value;

  static UserRole fromValue(String value) {
    return UserRole.values.firstWhere(
      (role) => role.value == value,
      orElse: () => UserRole.fieldWorker,
    );
  }
}

enum AccountStatus {
  active('active'),
  disabled('disabled');

  const AccountStatus(this.value);
  final String value;
}

class AppUser {
  const AppUser({
    required this.id,
    required this.email,
    required this.name,
    required this.role,
    required this.createdAt,
    required this.status,
  });

  final String id;
  final String email;
  final String name;
  final UserRole role;
  final DateTime createdAt;
  final AccountStatus status;

  bool get isActive => status == AccountStatus.active;

  factory AppUser.fromMap(String id, Map<dynamic, dynamic> map) {
    return AppUser(
      id: id,
      email: '${map['email'] ?? ''}',
      name: '${map['name'] ?? ''}',
      role: UserRole.fromValue('${map['role'] ?? UserRole.fieldWorker.value}'),
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        int.tryParse('${map['created_at'] ?? 0}') ?? 0,
      ),
      status:
          '${map['status'] ?? AccountStatus.active.value}' ==
              AccountStatus.disabled.value
          ? AccountStatus.disabled
          : AccountStatus.active,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'email': email,
      'name': name,
      'role': role.value,
      'created_at': createdAt.millisecondsSinceEpoch,
      'status': status.value,
    };
  }
}
