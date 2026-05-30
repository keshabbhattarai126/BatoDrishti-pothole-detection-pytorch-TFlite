import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/app_user.dart';
import 'firebase_service.dart';

export '../models/app_user.dart';

class AuthState extends ChangeNotifier {
  AuthState(this._firebase) {
    _sub = _firebase.authChanges().listen((firebaseUser) async {
      if (firebaseUser == null) {
        user = null;
        isLoading = false;
        notifyListeners();
        return;
      }
      user = await _firebase.fetchUser(firebaseUser.uid);
      isLoading = false;
      notifyListeners();
    });
  }

  final FirebaseService _firebase;
  late final StreamSubscription _sub;

  AppUser? user;
  bool isLoading = true;
  bool isBusy = false;
  String? error;

  Future<void> signIn(String email, String password) async {
    await _run(() async {
      user = await _firebase.signIn(email, password);
    });
  }

  Future<void> signUp({
    required String email,
    required String password,
    required String name,
    required UserRole role,
  }) async {
    await _run(() async {
      user = await _firebase.signUp(
        email: email,
        password: password,
        name: name,
        role: role,
      );
    });
  }

  Future<void> signOut() async {
    await _firebase.signOut();
    user = null;
    notifyListeners();
  }

  Future<void> _run(Future<void> Function() task) async {
    isBusy = true;
    error = null;
    notifyListeners();
    try {
      await task();
    } catch (exception) {
      error = exception.toString().replaceFirst('Exception: ', '');
    } finally {
      isBusy = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}
