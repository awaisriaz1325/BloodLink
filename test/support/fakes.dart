import 'dart:async';

import 'package:bloodlink/core/storage/local_settings.dart';
import 'package:bloodlink/features/auth/domain/app_user.dart';
import 'package:bloodlink/features/auth/domain/auth_failure.dart';
import 'package:bloodlink/features/auth/domain/auth_repository.dart';
import 'package:bloodlink/features/profile/domain/profile_repository.dart';
import 'package:bloodlink/features/profile/domain/user_profile.dart';
import 'package:material_ui/material_ui.dart';

/// In-memory [LocalSettings] for tests.
class FakeLocalSettings implements LocalSettings {
  FakeLocalSettings({
    this.onboardingSeen = false,
    this.themeMode = ThemeMode.system,
  });

  @override
  bool onboardingSeen;

  @override
  ThemeMode themeMode;

  @override
  Future<void> markOnboardingSeen() async => onboardingSeen = true;

  @override
  Future<void> setThemeMode(ThemeMode mode) async => themeMode = mode;
}

/// In-memory [AuthRepository]. Set [googleResult] or [failure] to steer it.
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({AppUser? signedIn}) : _user = signedIn;

  AppUser? _user;
  final _changes = StreamController<AppUser?>.broadcast();

  /// Returned by [signInWithGoogle]; null simulates a cancelled picker.
  AppUser? googleResult;

  /// When set, sign-in methods throw it.
  AuthFailure? failure;
  final calls = <String>[];

  void _set(AppUser? user) {
    _user = user;
    _changes.add(user);
  }

  @override
  Stream<AppUser?> authStateChanges() async* {
    yield _user;
    yield* _changes.stream;
  }

  @override
  AppUser? get currentUser => _user;

  @override
  Future<void> signInWithEmail(String email, String password) async {
    calls.add('signIn:$email');
    if (failure != null) throw failure!;
    _set(AppUser(uid: 'email-user', email: email));
  }

  @override
  Future<void> signUpWithEmail(String email, String password) async {
    calls.add('signUp:$email');
    if (failure != null) throw failure!;
    _set(AppUser(uid: 'email-user', email: email));
  }

  @override
  Future<void> sendPasswordReset(String email) async =>
      calls.add('reset:$email');

  @override
  Future<AppUser?> signInWithGoogle() async {
    calls.add('google');
    if (failure != null) throw failure!;
    if (googleResult != null) _set(googleResult);
    return googleResult;
  }

  @override
  Future<void> signOut() async {
    calls.add('signOut');
    _set(null);
  }
}

/// In-memory [ProfileRepository].
class FakeProfileRepository implements ProfileRepository {
  FakeProfileRepository([Map<String, UserProfile>? profiles])
    : profiles = {...?profiles};

  final Map<String, UserProfile> profiles;
  final saved = <({UserProfile profile, String phone, String? email})>[];
  final _changes = StreamController<String>.broadcast();

  /// When set, [saveProfile] throws it.
  Exception? failure;

  @override
  Stream<UserProfile?> watchProfile(String uid) async* {
    yield profiles[uid];
    yield* _changes.stream.where((id) => id == uid).map((id) => profiles[id]);
  }

  @override
  Future<void> saveProfile(
    UserProfile profile, {
    required String phone,
    String? email,
  }) async {
    if (failure != null) throw failure!;
    saved.add((profile: profile, phone: phone, email: email));
    profiles[profile.uid] = profile;
    _changes.add(profile.uid);
  }
}
