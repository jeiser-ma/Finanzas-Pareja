import 'package:flutter/material.dart';

import '../../core/dates.dart';
import '../../core/money.dart';
import '../../models/account.dart';
import '../../models/budget.dart';
import '../../models/domain_enums.dart';
import '../../models/household.dart';
import '../../models/movement.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../widgets/widgets.dart';

/// Card de movimiento estilo `.movement-row`.
class MovementCard extends StatelessWidget {
  const MovementCard({
    super.key,
    required this.movement,
    required this.accountMap,
    required this.budgetMap,
    required this.memberMap,
    required this.onEdit,
    required this.onClone,
    required this.onDelete,
    this.onSplit,
    this.onViewCycle,
  });

  final Movement movement;
  final Map<String, Account> accountMap;
  final Map<String, Budget> budgetMap;
  final Map<String, HouseholdMember> memberMap;
  final VoidCallback onEdit;
  final VoidCallback onClone;
  final VoidCallback onDelete;
  final VoidCallback? onSplit;
  final VoidCallback? onViewCycle;

  @override
  Widget build(BuildContext context) {
    final accountName = accountMap[movement.cuentaId]?.nombre ?? 'Cuenta';
    final destName = movement.cuentaDestinoId == null
        ? null
        : (accountMap[movement.cuentaDestinoId]?.nombre ?? 'Destino');
    final budgetName = movement.presupuestoId == null
        ? null
        : budgetMap[movement.presupuestoId]?.nombre;

    final title = movement.concepto.trim().isNotEmpty
        ? movement.concepto.trim()
        : (movement.categoria?.trim().isNotEmpty == true
              ? movement.categoria!
              : movement.tipo.firestoreValue);

    final (amountColor, amountPrefix) = switch (movement.tipo) {
      MovementType.ingreso => (AppColors.income, '+'),
      MovementType.gasto => (AppColors.expense, '-'),
      MovementType.transferencia => (Colors.white, ''),
      MovementType.pagoTarjeta => (AppColors.accentBlueSoft, ''),
    };

    final typeTone = switch (movement.tipo) {
      MovementType.ingreso => StatusPillTone.income,
      MovementType.gasto => StatusPillTone.expense,
      _ => StatusPillTone.blue,
    };

    return AppPanel(
      radius: 16,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (movement.usuarioUids.isNotEmpty) ...[
                      Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        children: [
                          for (final uid in movement.usuarioUids)
                            if (memberMap[uid] != null)
                              UserAvatar(
                                nombre: memberMap[uid]!.nombre,
                                colorHex: memberMap[uid]!.color,
                                avatarUrl: memberMap[uid]!.avatar,
                                radius: 16,
                              ),
                        ],
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: AppTextStyles.cardTitle),
                          const SizedBox(height: 4),
                          Text(
                            destName == null
                                ? '${formatDisplayDate(movement.fecha)} · $accountName'
                                : '${formatDisplayDate(movement.fecha)} · $accountName → $destName',
                            style: AppTextStyles.caption,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '$amountPrefix${formatMoney(movement.monto)}',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: amountColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              StatusPill(label: movement.tipo.firestoreValue, tone: typeTone),
              if (movement.categoria != null &&
                  movement.categoria!.trim().isNotEmpty)
                StatusPill(
                  label:
                      movement.subcategoria != null &&
                          movement.subcategoria!.trim().isNotEmpty
                      ? '${movement.categoria} · ${movement.subcategoria}'
                      : movement.categoria!,
                  tone: StatusPillTone.neutral,
                ),
              if (budgetName != null)
                StatusPill(label: budgetName, tone: StatusPillTone.blue),
              if (movement.cuotaTotal > 1)
                StatusPill(
                  label: 'Cuota ${movement.cuota}',
                  tone: StatusPillTone.blue,
                ),
              if (movement.esImpuestoTarjeta)
                const StatusPill(
                  label: 'Impuesto tarjeta',
                  tone: StatusPillTone.expense,
                ),
            ],
          ),
          if (movement.detalles.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(movement.detalles, style: AppTextStyles.muted),
          ],
          if (!movement.esImpuestoTarjeta) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.only(top: 10),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: AppColors.borderSubtle)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (movement.tipo == MovementType.pagoTarjeta &&
                      onViewCycle != null) ...[
                    AppIconButton(
                      icon: Icons.receipt_long_rounded,
                      tone: AppIconButtonTone.edit,
                      tooltip: 'Ver consumos del ciclo',
                      size: 36,
                      iconSize: 18,
                      onPressed: onViewCycle,
                    ),
                    const SizedBox(width: 6),
                  ],
                  if (movement.tipo == MovementType.gasto &&
                      movement.cuotaTotal <= 1 &&
                      !movement.esImpuestoTarjeta &&
                      onSplit != null) ...[
                    AppIconButton(
                      icon: Icons.call_split_rounded,
                      tone: AppIconButtonTone.edit,
                      tooltip: 'Fraccionar en cuotas',
                      size: 36,
                      iconSize: 18,
                      onPressed: onSplit,
                    ),
                    const SizedBox(width: 6),
                  ],
                  AppIconButton(
                    icon: Icons.edit_outlined,
                    tone: AppIconButtonTone.edit,
                    tooltip: 'Editar',
                    size: 36,
                    iconSize: 18,
                    onPressed: onEdit,
                  ),
                  if (movement.tipo != MovementType.pagoTarjeta &&
                      movement.cuotaTotal <= 1) ...[
                    const SizedBox(width: 6),
                    AppIconButton(
                      icon: Icons.copy_rounded,
                      tone: AppIconButtonTone.clone,
                      tooltip: 'Clonar',
                      size: 36,
                      iconSize: 18,
                      onPressed: onClone,
                    ),
                  ],
                  const SizedBox(width: 6),
                  AppIconButton(
                    icon: Icons.delete_outline_rounded,
                    tone: AppIconButtonTone.danger,
                    tooltip: 'Eliminar',
                    size: 36,
                    iconSize: 18,
                    onPressed: onDelete,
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
