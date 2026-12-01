import 'package:flutter/material.dart';

import '../core/colors.dart';
import '../models/domain_enums.dart';
import '../models/household.dart';
import '../session/session_scope.dart';
import 'status_views.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    final household = session.selected!;
    final theme = Theme.of(context);
    final members = _membersOf(household);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Finanzas Pareja'),
        actions: [
          if (session.households.length > 1)
            IconButton(
              tooltip: 'Cambiar de espacio',
              onPressed: session.busy ? null : session.openHouseholdPicker,
              icon: const Icon(Icons.swap_horiz),
            ),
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
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          if (session.error != null) ...[
            ErrorBanner(message: session.error!, onDismiss: session.clearError),
            const SizedBox(height: 16),
          ],
          Text('Hola, ${session.profile?.nombre ?? ''}', style: theme.textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(
            'Moneda: ${household.monedaDefault}',
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 24),
          Text('Personas del hogar', style: theme.textTheme.titleMedium),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final member in members)
                Chip(
                  avatar: CircleAvatar(
                    backgroundColor: colorFromHex(member.color),
                    child: Text(
                      _initial(member.nombre, member.email),
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                    ),
                  ),
                  label: Text(member.nombre),
                ),
            ],
          ),
        ],
      ),
    );
  }

  List<HouseholdMember> _membersOf(Household household) {
    if (household.members.isNotEmpty) {
      final members = household.members.values.toList();
      members.sort((a, b) => a.nombre.toLowerCase().compareTo(b.nombre.toLowerCase()));
      return members;
    }
    return [
      for (final uid in household.memberUids)
        HouseholdMember(
          uid: uid,
          nombre: uid,
          email: '',
          color: '#2563EB',
          role: household.isOwner(uid) ? HouseholdRole.owner : HouseholdRole.member,
        ),
    ];
  }
}

String _initial(String nombre, String email) {
  final source = nombre.trim().isNotEmpty ? nombre.trim() : email.trim();
  if (source.isEmpty) return '?';
  return source[0].toUpperCase();
}
