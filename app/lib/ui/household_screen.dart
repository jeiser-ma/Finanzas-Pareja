import 'package:flutter/material.dart';

import '../session/session_scope.dart';
import 'status_views.dart';

class HouseholdScreen extends StatefulWidget {
  const HouseholdScreen({super.key});

  @override
  State<HouseholdScreen> createState() => _HouseholdScreenState();
}

class _HouseholdScreenState extends State<HouseholdScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nombreController = TextEditingController();
  var _seeded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_seeded) return;
    _seeded = true;
    final nombre = SessionScope.of(context).profile?.nombre;
    final suggestion = (nombre == null || nombre.isEmpty)
        ? 'Mi hogar'
        : 'Hogar de $nombre';
    _nombreController.text = suggestion.length <= 80
        ? suggestion
        : suggestion.substring(0, 80);
  }

  @override
  void dispose() {
    _nombreController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    final theme = Theme.of(context);
    final hasHouseholds = session.households.isNotEmpty;
    return PopScope(
      canPop: session.selected == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) session.closeHouseholdPicker();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(hasHouseholds ? 'Elegí un hogar' : 'Creá tu hogar'),
          leading: session.selected == null
              ? null
              : IconButton(
                  tooltip: 'Volver',
                  onPressed: session.busy ? null : session.closeHouseholdPicker,
                  icon: const Icon(Icons.arrow_back),
                ),
          actions: [
            IconButton(
              tooltip: 'Cerrar sesión',
              onPressed: session.busy
                  ? null
                  : () {
                      session.signOut();
                    },
              icon: const Icon(Icons.logout),
            ),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  Text(
                    'Hola, ${session.profile?.nombre ?? ''}',
                    style: theme.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    hasHouseholds
                        ? 'Elegí el hogar con el que querés trabajar o creá uno nuevo.'
                        : 'Creá el espacio donde van a convivir las cuentas, los presupuestos y los movimientos.',
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (session.error != null) ...[
                    const SizedBox(height: 16),
                    ErrorBanner(
                      message: session.error!,
                      onDismiss: session.clearError,
                    ),
                  ],
                  if (hasHouseholds) ...[
                    const SizedBox(height: 16),
                    for (final household in session.households)
                      Card(
                        child: ListTile(
                          enabled: !session.busy,
                          title: Text(household.nombre),
                          subtitle: Text(
                            '${household.monedaDefault} · ${_roleLabel(household.isOwner(session.firebaseUser!.uid))} · ${_peopleLabel(household.memberUids.length)}',
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: session.busy
                              ? null
                              : () => session.selectHousehold(household),
                        ),
                      ),
                    const SizedBox(height: 8),
                    Text('O creá otro', style: theme.textTheme.titleMedium),
                  ],
                  const SizedBox(height: 16),
                  Form(
                    key: _formKey,
                    child: TextFormField(
                      controller: _nombreController,
                      enabled: !session.busy,
                      textInputAction: TextInputAction.done,
                      maxLength: 80,
                      decoration: const InputDecoration(
                        labelText: 'Nombre del hogar',
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        final trimmed = value?.trim() ?? '';
                        if (trimmed.isEmpty || trimmed.length > 80) {
                          return 'Escribí un nombre de hasta 80 caracteres.';
                        }
                        return null;
                      },
                      onFieldSubmitted: (_) => _submit(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  FilledButton(
                    onPressed: session.busy ? null : _submit,
                    child: session.busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Crear hogar'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _submit() {
    if (_formKey.currentState?.validate() != true) return;
    SessionScope.of(context).createHousehold(_nombreController.text);
  }

  String _roleLabel(bool owner) => owner ? 'lo administrás' : 'formás parte';

  String _peopleLabel(int count) => count == 1 ? '1 persona' : '$count personas';
}
