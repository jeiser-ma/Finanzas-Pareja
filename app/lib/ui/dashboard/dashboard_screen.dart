import 'package:flutter/material.dart';

import '../../core/money.dart';
import '../../models/domain_enums.dart';
import '../../models/household.dart';
import '../../services/dashboard_service.dart';
import '../../session/session_scope.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../widgets/widgets.dart';
import '../status_views.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key, required this.household});

  final Household household;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _service = DashboardService();
  bool _cuadreExpanded = false;

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    final householdId = widget.household.id;

    return StreamBuilder<DashboardData>(
      stream: _service.watch(householdId),
      builder: (context, snapshot) {
        final data = snapshot.data;
        final isLoading = snapshot.connectionState == ConnectionState.waiting && data == null;
        final error = snapshot.error;

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          children: [
            if (session.error != null) ...[
              ErrorBanner(
                message: session.error!,
                onDismiss: session.clearError,
              ),
              const SizedBox(height: 16),
            ],
            if (error != null) ...[
              ErrorBanner(message: error.toString()),
              const SizedBox(height: 16),
            ],

            // ── Patrimonio neto card ──────────────────────────────────────
            _PatrimonioCard(
              data: data,
              isLoading: isLoading,
              cuadreExpanded: _cuadreExpanded,
              onToggleCuadre: () =>
                  setState(() => _cuadreExpanded = !_cuadreExpanded),
            ),
            const SizedBox(height: 14),

            // ── Flujo del mes card ────────────────────────────────────────
            _FlujoMesCard(data: data, isLoading: isLoading),
            const SizedBox(height: 14),

            // ── Saldo por cuenta ─────────────────────────────────────────
            if (data != null && data.saldoPorCuenta.isNotEmpty) ...[
              _AccountBalancesCard(data: data),
              const SizedBox(height: 14),
            ],

            // ── Top gastos del mes ────────────────────────────────────────
            if (data != null && data.topGastos.isNotEmpty) ...[
              _TopGastosCard(data: data),
              const SizedBox(height: 14),
            ],

            // ── Presupuestos ─────────────────────────────────────────────
            if (data != null && data.presupuestosDetalle.isNotEmpty) ...[
              _PresupuestosCard(data: data),
              const SizedBox(height: 14),
            ],

            // ── Miembros + flujo por usuario ─────────────────────────────
            _MembersCard(
              household: widget.household,
              data: data,
            ),
          ],
        );
      },
    );
  }
}

// ──────────────────────────────────────────────────────────────────────────────
// Patrimonio neto
// ──────────────────────────────────────────────────────────────────────────────

class _PatrimonioCard extends StatelessWidget {
  const _PatrimonioCard({
    required this.data,
    required this.isLoading,
    required this.cuadreExpanded,
    required this.onToggleCuadre,
  });

  final DashboardData? data;
  final bool isLoading;
  final bool cuadreExpanded;
  final VoidCallback onToggleCuadre;

  @override
  Widget build(BuildContext context) {
    final patrimonio = data?.patrimonioNeto ?? 0;
    final ingresos = data?.totalIngresosHistorico ?? 0;
    final egresos = data?.totalEgresosHistorico ?? 0;
    final cuadreOk = data?.cuadreOk ?? true;
    final cuadreDetalle = data?.cuadreDetalle;
    final diferencia = data?.diferenciaCuadre ?? 0;

    return AppPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Patrimonio neto',
                style: AppTextStyles.muted,
              ),
              const Text(
                'Activos − Pasivos',
                style: AppTextStyles.caption,
              ),
            ],
          ),
          const SizedBox(height: 10),
          isLoading
              ? _shimmer(height: 36, width: 160)
              : Text(
                  formatMoney(patrimonio),
                  style: AppTextStyles.amountHero.copyWith(
                    color: patrimonio >= 0
                        ? AppColors.textPrimary
                        : AppColors.expense,
                  ),
                ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Ingresos acum.', style: AppTextStyles.caption),
                    const SizedBox(height: 4),
                    isLoading
                        ? _shimmer(height: 18, width: 80)
                        : Text(
                            formatMoney(ingresos),
                            style: AppTextStyles.cardTitle.copyWith(
                              color: AppColors.income,
                            ),
                          ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Gastos acum.', style: AppTextStyles.caption),
                    const SizedBox(height: 4),
                    isLoading
                        ? _shimmer(height: 18, width: 80)
                        : Text(
                            formatMoney(egresos),
                            style: AppTextStyles.cardTitle.copyWith(
                              color: AppColors.expense,
                            ),
                          ),
                  ],
                ),
              ),
            ],
          ),

          // ── Cuadre alert ────────────────────────────────────────────────
          if (!cuadreOk && cuadreDetalle != null) ...[
            const SizedBox(height: 14),
            Container(
              decoration: BoxDecoration(
                color: AppColors.warningText.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.warningBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InkWell(
                    onTap: onToggleCuadre,
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.warning_amber_rounded,
                            size: 16,
                            color: AppColors.warningText,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Ecuación de cuadre desfasada',
                              style: AppTextStyles.caption.copyWith(
                                color: AppColors.warningText,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Icon(
                            cuadreExpanded
                                ? Icons.keyboard_arrow_up_rounded
                                : Icons.keyboard_arrow_down_rounded,
                            size: 18,
                            color: AppColors.warningText,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (cuadreExpanded)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _CuadreRow(
                            label: 'Diferencia',
                            monto: diferencia,
                          ),
                          if (cuadreDetalle.ingresoSinCuenta > 0)
                            _CuadreRow(
                              label: 'Ingresos sin cuenta',
                              monto: cuadreDetalle.ingresoSinCuenta,
                            ),
                          if (cuadreDetalle.gastoSinCuenta > 0)
                            _CuadreRow(
                              label: 'Gastos sin cuenta',
                              monto: cuadreDetalle.gastoSinCuenta,
                            ),
                          if (cuadreDetalle.trasladoSinDestino > 0)
                            _CuadreRow(
                              label: 'Traslados sin destino',
                              monto: cuadreDetalle.trasladoSinDestino,
                            ),
                          if (cuadreDetalle.trasladoSinOrigen > 0)
                            _CuadreRow(
                              label: 'Traslados sin origen',
                              monto: cuadreDetalle.trasladoSinOrigen,
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CuadreRow extends StatelessWidget {
  const _CuadreRow({required this.label, required this.monto});

  final String label;
  final double monto;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: AppTextStyles.caption.copyWith(
              color: AppColors.warningText.withValues(alpha: 0.85),
            ),
          ),
          Text(
            formatMoney(monto),
            style: AppTextStyles.caption.copyWith(
              color: AppColors.warningText,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

// ──────────────────────────────────────────────────────────────────────────────
// Flujo del mes
// ──────────────────────────────────────────────────────────────────────────────

class _FlujoMesCard extends StatelessWidget {
  const _FlujoMesCard({required this.data, required this.isLoading});

  final DashboardData? data;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final flujo = data?.flujoNetoMes ?? 0;
    final ingresos = data?.ingresosMes ?? 0;
    final gastos = data?.gastosMes ?? 0;

    return AppPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Flujo de caja del mes', style: AppTextStyles.muted),
              const StatusPill(label: 'Este mes', tone: StatusPillTone.blue),
            ],
          ),
          const SizedBox(height: 10),
          isLoading
              ? _shimmer(height: 30, width: 140)
              : Text(
                  formatMoney(flujo, showSign: true),
                  style: AppTextStyles.amountLarge.copyWith(
                    color: flujo >= 0 ? AppColors.income : AppColors.expense,
                  ),
                ),
          const SizedBox(height: 4),
          const Text('Ingresos menos gastos del mes', style: AppTextStyles.caption),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: AppPanel(
                  radius: 12,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  backgroundColor: AppColors.incomeCardBg,
                  borderColor: AppColors.incomeBorder,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Ingresos del mes',
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.incomeText,
                        ),
                      ),
                      const SizedBox(height: 4),
                      isLoading
                          ? _shimmer(height: 16, width: 70)
                          : Text(
                              formatMoney(ingresos),
                              style: AppTextStyles.cardTitle.copyWith(
                                color: AppColors.incomeText,
                              ),
                            ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: AppPanel(
                  radius: 12,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  backgroundColor: AppColors.expenseCardBg,
                  borderColor: AppColors.expenseBorder,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Gastos del mes',
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.expenseText,
                        ),
                      ),
                      const SizedBox(height: 4),
                      isLoading
                          ? _shimmer(height: 16, width: 70)
                          : Text(
                              formatMoney(gastos),
                              style: AppTextStyles.cardTitle.copyWith(
                                color: AppColors.expenseText,
                              ),
                            ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ──────────────────────────────────────────────────────────────────────────────
// Saldo por cuenta
// ──────────────────────────────────────────────────────────────────────────────

class _AccountBalancesCard extends StatelessWidget {
  const _AccountBalancesCard({required this.data});

  final DashboardData data;

  @override
  Widget build(BuildContext context) {
    // Sort: Activos first, then Pasivos
    final sorted = [...data.saldoPorCuenta]
      ..sort((a, b) {
        if (a.tipo == b.tipo) return a.nombre.compareTo(b.nombre);
        return a.tipo == AccountType.activo ? -1 : 1;
      });

    return AppPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Saldo por cuenta', style: AppTextStyles.sectionTitle),
          const SizedBox(height: 14),
          ...sorted.map((acc) => _AccountRow(balance: acc)),
        ],
      ),
    );
  }
}

class _AccountRow extends StatelessWidget {
  const _AccountRow({required this.balance});

  final AccountBalance balance;

  @override
  Widget build(BuildContext context) {
    final isPasivo = balance.tipo == AccountType.pasivo;
    final color = isPasivo ? AppColors.expense : AppColors.income;
    final labelColor = isPasivo ? AppColors.expenseText : AppColors.incomeText;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  balance.nombre,
                  style: AppTextStyles.body.copyWith(fontSize: 13),
                ),
                if (balance.esCicloAbierto && balance.cicloDesde != null)
                  Text(
                    'Ciclo abierto desde ${_formatDate(balance.cicloDesde!)}',
                    style: AppTextStyles.caption,
                  ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                formatMoney(balance.saldo),
                style: AppTextStyles.cardTitle.copyWith(color: labelColor),
              ),
              if (isPasivo)
                Text(
                  'deuda ciclo',
                  style: AppTextStyles.caption.copyWith(fontSize: 10),
                ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatDate(String iso) {
    // YYYY-MM-DD → DD/MM/YYYY
    final parts = iso.split('-');
    if (parts.length != 3) return iso;
    return '${parts[2]}/${parts[1]}/${parts[0]}';
  }
}

// ──────────────────────────────────────────────────────────────────────────────
// Top gastos del mes
// ──────────────────────────────────────────────────────────────────────────────

class _TopGastosCard extends StatelessWidget {
  const _TopGastosCard({required this.data});

  final DashboardData data;

  @override
  Widget build(BuildContext context) {
    final topTotal =
        data.topGastos.fold<double>(0, (s, e) => s + e.monto);
    final total = data.gastosMes > 0 ? data.gastosMes : topTotal;

    return AppPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Top categorías del mes',
                style: AppTextStyles.sectionTitle,
              ),
              const StatusPill(label: 'Gastos', tone: StatusPillTone.expense),
            ],
          ),
          const SizedBox(height: 14),
          ...data.topGastos.map(
            (cat) => _CategoryRow(cat: cat, total: total),
          ),
        ],
      ),
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({required this.cat, required this.total});

  final CategoryExpense cat;
  final double total;

  @override
  Widget build(BuildContext context) {
    final pct = total > 0 ? (cat.monto / total).clamp(0.0, 1.0) : 0.0;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  cat.categoria,
                  style: AppTextStyles.body.copyWith(fontSize: 13),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                formatMoney(cat.monto),
                style: AppTextStyles.cardTitle.copyWith(
                  color: AppColors.expenseText,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          AppProgressBar(
            progress: pct,
            color: AppColors.expense,
          ),
        ],
      ),
    );
  }
}

// ──────────────────────────────────────────────────────────────────────────────
// Presupuestos
// ──────────────────────────────────────────────────────────────────────────────

class _PresupuestosCard extends StatelessWidget {
  const _PresupuestosCard({required this.data});

  final DashboardData data;

  @override
  Widget build(BuildContext context) {
    return AppPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Presupuestos', style: AppTextStyles.sectionTitle),
          const SizedBox(height: 14),
          ...data.presupuestosDetalle.map((b) => _BudgetRow(budget: b)),
        ],
      ),
    );
  }
}

class _BudgetRow extends StatelessWidget {
  const _BudgetRow({required this.budget});

  final BudgetBalance budget;

  @override
  Widget build(BuildContext context) {
    final pct = (budget.porcentaje / 100).clamp(0.0, 1.0);
    final isOver = budget.realGastado > budget.monto;
    final barColor = isOver ? AppColors.expense : AppColors.accentBlue;
    final montoColor = isOver ? AppColors.expenseText : AppColors.textPrimary;

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  budget.nombre,
                  style: AppTextStyles.cardTitle,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                '${formatMoney(budget.realGastado)} / ${formatMoney(budget.monto)}',
                style: AppTextStyles.caption.copyWith(color: montoColor),
              ),
            ],
          ),
          const SizedBox(height: 6),
          AppProgressBar(progress: pct, color: barColor),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                isOver
                    ? 'Excedido por ${formatMoney(budget.realGastado - budget.monto)}'
                    : 'Resta ${formatMoney(budget.restante)}',
                style: AppTextStyles.caption.copyWith(
                  color: isOver ? AppColors.expenseText : AppColors.muted,
                ),
              ),
              Text(
                '${budget.porcentaje.toStringAsFixed(0)}%',
                style: AppTextStyles.caption,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ──────────────────────────────────────────────────────────────────────────────
// Miembros + flujo por usuario
// ──────────────────────────────────────────────────────────────────────────────

class _MembersCard extends StatelessWidget {
  const _MembersCard({required this.household, required this.data});

  final Household household;
  final DashboardData? data;

  @override
  Widget build(BuildContext context) {
    final members = _sortedMembers();

    return AppPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Miembros', style: AppTextStyles.sectionTitle),
              StatusPill(
                label: household.monedaDefault,
                tone: StatusPillTone.neutral,
                uppercase: true,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final member in members)
                UserChip(
                  nombre: member.nombre,
                  colorHex: member.color,
                  avatarUrl: member.avatar,
                  active: true,
                ),
            ],
          ),
          if (data != null && data!.saldoPorUsuario.isNotEmpty) ...[
            const SizedBox(height: 14),
            const Divider(color: AppColors.border, height: 1),
            const SizedBox(height: 10),
            Text(
              'Flujo este mes por miembro',
              style: AppTextStyles.caption.copyWith(
                color: AppColors.muted,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            for (final u in data!.saldoPorUsuario)
              _UserFlujoRow(uid: u.uid, flujo: u.flujo, household: household),
          ],
        ],
      ),
    );
  }

  List<HouseholdMember> _sortedMembers() {
    if (household.members.isNotEmpty) {
      final list = household.members.values.toList();
      list.sort(
        (a, b) => a.nombre.toLowerCase().compareTo(b.nombre.toLowerCase()),
      );
      return list;
    }
    return [
      for (final uid in household.memberUids)
        HouseholdMember(
          uid: uid,
          nombre: uid,
          email: '',
          color: '#2563EB',
          role: household.isOwner(uid)
              ? HouseholdRole.owner
              : HouseholdRole.member,
        ),
    ];
  }
}

class _UserFlujoRow extends StatelessWidget {
  const _UserFlujoRow({
    required this.uid,
    required this.flujo,
    required this.household,
  });

  final String uid;
  final double flujo;
  final Household household;

  @override
  Widget build(BuildContext context) {
    final member = household.member(uid);
    final nombre = member?.nombre ?? uid;
    final color = flujo >= 0 ? AppColors.incomeText : AppColors.expenseText;

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            nombre,
            style: AppTextStyles.body.copyWith(fontSize: 13),
          ),
          Text(
            formatMoney(flujo, showSign: true),
            style: AppTextStyles.cardTitle.copyWith(color: color),
          ),
        ],
      ),
    );
  }
}

// ──────────────────────────────────────────────────────────────────────────────
// Shimmer placeholder
// ──────────────────────────────────────────────────────────────────────────────

Widget _shimmer({required double height, required double width}) {
  return Container(
    height: height,
    width: width,
    decoration: BoxDecoration(
      color: AppColors.cardSurface,
      borderRadius: BorderRadius.circular(6),
    ),
  );
}

