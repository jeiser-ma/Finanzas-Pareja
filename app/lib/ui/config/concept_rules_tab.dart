import 'package:flutter/material.dart';

import '../../models/concept_rule.dart';
import '../../repositories/concept_rule_repository.dart';
import '../../services/error_message.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../widgets/widgets.dart';

class ConceptRulesTab extends StatefulWidget {
  const ConceptRulesTab({
    super.key,
    required this.householdId,
    required this.rules,
  });

  final String householdId;
  final List<ConceptRule> rules;

  @override
  State<ConceptRulesTab> createState() => ConceptRulesTabState();
}

class ConceptRulesTabState extends State<ConceptRulesTab> {
  Future<void> _deleteRule(ConceptRule rule) async {
    final confirmed = await showConfirmDeleteSheet(
      context,
      title: 'Eliminar mapeo de concepto',
      message: '¿Querés eliminar el mapeo para "${rule.clave}"?',
    );
    if (!confirmed || !mounted) return;
    try {
      await ConceptRuleRepository().delete(widget.householdId, rule.id);
      if (mounted) {
        showAppToast(context, 'Mapeo eliminado.');
      }
    } catch (error) {
      if (mounted) {
        showAppToast(context, describeError(error), isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final sorted = [...widget.rules]
      ..sort((a, b) => a.clave.toLowerCase().compareTo(b.clave.toLowerCase()));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionCountHeader(title: 'Mapeos de Concepto', count: sorted.length),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.cardSurface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: const Text(
            'Se aprenden automáticamente al guardar gastos con categoría. Podés eliminar los mapeos que ya no necesites.',
            style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
          ),
        ),
        const SizedBox(height: 12),
        if (sorted.isEmpty)
          const EmptyStateCard(
            icon: Icons.alt_route_rounded,
            title: 'Sin mapeos de concepto',
            message:
                'Los mapeos se generan automáticamente cuando registrás gastos con categoría y concepto.',
          )
        else
          for (var i = 0; i < sorted.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            _ConceptRuleCard(
              rule: sorted[i],
              onDelete: () => _deleteRule(sorted[i]),
            ),
          ],
      ],
    );
  }
}

class _ConceptRuleCard extends StatelessWidget {
  const _ConceptRuleCard({required this.rule, required this.onDelete});

  final ConceptRule rule;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final cat = rule.categoria;
    final sub = rule.subcategoria;

    return AppPanel(
      radius: 16,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  rule.clave,
                  style: AppTextStyles.cardTitle.copyWith(fontSize: 15),
                ),
              ),
              AppIconButton(
                icon: Icons.delete_outline_rounded,
                tone: AppIconButtonTone.danger,
                iconSize: 18,
                onPressed: onDelete,
              ),
            ],
          ),
          if ((cat != null && cat.isNotEmpty) ||
              (sub != null && sub.isNotEmpty)) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (cat != null && cat.isNotEmpty)
                  StatusPill(label: cat, tone: StatusPillTone.blue),
                if (cat != null &&
                    cat.isNotEmpty &&
                    sub != null &&
                    sub.isNotEmpty)
                  const Text(
                    '›',
                    style: TextStyle(
                      color: AppColors.muted,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                if (sub != null && sub.isNotEmpty)
                  StatusPill(label: sub, tone: StatusPillTone.neutral),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
