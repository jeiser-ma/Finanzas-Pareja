import 'dart:async';

import '../models/account.dart';
import '../models/budget.dart';
import '../models/domain_enums.dart';
import '../models/movement.dart';
import '../repositories/account_repository.dart';
import '../repositories/budget_repository.dart';
import '../repositories/movement_repository.dart';

// ---------------------------------------------------------------------------
// Value objects
// ---------------------------------------------------------------------------

class AccountBalance {
  const AccountBalance({
    required this.accountId,
    required this.nombre,
    required this.tipo,
    required this.saldo,
    this.titularUids = const [],
    this.esCicloAbierto = false,
    this.cicloDesde,
  });

  final String accountId;
  final String nombre;
  final AccountType tipo;
  final double saldo;
  final List<String> titularUids;

  /// true for Pasivo accounts — saldo is the open-cycle debt, not the full ledger balance.
  final bool esCicloAbierto;

  /// ISO date of the start of the open cycle (last card payment date + 1 day).
  final String? cicloDesde;
}

class BudgetBalance {
  const BudgetBalance({
    required this.budgetId,
    required this.nombre,
    required this.monto,
    required this.gastado,
    required this.ingresos,
    required this.porcentaje,
    this.porUsuario = const {},
  });

  final String budgetId;
  final String nombre;
  final double monto;
  final double gastado;
  final double ingresos;

  /// Net expense = gastado - ingresos
  double get realGastado => gastado - ingresos;

  /// Remaining budget = monto - realGastado
  double get restante => monto - realGastado;
  final double porcentaje;

  /// uid → net expense by that user against this budget
  final Map<String, double> porUsuario;
}

class UserBalance {
  const UserBalance({required this.uid, required this.flujo});

  final String uid;
  final double flujo; // ingresos - gastos for the current month
}

class CategoryExpense {
  const CategoryExpense({required this.categoria, required this.monto});

  final String categoria;
  final double monto;
}

class CuadreDetalle {
  const CuadreDetalle({
    required this.ingresoSinCuenta,
    required this.gastoSinCuenta,
    required this.trasladoSinDestino,
    required this.trasladoSinOrigen,
  });

  final double ingresoSinCuenta;
  final double gastoSinCuenta;
  final double trasladoSinDestino;
  final double trasladoSinOrigen;

  bool get hasIssues =>
      ingresoSinCuenta > 0 ||
      gastoSinCuenta > 0 ||
      trasladoSinDestino > 0 ||
      trasladoSinOrigen > 0;
}

class DashboardData {
  const DashboardData({
    required this.patrimonioNeto,
    required this.totalIngresosHistorico,
    required this.totalEgresosHistorico,
    required this.ingresosMes,
    required this.gastosMes,
    required this.cuadreOk,
    required this.diferenciaCuadre,
    required this.cuadreDetalle,
    required this.saldoPorCuenta,
    required this.presupuestosDetalle,
    required this.saldoPorUsuario,
    required this.topGastos,
  });

  final double patrimonioNeto;
  final double totalIngresosHistorico;
  final double totalEgresosHistorico;
  final double ingresosMes;
  final double gastosMes;

  double get flujoNetoMes => ingresosMes - gastosMes;

  final bool cuadreOk;
  final double diferenciaCuadre;
  final CuadreDetalle cuadreDetalle;
  final List<AccountBalance> saldoPorCuenta;
  final List<BudgetBalance> presupuestosDetalle;
  final List<UserBalance> saldoPorUsuario;
  final List<CategoryExpense> topGastos;
}

// ---------------------------------------------------------------------------
// Service
// ---------------------------------------------------------------------------

class DashboardService {
  DashboardService({
    MovementRepository? movements,
    AccountRepository? accounts,
    BudgetRepository? budgets,
  })  : _movements = movements ?? MovementRepository(),
        _accounts = accounts ?? AccountRepository(),
        _budgets = budgets ?? BudgetRepository();

  final MovementRepository _movements;
  final AccountRepository _accounts;
  final BudgetRepository _budgets;

  /// Reactive stream of [DashboardData] for the given household.
  /// Recalculates whenever movements, accounts, or budgets change.
  Stream<DashboardData> watch(String householdId) {
    return _combineLatest3(
      _movements.watchAll(householdId),
      _accounts.watch(householdId),
      _budgets.watch(householdId),
      _compute,
    );
  }

  /// Manual combineLatest3 — emits when all three sources have produced at
  /// least one value, then re-emits on every subsequent update from any source.
  static Stream<R> _combineLatest3<A, B, C, R>(
    Stream<A> a,
    Stream<B> b,
    Stream<C> c,
    R Function(A, B, C) combine,
  ) {
    late StreamController<R> controller;
    StreamSubscription<A>? subA;
    StreamSubscription<B>? subB;
    StreamSubscription<C>? subC;

    A? latestA;
    B? latestB;
    C? latestC;
    bool hasA = false, hasB = false, hasC = false;

    void tryEmit() {
      if (hasA && hasB && hasC) {
        try {
          controller.add(combine(latestA as A, latestB as B, latestC as C));
        } catch (e, st) {
          controller.addError(e, st);
        }
      }
    }

    controller = StreamController<R>(
      onListen: () {
        subA = a.listen(
          (v) { latestA = v; hasA = true; tryEmit(); },
          onError: controller.addError,
          onDone: () { if (!hasB || !hasC) controller.close(); },
        );
        subB = b.listen(
          (v) { latestB = v; hasB = true; tryEmit(); },
          onError: controller.addError,
          onDone: () { if (!hasA || !hasC) controller.close(); },
        );
        subC = c.listen(
          (v) { latestC = v; hasC = true; tryEmit(); },
          onError: controller.addError,
          onDone: () { if (!hasA || !hasB) controller.close(); },
        );
      },
      onCancel: () {
        subA?.cancel();
        subB?.cancel();
        subC?.cancel();
      },
    );

    return controller.stream;
  }

  // ---------------------------------------------------------------------------
  // Core computation  (ported from getDashboardData() in Código.js line 2011)
  // ---------------------------------------------------------------------------

  DashboardData _compute(
    List<Movement> movements,
    List<Account> accounts,
    List<Budget> budgets,
  ) {
    // Determine current-month bounds as YYYY-MM strings
    final now = DateTime.now();
    final monthPrefix = '${now.year}-${now.month.toString().padLeft(2, '0')}';

    // ---- account metadata maps ------------------------------------------------
    final accountMap = {for (final a in accounts) a.id: a};

    // ---- running totals -------------------------------------------------------
    double totalIngresos = 0;
    double totalEgresos = 0;
    double ingresosMes = 0;
    double gastosMes = 0;

    // ledger balance per accountId (all time, signs follow ownership)
    final Map<String, double> ledger = {};

    // per-user flujo (income – expenses) for current month only
    final Map<String, double> userFlujo = {};

    // category expenses current month
    final Map<String, double> catExpenses = {};

    // budget accumulators: budgetId → {gastado, ingresos, porUsuario}
    final Map<String, _BudgetAcc> budgetAcc = {
      for (final b in budgets) b.id: _BudgetAcc(),
    };

    // cuadre anomaly accumulators
    double ingresoSinCuenta = 0;
    double gastoSinCuenta = 0;
    double trasladoSinDestino = 0;
    double trasladoSinOrigen = 0;

    for (final m in movements) {
      final isMes = m.fecha.startsWith(monthPrefix);
      final cuenta = m.cuentaId.trim();
      final destino = m.cuentaDestinoId?.trim();

      // ---- cuadre anomaly detection -----------------------------------------
      if (m.tipo == MovementType.ingreso) {
        if (cuenta.isEmpty) ingresoSinCuenta += m.monto;
      } else if (m.tipo == MovementType.gasto) {
        if (cuenta.isEmpty) gastoSinCuenta += m.monto;
      } else {
        // transferencia | pagoTarjeta
        if (destino == null || destino.isEmpty) trasladoSinDestino += m.monto;
        if (cuenta.isEmpty) trasladoSinOrigen += m.monto;
      }

      // ---- main accounting --------------------------------------------------
      switch (m.tipo) {
        case MovementType.ingreso:
          totalIngresos += m.monto;
          if (cuenta.isNotEmpty) {
            ledger[cuenta] = (ledger[cuenta] ?? 0) + m.monto;
          }
          if (isMes) {
            ingresosMes += m.monto;
            // per-user (only single-owner accounts)
            final account = accountMap[cuenta];
            if (account != null && account.titularUids.length == 1) {
              final uid = account.titularUids.first;
              userFlujo[uid] = (userFlujo[uid] ?? 0) + m.monto;
            }
          }

        case MovementType.gasto:
          totalEgresos += m.monto;
          if (cuenta.isNotEmpty) {
            ledger[cuenta] = (ledger[cuenta] ?? 0) - m.monto;
          }
          if (isMes) {
            gastosMes += m.monto;
            final cat = m.categoria ?? 'Sin categoría';
            catExpenses[cat] = (catExpenses[cat] ?? 0) + m.monto;
            // per-user
            final account = accountMap[cuenta];
            if (account != null && account.titularUids.length == 1) {
              final uid = account.titularUids.first;
              userFlujo[uid] = (userFlujo[uid] ?? 0) - m.monto;
            }
          }
          // budget
          if (m.presupuestoId != null && budgetAcc.containsKey(m.presupuestoId)) {
            final acc = budgetAcc[m.presupuestoId]!;
            acc.gastado += m.monto;
            for (final uid in m.usuarioUids) {
              acc.porUsuario[uid] = (acc.porUsuario[uid] ?? 0) + m.monto;
            }
          }

        case MovementType.transferencia:
          if (cuenta.isNotEmpty) {
            ledger[cuenta] = (ledger[cuenta] ?? 0) - m.monto;
          }
          if (destino != null && destino.isNotEmpty) {
            ledger[destino] = (ledger[destino] ?? 0) + m.monto;
          }

        case MovementType.pagoTarjeta:
          if (cuenta.isNotEmpty) {
            ledger[cuenta] = (ledger[cuenta] ?? 0) - m.monto;
          }
          if (destino != null && destino.isNotEmpty) {
            // The card payment hits the Pasivo account as a credit (reduces debt)
            ledger[destino] = (ledger[destino] ?? 0) + m.monto;
          }
      }

      // budget income side (ingreso linked to a budget)
      if (m.tipo == MovementType.ingreso &&
          m.presupuestoId != null &&
          budgetAcc.containsKey(m.presupuestoId)) {
        budgetAcc[m.presupuestoId]!.ingresos += m.monto;
      }
    }

    // ---- Build AccountBalance list -------------------------------------------
    final today = _isoDate(now);
    final saldoPorCuenta = <AccountBalance>[];
    double patrimonioActivos = 0;
    double deudasPasivo = 0;

    for (final account in accounts) {
      if (!account.activa) continue;
      final ledgerBalance = ledger[account.id] ?? 0;

      if (account.tipo == AccountType.pasivo) {
        // For Pasivo, show open-cycle debt = sum of Gastos since last PagoTarjeta
        final cycleResult = _computePasivoOpenCycle(
          movements: movements,
          cardAccountId: account.id,
          today: today,
        );
        final deuda = cycleResult.balance;
        deudasPasivo += deuda;
        saldoPorCuenta.add(AccountBalance(
          accountId: account.id,
          nombre: account.nombre,
          tipo: account.tipo,
          saldo: deuda,
          titularUids: account.titularUids,
          esCicloAbierto: true,
          cicloDesde: cycleResult.cicloDesde,
        ));
      } else {
        patrimonioActivos += ledgerBalance;
        saldoPorCuenta.add(AccountBalance(
          accountId: account.id,
          nombre: account.nombre,
          tipo: account.tipo,
          saldo: ledgerBalance,
          titularUids: account.titularUids,
        ));
      }
    }

    final patrimonioNeto = patrimonioActivos - deudasPasivo;

    // ---- Ecuación de cuadre --------------------------------------------------
    // saldoLedger = sum of all account balances (activos only for patrimonioNeto,
    // but here we sum all ledger entries to detect float issues)
    double saldoLedger = patrimonioActivos;
    final flujoNeto = totalIngresos - totalEgresos;
    final diferencia = saldoLedger - flujoNeto;
    final cuadreOk = diferencia.abs() < 0.5;

    // ---- Budget balances -----------------------------------------------------
    final presupuestosDetalle = budgets.map((b) {
      final acc = budgetAcc[b.id] ?? _BudgetAcc();
      final realGastado = acc.gastado - acc.ingresos;
      final pct = b.monto > 0 ? (realGastado / b.monto * 100).clamp(0, 999) : 0.0;
      return BudgetBalance(
        budgetId: b.id,
        nombre: b.nombre,
        monto: b.monto,
        gastado: acc.gastado,
        ingresos: acc.ingresos,
        porcentaje: pct.toDouble(),
        porUsuario: Map<String, double>.from(acc.porUsuario),
      );
    }).toList();

    // ---- Top category expenses current month (top 4) -------------------------
    final sortedCats = catExpenses.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topGastos = sortedCats
        .take(4)
        .map((e) => CategoryExpense(categoria: e.key, monto: e.value))
        .toList();

    // ---- User balances -------------------------------------------------------
    final saldoPorUsuario = userFlujo.entries
        .map((e) => UserBalance(uid: e.key, flujo: e.value))
        .toList()
      ..sort((a, b) => b.flujo.compareTo(a.flujo));

    return DashboardData(
      patrimonioNeto: patrimonioNeto,
      totalIngresosHistorico: totalIngresos,
      totalEgresosHistorico: totalEgresos,
      ingresosMes: ingresosMes,
      gastosMes: gastosMes,
      cuadreOk: cuadreOk,
      diferenciaCuadre: diferencia,
      cuadreDetalle: CuadreDetalle(
        ingresoSinCuenta: ingresoSinCuenta,
        gastoSinCuenta: gastoSinCuenta,
        trasladoSinDestino: trasladoSinDestino,
        trasladoSinOrigen: trasladoSinOrigen,
      ),
      saldoPorCuenta: saldoPorCuenta,
      presupuestosDetalle: presupuestosDetalle,
      saldoPorUsuario: saldoPorUsuario,
      topGastos: topGastos,
    );
  }

  // ---------------------------------------------------------------------------
  // Pasivo open-cycle balance (ported from computePasivoOpenCycleBalance_)
  // ---------------------------------------------------------------------------

  _CycleResult _computePasivoOpenCycle({
    required List<Movement> movements,
    required String cardAccountId,
    required String today,
  }) {
    // Find the last PagoTarjeta for this card account (cuentaDestinoId == cardAccountId)
    String? lastPaymentClose;
    for (final m in movements) {
      if (m.tipo == MovementType.pagoTarjeta &&
          m.cuentaDestinoId == cardAccountId) {
        // movements are ordered by fecha desc, so first match is most recent
        lastPaymentClose = m.fechaCierre ?? m.fecha;
        break;
      }
    }

    final cycloDesde = lastPaymentClose;

    // Sum Gastos in this card account after the last payment close (exclusive)
    // excluding esImpuestoTarjeta children
    double balance = 0;
    for (final m in movements) {
      if (m.tipo != MovementType.gasto) continue;
      if (m.cuentaId != cardAccountId) continue;
      if (m.esImpuestoTarjeta) continue;
      if (cycloDesde != null && m.fecha.compareTo(cycloDesde) <= 0) continue;
      if (m.fecha.compareTo(today) > 0) continue;
      balance += m.monto;
    }

    return _CycleResult(balance: balance, cicloDesde: cycloDesde);
  }

  static String _isoDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

// ---------------------------------------------------------------------------
// Private helpers
// ---------------------------------------------------------------------------

class _BudgetAcc {
  double gastado = 0;
  double ingresos = 0;
  final Map<String, double> porUsuario = {};
}

class _CycleResult {
  const _CycleResult({required this.balance, this.cicloDesde});
  final double balance;
  final String? cicloDesde;
}
