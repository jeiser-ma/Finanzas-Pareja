import 'package:flutter/material.dart';

import '../session/session_scope.dart';
import '../widgets/widgets.dart';
import 'config/config_screen.dart';
import 'dashboard/dashboard_screen.dart';
import 'movements/movements_screen.dart';
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _navItems = [
    AppNavItem(label: 'Dashboard', icon: Icons.dashboard_rounded),
    AppNavItem(label: 'Movimientos', icon: Icons.receipt_long_rounded),
    AppNavItem(label: 'Configuración', icon: Icons.settings_rounded),
  ];

  static const _titles = ['Dashboard', 'Movimientos', 'Configuración'];

  final _movementsKey = GlobalKey<MovementsScreenState>();
  final _configKey = GlobalKey<ConfigScreenState>();
  int _tabIndex = 0;

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    final household = session.selected!;

    return Scaffold(
      body: Column(
        children: [
          AppHeader(
            title: _titles[_tabIndex],
            actions: [
              if (session.households.length > 1)
                AppIconButton(
                  icon: Icons.swap_horiz_rounded,
                  tooltip: 'Cambiar de espacio',
                  onPressed: session.busy ? null : session.openHouseholdPicker,
                ),
              AppIconButton(
                icon: Icons.logout_rounded,
                tooltip: 'Cerrar sesión',
                onPressed: session.busy
                    ? null
                    : () {
                        session.signOut();
                      },
              ),
            ],
          ),
          Expanded(
            child: IndexedStack(
              index: _tabIndex,
              children: [
                DashboardScreen(household: household),
                MovementsScreen(key: _movementsKey),
                ConfigScreen(key: _configKey),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: AppFab(
        tooltip: _tabIndex == 2 ? 'Nuevo elemento' : 'Cargar movimiento',
        onPressed: () {
          if (_tabIndex == 2) {
            _configKey.currentState?.triggerAdd();
            return;
          }
          _movementsKey.currentState?.openForm();
        },
      ),
      bottomNavigationBar: AppBottomNav(
        items: _navItems,
        currentIndex: _tabIndex,
        onSelect: (index) => setState(() => _tabIndex = index),
      ),
    );
  }
}

