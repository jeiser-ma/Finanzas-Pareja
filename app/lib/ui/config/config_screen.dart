import 'package:flutter/material.dart';

import '../../models/account.dart';
import '../../models/budget.dart';
import '../../models/concept_rule.dart';
import '../../models/household.dart';
import '../../models/household_config.dart';
import '../../models/mail_rule.dart';
import '../../repositories/account_repository.dart';
import '../../repositories/budget_repository.dart';
import '../../repositories/concept_rule_repository.dart';
import '../../repositories/household_config_repository.dart';
import '../../repositories/mail_rule_repository.dart';
import '../../services/error_message.dart';
import '../../session/session_scope.dart';
import '../../theme/app_text_styles.dart';
import '../../widgets/widgets.dart';
import 'accounts_tab.dart';
import 'budgets_tab.dart';
import 'concept_rules_tab.dart';
import 'mail_rules_tab.dart';
import 'simple_catalog_tab.dart';

class ConfigScreen extends StatefulWidget {
  const ConfigScreen({super.key});

  @override
  State<ConfigScreen> createState() => ConfigScreenState();
}

class ConfigScreenState extends State<ConfigScreen> {
  static const _tabs = [
    'Categorías',
    'Subcategorías',
    'Cuentas',
    'Presupuestos',
    'Reglas Mail',
    'Mapeos',
  ];

  final _configRepo = HouseholdConfigRepository();
  final _accountRepo = AccountRepository();
  final _budgetRepo = BudgetRepository();
  final _mailRuleRepo = MailRuleRepository();
  final _conceptRuleRepo = ConceptRuleRepository();
  final _catalogFocusNode = FocusNode();
  final _mailRulesKey = GlobalKey<MailRulesTabState>();

  int _tabIndex = 0;

  @override
  void dispose() {
    _catalogFocusNode.dispose();
    super.dispose();
  }

  /// Llamado desde el FAB `+` cuando la pestaña activa del shell es Configuración.
  void triggerAdd() {
    final session = SessionScope.of(context);
    final household = session.selected;
    final uid = session.firebaseUser?.uid;
    if (household == null || uid == null) return;

    switch (_tabIndex) {
      case 0:
      case 1:
        _catalogFocusNode.requestFocus();
      case 2:
        _openAccountDialog(household, uid);
      case 3:
        _openBudgetDialog(household.id);
      case 4:
        _mailRulesKey.currentState?.openCreateModal();
      case 5:
        // Mapeos es solo lectura
        break;
    }
  }

  Future<void> _openAccountDialog(
    Household household,
    String currentUid, {
    Account? existing,
  }) {
    final members = _sortedMembers(household);
    return showAccountFormDialog(
      context,
      members: members,
      currentUid: currentUid,
      existing: existing,
      onSave: (account) async {
        if (existing == null) {
          await _accountRepo.create(household.id, account);
          if (mounted) showAppToast(context, 'Cuenta creada.');
        } else {
          await _accountRepo.update(household.id, account);
          if (mounted) showAppToast(context, 'Cuenta actualizada.');
        }
      },
    );
  }

  Future<void> _deleteAccount(String householdId, Account account) async {
    final confirmed = await showConfirmDeleteSheet(
      context,
      title: 'Eliminar cuenta',
      message:
          '¿Querés eliminar "${account.nombre}"? Si ya tiene movimientos, conviene archivarla desde Editar.',
    );
    if (!confirmed || !mounted) return;
    try {
      await _accountRepo.delete(householdId, account.id);
      if (mounted) showAppToast(context, 'Cuenta eliminada.');
    } catch (error) {
      if (mounted) showAppToast(context, describeError(error), isError: true);
    }
  }

  Future<void> _openBudgetDialog(String householdId, {Budget? existing}) {
    return showBudgetFormDialog(
      context,
      existing: existing,
      onSave: (budget) async {
        if (existing == null) {
          final created = await _budgetRepo.create(householdId, budget);
          if (budget.activo) {
            await _budgetRepo.setActive(householdId, created.id);
          }
          if (mounted) showAppToast(context, 'Presupuesto creado.');
        } else {
          await _budgetRepo.update(householdId, budget);
          if (budget.activo && !existing.activo) {
            await _budgetRepo.setActive(householdId, budget.id);
          }
          if (mounted) showAppToast(context, 'Presupuesto actualizado.');
        }
      },
    );
  }

  Future<void> _deleteBudget(String householdId, Budget budget) async {
    final confirmed = await showConfirmDeleteSheet(
      context,
      title: 'Eliminar presupuesto',
      message: '¿Querés eliminar "${budget.nombre}"?',
    );
    if (!confirmed || !mounted) return;
    try {
      await _budgetRepo.delete(householdId, budget.id);
      if (mounted) showAppToast(context, 'Presupuesto eliminado.');
    } catch (error) {
      if (mounted) showAppToast(context, describeError(error), isError: true);
    }
  }

  Future<void> _activateBudget(String householdId, Budget budget) async {
    try {
      final newState = !budget.activo;
      await _budgetRepo.setActivo(householdId, budget.id, newState);
      if (mounted) {
        showAppToast(
          context,
          newState
              ? '"${budget.nombre}" quedó como presupuesto activo.'
              : '"${budget.nombre}" fue desactivado.',
        );
      }
    } catch (error) {
      if (mounted) showAppToast(context, describeError(error), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    final household = session.selected!;
    final uid = session.firebaseUser!.uid;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
      children: [
        AppPanel(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Configuración', style: AppTextStyles.sectionTitle),
              const SizedBox(height: 4),
              const Text(
                'Administrá cuentas, presupuestos y categorías.',
                style: AppTextStyles.caption,
              ),
              const SizedBox(height: 14),
              AppTabBar(
                tabs: _tabs,
                selectedIndex: _tabIndex,
                onSelect: (index) => setState(() => _tabIndex = index),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        switch (_tabIndex) {
          0 => _buildCatalogStream(household.id, isSubcategory: false),
          1 => _buildCatalogStream(household.id, isSubcategory: true),
          2 => _buildAccountsStream(household, uid),
          3 => _buildBudgetsStream(household.id),
          4 => _buildMailRulesStream(household, uid),
          _ => _buildConceptRulesStream(household.id),
        },
      ],
    );
  }

  Widget _buildCatalogStream(
    String householdId, {
    required bool isSubcategory,
  }) {
    return StreamBuilder<HouseholdConfig?>(
      stream: _configRepo.watch(householdId),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return EmptyStateCard(
            title: 'Error al cargar',
            message: describeError(snapshot.error!),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(),
            ),
          );
        }
        final config = snapshot.data ?? HouseholdConfig.initial();
        return SimpleCatalogTab(
          key: ValueKey(isSubcategory ? 'subcategorias' : 'categorias'),
          title: isSubcategory ? 'Subcategorías' : 'Categorías',
          singularLabel: isSubcategory ? 'Subcategoría' : 'Categoría',
          placeholder: isSubcategory
              ? 'Nueva subcategoría...'
              : 'Nueva categoría...',
          items: isSubcategory ? config.subcategorias : config.categorias,
          inputFocusNode: _catalogFocusNode,
          onAdd: (value) => isSubcategory
              ? _configRepo.addSubcategoria(householdId, value)
              : _configRepo.addCategoria(householdId, value),
          onRemove: (value) => isSubcategory
              ? _configRepo.removeSubcategoria(householdId, value)
              : _configRepo.removeCategoria(householdId, value),
        );
      },
    );
  }

  Widget _buildAccountsStream(Household household, String uid) {
    final members = _sortedMembers(household);
    return StreamBuilder<List<Account>>(
      stream: _accountRepo.watch(household.id),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return EmptyStateCard(
            title: 'Error al cargar cuentas',
            message: describeError(snapshot.error!),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(),
            ),
          );
        }
        return AccountsTab(
          accounts: snapshot.data ?? const [],
          members: members,
          onEdit: (account) =>
              _openAccountDialog(household, uid, existing: account),
          onDelete: (account) => _deleteAccount(household.id, account),
        );
      },
    );
  }

  Widget _buildBudgetsStream(String householdId) {
    return StreamBuilder<List<Budget>>(
      stream: _budgetRepo.watch(householdId),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return EmptyStateCard(
            title: 'Error al cargar presupuestos',
            message: describeError(snapshot.error!),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(),
            ),
          );
        }
        return BudgetsTab(
          budgets: snapshot.data ?? const [],
          onEdit: (budget) => _openBudgetDialog(householdId, existing: budget),
          onDelete: (budget) => _deleteBudget(householdId, budget),
          onToggleActive: (budget) => _activateBudget(householdId, budget),
        );
      },
    );
  }

  Widget _buildMailRulesStream(Household household, String uid) {
    return StreamBuilder<List<Account>>(
      stream: _accountRepo.watch(household.id),
      builder: (context, accountSnapshot) {
        final accounts = accountSnapshot.data ?? const [];
        return StreamBuilder<List<MailRule>>(
          stream: _mailRuleRepo.watch(household.id),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return EmptyStateCard(
                title: 'Error al cargar reglas',
                message: describeError(snapshot.error!),
              );
            }
            if (snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: CircularProgressIndicator(),
                ),
              );
            }
            return MailRulesTab(
              key: _mailRulesKey,
              householdId: household.id,
              currentUid: uid,
              rules: snapshot.data ?? const [],
              accounts: accounts,
            );
          },
        );
      },
    );
  }

  Widget _buildConceptRulesStream(String householdId) {
    return StreamBuilder<List<ConceptRule>>(
      stream: _conceptRuleRepo.watch(householdId),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return EmptyStateCard(
            title: 'Error al cargar mapeos',
            message: describeError(snapshot.error!),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(),
            ),
          );
        }
        return ConceptRulesTab(
          householdId: householdId,
          rules: snapshot.data ?? const [],
        );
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
