import 'package:flutter/material.dart';

import '../../models/account.dart';
import '../../models/domain_enums.dart';
import '../../models/mail_rule.dart';
import '../../repositories/mail_rule_repository.dart';
import '../../services/error_message.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../widgets/widgets.dart';
import 'mail_rule_form_modal.dart';
import '../gmail_sync/gmail_sync_screen.dart';

class MailRulesTab extends StatefulWidget {
  const MailRulesTab({
    super.key,
    required this.householdId,
    required this.currentUid,
    required this.rules,
    required this.accounts,
  });

  final String householdId;
  final String currentUid;
  final List<MailRule> rules;
  final List<Account> accounts;

  @override
  State<MailRulesTab> createState() => MailRulesTabState();
}

class MailRulesTabState extends State<MailRulesTab> {
  Future<void> openCreateModal() async {
    final repo = MailRuleRepository();
    await showMailRuleFormModal(
      context,
      accounts: widget.accounts,
      currentUid: widget.currentUid,
      onSave: (ruleDraft) async {
        await repo.create(widget.householdId, ruleDraft);
        if (mounted) {
          showAppToast(context, 'Regla de correo creada.');
        }
      },
    );
  }

  Future<void> _openEditModal(MailRule existing) async {
    final repo = MailRuleRepository();
    await showMailRuleFormModal(
      context,
      existing: existing,
      accounts: widget.accounts,
      currentUid: widget.currentUid,
      onSave: (ruleDraft) async {
        await repo.update(widget.householdId, ruleDraft);
        if (mounted) {
          showAppToast(context, 'Regla de correo actualizada.');
        }
      },
    );
  }

  Future<void> _deleteRule(MailRule rule) async {
    final confirmed = await showConfirmDeleteSheet(
      context,
      title: 'Eliminar regla de correo',
      message: '¿Querés eliminar "${rule.nombre}"?',
    );
    if (!confirmed || !mounted) return;
    try {
      await MailRuleRepository().delete(widget.householdId, rule.id);
      if (mounted) {
        showAppToast(context, 'Regla eliminada.');
      }
    } catch (error) {
      if (mounted) {
        showAppToast(context, describeError(error), isError: true);
      }
    }
  }

  Future<void> _toggleActive(MailRule rule) async {
    try {
      final updated = MailRule(
        id: rule.id,
        nombre: rule.nombre,
        ownerUid: rule.ownerUid,
        fromGmail: rule.fromGmail,
        subjectGmail: rule.subjectGmail,
        regexGmail: rule.regexGmail,
        tagGmail: rule.tagGmail,
        tipoMov: rule.tipoMov,
        cuentaId: rule.cuentaId,
        activo: !rule.activo,
        excludeFrom: rule.excludeFrom,
        excludeSubject: rule.excludeSubject,
        excludeBody: rule.excludeBody,
      );
      await MailRuleRepository().update(widget.householdId, updated);
      if (mounted) {
        showAppToast(
          context,
          updated.activo ? 'Regla activada.' : 'Regla desactivada.',
        );
      }
    } catch (error) {
      if (mounted) {
        showAppToast(context, describeError(error), isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final accountMap = {for (final a in widget.accounts) a.id: a.nombre};
    final sorted = [
      ...widget.rules,
    ]..sort((a, b) => a.nombre.toLowerCase().compareTo(b.nombre.toLowerCase()));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ElevatedButton.icon(
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => GmailSyncScreen(
                  householdId: widget.householdId,
                  currentUid: widget.currentUid,
                  defaultUserUids: [widget.currentUid],
                ),
              ),
            );
          },
          icon: const Icon(Icons.sync_rounded, size: 18),
          label: const Text('Sincronizar Correos de Gmail'),
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 12),
          ),
        ),
        const SizedBox(height: 16),
        SectionCountHeader(title: 'Reglas de Correo', count: sorted.length),
        const SizedBox(height: 12),
        if (sorted.isEmpty)
          const EmptyStateCard(
            icon: Icons.mail_outline_rounded,
            title: 'Sin reglas de correo',
            message:
                'Automatizá la importación de movimientos creando reglas basadas en correos bancarios.',
          )
        else
          for (var i = 0; i < sorted.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            _MailRuleCard(
              rule: sorted[i],
              accountName: sorted[i].cuentaId != null
                  ? accountMap[sorted[i].cuentaId]
                  : null,
              onEdit: () => _openEditModal(sorted[i]),
              onDelete: () => _deleteRule(sorted[i]),
              onToggleActive: () => _toggleActive(sorted[i]),
            ),
          ],
      ],
    );
  }
}

class _MailRuleCard extends StatelessWidget {
  const _MailRuleCard({
    required this.rule,
    this.accountName,
    required this.onEdit,
    required this.onDelete,
    required this.onToggleActive,
  });

  final MailRule rule;
  final String? accountName;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onToggleActive;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: rule.activo ? 1 : 0.65,
      child: AppPanel(
        radius: 16,
        padding: const EdgeInsets.all(14),
        onTap: onEdit,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(rule.nombre, style: AppTextStyles.cardTitle),
                ),
                Switch(value: rule.activo, onChanged: (_) => onToggleActive()),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                StatusPill(
                  label: rule.tipoMov.firestoreValue,
                  tone: rule.tipoMov == MovementType.ingreso
                      ? StatusPillTone.income
                      : StatusPillTone.expense,
                ),
                if (rule.tagGmail.isNotEmpty)
                  StatusPill(
                    label: '#${rule.tagGmail}',
                    tone: StatusPillTone.neutral,
                  ),
                if (accountName != null)
                  StatusPill(
                    label: 'Cuenta: $accountName',
                    tone: StatusPillTone.blue,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (rule.fromGmail.isNotEmpty)
              Text('De: ${rule.fromGmail}', style: AppTextStyles.caption),
            if (rule.subjectGmail.isNotEmpty)
              Text(
                'Asunto: ${rule.subjectGmail}',
                style: AppTextStyles.caption,
              ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.bg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'Patrón: ${rule.regexGmail}',
                style: AppTextStyles.mono.copyWith(fontSize: 12),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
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
                    tooltip: 'Editar regla',
                    size: 36,
                    iconSize: 18,
                    onPressed: onEdit,
                  ),
                  const SizedBox(width: 6),
                  AppIconButton(
                    icon: Icons.delete_outline_rounded,
                    tone: AppIconButtonTone.danger,
                    tooltip: 'Eliminar regla',
                    size: 36,
                    iconSize: 18,
                    onPressed: onDelete,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
