import 'package:flutter/material.dart';

import '../session/session_scope.dart';
import '../theme/app_colors.dart';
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
    AppNavItem(label: 'Inicio', icon: Icons.dashboard_rounded),
    AppNavItem(label: 'Movimientos', icon: Icons.receipt_long_rounded),
    AppNavItem(label: 'Config', icon: Icons.settings_rounded),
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
      body: Stack(
        children: [
          Column(
            children: [
              AppHeader(
                title: _titles[_tabIndex],
                actions: [
                  if (session.households.length > 1)
                    AppIconButton(
                      icon: Icons.swap_horiz_rounded,
                      tooltip: 'Cambiar de espacio',
                      onPressed: session.busy
                          ? null
                          : session.openHouseholdPicker,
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
          Positioned(
            left: 12,
            right: 12,
            bottom: 16,
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  Expanded(
                    child: Material(
                      color: AppColors.cardSurface,
                      elevation: 12,
                      shadowColor: Colors.black.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(100),
                      clipBehavior: Clip.antiAlias,
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(100),
                          border: Border.all(color: AppColors.border),
                        ),
                        padding: const EdgeInsets.all(8),
                        child: Row(
                          children: [
                            for (var i = 0; i < _navItems.length; i++)
                              Expanded(
                                child: AppNavButton(
                                  item: _navItems[i],
                                  active: i == _tabIndex,
                                  onTap: () => setState(() => _tabIndex = i),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox.square(
                    dimension:
                        74, // Ajusta este valor (ej. 60, 64, 68) según qué tan grande lo quieras
                    child: AppFab(
                      tooltip: _tabIndex == 2
                          ? 'Nuevo elemento'
                          : 'Cargar movimiento',
                      onPressed: () {
                        if (_tabIndex == 2) {
                          _configKey.currentState?.triggerAdd();
                          return;
                        }
                        _movementsKey.currentState?.openForm();
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
