import 'dart:async';
import 'package:flutter/material.dart';

import '../../core/dates.dart';
import '../../core/money.dart';
import '../../models/account.dart';
import '../../models/budget.dart';
import '../../models/domain_enums.dart';
import '../../models/household.dart';
import '../../models/household_config.dart';
import '../../models/movement.dart';
import '../../repositories/movement_repository.dart';
import '../../services/card_payment_service.dart';
import '../../services/error_message.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../widgets/widgets.dart';

/// Pantalla completa para cargar, editar o clonar un movimiento (`#screen-cargar`).
class MovementFormScreen extends StatefulWidget {
  const MovementFormScreen({
    super.key,
    required this.householdId,
    required this.currentUid,
    required this.members,
    required this.accounts,
    required this.budgets,
    required this.config,
    this.existing,
    this.isClone = false,
  });

  final String householdId;
  final String currentUid;
  final List<HouseholdMember> members;
  final List<Account> accounts;
  final List<Budget> budgets;
  final HouseholdConfig config;
  final Movement? existing;
  final bool isClone;

  @override
  State<MovementFormScreen> createState() => _MovementFormScreenState();
}

class _MovementFormScreenState extends State<MovementFormScreen> {
  final _repo = MovementRepository();
  final _cardPaymentService = CardPaymentService();
  late final TextEditingController _amountCtrl;
  late final TextEditingController _conceptoCtrl;
  late final TextEditingController _detallesCtrl;

  late MovementType _tipo;
  late Set<String> _usuarioUids;
  String? _cuentaId;
  String? _cuentaDestinoId;
  String? _categoria;
  String? _subcategoria;
  String? _presupuestoId;
  late String _fecha;
  String? _fechaCierre;
  bool _saving = false;

  CyclePreview? _cyclePreview;
  bool _loadingCyclePreview = false;
  Timer? _debounceTimer;

  bool get _isEdit => widget.existing != null && !widget.isClone;

  bool get _needsDestination =>
      _tipo == MovementType.transferencia || _tipo == MovementType.pagoTarjeta;

  bool get _showsCategoryAndBudget => !_needsDestination;

  List<Account> get _activeAccounts =>
      widget.accounts.where((a) => a.activa).toList();

  List<Account> get _originAccounts {
    final pool = _activeAccounts;
    if (_needsDestination) {
      return pool.where((a) => a.tipo == AccountType.activo).toList();
    }
    return pool;
  }

  List<Account> get _destinationAccounts {
    final pool = _activeAccounts;
    if (_tipo == MovementType.transferencia) {
      return pool
          .where((a) => a.tipo == AccountType.activo && a.id != _cuentaId)
          .toList();
    }
    if (_tipo == MovementType.pagoTarjeta) {
      return pool
          .where((a) => a.tipo == AccountType.pasivo && a.id != _cuentaId)
          .toList();
    }
    return const [];
  }

  @override
  void initState() {
    super.initState();
    final src = widget.existing;
    _amountCtrl = TextEditingController(
      text: src != null ? formatEditableAmount(src.monto) : '',
    );
    _amountCtrl.addListener(_onCardPaymentParamChanged);
    _conceptoCtrl = TextEditingController(text: src?.concepto ?? '');
    _detallesCtrl = TextEditingController(text: src?.detalles ?? '');

    _tipo = src?.tipo ?? MovementType.gasto;
    _usuarioUids = src != null && src.usuarioUids.isNotEmpty
        ? {...src.usuarioUids}
        : {widget.currentUid};
    _cuentaId = src?.cuentaId;
    _cuentaDestinoId = src?.cuentaDestinoId;
    _categoria = src?.categoria;
    _subcategoria = src?.subcategoria;
    _presupuestoId = src != null ? src.presupuestoId : _defaultActiveBudgetId();
    _fecha = (src != null && !widget.isClone) ? src.fecha : todayIso();
    _fechaCierre = (src != null && !widget.isClone) ? src.fechaCierre : null;

    _syncAccountsForType();
  }

  String? _defaultActiveBudgetId() {
    for (final b in widget.budgets) {
      if (b.activo) return b.id;
    }
    return null;
  }

  void _onCardPaymentParamChanged() {
    if (_tipo != MovementType.pagoTarjeta || _cuentaDestinoId == null) {
      if (_cyclePreview != null) setState(() => _cyclePreview = null);
      return;
    }
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
      _fetchCyclePreview();
    });
  }

  Future<void> _fetchCyclePreview() async {
    if (_tipo != MovementType.pagoTarjeta || _cuentaDestinoId == null) return;
    final monto = parseMoneyInput(_amountCtrl.text) ?? 0.0;
    if (!mounted) return;
    setState(() => _loadingCyclePreview = true);
    try {
      final preview = await _cardPaymentService.previewCycle(
        widget.householdId,
        cardAccountId: _cuentaDestinoId,
        paymentDateIso: _fecha,
        closeDateIso: _fechaCierre,
        monto: monto,
        excludeId: _isEdit ? widget.existing?.id : null,
      );
      if (mounted) {
        setState(() {
          _cyclePreview = preview;
          if (_fechaCierre == null || _fechaCierre!.isEmpty) {
            _fechaCierre = preview.fechaCierre;
          }
        });
      }
    } catch (e, st) {
      debugPrint('Error in _fetchCyclePreview: $e\n$st');
    } finally {
      if (mounted) setState(() => _loadingCyclePreview = false);
    }
  }

  void _syncAccountsForType() {
    final origins = _originAccounts;
    if (_cuentaId == null || !origins.any((a) => a.id == _cuentaId)) {
      _cuentaId = origins.isNotEmpty ? origins.first.id : null;
    }
    if (_needsDestination) {
      final dests = _destinationAccounts;
      if (_cuentaDestinoId == null ||
          !dests.any((a) => a.id == _cuentaDestinoId)) {
        _cuentaDestinoId = dests.isNotEmpty ? dests.first.id : null;
      }
      _categoria = null;
      _subcategoria = null;
      _presupuestoId = null;
      if (_tipo == MovementType.pagoTarjeta) {
        if (_fechaCierre == null) {
          final destAcc = widget.accounts
              .where((a) => a.id == _cuentaDestinoId)
              .firstOrNull;
          _fechaCierre = _cardPaymentService.suggestFechaCierre(
            _fecha,
            destAcc?.diaCierre,
          );
        }
        _fetchCyclePreview();
      }
    } else {
      _cuentaDestinoId = null;
      _fechaCierre = null;
      _cyclePreview = null;
      if (_tipo == MovementType.gasto && _presupuestoId == null && !_isEdit) {
        _presupuestoId = _defaultActiveBudgetId();
      }
    }
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _amountCtrl.removeListener(_onCardPaymentParamChanged);
    _amountCtrl.dispose();
    _conceptoCtrl.dispose();
    _detallesCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool isCloseDate}) async {
    final current =
        parseIsoDate(isCloseDate ? _fechaCierre : _fecha) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2015),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      if (isCloseDate) {
        _fechaCierre = toIsoDate(picked);
      } else {
        _fecha = toIsoDate(picked);
        if (_tipo == MovementType.pagoTarjeta && _cuentaDestinoId != null) {
          final destAcc = widget.accounts
              .where((a) => a.id == _cuentaDestinoId)
              .firstOrNull;
          _fechaCierre = _cardPaymentService.suggestFechaCierre(
            _fecha,
            destAcc?.diaCierre,
          );
        }
      }
    });
    if (_tipo == MovementType.pagoTarjeta) {
      _fetchCyclePreview();
    }
  }

  Future<void> _submit() async {
    if (_saving) return;
    final monto = parseMoneyInput(_amountCtrl.text);
    if (monto == null || monto <= 0) {
      showAppToast(context, 'Ingresá un monto mayor a cero.', isError: true);
      return;
    }
    if (_usuarioUids.isEmpty) {
      showAppToast(
        context,
        'Seleccioná quién realizó el movimiento.',
        isError: true,
      );
      return;
    }
    if (_cuentaId == null) {
      showAppToast(
        context,
        'Primero creá una cuenta en Configuración.',
        isError: true,
      );
      return;
    }
    if (_needsDestination && _cuentaDestinoId == null) {
      showAppToast(
        context,
        _tipo == MovementType.pagoTarjeta
            ? 'Necesitás una cuenta Pasivo (tarjeta) en Configuración.'
            : 'Necesitás otra cuenta Activo como destino.',
        isError: true,
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final movement = Movement(
        id: _isEdit ? widget.existing!.id : '',
        fecha: _fecha,
        tipo: _tipo,
        cuentaId: _cuentaId!,
        cuentaDestinoId: _needsDestination ? _cuentaDestinoId : null,
        presupuestoId: _showsCategoryAndBudget ? _presupuestoId : null,
        concepto: _conceptoCtrl.text.trim(),
        detalles: _detallesCtrl.text.trim(),
        monto: monto,
        categoria: _showsCategoryAndBudget ? _categoria : null,
        subcategoria: _showsCategoryAndBudget ? _subcategoria : null,
        usuarioUids: _usuarioUids.toList(),
        cuota: _isEdit ? widget.existing!.cuota : '1/1',
        cuotaActual: _isEdit ? widget.existing!.cuotaActual : 1,
        cuotaTotal: _isEdit ? widget.existing!.cuotaTotal : 1,
        grupoCuotasId: _isEdit ? widget.existing!.grupoCuotasId : null,
        fechaCierre: _tipo == MovementType.pagoTarjeta ? _fechaCierre : null,
        pagoTarjetaPadreId: _isEdit
            ? widget.existing!.pagoTarjetaPadreId
            : null,
        impuestoHijoId: _isEdit ? widget.existing!.impuestoHijoId : null,
        esImpuestoTarjeta: _isEdit ? widget.existing!.esImpuestoTarjeta : false,
        source: _isEdit ? widget.existing!.source : MovementSource.manual,
        createdByUid: _isEdit
            ? widget.existing!.createdByUid
            : widget.currentUid,
      );

      if (_isEdit) {
        await _repo.update(widget.householdId, movement);
      } else {
        await _repo.create(widget.householdId, movement);
      }

      if (mounted) {
        Navigator.of(context).pop(true);
      }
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
    final title = _isEdit
        ? 'Editar movimiento'
        : widget.isClone
        ? 'Clonar movimiento'
        : 'Cargar movimiento';

    final origins = _originAccounts;
    final dests = _destinationAccounts;

    return Scaffold(
      body: Column(
        children: [
          AppHeader(
            title: title,
            onBack: _saving ? null : () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              children: [
                const Text('Monto', style: AppTextStyles.muted),
                const SizedBox(height: 8),
                AppPanel(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      const Text(
                        '\$',
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                          color: AppColors.placeholder,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _amountCtrl,
                          enabled: !_saving,
                          autofocus: !_isEdit && !widget.isClone,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          style: AppTextStyles.amountHero,
                          decoration: const InputDecoration(
                            hintText: '0',
                            hintStyle: TextStyle(
                              fontSize: 34,
                              fontWeight: FontWeight.w800,
                              color: AppColors.placeholder,
                            ),
                            filled: false,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                const Text('Tipo de movimiento', style: AppTextStyles.muted),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final tipo in MovementType.values) ...[
                        AppChip(
                          label: tipo.firestoreValue,
                          icon: switch (tipo) {
                            MovementType.ingreso => Icons.add,
                            MovementType.gasto => Icons.remove,
                            MovementType.transferencia => Icons.swap_horiz,
                            MovementType.pagoTarjeta => Icons.credit_card,
                          },
                          active: _tipo == tipo,
                          tone: switch (tipo) {
                            MovementType.ingreso => AppChipTone.income,
                            MovementType.gasto => AppChipTone.expense,
                            _ => AppChipTone.neutral,
                          },
                          onTap: _saving
                              ? null
                              : () => setState(() {
                                  _tipo = tipo;
                                  _syncAccountsForType();
                                }),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  '¿Quién realizó el movimiento?',
                  style: AppTextStyles.muted,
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
                        active: _usuarioUids.contains(member.uid),
                        onTap: _saving
                            ? null
                            : () {
                                setState(() {
                                  if (_usuarioUids.contains(member.uid)) {
                                    if (_usuarioUids.length > 1) {
                                      _usuarioUids.remove(member.uid);
                                    }
                                  } else {
                                    _usuarioUids.add(member.uid);
                                  }
                                });
                              },
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  _needsDestination ? 'Cuenta real (Origen)' : 'Cuenta',
                  style: AppTextStyles.muted,
                ),
                const SizedBox(height: 8),
                if (origins.isEmpty)
                  const Text(
                    'No hay cuentas disponibles. Creá una en Configuración.',
                    style: AppTextStyles.caption,
                  )
                else
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final acc in origins) ...[
                          AppChip(
                            label: acc.nombre,
                            dotColor: acc.tipo == AccountType.activo
                                ? AppColors.income
                                : AppColors.expense,
                            active: _cuentaId == acc.id,
                            onTap: _saving
                                ? null
                                : () => setState(() {
                                    _cuentaId = acc.id;
                                    _syncAccountsForType();
                                  }),
                          ),
                          const SizedBox(width: 8),
                        ],
                      ],
                    ),
                  ),
                if (_needsDestination) ...[
                  const SizedBox(height: 18),
                  Text(
                    _tipo == MovementType.pagoTarjeta
                        ? 'Tarjeta a pagar (Pasivo)'
                        : 'Cuenta destino (Activo)',
                    style: AppTextStyles.muted,
                  ),
                  const SizedBox(height: 8),
                  if (dests.isEmpty)
                    Text(
                      _tipo == MovementType.pagoTarjeta
                          ? 'No hay cuentas Pasivo creadas.'
                          : 'Necesitás al menos 2 cuentas Activo.',
                      style: AppTextStyles.caption,
                    )
                  else
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final acc in dests) ...[
                            AppChip(
                              label: acc.nombre,
                              dotColor: acc.tipo == AccountType.activo
                                  ? AppColors.income
                                  : AppColors.expense,
                              active: _cuentaDestinoId == acc.id,
                              onTap: _saving
                                  ? null
                                  : () => setState(() {
                                      _cuentaDestinoId = acc.id;
                                      if (_tipo == MovementType.pagoTarjeta) {
                                        _fechaCierre = _cardPaymentService
                                            .suggestFechaCierre(
                                              _fecha,
                                              acc.diaCierre,
                                            );
                                      }
                                      _fetchCyclePreview();
                                    }),
                            ),
                            const SizedBox(width: 8),
                          ],
                        ],
                      ),
                    ),
                ],
                if (_showsCategoryAndBudget) ...[
                  const SizedBox(height: 18),
                  const Text('Categoría', style: AppTextStyles.muted),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        AppChip(
                          label: 'Ninguna',
                          active: _categoria == null,
                          onTap: _saving
                              ? null
                              : () => setState(() => _categoria = null),
                        ),
                        const SizedBox(width: 8),
                        for (final cat in widget.config.categorias) ...[
                          AppChip(
                            label: cat,
                            active: _categoria == cat,
                            onTap: _saving
                                ? null
                                : () => setState(() => _categoria = cat),
                          ),
                          const SizedBox(width: 8),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text('Subcategoría', style: AppTextStyles.muted),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        AppChip(
                          label: 'Ninguna',
                          active: _subcategoria == null,
                          onTap: _saving
                              ? null
                              : () => setState(() => _subcategoria = null),
                        ),
                        const SizedBox(width: 8),
                        for (final sub in widget.config.subcategorias) ...[
                          AppChip(
                            label: sub,
                            active: _subcategoria == sub,
                            onTap: _saving
                                ? null
                                : () => setState(() => _subcategoria = sub),
                          ),
                          const SizedBox(width: 8),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Presupuesto / Fondo afectado',
                    style: AppTextStyles.muted,
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        AppChip(
                          label: 'Ninguna',
                          active: _presupuestoId == null,
                          onTap: _saving
                              ? null
                              : () => setState(() => _presupuestoId = null),
                        ),
                        const SizedBox(width: 8),
                        for (final b in widget.budgets) ...[
                          AppChip(
                            label: b.activo ? '${b.nombre} ★' : b.nombre,
                            active: _presupuestoId == b.id,
                            onTap: _saving
                                ? null
                                : () => setState(() => _presupuestoId = b.id),
                          ),
                          const SizedBox(width: 8),
                        ],
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                const Text('Fecha', style: AppTextStyles.muted),
                const SizedBox(height: 8),
                AppPanel(
                  radius: 13,
                  backgroundColor: AppColors.bg,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  onTap: _saving ? null : () => _pickDate(isCloseDate: false),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        formatDisplayDate(_fecha),
                        style: AppTextStyles.body,
                      ),
                      const Icon(
                        Icons.calendar_today_rounded,
                        size: 18,
                        color: AppColors.muted,
                      ),
                    ],
                  ),
                ),
                if (_tipo == MovementType.pagoTarjeta) ...[
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Cierre anterior',
                              style: AppTextStyles.muted,
                            ),
                            const SizedBox(height: 8),
                            AppPanel(
                              radius: 13,
                              backgroundColor: AppColors.bg,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 12,
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    _cyclePreview?.cierreAnterior != null
                                        ? formatDisplayDate(
                                            _cyclePreview!.cierreAnterior!,
                                          )
                                        : '—',
                                    style: AppTextStyles.body.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const Icon(
                                    Icons.event_rounded,
                                    size: 18,
                                    color: AppColors.muted,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Cierre actual',
                              style: AppTextStyles.muted,
                            ),
                            const SizedBox(height: 8),
                            AppPanel(
                              radius: 13,
                              backgroundColor: AppColors.bg,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 12,
                              ),
                              onTap: _saving
                                  ? null
                                  : () async {
                                      await _pickDate(isCloseDate: true);
                                      _fetchCyclePreview();
                                    },
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    _fechaCierre == null
                                        ? 'Elegir cierre'
                                        : formatDisplayDate(_fechaCierre!),
                                    style: AppTextStyles.body,
                                  ),
                                  const Icon(
                                    Icons.event_rounded,
                                    size: 18,
                                    color: AppColors.muted,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (_loadingCyclePreview)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(8.0),
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  else if (_cyclePreview != null)
                    AppPanel(
                      padding: const EdgeInsets.all(14),
                      backgroundColor: AppColors.accentBlue.withValues(
                        alpha: 0.07,
                      ),
                      borderColor: AppColors.accentBlue.withValues(alpha: 0.35),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.info_outline_rounded,
                                size: 16,
                                color: AppColors.accentBlue,
                              ),
                              const SizedBox(width: 6),
                              const Text(
                                'Resumen del ciclo',
                                style: AppTextStyles.muted,
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              StatusPill(
                                label: _cyclePreview!.cicloInicio != null
                                    ? formatDisplayDate(
                                        _cyclePreview!.cicloInicio!,
                                      )
                                    : '—',
                                tone: StatusPillTone.blue,
                              ),
                              const Text('al', style: AppTextStyles.caption),
                              StatusPill(
                                label: formatDisplayDate(
                                  _cyclePreview!.fechaCierre,
                                ),
                                tone: StatusPillTone.blue,
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              RichText(
                                text: TextSpan(
                                  style: AppTextStyles.caption,
                                  children: [
                                    const TextSpan(
                                      text: 'Consumos: ',
                                      style: TextStyle(color: AppColors.muted),
                                    ),
                                    TextSpan(
                                      text:
                                          '-${formatMoney(_cyclePreview!.consumosCiclo)}',
                                      style: const TextStyle(
                                        color: AppColors.expense,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              RichText(
                                text: TextSpan(
                                  style: AppTextStyles.caption,
                                  children: [
                                    const TextSpan(
                                      text: 'Impuesto est.: ',
                                      style: TextStyle(color: AppColors.muted),
                                    ),
                                    TextSpan(
                                      text:
                                          '-${formatMoney(_cyclePreview!.impuestoEstimado)}',
                                      style: const TextStyle(
                                        color: AppColors.expense,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                ],
                const SizedBox(height: 16),
                const Text('Concepto / Comercio', style: AppTextStyles.muted),
                const SizedBox(height: 8),
                TextField(
                  controller: _conceptoCtrl,
                  enabled: !_saving,
                  maxLength: 250,
                  decoration: const InputDecoration(
                    hintText: 'Ej. Tienda Inglesa, UTE, ANTEL',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Detalles / Observaciones',
                  style: AppTextStyles.muted,
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _detallesCtrl,
                  enabled: !_saving,
                  maxLength: 500,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    hintText: 'Notas opcionales de la operación',
                    counterText: '',
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: double.infinity,
            decoration: const BoxDecoration(
              color: AppColors.bgTranslucent,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: AppPrimaryButton(
                  label: _isEdit
                      ? 'Actualizar movimiento'
                      : 'Guardar movimiento',
                  busy: _saving,
                  onPressed: _submit,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
