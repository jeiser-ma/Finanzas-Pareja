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

class MovementFilterState {
  const MovementFilterState({
    this.search = '',
    this.tipos = const {},
    this.usuarioUids = const {},
    this.fromDate,
    this.toDate,
    this.categoria,
    this.subcategoria,
    this.cuentaId,
    this.presupuestoId,
  });

  final String search;
  final Set<MovementType> tipos;
  final Set<String> usuarioUids;
  final String? fromDate;
  final String? toDate;
  final String? categoria;
  final String? subcategoria;
  final String? cuentaId;
  final String? presupuestoId;

  bool get hasActiveFilters =>
      search.trim().isNotEmpty ||
      tipos.isNotEmpty ||
      usuarioUids.isNotEmpty ||
      fromDate != null ||
      toDate != null ||
      categoria != null ||
      subcategoria != null ||
      cuentaId != null ||
      presupuestoId != null;

  bool matches(Movement m) {
    final q = search.trim().toLowerCase();
    if (q.isNotEmpty) {
      final inConcept = m.concepto.toLowerCase().contains(q);
      final inDetails = m.detalles.toLowerCase().contains(q);
      if (!inConcept && !inDetails) return false;
    }
    if (tipos.isNotEmpty && !tipos.contains(m.tipo)) return false;
    if (usuarioUids.isNotEmpty &&
        !m.usuarioUids.any((uid) => usuarioUids.contains(uid))) {
      return false;
    }
    if (fromDate != null && m.fecha.compareTo(fromDate!) < 0) return false;
    if (toDate != null && m.fecha.compareTo(toDate!) > 0) return false;
    if (categoria != null && m.categoria != categoria) return false;
    if (subcategoria != null && m.subcategoria != subcategoria) return false;
    if (cuentaId != null &&
        m.cuentaId != cuentaId &&
        m.cuentaDestinoId != cuentaId) {
      return false;
    }
    if (presupuestoId != null && m.presupuestoId != presupuestoId) return false;
    return true;
  }

  MovementFilterState copyWith({
    String? search,
    Set<MovementType>? tipos,
    Set<String>? usuarioUids,
    String? Function()? fromDate,
    String? Function()? toDate,
    String? Function()? categoria,
    String? Function()? subcategoria,
    String? Function()? cuentaId,
    String? Function()? presupuestoId,
  }) {
    return MovementFilterState(
      search: search ?? this.search,
      tipos: tipos ?? this.tipos,
      usuarioUids: usuarioUids ?? this.usuarioUids,
      fromDate: fromDate != null ? fromDate() : this.fromDate,
      toDate: toDate != null ? toDate() : this.toDate,
      categoria: categoria != null ? categoria() : this.categoria,
      subcategoria: subcategoria != null ? subcategoria() : this.subcategoria,
      cuentaId: cuentaId != null ? cuentaId() : this.cuentaId,
      presupuestoId:
          presupuestoId != null ? presupuestoId() : this.presupuestoId,
    );
  }
}

class MovementFiltersPanel extends StatefulWidget {
  const MovementFiltersPanel({
    super.key,
    required this.filter,
    required this.onChanged,
    required this.onClear,
    required this.filteredIncome,
    required this.filteredExpense,
    required this.members,
    required this.accounts,
    required this.budgets,
    required this.categorias,
    required this.subcategorias,
  });

  final MovementFilterState filter;
  final ValueChanged<MovementFilterState> onChanged;
  final VoidCallback onClear;
  final double filteredIncome;
  final double filteredExpense;
  final List<HouseholdMember> members;
  final List<Account> accounts;
  final List<Budget> budgets;
  final List<String> categorias;
  final List<String> subcategorias;

  @override
  State<MovementFiltersPanel> createState() => _MovementFiltersPanelState();
}

class _MovementFiltersPanelState extends State<MovementFiltersPanel> {
  final _searchCtrl = TextEditingController();
  bool _expanded = false;

  @override
  void didUpdateWidget(covariant MovementFiltersPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.filter.search.isEmpty && _searchCtrl.text.isNotEmpty) {
      _searchCtrl.clear();
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool isFrom}) async {
    final currentIso = isFrom ? widget.filter.fromDate : widget.filter.toDate;
    final initial = parseIsoDate(currentIso) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2015),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    final iso = toIsoDate(picked);
    widget.onChanged(
      isFrom
          ? widget.filter.copyWith(fromDate: () => iso)
          : widget.filter.copyWith(toDate: () => iso),
    );
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.filter;
    return AppPanel(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Text('Filtros', style: AppTextStyles.sectionTitle),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  f.hasActiveFilters
                      ? 'Filtros activos'
                      : 'Filtrá tus operaciones.',
                  style: AppTextStyles.caption.copyWith(
                    color: f.hasActiveFilters
                        ? AppColors.accentBlue
                        : AppColors.muted,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (f.hasActiveFilters) ...[
                AppIconButton(
                  icon: Icons.refresh_rounded,
                  tooltip: 'Limpiar filtros',
                  size: 32,
                  iconSize: 16,
                  onPressed: widget.onClear,
                ),
                const SizedBox(width: 6),
              ],
              AppIconButton(
                icon: _expanded
                    ? Icons.keyboard_arrow_up_rounded
                    : Icons.keyboard_arrow_down_rounded,
                tooltip: _expanded ? 'Ocultar filtros' : 'Mostrar filtros',
                tone: _expanded
                    ? AppIconButtonTone.edit
                    : AppIconButtonTone.neutral,
                size: 32,
                iconSize: 18,
                onPressed: () => setState(() => _expanded = !_expanded),
              ),
            ],
          ),
          if (_expanded) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _searchCtrl,
              maxLength: 120,
              decoration: InputDecoration(
                hintText: 'Buscar por concepto o detalles...',
                counterText: '',
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  size: 18,
                  color: AppColors.muted,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(999),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(999),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
              ),
              onChanged: (value) =>
                  widget.onChanged(f.copyWith(search: value)),
            ),
            const SizedBox(height: 12),
            const Text('Tipo mov.', style: AppTextStyles.caption),
            const SizedBox(height: 6),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final tipo in MovementType.values) ...[
                    AppChip(
                      label: tipo.firestoreValue,
                      compact: true,
                      active: f.tipos.contains(tipo),
                      tone: switch (tipo) {
                        MovementType.ingreso => AppChipTone.income,
                        MovementType.gasto => AppChipTone.expense,
                        _ => AppChipTone.neutral,
                      },
                      onTap: () {
                        final next = {...f.tipos};
                        if (!next.add(tipo)) next.remove(tipo);
                        widget.onChanged(f.copyWith(tipos: next));
                      },
                    ),
                    const SizedBox(width: 6),
                  ],
                ],
              ),
            ),
            if (widget.members.isNotEmpty) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  const Text('Usuario', style: AppTextStyles.caption),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final member in widget.members) ...[
                            UserChip(
                              nombre: member.nombre,
                              colorHex: member.color,
                              avatarUrl: member.avatar,
                              active: f.usuarioUids.contains(member.uid),
                              onTap: () {
                                final next = {...f.usuarioUids};
                                if (!next.add(member.uid)) {
                                  next.remove(member.uid);
                                }
                                widget.onChanged(
                                  f.copyWith(usuarioUids: next),
                                );
                              },
                            ),
                            const SizedBox(width: 6),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _DateFilterButton(
                    label: 'Desde',
                    isoDate: f.fromDate,
                    onTap: () => _pickDate(isFrom: true),
                    onClear: f.fromDate == null
                        ? null
                        : () => widget.onChanged(
                              f.copyWith(fromDate: () => null),
                            ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _DateFilterButton(
                    label: 'Hasta',
                    isoDate: f.toDate,
                    onTap: () => _pickDate(isFrom: false),
                    onClear: f.toDate == null
                        ? null
                        : () => widget.onChanged(
                              f.copyWith(toDate: () => null),
                            ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _FilterDropdown<String>(
                    label: 'Categoría',
                    value: f.categoria,
                    hint: 'Todas',
                    items: [
                      for (final c in widget.categorias)
                        DropdownMenuItem(value: c, child: Text(c)),
                    ],
                    onChanged: (v) =>
                        widget.onChanged(f.copyWith(categoria: () => v)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _FilterDropdown<String>(
                    label: 'Subcategoría',
                    value: f.subcategoria,
                    hint: 'Todas',
                    items: [
                      for (final s in widget.subcategorias)
                        DropdownMenuItem(value: s, child: Text(s)),
                    ],
                    onChanged: (v) =>
                        widget.onChanged(f.copyWith(subcategoria: () => v)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _FilterDropdown<String>(
                    label: 'Cuenta',
                    value: f.cuentaId,
                    hint: 'Todas',
                    items: [
                      for (final a in widget.accounts)
                        DropdownMenuItem(value: a.id, child: Text(a.nombre)),
                    ],
                    onChanged: (v) =>
                        widget.onChanged(f.copyWith(cuentaId: () => v)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _FilterDropdown<String>(
                    label: 'Presupuesto',
                    value: f.presupuestoId,
                    hint: 'Todos',
                    items: [
                      for (final b in widget.budgets)
                        DropdownMenuItem(value: b.id, child: Text(b.nombre)),
                    ],
                    onChanged: (v) =>
                        widget.onChanged(f.copyWith(presupuestoId: () => v)),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: AppPanel(
                  radius: 12,
                  backgroundColor: AppColors.bg,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Ingresos filtrados',
                        style: AppTextStyles.caption,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        formatMoney(widget.filteredIncome),
                        style: AppTextStyles.cardTitle.copyWith(
                          color: AppColors.income,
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
                  backgroundColor: AppColors.bg,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Gastos filtrados',
                        style: AppTextStyles.caption,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        formatMoney(widget.filteredExpense),
                        style: AppTextStyles.cardTitle.copyWith(
                          color: AppColors.expense,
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

class _DateFilterButton extends StatelessWidget {
  const _DateFilterButton({
    required this.label,
    required this.isoDate,
    required this.onTap,
    this.onClear,
  });

  final String label;
  final String? isoDate;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTextStyles.caption),
        const SizedBox(height: 4),
        AppPanel(
          radius: 11,
          backgroundColor: AppColors.bg,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          onTap: onTap,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  isoDate == null ? 'Elegir' : formatDisplayDate(isoDate!),
                  style: TextStyle(
                    fontSize: 12,
                    color: isoDate == null
                        ? AppColors.placeholder
                        : AppColors.textPrimary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (onClear != null)
                GestureDetector(
                  onTap: onClear,
                  child: const Icon(
                    Icons.close_rounded,
                    size: 15,
                    color: AppColors.muted,
                  ),
                )
              else
                const Icon(
                  Icons.calendar_today_rounded,
                  size: 14,
                  color: AppColors.muted,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _FilterDropdown<T> extends StatelessWidget {
  const _FilterDropdown({
    required this.label,
    required this.value,
    required this.hint,
    required this.items,
    required this.onChanged,
  });

  final String label;
  final T? value;
  final String hint;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTextStyles.caption),
        const SizedBox(height: 4),
        DropdownButtonFormField<T?>(
          initialValue: value,
          isExpanded: true,
          dropdownColor: AppColors.card,
          style: const TextStyle(fontSize: 12, color: AppColors.textPrimary),
          decoration: const InputDecoration(
            contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            isDense: true,
          ),
          items: [
            DropdownMenuItem<T?>(
              value: null,
              child: Text(
                hint,
                style: const TextStyle(color: AppColors.muted, fontSize: 12),
              ),
            ),
            ...items,
          ],
          onChanged: onChanged,
        ),
      ],
    );
  }
}
