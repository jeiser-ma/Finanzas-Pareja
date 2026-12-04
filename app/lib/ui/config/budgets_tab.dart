import 'package:flutter/material.dart';

import '../../core/money.dart';
import '../../models/budget.dart';
import '../../services/error_message.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../widgets/widgets.dart';

class BudgetsTab extends StatelessWidget {
  const BudgetsTab({
    super.key,
    required this.budgets,
    required this.onEdit,
    required this.onDelete,
    required this.onToggleActive,
  });

  final List<Budget> budgets;
  final ValueChanged<Budget> onEdit;
  final ValueChanged<Budget> onDelete;
  final ValueChanged<Budget> onToggleActive;

  @override
  Widget build(BuildContext context) {
    final sorted = [...budgets]
      ..sort((a, b) {
        if (a.activo != b.activo) return a.activo ? -1 : 1;
        return a.nombre.toLowerCase().compareTo(b.nombre.toLowerCase());
      });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionCountHeader(title: 'Presupuestos', count: sorted.length),
        const SizedBox(height: 12),
        if (sorted.isEmpty)
          const EmptyStateCard(
            icon: Icons.savings_outlined,
            title: 'Sin presupuestos',
            message:
                'Tocá el botón + para crear un presupuesto mensual o de proyecto.',
          )
        else
          for (var i = 0; i < sorted.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            _BudgetConfigCard(
              budget: sorted[i],
              onEdit: () => onEdit(sorted[i]),
              onDelete: () => onDelete(sorted[i]),
              onActivate: () => onToggleActive(sorted[i]),
            ),
          ],
      ],
    );
  }
}

class _BudgetConfigCard extends StatelessWidget {
  const _BudgetConfigCard({
    required this.budget,
    required this.onEdit,
    required this.onDelete,
    required this.onActivate,
  });

  final Budget budget;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onActivate;

  @override
  Widget build(BuildContext context) {
    return AppPanel(
      radius: 18,
      padding: const EdgeInsets.all(15),
      borderColor: budget.activo
          ? AppColors.accentBlue.withValues(alpha: 0.55)
          : AppColors.border,
      leftAccentColor: budget.activo ? AppColors.primary : null,
      onTap: onEdit,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(budget.nombre, style: AppTextStyles.sectionTitle),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          formatMoney(budget.monto),
                          style: AppTextStyles.cardTitle.copyWith(
                            color: AppColors.accentBlueSoft,
                          ),
                        ),
                        StatusPill(
                          label: budget.activo ? 'Activo' : 'Inactivo',
                          tone: budget.activo
                              ? StatusPillTone.blue
                              : StatusPillTone.neutral,
                          uppercase: true,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Tooltip(
                message: budget.activo
                    ? 'Presupuesto activo (tocar para desactivar)'
                    : 'Presupuesto inactivo (tocar para activar)',
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: budget.activo
                        ? AppColors.editBg
                        : AppColors.cardSurface,
                    border: Border.all(
                      color: budget.activo
                          ? AppColors.editBorder
                          : AppColors.border,
                    ),
                  ),
                  child: InkWell(
                    onTap: onActivate,
                    customBorder: const CircleBorder(),
                    child: Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: Icon(
                        budget.activo
                            ? Icons.check_circle_rounded
                            : Icons.check_circle_outline_rounded,
                        size: 20,
                        color: budget.activo
                            ? AppColors.accentBlue
                            : AppColors.muted,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (budget.detalles.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(budget.detalles, style: AppTextStyles.muted),
          ],
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.only(top: 8),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                AppIconButton(
                  icon: Icons.edit_outlined,
                  tone: AppIconButtonTone.edit,
                  tooltip: 'Editar presupuesto',
                  size: 36,
                  iconSize: 18,
                  onPressed: onEdit,
                ),
                const SizedBox(width: 6),
                AppIconButton(
                  icon: Icons.delete_outline_rounded,
                  tone: AppIconButtonTone.danger,
                  tooltip: 'Eliminar presupuesto',
                  size: 36,
                  iconSize: 18,
                  onPressed: onDelete,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Diálogo modal para crear o editar un presupuesto.
Future<void> showBudgetFormDialog(
  BuildContext context, {
  required Future<void> Function(Budget budget) onSave,
  Budget? existing,
}) {
  return showDialog<void>(
    context: context,
    builder: (context) => _BudgetFormDialog(onSave: onSave, existing: existing),
  );
}

class _BudgetFormDialog extends StatefulWidget {
  const _BudgetFormDialog({required this.onSave, this.existing});

  final Future<void> Function(Budget budget) onSave;
  final Budget? existing;

  @override
  State<_BudgetFormDialog> createState() => _BudgetFormDialogState();
}

class _BudgetFormDialogState extends State<_BudgetFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nombreCtrl;
  late final TextEditingController _montoCtrl;
  late final TextEditingController _detallesCtrl;
  late bool _activo;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final budget = widget.existing;
    _nombreCtrl = TextEditingController(text: budget?.nombre ?? '');
    _montoCtrl = TextEditingController(
      text: budget != null ? formatEditableAmount(budget.monto) : '',
    );
    _detallesCtrl = TextEditingController(text: budget?.detalles ?? '');
    _activo = budget?.activo ?? false;
  }

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _montoCtrl.dispose();
    _detallesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_formKey.currentState?.validate() != true || _saving) return;
    final monto = parseMoneyInput(_montoCtrl.text);
    if (monto == null || monto <= 0) {
      showAppToast(context, 'Ingresá un monto mayor a cero.', isError: true);
      return;
    }

    setState(() => _saving = true);
    try {
      final budget = Budget(
        id: widget.existing?.id ?? '',
        nombre: _nombreCtrl.text.trim(),
        monto: monto,
        detalles: _detallesCtrl.text.trim(),
        activo: _activo,
      );
      await widget.onSave(budget);
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) {
        showAppToast(context, describeError(error), isError: true);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return AlertDialog(
      title: Text(
        isEdit ? 'Editar presupuesto' : 'Nuevo presupuesto',
        style: AppTextStyles.headerTitle,
      ),
      content: SingleChildScrollView(
        child: SizedBox(
          width: 360,
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _nombreCtrl,
                  enabled: !_saving,
                  maxLength: 80,
                  decoration: const InputDecoration(
                    labelText: 'Nombre',
                    hintText: 'Ej. Noviembre 2026',
                    counterText: '',
                  ),
                  validator: (value) {
                    final trimmed = value?.trim() ?? '';
                    if (trimmed.isEmpty) return 'Escribí un nombre.';
                    if (trimmed.toLowerCase() == 'ninguna') {
                      return 'No puede llamarse Ninguna.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _montoCtrl,
                  enabled: !_saving,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Monto tope / asignado',
                    hintText: 'Ej. 60000',
                    prefixText: '\$ ',
                  ),
                  validator: (value) {
                    final parsed = parseMoneyInput(value ?? '');
                    if (parsed == null || parsed <= 0) {
                      return 'Ingresá un monto mayor a cero.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _detallesCtrl,
                  enabled: !_saving,
                  maxLength: 300,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Detalles / notas (opcional)',
                    hintText: 'Ej. Presupuesto mensual del hogar',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 12),
                AppPanel(
                  radius: 14,
                  backgroundColor: AppColors.bg,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Presupuesto activo',
                            style: AppTextStyles.cardTitle,
                          ),
                          Text(
                            _activo
                                ? 'Se sugiere al cargar gastos'
                                : 'Inactivo',
                            style: AppTextStyles.caption,
                          ),
                        ],
                      ),
                      Switch(
                        value: _activo,
                        onChanged: _saving
                            ? null
                            : (value) => setState(() => _activo = value),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        AppSecondaryButton(
          label: 'Cancelar',
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
        ),
        AppPrimaryButton(
          label: isEdit ? 'Guardar' : 'Crear',
          busy: _saving,
          onPressed: _submit,
        ),
      ],
    );
  }
}
