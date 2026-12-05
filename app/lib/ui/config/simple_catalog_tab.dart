import 'package:flutter/material.dart';

import '../../services/error_message.dart';
import '../../theme/app_text_styles.dart';
import '../../widgets/widgets.dart';

/// Vista reutilizable para listas simples como Categorías y Subcategorías.
class SimpleCatalogTab extends StatefulWidget {
  const SimpleCatalogTab({
    super.key,
    required this.title,
    required this.singularLabel,
    required this.placeholder,
    required this.items,
    required this.onAdd,
    required this.onRemove,
    this.inputFocusNode,
  });

  final String title;
  final String singularLabel;
  final String placeholder;
  final List<String> items;
  final Future<void> Function(String value) onAdd;
  final Future<void> Function(String value) onRemove;
  final FocusNode? inputFocusNode;

  @override
  State<SimpleCatalogTab> createState() => _SimpleCatalogTabState();
}

class _SimpleCatalogTabState extends State<SimpleCatalogTab> {
  final _controller = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _handleAdd() async {
    final value = _controller.text.trim();
    if (value.isEmpty || _busy) return;

    final exists = widget.items.any(
      (item) => item.trim().toLowerCase() == value.toLowerCase(),
    );
    if (exists) {
      showAppToast(context, 'Ya existe "$value".', isError: true);
      return;
    }

    setState(() => _busy = true);
    try {
      await widget.onAdd(value);
      _controller.clear();
      if (mounted) {
        showAppToast(context, '${widget.singularLabel} agregada.');
      }
    } catch (error) {
      if (mounted) {
        showAppToast(context, describeError(error), isError: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _handleRemove(String item) async {
    final confirmed = await showConfirmDeleteSheet(
      context,
      title: 'Eliminar ${widget.singularLabel.toLowerCase()}',
      message:
          '¿Querés quitar "$item"? Los movimientos ya cargados mantienen su texto.',
    );
    if (!confirmed || !mounted) return;
    try {
      await widget.onRemove(item);
      if (mounted) {
        showAppToast(context, '${widget.singularLabel} eliminada.');
      }
    } catch (error) {
      if (mounted) {
        showAppToast(context, describeError(error), isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final sorted = [...widget.items]
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionCountHeader(title: widget.title, count: sorted.length),
        const SizedBox(height: 12),
        QuickAddPill(
          controller: _controller,
          focusNode: widget.inputFocusNode,
          hintText: widget.placeholder,
          busy: _busy,
          onSubmit: _handleAdd,
        ),
        const SizedBox(height: 12),
        if (sorted.isEmpty)
          EmptyStateCard(
            title: 'Lista vacía',
            message:
                'Escribí arriba y tocá + para agregar una ${widget.singularLabel.toLowerCase()}.',
          )
        else
          for (var i = 0; i < sorted.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            AppPanel(
              radius: 16,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(sorted[i], style: AppTextStyles.cardTitle),
                  ),
                  AppIconButton(
                    icon: Icons.delete_outline_rounded,
                    tone: AppIconButtonTone.danger,
                    tooltip: 'Eliminar',
                    size: 36,
                    iconSize: 18,
                    onPressed: () => _handleRemove(sorted[i]),
                  ),
                ],
              ),
            ),
          ],
      ],
    );
  }
}
