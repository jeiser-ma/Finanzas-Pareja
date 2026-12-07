import '../models/domain_enums.dart';
import '../models/mail_rule.dart';
import '../models/movement.dart';
import '../ui/config/mail_rule_form_modal.dart';

class ParsedMailMovement {
  const ParsedMailMovement({
    required this.rule,
    required this.msgId,
    required this.subject,
    required this.sender,
    required this.date,
    required this.movement,
  });

  final MailRule rule;
  final String msgId;
  final String subject;
  final String sender;
  final String date;
  final Movement movement;
}

class MailParserService {
  /// Compila el patrón de la regla reemplazando los tokens por expresiones regulares.
  static RegExp compilePattern(String template) {
    var compiled = template;
    mailTokenCatalog.forEach((token, rx) {
      if (token != '{ignorar}') {
        compiled = compiled.replaceAll(token, rx);
      } else {
        compiled = compiled.replaceAll('{ignorar}', rx);
      }
    });
    return RegExp(compiled, caseSensitive: false);
  }

  /// Intenta parsear un correo electrónico usando las reglas activas.
  static ParsedMailMovement? parseEmail({
    required MailRule rule,
    required String msgId,
    required String subject,
    required String sender,
    required String body,
    required String currentUid,
    required List<String> defaultUserUids,
  }) {
    // 1. Validar remitente si está definido
    if (rule.fromGmail.isNotEmpty) {
      if (!sender.toLowerCase().contains(rule.fromGmail.toLowerCase())) {
        return null;
      }
    }

    // 2. Validar asunto si está definido
    if (rule.subjectGmail.isNotEmpty) {
      if (!subject.toLowerCase().contains(rule.subjectGmail.toLowerCase())) {
        return null;
      }
    }

    // 3. Evaluar patrón regex sobre el texto combinado (Asunto + Cuerpo) o solo Cuerpo
    final fullText = 'Asunto: $subject\n\n$body';
    try {
      final reg = compilePattern(rule.regexGmail);
      final match = reg.firstMatch(fullText);
      if (match == null) return null;

      // Extraer grupos según los tokens presentes en el patrón
      // Orden de tokens comunes en la plantilla: buscamos qué tokens están en el regex
      // Simplificación robusta: mapear nombres de tokens o extraer por grupos numéricos.
      // Como cada token en mailTokenCatalog tiene un grupo `(...)`, podemos asociarlos.

      double monto = 0.0;
      String comercio = 'Gasto por correo';
      String cuotas = '1/1';
      int cuotaActual = 1;
      int cuotaTotal = 1;
      String fechaHoy = DateTime.now().toIso8601String().substring(0, 10);

      // Extracción heurística de los grupos de captura del match
      for (int i = 1; i <= match.groupCount; i++) {
        final val = match.group(i);
        if (val == null) continue;

        // Intentar adivinar si es monto (tiene formato numérico con coma/punto)
        if (monto == 0.0 && RegExp(r'^[\d.,]+$').hasMatch(val)) {
          final cleanMonto = val.replaceAll('.', '').replaceAll(',', '.');
          monto = double.tryParse(cleanMonto) ?? 0.0;
        } else if (RegExp(r'^\d+(?:\/\d+)?$').hasMatch(val) &&
            val.contains('/')) {
          cuotas = val;
          final parts = val.split('/');
          cuotaActual = int.tryParse(parts[0]) ?? 1;
          cuotaTotal = int.tryParse(parts[1]) ?? 1;
        } else if (RegExp(
          r'^\d{1,2}[\/\-]\d{1,2}[\/\-]\d{2,4}$',
        ).hasMatch(val)) {
          fechaHoy = val; // Podría formatearse a YYYY-MM-DD
        } else if (val.length > 2 && comercio == 'Gasto por correo') {
          comercio = val.trim();
        }
      }

      final movementId = 'gmail_$msgId';
      final draft = Movement(
        id: movementId,
        fecha: fechaHoy,
        tipo: rule.tipoMov,
        cuentaId: rule.cuentaId ?? '',
        monto: monto,
        concepto: comercio,
        detalles: 'Importado de Gmail: $subject',
        usuarioUids: defaultUserUids.isNotEmpty
            ? defaultUserUids
            : [currentUid],
        cuota: cuotas,
        cuotaActual: cuotaActual,
        cuotaTotal: cuotaTotal,
        source: MovementSource.gmail,
        createdByUid: currentUid,
      );

      return ParsedMailMovement(
        rule: rule,
        msgId: msgId,
        subject: subject,
        sender: sender,
        date: fechaHoy,
        movement: draft,
      );
    } catch (e) {
      return null;
    }
  }
}
