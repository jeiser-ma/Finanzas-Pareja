import 'package:flutter/material.dart';

import '../../models/account.dart';
import '../../models/domain_enums.dart';
import '../../models/mail_rule.dart';
import '../../services/error_message.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../widgets/widgets.dart';

const mailTokenCatalog = {
  '{cardnro}': r'(\d+)',
  '{monto}': r'([\d.,]+)',
  '{comercio}': r'(.+?)',
  '{concepto}': r'(.+?)',
  '{cuotas}': r'(\d+(?:\/\d+)?)',
  '{moneda}': r'(UYU|USD|\$U|U\$S|\$)',
  '{banco}': r'(.+?)',
  '{fecha}': r'(\d{1,2}[\/\-]\d{1,2}[\/\-]\d{2,4})',
  '{ignorar}': r'(?:.*?)',
};

class MailTokenInfo {
  final String clave;
  final String tipoDato;
  final String descripcion;

  const MailTokenInfo(this.clave, this.tipoDato, this.descripcion);
}

const mailTokenDictionary = [
  MailTokenInfo(
    '{cardnro}',
    'Dígitos tarjeta',
    'Busca coincidencia en Accounts.CardNro.',
  ),
  MailTokenInfo('{monto}', 'Importe', 'Monto numérico de la compra.'),
  MailTokenInfo('{comercio}', 'Texto', 'Nombre del comercio (Concepto).'),
  MailTokenInfo('{concepto}', 'Texto', 'Concepto u operación.'),
  MailTokenInfo('{cuotas}', 'Cuotas', 'Ej. 3 o 1/6 (opcional).'),
  MailTokenInfo('{moneda}', 'Moneda', r'Ej. UYU, USD, $U, $.'),
  MailTokenInfo('{banco}', 'Banco', 'Institución o banco.'),
  MailTokenInfo('{fecha}', 'Fecha', 'Fecha de la operación.'),
  MailTokenInfo('{ignorar}', 'Variable', 'Descarta texto variable.'),
];

Future<void> showMailRuleFormModal(
  BuildContext context, {
  required List<Account> accounts,
  required String currentUid,
  required Future<void> Function(MailRule rule) onSave,
  MailRule? existing,
}) {
  final isEdit = existing != null;
  return showAppBottomSheet(
    context: context,
    title: isEdit ? 'Editar regla de correo' : 'Nueva regla de correo',
    child: _MailRuleFormBottomSheet(
      accounts: accounts,
      currentUid: currentUid,
      onSave: onSave,
      existing: existing,
    ),
  );
}

class _MailRuleFormBottomSheet extends StatefulWidget {
  const _MailRuleFormBottomSheet({
    required this.accounts,
    required this.currentUid,
    required this.onSave,
    this.existing,
  });

  final List<Account> accounts;
  final String currentUid;
  final Future<void> Function(MailRule rule) onSave;
  final MailRule? existing;

  @override
  State<_MailRuleFormBottomSheet> createState() =>
      _MailRuleFormBottomSheetState();
}

class _MailRuleFormBottomSheetState extends State<_MailRuleFormBottomSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nombreCtrl;
  late final TextEditingController _fromCtrl;
  late final TextEditingController _subjectCtrl;
  late final TextEditingController _regexCtrl;
  late final TextEditingController _tagCtrl;
  late final TextEditingController _testSampleCtrl;

  late MovementType _tipoMov;
  String? _cuentaId;
  late bool _activo;

  final List<String> _excludeFrom = [];
  final List<String> _excludeSubject = [];
  final List<String> _excludeBody = [];

  final _excludeFromCtrl = TextEditingController();
  final _excludeSubjectCtrl = TextEditingController();
  final _excludeBodyCtrl = TextEditingController();

  bool _saving = false;
  bool _showTokenHelp = false;
  bool _showTester = false;
  bool _showExclusions = false;
  bool _showExcludeBodyInfo = false;
  bool? _testSuccess;
  String? _testResultText;
  List<MapEntry<String, String>>? _testMatchedPairs;

  @override
  void initState() {
    super.initState();
    final r = widget.existing;
    _nombreCtrl = TextEditingController(text: r?.nombre ?? '');
    _fromCtrl = TextEditingController(text: r?.fromGmail ?? '');
    _subjectCtrl = TextEditingController(text: r?.subjectGmail ?? '');
    _regexCtrl = TextEditingController(text: r?.regexGmail ?? '');
    _tagCtrl = TextEditingController(text: r?.tagGmail ?? 'Registered');
    _testSampleCtrl = TextEditingController(
      text:
          'Estimado cliente, su tarjeta *9004 registró una compra en TIENDA INGLESA por \$U 1.500,00 el 10/11/2026 en 3 cuotas.',
    );

    _tipoMov = r?.tipoMov ?? MovementType.gasto;
    _cuentaId = r?.cuentaId;
    _activo = r?.activo ?? true;

    if (r != null) {
      _excludeFrom.addAll(r.excludeFrom);
      _excludeSubject.addAll(r.excludeSubject);
      _excludeBody.addAll(r.excludeBody);
      if (_excludeFrom.isNotEmpty ||
          _excludeSubject.isNotEmpty ||
          _excludeBody.isNotEmpty) {
        _showExclusions = true;
      }
    }
  }

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _fromCtrl.dispose();
    _subjectCtrl.dispose();
    _regexCtrl.dispose();
    _tagCtrl.dispose();
    _testSampleCtrl.dispose();
    _excludeFromCtrl.dispose();
    _excludeSubjectCtrl.dispose();
    _excludeBodyCtrl.dispose();
    super.dispose();
  }

  void _insertToken(String token) {
    final text = _regexCtrl.text;
    final selection = _regexCtrl.selection;
    if (selection.isValid && selection.start >= 0) {
      final newText =
          text.substring(0, selection.start) +
          token +
          text.substring(selection.end);
      _regexCtrl.text = newText;
      _regexCtrl.selection = TextSelection.collapsed(
        offset: selection.start + token.length,
      );
    } else {
      _regexCtrl.text = text + token;
    }
  }

  void _runTestMatch() {
    final pattern = _regexCtrl.text.trim();
    final sample = _testSampleCtrl.text;
    if (pattern.isEmpty) {
      setState(() {
        _testSuccess = false;
        _testResultText = 'Ingresá una plantilla o patrón regex.';
        _testMatchedPairs = null;
      });
      return;
    }

    try {
      var compiled = pattern;
      mailTokenCatalog.forEach((token, rx) {
        compiled = compiled.replaceAll(token, rx);
      });

      final regex = RegExp(compiled, caseSensitive: false);
      final match = regex.firstMatch(sample);
      if (match == null) {
        setState(() {
          _testSuccess = false;
          _testResultText = 'Sin coincidencia con el correo de prueba.';
          _testMatchedPairs = null;
        });
      } else {
        final tokenOccurrences = <MapEntry<int, String>>[];
        for (final token in mailTokenCatalog.keys) {
          if (token == '{ignorar}') continue;
          int index = pattern.indexOf(token);
          while (index != -1) {
            tokenOccurrences.add(MapEntry(index, token));
            index = pattern.indexOf(token, index + 1);
          }
        }
        tokenOccurrences.sort((a, b) => a.key.compareTo(b.key));

        final matchedPairs = <MapEntry<String, String>>[];
        for (var i = 1; i <= match.groupCount; i++) {
          if (i - 1 < tokenOccurrences.length) {
            final tokenName = tokenOccurrences[i - 1].value;
            final val = match.group(i) ?? '';
            matchedPairs.add(MapEntry(tokenName, val));
          } else {
            matchedPairs.add(MapEntry('Grupo $i', match.group(i) ?? ''));
          }
        }

        setState(() {
          _testSuccess = true;
          _testResultText = matchedPairs.isEmpty
              ? '¡Match exitoso! (Sin grupos de captura)'
              : null;
          _testMatchedPairs = matchedPairs;
        });
      }
    } catch (e) {
      setState(() {
        _testSuccess = false;
        _testResultText = 'Error en el patrón: $e';
        _testMatchedPairs = null;
      });
    }
  }

  void _addExclusion(String field, TextEditingController controller) {
    final text = controller.text.trim();
    if (text.isEmpty) return;
    final parts = text
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty);
    setState(() {
      final targetList = switch (field) {
        'from' => _excludeFrom,
        'subject' => _excludeSubject,
        _ => _excludeBody,
      };
      for (final p in parts) {
        if (!targetList.contains(p)) {
          targetList.add(p);
        }
      }
      controller.clear();
    });
  }

  void _removeExclusion(String field, int index) {
    setState(() {
      final targetList = switch (field) {
        'from' => _excludeFrom,
        'subject' => _excludeSubject,
        _ => _excludeBody,
      };
      if (index >= 0 && index < targetList.length) {
        targetList.removeAt(index);
      }
    });
  }

  Widget _buildExclusionField({
    required String label,
    required String hint,
    required TextEditingController controller,
    required List<String> items,
    required String fieldKey,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTextStyles.caption),
        const SizedBox(height: 6),
        Container(
          decoration: BoxDecoration(
            color: AppColors.bg,
            borderRadius: BorderRadius.circular(100),
            border: Border.all(color: AppColors.border),
          ),
          padding: const EdgeInsets.only(left: 14, right: 4, top: 2, bottom: 2),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  enabled: !_saving,
                  maxLength: 120,
                  decoration: InputDecoration(
                    hintText: hint,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    counterText: '',
                    isDense: true,
                  ),
                  onSubmitted: (_) => _addExclusion(fieldKey, controller),
                ),
              ),
              SizedBox(
                width: 32,
                height: 32,
                child: IconButton(
                  padding: EdgeInsets.zero,
                  onPressed: _saving
                      ? null
                      : () => _addExclusion(fieldKey, controller),
                  icon: const Icon(Icons.add, size: 18),
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: const CircleBorder(),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (items.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var i = 0; i < items.length; i++)
                Chip(
                  label: Text(items[i]),
                  deleteIcon: const Icon(Icons.close, size: 14),
                  onDeleted: _saving
                      ? null
                      : () => _removeExclusion(fieldKey, i),
                  backgroundColor: AppColors.activeChipBg,
                  labelStyle: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textPrimary,
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Future<void> _submit() async {
    if (_formKey.currentState?.validate() != true || _saving) return;

    _addExclusion('from', _excludeFromCtrl);
    _addExclusion('subject', _excludeSubjectCtrl);
    _addExclusion('body', _excludeBodyCtrl);

    setState(() => _saving = true);
    try {
      final rule = MailRule(
        id: widget.existing?.id ?? '',
        nombre: _nombreCtrl.text.trim(),
        ownerUid: widget.existing?.ownerUid ?? widget.currentUid,
        fromGmail: _fromCtrl.text.trim(),
        subjectGmail: _subjectCtrl.text.trim(),
        regexGmail: _regexCtrl.text.trim(),
        tagGmail: _tagCtrl.text.trim(),
        tipoMov: _tipoMov,
        cuentaId: _cuentaId,
        activo: _activo,
        excludeFrom: _excludeFrom,
        excludeSubject: _excludeSubject,
        excludeBody: _excludeBody,
      );

      await widget.onSave(rule);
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

    return Form(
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
              labelText: 'Nombre de la regla',
              hintText: 'Ej. Notificación BROU Compra',
              counterText: '',
            ),
            validator: (v) =>
                (v?.trim().isEmpty ?? true) ? 'Escribí un nombre.' : null,
          ),
          const SizedBox(height: 12),
          AppPanel(
            radius: 14,
            backgroundColor: AppColors.bg,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Regla activa', style: AppTextStyles.cardTitle),
                Switch(
                  value: _activo,
                  onChanged: _saving
                      ? null
                      : (val) => setState(() => _activo = val),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _fromCtrl,
                  enabled: !_saving,
                  decoration: const InputDecoration(
                    labelText: 'Remitente (From)',
                    hintText: 'Ej. notificaciones@brou.com.uy',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextFormField(
                  controller: _subjectCtrl,
                  enabled: !_saving,
                  decoration: const InputDecoration(
                    labelText: 'Asunto (Subject)',
                    hintText: 'Ej. Compra realizada',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text('Tipo de movimiento', style: AppTextStyles.caption),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: AppChip(
                  label: MovementType.gasto.firestoreValue,
                  icon: Icons.remove,
                  active: _tipoMov == MovementType.gasto,
                  tone: AppChipTone.expense,
                  onTap: _saving
                      ? null
                      : () => setState(() => _tipoMov = MovementType.gasto),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: AppChip(
                  label: MovementType.ingreso.firestoreValue,
                  icon: Icons.add,
                  active: _tipoMov == MovementType.ingreso,
                  tone: AppChipTone.income,
                  onTap: _saving
                      ? null
                      : () => setState(() => _tipoMov = MovementType.ingreso),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text('Cuenta predeterminada', style: AppTextStyles.caption),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                AppChip(
                  label: 'Auto por CardNro / Banco',
                  active: _cuentaId == null,
                  onTap: _saving
                      ? null
                      : () => setState(() => _cuentaId = null),
                ),
                const SizedBox(width: 8),
                for (final a in widget.accounts) ...[
                  AppChip(
                    label: a.nombre,
                    dotColor: a.tipo == AccountType.activo
                        ? AppColors.income
                        : AppColors.expense,
                    active: _cuentaId == a.id,
                    onTap: _saving
                        ? null
                        : () => setState(() => _cuentaId = a.id),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 24),
          TextFormField(
            controller: _tagCtrl,
            enabled: !_saving,
            maxLength: 80,
            decoration: const InputDecoration(
              labelText: 'Etiqueta Gmail',
              hintText: 'Ej. Registered',
              counterText: '',
            ),
          ),

          const SizedBox(height: 14),
          const Text(
            'Plantilla de extracción (frase del mail)',
            style: AppTextStyles.caption,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _regexCtrl,
            enabled: !_saving,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Plantilla / Patrón regex',
              hintText:
                  'Ej. Compra con tarjeta *{cardnro} en {comercio} por {moneda} {monto}',
            ),
            validator: (v) =>
                (v?.trim().isEmpty ?? true) ? 'Escribí un patrón.' : null,
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final token in mailTokenCatalog.keys) ...[
                  AppChip(
                    label: token,
                    textColor: AppColors.accentBlue,
                    onTap: _saving ? null : () => _insertToken(token),
                  ),
                  const SizedBox(width: 4),
                ],
              ],
            ),
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => setState(() => _showTokenHelp = !_showTokenHelp),
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _showTokenHelp ? 'Ocultar variables' : 'Ver variables',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    _showTokenHelp
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    size: 16,
                    color: AppColors.primary,
                  ),
                ],
              ),
            ),
          ),
          if (_showTokenHelp) ...[
            const SizedBox(height: 10),
            AppAlertCard(
              title: 'Variables disponibles para plantillas',
              type: AppAlertType.info,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final info in mailTokenDictionary) ...[
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: RichText(
                        text: TextSpan(
                          style: AppTextStyles.caption.copyWith(fontSize: 11),
                          children: [
                            TextSpan(
                              text: info.clave,
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontWeight: FontWeight.w700,
                                color: AppColors.accentBlue,
                              ),
                            ),
                            TextSpan(
                              text: ' (${info.tipoDato}): ',
                              style: const TextStyle(color: AppColors.muted),
                            ),
                            TextSpan(
                              text: info.descripcion,
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          const Text('Prueba y validación', style: AppTextStyles.caption),
          const SizedBox(height: 6),
          AppPanel(
            radius: 12,
            backgroundColor: AppColors.bg,
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                InkWell(
                  onTap: () => setState(() => _showTester = !_showTester),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(
                        child: Row(
                          children: [
                            Icon(
                              Icons.science_outlined,
                              size: 18,
                              color: AppColors.muted,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Probar con texto de ejemplo',
                              style: AppTextStyles.cardTitle,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        _showTester
                            ? Icons.expand_less_rounded
                            : Icons.expand_more_rounded,
                        color: AppColors.muted,
                      ),
                    ],
                  ),
                ),
                if (_showTester) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: _testSampleCtrl,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      hintText:
                          'Pega aquí un fragmento de correo real para validar...',
                      labelText: 'Texto del correo de prueba',
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _runTestMatch,
                      icon: const Icon(Icons.science_outlined, size: 16),
                      label: const Text('Probar patrón'),
                    ),
                  ),
                  if (_testResultText != null || _testMatchedPairs != null) ...[
                    const SizedBox(height: 12),
                    AppAlertCard(
                      title: _testSuccess == true
                          ? '¡Match exitoso!'
                          : 'Resultado de la prueba',
                      type: _testSuccess == true
                          ? AppAlertType.success
                          : AppAlertType.error,
                      child:
                          _testMatchedPairs != null &&
                              _testMatchedPairs!.isNotEmpty
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (final pair in _testMatchedPairs!)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 4),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          pair.key,
                                          style: AppTextStyles.mono.copyWith(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.accentBlue,
                                          ),
                                        ),
                                        const SizedBox(width: 16),
                                        Expanded(
                                          child: Text(
                                            pair.value,
                                            textAlign: TextAlign.right,
                                            style: AppTextStyles.mono.copyWith(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            )
                          : Text(
                              _testResultText ?? '',
                              style: AppTextStyles.mono.copyWith(fontSize: 12),
                            ),
                    ),
                  ],
                ],
              ],
            ),
          ),

          const SizedBox(height: 14),
          AppPanel(
            radius: 12,
            backgroundColor: AppColors.bg,
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                InkWell(
                  onTap: () =>
                      setState(() => _showExclusions = !_showExclusions),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            const Icon(
                              Icons.filter_list_off_rounded,
                              size: 18,
                              color: AppColors.muted,
                            ),
                            const SizedBox(width: 8),
                            const Text(
                              'Filtros de exclusión (opcional)',
                              style: AppTextStyles.cardTitle,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (_excludeFrom.isNotEmpty ||
                                _excludeSubject.isNotEmpty ||
                                _excludeBody.isNotEmpty) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.expenseBg,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: AppColors.expense.withValues(
                                      alpha: 0.3,
                                    ),
                                  ),
                                ),
                                child: Text(
                                  '${_excludeFrom.length + _excludeSubject.length + _excludeBody.length}',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.expenseChipText,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      Icon(
                        _showExclusions
                            ? Icons.expand_less_rounded
                            : Icons.expand_more_rounded,
                        color: AppColors.muted,
                      ),
                    ],
                  ),
                ),
                if (_showExclusions) ...[
                  const SizedBox(height: 12),
                  _buildExclusionField(
                    label: 'Excluir remitente (From)',
                    hint: 'Ej. promo@brou.com.uy',
                    controller: _excludeFromCtrl,
                    items: _excludeFrom,
                    fieldKey: 'from',
                  ),
                  const SizedBox(height: 12),
                  _buildExclusionField(
                    label: 'Excluir asunto (Subject)',
                    hint: 'Ej. DGI',
                    controller: _excludeSubjectCtrl,
                    items: _excludeSubject,
                    fieldKey: 'subject',
                  ),
                  const SizedBox(height: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text(
                            'Excluir texto (Cuerpo / Asunto)',
                            style: AppTextStyles.caption,
                          ),
                          const SizedBox(width: 6),
                          GestureDetector(
                            onTap: () => setState(
                              () =>
                                  _showExcludeBodyInfo = !_showExcludeBodyInfo,
                            ),
                            child: Container(
                              width: 16,
                              height: 16,
                              decoration: BoxDecoration(
                                color: AppColors.activeChipBg,
                                shape: BoxShape.circle,
                                border: Border.all(color: AppColors.border),
                              ),
                              child: const Center(
                                child: Text(
                                  'i',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (_showExcludeBodyInfo) ...[
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppColors.bg,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: const Text(
                            'Descarta el correo si el texto aparece en el cuerpo o en el asunto (Gmail no distingue un filtro exclusivo solo para el cuerpo).',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 6),
                      Container(
                        decoration: BoxDecoration(
                          color: AppColors.bg,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: AppColors.border),
                        ),
                        padding: const EdgeInsets.only(
                          left: 14,
                          right: 4,
                          top: 2,
                          bottom: 2,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _excludeBodyCtrl,
                                enabled: !_saving,
                                maxLength: 120,
                                decoration: const InputDecoration(
                                  hintText: 'Ej. Anulado',
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  counterText: '',
                                  isDense: true,
                                ),
                                onSubmitted: (_) =>
                                    _addExclusion('body', _excludeBodyCtrl),
                              ),
                            ),
                            SizedBox(
                              width: 32,
                              height: 32,
                              child: IconButton(
                                padding: EdgeInsets.zero,
                                onPressed: _saving
                                    ? null
                                    : () => _addExclusion(
                                        'body',
                                        _excludeBodyCtrl,
                                      ),
                                icon: const Icon(Icons.add, size: 18),
                                style: IconButton.styleFrom(
                                  backgroundColor: AppColors.primary,
                                  foregroundColor: Colors.white,
                                  shape: const CircleBorder(),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_excludeBody.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (var i = 0; i < _excludeBody.length; i++)
                              Chip(
                                label: Text(_excludeBody[i]),
                                deleteIcon: const Icon(Icons.close, size: 14),
                                onDeleted: _saving
                                    ? null
                                    : () => _removeExclusion('body', i),
                                backgroundColor: AppColors.activeChipBg,
                                labelStyle: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 20),
          AppPrimaryButton(
            label: isEdit ? 'Guardar regla' : 'Crear regla',
            busy: _saving,
            onPressed: _submit,
          ),
        ],
      ),
    );
  }
}
