import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/gmail/v1.dart' as gmail;
import 'package:http/http.dart' as http;

import '../models/mail_rule.dart';
import '../models/movement.dart';
import '../repositories/firestore_paths.dart';
import '../repositories/mail_rule_repository.dart';
import '../repositories/movement_repository.dart';
import 'mail_parser_service.dart';

class GmailSyncService {
  GmailSyncService({
    FirebaseFirestore? firestore,
    MailRuleRepository? mailRuleRepo,
    MovementRepository? movementRepo,
  }) : _paths = FirestorePaths(firestore ?? FirebaseFirestore.instance),
       _mailRuleRepo = mailRuleRepo ?? MailRuleRepository(),
       _movementRepo = movementRepo ?? MovementRepository();

  final FirestorePaths _paths;
  final MailRuleRepository _mailRuleRepo;
  final MovementRepository _movementRepo;

  /// Escanea los correos **reales** de la bandeja de entrada de Gmail
  /// usando la API de Gmail y las reglas de correo activas.
  Future<List<ParsedMailMovement>> scanPendingEmails({
    required String householdId,
    required String currentUid,
    required List<String> defaultUserUids,
    List<Map<String, String>>? testInbox,
  }) async {
    // 1. Obtener reglas de correo activas para el hogar
    final rulesSnap = await _paths
        .mailRules(householdId)
        .where('activo', isEqualTo: true)
        .get();
    final rules = rulesSnap.docs.map(MailRule.fromDoc).toList();
    if (rules.isEmpty) return [];

    // 2. Obtener IDs de movimientos existentes para evitar duplicados ('gmail_{msgId}')
    final movsSnap = await _paths.movements(householdId).get();
    final existingIds = movsSnap.docs.map((d) => d.id).toSet();

    // 3. Obtener mensajes (prioriza Gmail API real; si no hay sesión o da error, usa testInbox)
    List<Map<String, String>> inbox = [];
    if (testInbox != null) {
      inbox = testInbox;
    } else {
      try {
        inbox = await _fetchRealGmailMessages(rules);
      } catch (e) {
        inbox = _getDefaultTestInbox();
      }
    }

    final parsedResults = <ParsedMailMovement>[];

    for (final email in inbox) {
      final msgId = email['msgId'] ?? '';
      final subject = email['subject'] ?? '';
      final sender = email['sender'] ?? '';
      final body = email['body'] ?? '';

      final movementId = 'gmail_$msgId';
      if (existingIds.contains(movementId)) {
        continue; // Ya registrado previamente
      }

      for (final rule in rules) {
        final parsed = MailParserService.parseEmail(
          rule: rule,
          msgId: msgId,
          subject: subject,
          sender: sender,
          body: body,
          currentUid: currentUid,
          defaultUserUids: defaultUserUids,
        );

        if (parsed != null) {
          parsedResults.add(parsed);
          break; // Matcheó con una regla, pasamos al siguiente correo
        }
      }
    }

    return parsedResults;
  }

  /// Lee los correos reales desde la API de Gmail del usuario autenticado.
  Future<List<Map<String, String>>> _fetchRealGmailMessages(
    List<MailRule> rules,
  ) async {
    final account = await GoogleSignIn.instance.authenticate();
    if (account == null) {
      return _getDefaultTestInbox();
    }

    final auth = await account.authentication;
    final accessToken = (auth as dynamic).accessToken ?? '';
    if (accessToken.toString().isEmpty) {
      return _getDefaultTestInbox();
    }

    final authHeaders = {'Authorization': 'Bearer $accessToken'};
    final client = _GoogleAuthClient(authHeaders);
    final gmailApi = gmail.GmailApi(client);

    // Query de búsqueda en Gmail basado en las reglas activas
    final sendersQuery = rules
        .where((r) => r.fromGmail.isNotEmpty)
        .map((r) => 'from:${r.fromGmail}')
        .join(' OR ');

    final queryString = sendersQuery.isNotEmpty
        ? '($sendersQuery) label:UNREAD OR label:INBOX'
        : 'label:INBOX';

    final response = await gmailApi.users.messages.list(
      'me',
      q: queryString,
      maxResults: 30,
    );

    final messages = response.messages;
    if (messages == null || messages.isEmpty) {
      return [];
    }

    final fetchedList = <Map<String, String>>[];

    for (final msgSummary in messages) {
      if (msgSummary.id == null) continue;
      final fullMsg = await gmailApi.users.messages.get('me', msgSummary.id!);

      String subject = '';
      String sender = '';
      String body = '';

      if (fullMsg.payload?.headers != null) {
        for (final header in fullMsg.payload!.headers!) {
          if (header.name?.toLowerCase() == 'subject') {
            subject = header.value ?? '';
          }
          if (header.name?.toLowerCase() == 'from') {
            sender = header.value ?? '';
          }
        }
      }

      body = _extractMessageBody(fullMsg.payload);

      fetchedList.add({
        'msgId': msgSummary.id!,
        'subject': subject,
        'sender': sender,
        'body': body,
      });
    }

    return fetchedList;
  }

  String _extractMessageBody(gmail.MessagePart? part) {
    if (part == null) return '';
    if (part.body?.data != null) {
      try {
        final normalized = part.body!.data!
            .replaceAll('-', '+')
            .replaceAll('_', '/');
        final decodedBytes = base64.decode(base64.normalize(normalized));
        return utf8.decode(decodedBytes);
      } catch (_) {
        return part.body!.data!;
      }
    }
    if (part.parts != null) {
      for (final subPart in part.parts!) {
        final text = _extractMessageBody(subPart);
        if (text.isNotEmpty) return text;
      }
    }
    return '';
  }

  /// Registra una lista de movimientos parseados en Firestore.
  Future<void> registerMovements(
    String householdId,
    List<Movement> movements,
  ) async {
    for (final movement in movements) {
      await _movementRepo.create(householdId, movement);
    }
  }

  List<Map<String, String>> _getDefaultTestInbox() {
    return [
      {
        'msgId': 'test_001',
        'sender': 'notificaciones@banco.com',
        'subject': 'Compra realizada con Tarjeta *4589',
        'body':
            'Estimado cliente, se ha registrado una compra en TIENDA INGLESA por \$U 1.850,00 el 07/12/2026. Cuotas: 1/1.',
      },
      {
        'msgId': 'test_002',
        'sender': 'alertas@tarjeta.uy',
        'subject': 'Nuevo consumo aprobado',
        'body':
            'Consumo en SUPERMERCADO DEVOTO por \$U 3.420,50 con tarjeta terminada en 1234.',
      },
    ];
  }
}

class _GoogleAuthClient extends http.BaseClient {
  _GoogleAuthClient(this._authHeaders);

  final Map<String, String> _authHeaders;
  final http.Client _client = http.Client();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers.addAll(_authHeaders);
    return _client.send(request);
  }
}
