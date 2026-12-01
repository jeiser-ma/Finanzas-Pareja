import 'package:flutter/material.dart';

import '../session/session_controller.dart';
import '../session/session_scope.dart';
import 'home_screen.dart';
import 'household_screen.dart';
import 'login_screen.dart';
import 'status_views.dart';

class FinanzasApp extends StatefulWidget {
  const FinanzasApp({super.key});

  @override
  State<FinanzasApp> createState() => _FinanzasAppState();
}

class _FinanzasAppState extends State<FinanzasApp> {
  late final SessionController _session;

  @override
  void initState() {
    super.initState();
    _session = SessionController()..start();
  }

  @override
  void dispose() {
    _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Finanzas Pareja',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2563EB)),
        useMaterial3: true,
      ),
      home: SessionScope(
        controller: _session,
        child: const RootScreen(),
      ),
    );
  }
}

class RootScreen extends StatelessWidget {
  const RootScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    if (session.initializing &&
        session.firebaseUser == null &&
        session.error == null) {
      return const SplashView(message: 'Cargando…');
    }
    if (session.firebaseUser == null) {
      return LoginScreen(
        onSignIn: () {
          session.signIn();
        },
        busy: session.busy,
        error: session.error,
        onDismissError: session.clearError,
      );
    }
    if (!session.ready) {
      if (session.error != null) {
        return RecoveryView(
          message: session.error!,
          onRetry: () {
            session.retry();
          },
          onSignOut: () {
            session.signOut();
          },
        );
      }
      return const SplashView(message: 'Preparando tu cuenta…');
    }
    if (session.choosingHousehold || session.selected == null) {
      return const HouseholdScreen();
    }
    return const HomeScreen();
  }
}
