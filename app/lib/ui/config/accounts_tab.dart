import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/account.dart';
import '../../models/domain_enums.dart';
import '../../models/household.dart';
import '../../services/error_message.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../widgets/widgets.dart';

class AccountsTab extends StatelessWidget {
  const AccountsTab({
    super.key,
    required this.accounts,
    required this.members,
    required this.onEdit,
    required this.onDelete,
  });

  final List<Account> accounts;
  final List<HouseholdMember> members;
  final ValueChanged<Account> onEdit;
  final ValueChanged<Account> onDelete;

  @override
  Widget build(BuildContext context) {
    final memberMap = {for (final m in members) m.uid: m};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionCountHeader(title: 'Cuentas', count: accounts.length),
        const SizedBox(height: 12),
        if (accounts.isEmpty)
          const EmptyStateCard(
            icon: Icons.account_balance_outlined,
            title: 'Sin cuentas',
            message:
                'Tocá el botón + para agregar tus cuentas bancarias, efectivo o tarjetas.',
          )
        else
          for (var i = 0; i < accounts.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            _AccountConfigCard(
              account: accounts[i],
              memberMap: memberMap,
              onEdit: () => onEdit(accounts[i]),
              onDelete: () => onDelete(accounts[i]),
            ),
          ],
      ],
    );
  }
}

class _AccountConfigCard extends StatelessWidget {
  const _AccountConfigCard({
    required this.account,
    required this.memberMap,
    required this.onEdit,
    required this.onDelete,
  });

  final Account account;
  final Map<String, HouseholdMember> memberMap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final isPasivo = account.tipo == AccountType.pasivo;
    final hasFooterInfo =
        account.cardNro.isNotEmpty || account.diaCierre != null;

    return Opacity(
      opacity: account.activa ? 1 : 0.65,
      child: AppPanel(
        radius: 16,
        padding: const EdgeInsets.all(14),
        onTap: onEdit,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                for (final uid in account.titularUids)
                  if (memberMap[uid] != null) ...[
                    UserChip(
                      nombre: memberMap[uid]!.nombre,
                      colorHex: memberMap[uid]!.color,
                      avatarUrl: memberMap[uid]!.avatar,
                      active: true,
                      showName: false,
                    ),
                    const SizedBox(width: 6),
                  ],
                Expanded(
                  child: Text(account.nombre, style: AppTextStyles.cardTitle),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                StatusPill(
                  label: account.tipo.firestoreValue,
                  tone: isPasivo
                      ? StatusPillTone.expense
                      : StatusPillTone.income,
                ),
                if (account.banco != null && account.banco!.trim().isNotEmpty)
                  StatusPill(
                    label: account.banco!,
                    tone: StatusPillTone.neutral,
                  ),
                if (!account.activa)
                  const StatusPill(
                    label: 'Archivada',
                    tone: StatusPillTone.neutral,
                    uppercase: true,
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.only(top: 8),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: hasFooterInfo
                        ? Wrap(
                            spacing: 10,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (account.cardNro.isNotEmpty)
                                Text(
                                  '•••• ${account.cardNro}',
                                  style: AppTextStyles.mono,
                                ),
                              if (account.diaCierre != null)
                                Text(
                                  'Cierre día ${account.diaCierre}',
                                  style: AppTextStyles.caption,
                                ),
                            ],
                          )
                        : const SizedBox.shrink(),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppIconButton(
                        icon: Icons.edit_outlined,
                        tone: AppIconButtonTone.edit,
                        tooltip: 'Editar cuenta',
                        size: 36,
                        iconSize: 18,
                        onPressed: onEdit,
                      ),
                      const SizedBox(width: 6),
                      AppIconButton(
                        icon: Icons.delete_outline_rounded,
                        tone: AppIconButtonTone.danger,
                        tooltip: 'Eliminar cuenta',
                        size: 36,
                        iconSize: 18,
                        onPressed: onDelete,
                      ),
                    ],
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

/// Diálogo modal para crear o editar una cuenta.
Future<void> showAccountFormDialog(
  BuildContext context, {
  required List<HouseholdMember> members,
  required String currentUid,
  required Future<void> Function(Account account) onSave,
  Account? existing,
}) {
  return showDialog<void>(
    context: context,
    builder: (context) => _AccountFormDialog(
      members: members,
      currentUid: currentUid,
      onSave: onSave,
      existing: existing,
    ),
  );
}

class _AccountFormDialog extends StatefulWidget {
  const _AccountFormDialog({
    required this.members,
    required this.currentUid,
    required this.onSave,
    this.existing,
  });

  final List<HouseholdMember> members;
  final String currentUid;
  final Future<void> Function(Account account) onSave;
  final Account? existing;

  @override
  State<_AccountFormDialog> createState() => _AccountFormDialogState();
}

class _AccountFormDialogState extends State<_AccountFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nombreCtrl;
  late final TextEditingController _bancoCtrl;
  late final TextEditingController _cardNroCtrl;
  late final TextEditingController _diaCierreCtrl;
  late AccountType _tipo;
  late Set<String> _titularUids;
  late bool _activa;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final acc = widget.existing;
    _nombreCtrl = TextEditingController(text: acc?.nombre ?? '');
    _bancoCtrl = TextEditingController(text: acc?.banco ?? '');
    _cardNroCtrl = TextEditingController(text: acc?.cardNro ?? '');
    _diaCierreCtrl = TextEditingController(
      text: acc?.diaCierre?.toString() ?? '',
    );
    _tipo = acc?.tipo ?? AccountType.activo;
    _titularUids = acc != null ? {...acc.titularUids} : {widget.currentUid};
    _activa = acc?.activa ?? true;
  }

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _bancoCtrl.dispose();
    _cardNroCtrl.dispose();
    _diaCierreCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_formKey.currentState?.validate() != true || _saving) return;
    setState(() => _saving = true);
    try {
      final diaCierreText = _diaCierreCtrl.text.trim();
      final diaCierre = _tipo == AccountType.pasivo && diaCierreText.isNotEmpty
          ? int.tryParse(diaCierreText)
          : null;

      final account = Account(
        id: widget.existing?.id ?? '',
        nombre: _nombreCtrl.text.trim(),
        tipo: _tipo,
        banco: _bancoCtrl.text.trim().isEmpty ? null : _bancoCtrl.text.trim(),
        titularUids: _titularUids.toList(),
        cardNro: _cardNroCtrl.text.trim(),
        diaCierre: diaCierre,
        activa: _activa,
      );

      await widget.onSave(account);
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
    final isPasivo = _tipo == AccountType.pasivo;

    return AlertDialog(
      title: Text(
        isEdit ? 'Editar cuenta' : 'Nueva cuenta',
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
                    hintText: 'Ej. BROU Débito, OCA, Efectivo',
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
                const Text('Tipo de cuenta', style: AppTextStyles.caption),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: AppChip(
                        label: 'Activo',
                        active: _tipo == AccountType.activo,
                        tone: AppChipTone.income,
                        onTap: _saving
                            ? null
                            : () => setState(() => _tipo = AccountType.activo),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: AppChip(
                        label: 'Pasivo',
                        active: _tipo == AccountType.pasivo,
                        tone: AppChipTone.expense,
                        onTap: _saving
                            ? null
                            : () => setState(() => _tipo = AccountType.pasivo),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  _tipo == AccountType.activo
                      ? 'Efectivo o tarjeta de débito'
                      : 'Tarjeta de crédito',
                  style: AppTextStyles.caption,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _bancoCtrl,
                  enabled: !_saving,
                  maxLength: 80,
                  decoration: const InputDecoration(
                    labelText: 'Banco / Institución (opcional)',
                    hintText: 'Ej. BROU, OCA, Santander',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _cardNroCtrl,
                        enabled: !_saving,
                        maxLength: 4,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        decoration: const InputDecoration(
                          labelText: 'Últimos 4 dígitos',
                          hintText: 'Ej. 9004',
                          counterText: '',
                        ),
                        validator: (value) {
                          final trimmed = value?.trim() ?? '';
                          if (trimmed.isNotEmpty && trimmed.length != 4) {
                            return 'Deben ser 4 dígitos.';
                          }
                          return null;
                        },
                      ),
                    ),
                    if (isPasivo) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: _diaCierreCtrl,
                          enabled: !_saving,
                          maxLength: 2,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          decoration: const InputDecoration(
                            labelText: 'Día de cierre',
                            hintText: '1–31',
                            counterText: '',
                          ),
                          validator: (value) {
                            final trimmed = value?.trim() ?? '';
                            if (trimmed.isEmpty) return null;
                            final day = int.tryParse(trimmed);
                            if (day == null || day < 1 || day > 31) {
                              return 'Entre 1 y 31.';
                            }
                            return null;
                          },
                        ),
                      ),
                    ],
                  ],
                ),
                if (widget.members.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  const Text(
                    'Titulares de la cuenta',
                    style: AppTextStyles.caption,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final member in widget.members)
                        UserChip(
                          nombre: member.nombre,
                          colorHex: member.color,
                          avatarUrl: member.avatar,
                          active: _titularUids.contains(member.uid),
                          onTap: _saving
                              ? null
                              : () {
                                  setState(() {
                                    if (_titularUids.contains(member.uid)) {
                                      _titularUids.remove(member.uid);
                                    } else {
                                      _titularUids.add(member.uid);
                                    }
                                  });
                                },
                        ),
                    ],
                  ),
                ],
                if (isEdit) ...[
                  const SizedBox(height: 14),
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
                              'Cuenta activa',
                              style: AppTextStyles.cardTitle,
                            ),
                            Text(
                              _activa ? 'Visible al cargar' : 'Archivada',
                              style: AppTextStyles.caption,
                            ),
                          ],
                        ),
                        Switch(
                          value: _activa,
                          onChanged: _saving
                              ? null
                              : (value) => setState(() => _activa = value),
                        ),
                      ],
                    ),
                  ),
                ],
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
