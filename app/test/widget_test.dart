import 'package:finanzas_pareja/ui/login_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('el login muestra Google y dispara el ingreso', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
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
        home: LoginScreen(onSignIn: () {}, error: 'Sin red'),
      ),
    );

    expect(find.text('Sin red'), findsOneWidget);
    expect(find.text('Continuar con Google'), findsOneWidget);
  });
}
