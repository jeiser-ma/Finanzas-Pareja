import 'package:flutter/material.dart';

import '../../models/domain_enums.dart';
import '../../services/gmail_sync_service.dart';
import '../../services/mail_parser_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../widgets/widgets.dart';

class GmailSyncScreen extends StatefulWidget {
  const GmailSyncScreen({
    super.key,
    required this.householdId,
    required this.currentUid,
    required this.defaultUserUids,
  });

  final String householdId;
  final String currentUid;
  final List<String> defaultUserUids;

  @override
  State<GmailSyncScreen> createState() => _GmailSyncScreenState();
}

class _GmailSyncScreenState extends State<GmailSyncScreen> {
  final _syncService = GmailSyncService();
  bool _isLoading = false;
  List<ParsedMailMovement> _pendingResults = [];
  String? _error;

  Future<void> _scanEmails() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final results = await _syncService.scanPendingEmails(
        householdId: widget.householdId,
        currentUid: widget.currentUid,
        defaultUserUids: widget.defaultUserUids,
      );
      setState(() {
        _pendingResults = results;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _registerSingle(ParsedMailMovement item) async {
    try {
      await _syncService.registerMovements(widget.householdId, [item.movement]);
      setState(() {
        _pendingResults.remove(item);
      });
      if (mounted) {
        showAppToast(
          context,
          'Movimiento registrado desde correo exitosamente.',
        );
      }
    } catch (e) {
      if (mounted) {
        showAppToast(context, 'Error al registrar: $e', isError: true);
      }
    }
  }

  Future<void> _registerAll() async {
    if (_pendingResults.isEmpty) return;
    try {
      final movements = _pendingResults.map((r) => r.movement).toList();
      await _syncService.registerMovements(widget.householdId, movements);
      setState(() {
        _pendingResults.clear();
      });
      if (mounted) {
        showAppToast(
          context,
          'Todos los movimientos pendientes fueron registrados.',
        );
      }
    } catch (e) {
      if (mounted) {
        showAppToast(
          context,
          'Error al registrar movimientos: $e',
          isError: true,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sincronizar Correos Gmail'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _isLoading ? null : _scanEmails,
            tooltip: 'Escanear bandeja',
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AppAlertCard(
              title: 'Sincronización por Expresiones Regulares',
              type: AppAlertType.info,
              child: Text(
                'Escanea los correos entrantes utilizando las reglas de correo activas para extraer y registrar gastos o ingresos automáticamente por expresiones regulares (Regex).',
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _isLoading ? null : _scanEmails,
              icon: _isLoading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.mark_email_unread_rounded),
              label: Text(
                _isLoading ? 'Escaneando...' : 'Escanear correos pendientes',
              ),
            ),
            const SizedBox(height: 16),
            if (_error != null) ...[
              AppAlertCard(
                title: 'Error de Sincronización',
                type: AppAlertType.error,
                child: Text(_error!),
              ),
              const SizedBox(height: 16),
            ],
            if (_pendingResults.isNotEmpty) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Correos detectados (${_pendingResults.length})',
                    style: AppTextStyles.sectionTitle,
                  ),
                  TextButton.icon(
                    onPressed: _registerAll,
                    icon: const Icon(Icons.done_all_rounded),
                    label: const Text('Registrar todos'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _pendingResults.isEmpty
                  ? const EmptyStateCard(
                      icon: Icons.mark_email_read_rounded,
                      title: 'Sin correos pendientes',
                      message:
                          'Presioná "Escanear correos pendientes" para buscar nuevos movimientos.',
                    )
                  : ListView.builder(
                      itemCount: _pendingResults.length,
                      itemBuilder: (context, index) {
                        final item = _pendingResults[index];
                        final isIngreso =
                            item.movement.tipo == MovementType.ingreso;
                        return Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          child: Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        item.subject,
                                        style: AppTextStyles.body.copyWith(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    StatusPill(
                                      label: item.movement.tipo.firestoreValue,
                                      tone: isIngreso
                                          ? StatusPillTone.income
                                          : StatusPillTone.expense,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'De: ${item.sender}',
                                  style: AppTextStyles.caption,
                                ),
                                const Divider(height: 20),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Comercio: ${item.movement.concepto}',
                                          style: AppTextStyles.body.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'Monto: \$U ${item.movement.monto.toStringAsFixed(2)}  ·  Cuota: ${item.movement.cuota}',
                                          style: AppTextStyles.caption.copyWith(
                                            color: AppColors.primary,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                    ElevatedButton(
                                      onPressed: () => _registerSingle(item),
                                      child: const Text('Registrar'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
