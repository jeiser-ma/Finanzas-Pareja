import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:finanzas_pareja/core/colors.dart';
import 'package:finanzas_pareja/core/domain_exception.dart';
import 'package:finanzas_pareja/core/ids.dart';
import 'package:finanzas_pareja/core/money.dart';
import 'package:finanzas_pareja/models/account.dart';
import 'package:finanzas_pareja/models/app_user.dart';
import 'package:finanzas_pareja/models/budget.dart';
import 'package:finanzas_pareja/models/concept_rule.dart';
import 'package:finanzas_pareja/models/domain_enums.dart';
import 'package:finanzas_pareja/models/household.dart';
import 'package:finanzas_pareja/models/household_config.dart';
import 'package:finanzas_pareja/models/mail_rule.dart';
import 'package:finanzas_pareja/models/movement.dart';
import 'package:finanzas_pareja/ui/movements/movement_filters.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('newUuidV4 tiene formato v4', () {
    final id = newUuidV4();
    expect(
      RegExp(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      ).hasMatch(id),
      isTrue,
    );
  });

  test('colorForUid es estable y pertenece a la paleta', () {
    expect(colorForUid('uid_1'), colorForUid('uid_1'));
    expect(memberPalette, contains(colorForUid('uid_1')));
  });

  test('AppUser lee el perfil y el hogar por defecto', () {
    final user = AppUser.fromMap('uid_1', {
      'uid': 'uid_1',
      'email': 'jeise@gmail.com',
      'nombre': 'Jeise',
      'avatar': 'https://example.com/a.png',
      'color': '#2563EB',
      'defaultHouseholdId': 'hh_1',
      'createdAt': Timestamp.fromMillisecondsSinceEpoch(0),
    });

    expect(user.nombre, 'Jeise');
    expect(user.defaultHouseholdId, 'hh_1');
    expect(user.createdAt, isNotNull);
  });

  test('el alta de un hogar deja un solo miembro owner', () {
    const owner = AppUser(
      uid: 'uid_1',
      email: 'jeise@gmail.com',
      nombre: 'Jeise',
      color: '#2563EB',
    );
    final data = Household(
      id: 'hh_1',
      nombre: 'Finanzas Pareja',
      ownerUid: owner.uid,
      memberUids: [owner.uid],
      members: {
        owner.uid: HouseholdMember(
          uid: owner.uid,
          nombre: owner.nombre,
          email: owner.email,
          color: owner.color,
          role: HouseholdRole.owner,
        ),
      },
      monedaDefault: 'UYU',
    ).toCreateFirestore();

    expect(data['memberUids'], ['uid_1']);
    expect(data['ownerUid'], 'uid_1');
    final members = data['members'] as Map<String, dynamic>;
    final ownerData = members['uid_1'] as Map<String, dynamic>;
    expect(ownerData['role'], 'owner');
    expect(data['createdAt'], isA<FieldValue>());
  });

  test('una cuenta pasivo acepta cierre y rechaza una tarjeta incompleta', () {
    final pasivo = Account(
      id: 'acc',
      nombre: 'OCA',
      tipo: AccountType.pasivo,
      titularUids: const ['uid_1'],
      cardNro: '1234',
      diaCierre: 15,
    ).toFirestore(isCreate: true);

    expect(pasivo['tipo'], 'Pasivo');
    expect(pasivo['diaCierre'], 15);
    expect(pasivo['cardNro'], '1234');

    expect(
      () => Account(
        id: 'acc',
        nombre: 'OCA',
        tipo: AccountType.pasivo,
        titularUids: const ['uid_1'],
        cardNro: '12',
      ).toFirestore(isCreate: true),
      throwsA(isA<DomainException>()),
    );
    expect(
      () => Account(
        id: 'acc',
        nombre: 'Caja',
        tipo: AccountType.activo,
        titularUids: const ['uid_1'],
        diaCierre: 15,
      ).toFirestore(isCreate: true),
      throwsA(isA<DomainException>()),
    );
  });

  test('un presupuesto rechaza monto cero y el nombre Ninguna', () {
    expect(
      () => const Budget(id: 'b', nombre: 'Noviembre', monto: 0).toFirestore(
        isCreate: true,
      ),
      throwsA(isA<DomainException>()),
    );
    expect(
      () => const Budget(id: 'b', nombre: 'Ninguna', monto: 10).toFirestore(
        isCreate: true,
      ),
      throwsA(isA<DomainException>()),
    );
  });

  test('un movimiento lee montos enteros y valida transferencia', () {
    final movement = Movement.fromMap('mov_1', {
      'fecha': '2026-11-30',
      'tipo': 'Gasto',
      'cuentaId': 'acc_oca',
      'concepto': 'Supermercado',
      'monto': 2450,
      'usuarioUids': ['uid_1'],
      'cuota': '1/1',
      'cuotaActual': 1,
      'cuotaTotal': 1,
      'esImpuestoTarjeta': false,
      'source': 'manual',
      'createdByUid': 'uid_1',
    });

    expect(movement.monto, 2450);
    final data = movement.toFirestore(isCreate: true);
    expect(data['cuentaDestinoId'], isNull);
    expect(data['esImpuestoTarjeta'], isFalse);
    expect(data['fecha'], '2026-11-30');

    expect(
      () => Movement(
        id: 'mov',
        fecha: '30-11-2026',
        tipo: MovementType.gasto,
        cuentaId: 'acc',
        monto: 10,
        usuarioUids: const ['uid_1'],
        createdByUid: 'uid_1',
      ).toFirestore(isCreate: true),
      throwsA(isA<DomainException>()),
    );
    expect(
      () => Movement(
        id: 'mov',
        fecha: '2026-11-30',
        tipo: MovementType.transferencia,
        cuentaId: 'acc',
        cuentaDestinoId: 'acc',
        monto: 10,
        usuarioUids: const ['uid_1'],
        createdByUid: 'uid_1',
      ).toFirestore(isCreate: true),
      throwsA(isA<DomainException>()),
    );
  });

  test('la clave más larga gana al mapear un concepto', () {
    final rules = [
      const ConceptRule(id: '1', clave: 'TIENDA'),
      const ConceptRule(id: '2', clave: 'tienda inglesa', categoria: 'Alimentación'),
    ];
    final matched = ConceptRule.match(rules, 'Pago en Tienda Inglesa Centro');
    expect(matched?.id, '2');
    expect(rules.last.toFirestore(isCreate: false)['clave'], 'TIENDA INGLESA');
    expect(
      () => const ConceptRule(id: '3', clave: 'ab').toFirestore(isCreate: true),
      throwsA(isA<DomainException>()),
    );
  });

  test('una regla de correo necesita remitente o asunto', () {
    expect(
      () => const MailRule(
        id: 'r',
        nombre: 'OCA',
        ownerUid: 'uid_1',
        regexGmail: 'compra {monto}',
        tipoMov: MovementType.gasto,
      ).toFirestore(isCreate: true),
      throwsA(isA<DomainException>()),
    );

    final data = const MailRule(
      id: 'r',
      nombre: 'OCA',
      ownerUid: 'uid_1',
      fromGmail: 'oca.com.uy',
      regexGmail: 'compra {monto}',
      tipoMov: MovementType.gasto,
      excludeFrom: ['', 'no-reply'],
    ).toFirestore(isCreate: true);
    expect(data['fromGmail'], 'oca.com.uy');
    expect(data['excludeFrom'], ['no-reply']);
  });

  test('la config inicial trae categorías, subcategorías y tipos', () {
    final config = HouseholdConfig.initial();
    expect(config.categorias, contains('Alimentación'));
    expect(config.subcategorias, contains('Supermercado'));
    expect(config.tiposMovimiento, [
      'Gasto',
      'Ingreso',
      'Transferencia',
      'Pago Tarjeta',
    ]);
  });

  test('formatMoney y parseMoneyInput manejan miles y decimales', () {
    expect(formatMoney(0), '\$ 0');
    expect(formatMoney(60000), '\$ 60.000');
    expect(formatMoney(2450.5), '\$ 2.450,50');
    expect(formatMoney(-1200), '-\$ 1.200');
    expect(parseMoneyInput('25000'), 25000);
    expect(parseMoneyInput('25.000,50'), 25000.5);
    expect(parseMoneyInput('2450.5'), 2450.5);
    expect(parseMoneyInput('abc'), isNull);
  });

  test('MovementFilterState filtra correctamente por todos los criterios', () {
    final mov1 = Movement.fromMap('m1', {
      'fecha': '2026-11-15',
      'tipo': 'Gasto',
      'cuentaId': 'acc_1',
      'concepto': 'Supermercado Tienda',
      'detalles': 'Compra mensual',
      'monto': 1500,
      'usuarioUids': ['uid_1'],
      'categoria': 'Alimentación',
      'subcategoria': 'Supermercado',
      'presupuestoId': 'b_1',
      'cuota': '1/1',
      'cuotaActual': 1,
      'cuotaTotal': 1,
      'esImpuestoTarjeta': false,
      'source': 'manual',
      'createdByUid': 'uid_1',
    });

    final mov2 = Movement.fromMap('m2', {
      'fecha': '2026-11-20',
      'tipo': 'Ingreso',
      'cuentaId': 'acc_2',
      'concepto': 'Salario',
      'detalles': 'Sueldo',
      'monto': 50000,
      'usuarioUids': ['uid_2'],
      'categoria': 'Otros',
      'subcategoria': 'Sueldo',
      'cuota': '1/1',
      'cuotaActual': 1,
      'cuotaTotal': 1,
      'esImpuestoTarjeta': false,
      'source': 'manual',
      'createdByUid': 'uid_2',
    });

    const filterEmpty = MovementFilterState();
    expect(filterEmpty.hasActiveFilters, isFalse);
    expect(filterEmpty.matches(mov1), isTrue);
    expect(filterEmpty.matches(mov2), isTrue);

    const filterSearch = MovementFilterState(search: 'super');
    expect(filterSearch.hasActiveFilters, isTrue);
    expect(filterSearch.matches(mov1), isTrue);
    expect(filterSearch.matches(mov2), isFalse);

    const filterTypes = MovementFilterState(tipos: {MovementType.ingreso});
    expect(filterTypes.matches(mov1), isFalse);
    expect(filterTypes.matches(mov2), isTrue);

    const filterUser = MovementFilterState(usuarioUids: {'uid_1'});
    expect(filterUser.matches(mov1), isTrue);
    expect(filterUser.matches(mov2), isFalse);

    const filterDates = MovementFilterState(
      fromDate: '2026-11-16',
      toDate: '2026-11-25',
    );
    expect(filterDates.matches(mov1), isFalse);
    expect(filterDates.matches(mov2), isTrue);

    const filterCategory = MovementFilterState(categoria: 'Alimentación');
    expect(filterCategory.matches(mov1), isTrue);
    expect(filterCategory.matches(mov2), isFalse);

    const filterAccount = MovementFilterState(cuentaId: 'acc_1');
    expect(filterAccount.matches(mov1), isTrue);
    expect(filterAccount.matches(mov2), isFalse);

    const filterBudget = MovementFilterState(presupuestoId: 'b_1');
    expect(filterBudget.matches(mov1), isTrue);
    expect(filterBudget.matches(mov2), isFalse);
  });
}
