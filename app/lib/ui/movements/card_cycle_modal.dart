import 'package:flutter/material.dart';

import '../../core/dates.dart';
import '../../core/money.dart';
import '../../services/card_payment_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../widgets/widgets.dart';

Future<void> showCardCycleModal(
  BuildContext context, {
  required String householdId,
  required String pagoTarjetaId,
}) async {
  final service = CardPaymentService();
  final details = await service.getCycleDetails(householdId, pagoTarjetaId);
  if (!context.mounted) return;

  if (details == null) {
    showAppToast(
      context,
      'No se pudieron cargar los detalles del ciclo.',
      isError: true,
    );
    return;
  }

  await showAppBottomSheet(
    context: context,
    title: 'Consumos del ciclo · ${details.tarjetaNombre ?? 'Tarjeta'}',
    child: _CardCycleBottomSheetContent(details: details),
  );
}

class _CardCycleBottomSheetContent extends StatelessWidget {
  const _CardCycleBottomSheetContent({required this.details});

  final CycleDetails details;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Ciclo: ${details.cicloInicio != null ? formatDisplayDate(details.cicloInicio!) : 'Inicio'} → ${formatDisplayDate(details.fechaCierre ?? details.pagoTarjeta.fecha)}',
          style: AppTextStyles.muted,
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: _SummaryCard(
                label: 'Pagado',
                value: formatMoney(details.montoPagado),
                color: AppColors.accentBlue,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _SummaryCard(
                label: 'Consumos',
                value: formatMoney(details.totalConsumos),
                color: AppColors.expense,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _SummaryCard(
                label: 'Impuestos',
                value: formatMoney(details.impuesto),
                color: AppColors.muted,
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        const Text(
          'Gastos incluidos en el ciclo',
          style: AppTextStyles.sectionTitle,
        ),
        const SizedBox(height: 10),
        if (details.consumos.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(
              child: Text(
                'No hay consumos registrados en este ciclo.',
                style: AppTextStyles.muted,
              ),
            ),
          )
        else
          ...details.consumos.map(
            (m) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AppPanel(
                radius: 12,
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            m.concepto.isNotEmpty
                                ? m.concepto
                                : (m.categoria ?? 'Gasto'),
                            style: AppTextStyles.cardTitle,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${formatDisplayDate(m.fecha)}${m.categoria != null ? ' · ${m.categoria}' : ''}',
                            style: AppTextStyles.caption,
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '-${formatMoney(m.monto)}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.expense,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AppPanel(
      radius: 12,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppTextStyles.caption),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
