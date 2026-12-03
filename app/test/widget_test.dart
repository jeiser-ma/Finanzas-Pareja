import 'package:finanzas_pareja/theme/app_theme.dart';
import 'package:finanzas_pareja/ui/login_screen.dart';
import 'package:finanzas_pareja/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('el login muestra Google y dispara el ingreso', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: LoginScreen(onSignIn: () => taps++),
      ),
    );

    expect(find.text('Finanzas Pareja'), findsOneWidget);
    expect(find.text('Continuar con Google'), findsOneWidget);

    await tester.tap(find.text('Continuar con Google'));
    await tester.pump();

    expect(taps, 1);
  });

  testWidgets('el login muestra el error de acceso', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: LoginScreen(onSignIn: () {}, error: 'Sin red'),
      ),
    );

    expect(find.text('Sin red'), findsOneWidget);
    expect(find.text('Continuar con Google'), findsOneWidget);
  });

  testWidgets('AppBottomNav cambia de pestaña al tocar', (tester) async {
    var selected = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          bottomNavigationBar: AppBottomNav(
            currentIndex: selected,
            items: const [
              AppNavItem(label: 'Dashboard', icon: Icons.dashboard_rounded),
              AppNavItem(label: 'Movimientos', icon: Icons.receipt_long_rounded),
              AppNavItem(label: 'Configuración', icon: Icons.settings_rounded),
            ],
            onSelect: (index) => selected = index,
          ),
        ),
      ),
    );

    await tester.tap(find.text('Configuración'));
    await tester.pump();

    expect(selected, 2);
  });

  testWidgets('AppChip y UserChip renderizan y responden al toque', (tester) async {
    var chipTapped = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: Row(
            children: [
              AppChip(
                label: 'Gasto',
                active: true,
                tone: AppChipTone.expense,
                onTap: () => chipTapped = true,
              ),
              const UserChip(nombre: 'Jeise', colorHex: '#2563EB', active: true),
            ],
          ),
        ),
      ),
    );

    expect(find.text('Gasto'), findsOneWidget);
    expect(find.text('Jeise'), findsOneWidget);

    await tester.tap(find.text('Gasto'));
    await tester.pump();

    expect(chipTapped, isTrue);
  });
}
