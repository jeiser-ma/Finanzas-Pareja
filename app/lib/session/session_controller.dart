import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/app_user.dart';
import '../models/household.dart';
import '../repositories/household_config_repository.dart';
import '../repositories/household_repository.dart';
import '../repositories/user_repository.dart';
import '../services/auth_service.dart';
import '../services/error_message.dart';

class SessionController extends ChangeNotifier {
  SessionController({
    AuthService? auth,
    UserRepository? users,
    HouseholdRepository? households,
    HouseholdConfigRepository? configs,
  }) : _auth = auth ?? AuthService(),
       _users = users ?? UserRepository(),
       _households = households ?? HouseholdRepository(),
       _configs = configs ?? HouseholdConfigRepository();

  final AuthService _auth;
  final UserRepository _users;
  final HouseholdRepository _households;
  final HouseholdConfigRepository _configs;

  User? firebaseUser;
  AppUser? profile;
  List<Household> households = const [];
  Household? selected;
  String? error;
  bool initializing = true;
  bool householdsReady = false;
  bool choosingHousehold = false;
  bool busy = false;

  bool get ready =>
      firebaseUser != null && profile != null && householdsReady && !initializing;

  StreamSubscription<User?>? _authSub;
  StreamSubscription<AppUser?>? _userSub;
  StreamSubscription<List<Household>>? _householdSub;
  int _generation = 0;
  bool _started = false;
  bool _disposed = false;
  bool _autoCreateAttempted = false;
  String? _ensuredConfigFor;

  void start() {
    if (_started) return;
    _started = true;
    _authSub = _auth.authStates().listen(
      _onAuth,
      onError: (Object error) {
        this.error = describeError(error);
        initializing = false;
        _notify();
      },
    );
  }

  Future<void> signIn() async {
    if (busy) return;
    busy = true;
    error = null;
    _notify();
    try {
      await _auth.signInWithGoogle();
    } on SignInCancelled {
      // El usuario cerró el selector.
    } catch (error) {
      this.error = describeError(error);
    } finally {
      busy = false;
      if (!_disposed) _notify();
    }
  }

  Future<void> signOut() async {
    _generation++;
    await _userSub?.cancel();
    await _householdSub?.cancel();
    _userSub = null;
    _householdSub = null;
    error = null;
    _notify();
    try {
      await _auth.signOut();
    } catch (error) {
      this.error = describeError(error);
      _notify();
    }
  }

  Future<void> retry() async {
    final user = firebaseUser;
    if (user == null) return;
    await _onAuth(user);
  }

  void clearError() {
    error = null;
    _notify();
  }

  void openHouseholdPicker() {
    choosingHousehold = true;
    _notify();
  }

  void closeHouseholdPicker() {
    if (selected == null) return;
    choosingHousehold = false;
    _notify();
  }

  Future<void> createHousehold(String nombre) async {
    final current = profile;
    if (current == null || busy) return;
    busy = true;
    error = null;
    _notify();
    try {
      final created = await _households.create(owner: current, nombre: nombre);
      if (_disposed) return;
      selected = created;
      choosingHousehold = false;
      _ensuredConfigFor = created.id;
    } catch (error) {
      if (_disposed) return;
      this.error = describeError(error);
    } finally {
      busy = false;
      if (!_disposed) _notify();
    }
  }

  Future<void> selectHousehold(Household household) async {
    final user = firebaseUser;
    if (user == null || busy) return;
    busy = true;
    error = null;
    _notify();
    try {
      await _configs.ensureInitial(household.id);
      await _users.setDefaultHousehold(user.uid, household.id);
      if (_disposed) return;
      selected = household;
      choosingHousehold = false;
      _ensuredConfigFor = household.id;
    } catch (error) {
      if (_disposed) return;
      this.error = describeError(error);
    } finally {
      busy = false;
      if (!_disposed) _notify();
    }
  }

  Future<void> _onAuth(User? user) async {
    final generation = ++_generation;
    await _userSub?.cancel();
    await _householdSub?.cancel();
    _userSub = null;
    _householdSub = null;
    firebaseUser = user;
    profile = null;
    households = const [];
    householdsReady = false;
    selected = null;
    choosingHousehold = false;
    _autoCreateAttempted = false;
    _ensuredConfigFor = null;
    error = null;
    if (user == null) {
      initializing = false;
      busy = false;
      _notify();
      return;
    }
    initializing = true;
    _notify();
    try {
      profile = await _users.syncSignedInUser(user);
      if (_disposed || generation != _generation) return;
      _householdSub = _households.watchForUser(user.uid).listen(
        (list) {
          if (_disposed || generation != _generation) return;
          households = list;
          if (list.isEmpty && !_autoCreateAttempted && profile != null) {
            _autoCreateAttempted = true;
            unawaited(_autoCreateDefaultHousehold(generation));
            return;
          }
          householdsReady = true;
          initializing = false;
          _resolveSelection();
          _notify();
        },
        onError: (Object error) {
          if (_disposed || generation != _generation) return;
          this.error = describeError(error);
          householdsReady = true;
          initializing = false;
          _notify();
        },
      );
      _userSub = _users.watch(user.uid).listen((next) {
        if (_disposed || generation != _generation || next == null) return;
        profile = next;
        _resolveSelection();
        _notify();
      });
    } catch (error) {
      if (_disposed || generation != _generation) return;
      this.error = describeError(error);
      initializing = false;
      _notify();
    }
  }

  void _resolveSelection() {
    if (profile == null) {
      selected = null;
      return;
    }
    final preferred = _find(profile!.defaultHouseholdId);
    if (preferred != null) {
      selected = preferred;
      _ensureConfigForSelection();
      return;
    }
    final current = selected;
    if (current != null) {
      final stillThere = _find(current.id);
      if (stillThere != null) {
        selected = stillThere;
        _ensureConfigForSelection();
        return;
      }
    }
    if (households.isNotEmpty) {
      selected = households.first;
      _ensureConfigForSelection();
      return;
    }
    selected = null;
  }

  Future<void> _autoCreateDefaultHousehold(int generation) async {
    final current = profile;
    if (current == null) return;
    try {
      final created = await _households.create(
        owner: current,
        nombre: 'Finanzas Pareja',
      );
      if (_disposed || generation != _generation) return;
      selected = created;
      _ensuredConfigFor = created.id;
      householdsReady = true;
      initializing = false;
      _notify();
    } catch (error) {
      if (_disposed || generation != _generation) return;
      this.error = describeError(error);
      householdsReady = true;
      initializing = false;
      _notify();
    }
  }

  Household? _find(String? id) {
    if (id == null) return null;
    for (final household in households) {
      if (household.id == id) return household;
    }
    return null;
  }

  void _ensureConfigForSelection() {
    final household = selected;
    if (household == null || _ensuredConfigFor == household.id) return;
    _ensuredConfigFor = household.id;
    unawaited(_ensureConfig(household.id));
  }

  Future<void> _ensureConfig(String householdId) async {
    try {
      await _configs.ensureInitial(householdId);
    } catch (error) {
      if (_disposed) return;
      if (_ensuredConfigFor == householdId) _ensuredConfigFor = null;
      this.error = describeError(error);
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _authSub?.cancel();
    _userSub?.cancel();
    _householdSub?.cancel();
    super.dispose();
  }
}
