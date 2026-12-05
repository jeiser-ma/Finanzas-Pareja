import 'package:flutter/material.dart';

import '../../models/account.dart';
import '../../models/budget.dart';
import '../../models/domain_enums.dart';
import '../../models/household.dart';
import '../../models/household_config.dart';
import '../../models/movement.dart';
import '../../repositories/account_repository.dart';
import '../../repositories/budget_repository.dart';
import '../../repositories/household_config_repository.dart';
import '../../repositories/movement_repository.dart';
import '../../services/error_message.dart';
import '../../session/session_scope.dart';
import '../../widgets/widgets.dart';
import '../../services/card_payment_service.dart';
import 'card_cycle_modal.dart';
import 'installment_modal.dart';
import 'movement_card.dart';
import 'movement_filters.dart';
import 'movement_form_screen.dart';

class MovementsScreen extends StatefulWidget {
  const MovementsScreen({super.key});

  @override
  State<MovementsScreen> createState() => MovementsScreenState();
}

class MovementsScreenState extends State<MovementsScreen> {
  final _movementRepo = MovementRepository();
  final _accountRepo = AccountRepository();
  final _budgetRepo = BudgetRepository();
  final _configRepo = HouseholdConfigRepository();

  MovementFilterState _filter = const MovementFilterState();

  List<Account> _latestAccounts = const [];
  List<Budget> _latestBudgets = const [];
  HouseholdConfig _latestConfig = HouseholdConfig.initial();

  /// Abre el formulario de carga (llamado desde el FAB `+` o desde editar/clonar).
  Future<void> openForm({Movement? existing, bool isClone = false}) async {
    final session = SessionScope.of(context);
    final household = session.selected;
    final uid = session.firebaseUser?.uid;
    if (household == null || uid == null) return;

    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => MovementFormScreen(
          householdId: household.id,
          currentUid: uid,
          members: _sortedMembers(household),
          accounts: _latestAccounts,
          budgets: _latestBudgets,
          config: _latestConfig,
          existing: existing,
          isClone: isClone,
        ),
      ),
    );
    if (saved == true && mounted) {
      showAppToast(
        context,
        existing != null && !isClone
            ? 'Movimiento actualizado.'
            : 'Movimiento guardado.',
      );
    }
  }

  Future<void> _deleteMovement(String householdId, Movement movement) async {
    bool inClosedCycle = false;
    if (movement.tipo == MovementType.gasto && !movement.esImpuestoTarjeta) {
      try {
        inClosedCycle = await CardPaymentService().isExpenseInClosedCycle(
          householdId,
          movement,
        );
      } catch (_) {}
    }

    if (!mounted) return;

    final message = inClosedCycle
        ? 'Este gasto está asociado al ciclo de un pago de tarjeta ya registrado. Al eliminarlo, se actualizará el monto del pago de tarjeta correspondiente para evitar desfasajes.\n\n¿Querés eliminar este movimiento de forma permanente?'
        : '¿Querés eliminar este movimiento de forma permanente?';

    final confirmed = await showConfirmDeleteSheet(
      context,
      title: 'Eliminar movimiento',
      message: message,
    );
    if (!confirmed || !mounted) return;
    try {
      await _movementRepo.delete(householdId, movement.id);
      if (mounted) showAppToast(context, 'Movimiento eliminado.');
    } catch (error) {
      if (mounted) showAppToast(context, describeError(error), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    final household = session.selected!;
    final members = _sortedMembers(household);
    final memberMap = {for (final m in members) m.uid: m};

    return StreamBuilder<List<Account>>(
      stream: _accountRepo.watch(household.id),
      builder: (context, accSnap) {
        final accounts = accSnap.data ?? const <Account>[];
        _latestAccounts = accounts;
        final accountMap = {for (final a in accounts) a.id: a};

        return StreamBuilder<List<Budget>>(
          stream: _budgetRepo.watch(household.id),
          builder: (context, budSnap) {
            final budgets = budSnap.data ?? const <Budget>[];
            _latestBudgets = budgets;
            final budgetMap = {for (final b in budgets) b.id: b};

            return StreamBuilder<HouseholdConfig?>(
              stream: _configRepo.watch(household.id),
              builder: (context, cfgSnap) {
                final config = cfgSnap.data ?? HouseholdConfig.initial();
                _latestConfig = config;

                return StreamBuilder<List<Movement>>(
                  stream: _movementRepo.watchRecent(household.id, limit: 200),
                  builder: (context, movSnap) {
                    if (movSnap.hasError) {
                      return ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          EmptyStateCard(
                            title: 'Error al cargar movimientos',
                            message: describeError(movSnap.error!),
                          ),
                        ],
                      );
                    }
                    if (movSnap.connectionState == ConnectionState.waiting &&
                        !movSnap.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    final all = movSnap.data ?? const <Movement>[];
                    final filtered = all.where(_filter.matches).toList();

                    var income = 0.0;
                    var expense = 0.0;
                    for (final m in filtered) {
                      if (m.tipo == MovementType.ingreso) income += m.monto;
                      if (m.tipo == MovementType.gasto) expense += m.monto;
                    }

                    return ListView(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
                      children: [
                        MovementFiltersPanel(
                          filter: _filter,
                          onChanged: (next) => setState(() => _filter = next),
                          onClear: () => setState(
                            () => _filter = const MovementFilterState(),
                          ),
                          filteredIncome: income,
                          filteredExpense: expense,
                          members: members,
                          accounts: accounts,
                          budgets: budgets,
                          categorias: config.categorias,
                          subcategorias: config.subcategorias,
                        ),
                        const SizedBox(height: 16),
                        SectionCountHeader(
                          title: 'Movimientos',
                          count: filtered.length,
                        ),
                        const SizedBox(height: 12),
                        if (filtered.isEmpty)
                          EmptyStateCard(
                            icon: Icons.receipt_long_rounded,
                            title: _filter.hasActiveFilters
                                ? 'Sin resultados'
                                : 'Sin movimientos',
                            message: _filter.hasActiveFilters
                                ? 'Probá limpiar o ajustar los filtros.'
                                : 'Tocá el botón + para registrar tu primer movimiento.',
                          )
                        else
                          for (var i = 0; i < filtered.length; i++) ...[
                            if (i > 0) const SizedBox(height: 10),
                            MovementCard(
                              movement: filtered[i],
                              accountMap: accountMap,
                              budgetMap: budgetMap,
                              memberMap: memberMap,
                              onEdit: () => openForm(existing: filtered[i]),
                              onClone: () => openForm(
                                existing: filtered[i],
                                isClone: true,
                              ),
                              onDelete: () =>
                                  _deleteMovement(household.id, filtered[i]),
                              onSplit:
                                  filtered[i].tipo == MovementType.gasto &&
                                      filtered[i].cuotaTotal <= 1 &&
                                      !filtered[i].esImpuestoTarjeta
                                  ? () => _splitInstallments(
                                      household.id,
                                      filtered[i],
                                    )
                                  : null,
                              onViewCycle:
                                  filtered[i].tipo == MovementType.pagoTarjeta
                                  ? () => showCardCycleModal(
                                      context,
                                      householdId: household.id,
                                      pagoTarjetaId: filtered[i].id,
                                    )
                                  : null,
                            ),
                          ],
                      ],
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }

  Future<void> _splitInstallments(String householdId, Movement movement) async {
    await showInstallmentModal(
      context,
      movement: movement,
      onSplit: (totalInstallments, totalAmount, firstDateIso) async {
        await MovementRepository().splitIntoInstallments(
          householdId,
          movement,
          totalInstallments,
          totalAmount,
          firstDateIso,
        );
        if (mounted) {
          showAppToast(
            context,
            'Movimiento fraccionado en $totalInstallments cuotas.',
          );
        }
      },
    );
  }

  List<HouseholdMember> _sortedMembers(Household household) {
    final list = household.members.values.toList();
    list.sort(
      (a, b) => a.nombre.toLowerCase().compareTo(b.nombre.toLowerCase()),
    );
    return list;
  }
}
