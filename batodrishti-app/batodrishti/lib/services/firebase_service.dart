import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import '../models/app_user.dart';
import '../models/pothole_detection.dart';
import '../models/task_model.dart';

class FirebaseService {
  FirebaseService({FirebaseAuth? auth, http.Client? client})
    : auth = auth ?? FirebaseAuth.instance,
      _client = client ?? http.Client();

  static const databaseUrl = 'https://batodristi-default-rtdb.firebaseio.com';
  static const firebaseApiKey = 'AIzaSyDs_xm7aZpvaRAlq4sR9f2nnGJGJ4r5PX0';

  final FirebaseAuth auth;
  final http.Client _client;

  Stream<User?> authChanges() => auth.authStateChanges();

  Future<AppUser?> currentAppUser() async {
    final user = auth.currentUser;
    if (user == null) return null;
    return fetchUser(user.uid);
  }

  Future<AppUser?> fetchUser(String uid) async {
    final value = await _get('users/$uid');
    if (value is! Map) return null;
    return AppUser.fromMap(uid, value);
  }

  Future<AppUser> signIn(String email, String password) async {
    final credential = await auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final user = credential.user;
    if (user == null) throw Exception('Login failed. Please try again.');

    final appUser = await fetchUser(user.uid);
    if (appUser == null) {
      await auth.signOut();
      throw Exception('No role profile found for this account.');
    }
    if (!appUser.isActive) {
      await auth.signOut();
      throw Exception('This account is disabled. Contact the administrator.');
    }
    return appUser;
  }

  Future<AppUser> signUp({
    required String email,
    required String password,
    required String name,
    required UserRole role,
  }) async {
    final credential = await auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final firebaseUser = credential.user;
    if (firebaseUser == null) {
      throw Exception('Signup failed. Please try again.');
    }

    final appUser = AppUser(
      id: firebaseUser.uid,
      email: email.trim(),
      name: name.trim(),
      role: role,
      createdAt: DateTime.now(),
      status: AccountStatus.active,
    );
    await _put('users/${firebaseUser.uid}', appUser.toMap());
    return appUser;
  }

  Future<void> createManagedUser({
    required String email,
    required String password,
    required String name,
    required UserRole role,
  }) async {
    final response = await _client.post(
      Uri.parse(
        'https://identitytoolkit.googleapis.com/v1/accounts:signUp',
      ).replace(queryParameters: {'key': firebaseApiKey}),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'email': email.trim(),
        'password': password,
        'returnSecureToken': false,
      }),
    );
    final value = _decode(response);
    if (value is! Map || value['localId'] is! String) {
      throw Exception('Firebase Auth did not return a user id.');
    }
    final uid = value['localId'] as String;
    final appUser = AppUser(
      id: uid,
      email: email.trim(),
      name: name.trim(),
      role: role,
      createdAt: DateTime.now(),
      status: AccountStatus.active,
    );
    await _put('users/$uid', appUser.toMap());
  }

  Future<void> signOut() => auth.signOut();

  Stream<List<AppUser>> watchUsers() {
    return Stream<void>.periodic(
      const Duration(seconds: 2),
    ).asyncMap((_) => _fetchUsers()).asBroadcastStream();
  }

  Stream<List<AppUser>> watchFieldWorkers() {
    return watchUsers().map(
      (users) => users
          .where((user) => user.role == UserRole.fieldWorker && user.isActive)
          .toList(),
    );
  }

  Future<List<AppUser>> _fetchUsers() async {
    final value = await _get('users');
    if (value is! Map) return <AppUser>[];
    return value.entries
        .where((entry) => entry.value is Map)
        .map((entry) => AppUser.fromMap('${entry.key}', entry.value as Map))
        .toList()
      ..sort((a, b) => a.name.compareTo(b.name));
  }

  Future<void> upsertUser(AppUser user) {
    return _put('users/${user.id}', user.toMap());
  }

  Future<void> deleteUserProfile(String uid) {
    return _delete('users/$uid');
  }

  Stream<List<TaskModel>> watchTasks({String? assignedTo}) {
    return Stream<void>.periodic(
      const Duration(seconds: 2),
    ).asyncMap((_) => _fetchTasks(assignedTo: assignedTo)).asBroadcastStream();
  }

  Future<List<TaskModel>> _fetchTasks({String? assignedTo}) async {
    final value = await _get('tasks');
    if (value is! Map) return <TaskModel>[];
    final tasks = value.entries
        .where((entry) => entry.value is Map)
        .map((entry) => TaskModel.fromMap('${entry.key}', entry.value as Map))
        .where((task) => assignedTo == null || task.assignedTo == assignedTo)
        .toList();
    tasks.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return tasks;
  }

  Future<void> createTask({
    required String createdBy,
    required String assignedTo,
    required String description,
    required String routeName,
  }) async {
    final key = await _postKey('tasks', {});
    final task = TaskModel(
      id: key,
      createdBy: createdBy,
      assignedTo: assignedTo,
      description: description.trim(),
      routeName: routeName.trim(),
      status: TaskStatus.assigned,
      createdAt: DateTime.now(),
    );
    await _put('tasks/$key', task.toMap());
  }

  Future<void> updateTaskStatus(String taskId, TaskStatus status) {
    return _patch('tasks/$taskId', {'status': status.value});
  }

  Future<void> deleteTask(String taskId) {
    return _delete('tasks/$taskId');
  }

  Future<void> saveDetection(PotholeDetection detection) {
    return _put('pothole_detections/${detection.id}', detection.toMap());
  }

  Future<dynamic> _get(String path) async {
    final response = await _client.get(await _uri(path));
    return _decode(response);
  }

  Future<void> _put(String path, Object? body) async {
    final response = await _client.put(
      await _uri(path),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );
    _decode(response);
  }

  Future<String> _postKey(String path, Object? body) async {
    final response = await _client.post(
      await _uri(path),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );
    final value = _decode(response);
    if (value is Map && value['name'] is String) return value['name'] as String;
    throw Exception('Firebase did not return a generated key.');
  }

  Future<void> _patch(String path, Object? body) async {
    final response = await _client.patch(
      await _uri(path),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );
    _decode(response);
  }

  Future<void> _delete(String path) async {
    final response = await _client.delete(await _uri(path));
    _decode(response);
  }

  Future<Uri> _uri(String path) async {
    final token = await auth.currentUser?.getIdToken();
    if (token == null) throw Exception('You must be logged in.');
    return Uri.parse(
      '$databaseUrl/$path.json',
    ).replace(queryParameters: {'auth': token});
  }

  dynamic _decode(http.Response response) {
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Firebase request failed: ${response.body}');
    }
    if (response.body.isEmpty || response.body == 'null') return null;
    return jsonDecode(response.body);
  }
}
