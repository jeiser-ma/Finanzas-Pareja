import 'package:flutter/material.dart';

import '../../core/dates.dart';
import '../../core/money.dart';
import '../../models/movement.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../widgets/widgets.dart';

Future<void> showInstallmentModal(
  BuildContext context, {
  required Movement movement,
  required Future<void> Function(
    int totalInstallments,
    double totalAmount,
    String firstDateIso,
  )
  onSplit,
}) {
  return showAppBottomSheet(
    context: context,
    title: 'Fraccionar en cuotas',
    child: _InstallmentBottomSheetContent(movement: movement, onSplit: onSplit),
  );
}

class _InstallmentBottomSheetContent extends StatefulWidget {
  const _InstallmentBottomSheetContent({
    required this.movement,
    required this.onSplit,
  });

  final Movement movement;
  final Future<void> Function(
    int totalInstallments,
    double totalAmount,
    String firstDateIso,
  )
  onSplit;

  @override
  State<_InstallmentBottomSheetContent> createState() =>
      _InstallmentBottomSheetContentState();
}

class _InstallmentBottomSheetContentState
    extends State<_InstallmentBottomSheetContent> {
  late final TextEditingController _cuotasCtrl;
  late final TextEditingController _montoCtrl;
  late String _fechaIso;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _cuotasCtrl = TextEditingController(text: '3');
    _montoCtrl = TextEditingController(
      text: formatEditableAmount(widget.movement.monto),
    );
    _fechaIso = widget.movement.fecha;
  }

  @override
  void dispose() {
    _cuotasCtrl.dispose();
    _montoCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final initial = parseIsoDate(_fechaIso) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      setState(() {
        _fechaIso = toIsoDate(picked);
      });
    }
  }

  Future<void> _submit() async {
    if (_saving) return;
    final n = int.tryParse(_cuotasCtrl.text.trim()) ?? 0;
    if (n < 2 || n > 60) {
      showAppToast(
        context,
        'Ingresá una cantidad de cuotas entre 2 y 60.',
        isError: true,
      );
      return;
    }
    final monto = parseMoneyInput(_montoCtrl.text);
    if (monto == null || monto <= 0) {
      showAppToast(
        context,
        'Ingresá un monto total mayor a cero.',
        isError: true,
      );
      return;
    }

    setState(() => _saving = true);
    try {
      await widget.onSplit(n, monto, _fechaIso);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        showAppToast(context, 'Error al fraccionar: $e', isError: true);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final n = int.tryParse(_cuotasCtrl.text.trim()) ?? 1;
    final montoTotal =
        parseMoneyInput(_montoCtrl.text) ?? widget.movement.monto;
    final validN = n >= 2 && n <= 60 ? n : 2;
    final base = double.parse((montoTotal / validN).toStringAsFixed(2));
    final last = double.parse(
      (montoTotal - (base * (validN - 1))).toStringAsFixed(2),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Fraccionarás "${widget.movement.concepto.isNotEmpty ? widget.movement.concepto : 'Gasto'}" en múltiples cuotas.',
          style: AppTextStyles.muted,
        ),
        const SizedBox(height: 32),
        TextFormField(
          controller: _cuotasCtrl,
          enabled: !_saving,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Cantidad de cuotas (2 - 60)',
            hintText: 'Ej. 12',
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _montoCtrl,
          enabled: !_saving,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Monto total',
            prefixText: '\$ ',
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        const Text('Fecha de la 1ª cuota', style: AppTextStyles.muted),
        const SizedBox(height: 8),
        AppPanel(
          radius: 13,
          backgroundColor: AppColors.bg,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          onTap: _saving ? null : _pickDate,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(formatDisplayDate(_fechaIso), style: AppTextStyles.body),
              const Icon(
                Icons.calendar_today_rounded,
                size: 18,
                color: AppColors.muted,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        AppAlertCard(
          title: 'Resumen del fraccionamiento',
          type: AppAlertType.info,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _InstallmentSummaryRow(
                label: 'Cuotas 1 a ${validN - 1}',
                value: '${formatMoney(base)} c/u',
              ),
              const SizedBox(height: 6),
              _InstallmentSummaryRow(
                label: 'Cuota $validN (última)',
                value: formatMoney(last),
              ),
              const SizedBox(height: 6),
              _InstallmentSummaryRow(
                label: 'Fecha última cuota',
                value: formatDisplayDate(addMonthsIso(_fechaIso, validN - 1)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        AppPrimaryButton(
          label: 'Fraccionar',
          busy: _saving,
          onPressed: _submit,
        ),
      ],
    );
  }
}

class _InstallmentSummaryRow extends StatelessWidget {
  const _InstallmentSummaryRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: AppTextStyles.body.copyWith(
            color: AppColors.muted,
            fontSize: 13,
          ),
        ),
        Text(
          value,
          style: AppTextStyles.body.copyWith(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
      ],
    );
  }
}
