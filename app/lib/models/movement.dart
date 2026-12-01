import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/domain_exception.dart';
import '../core/firestore_codec.dart';
import 'domain_enums.dart';

/// Movimiento en `households/{householdId}/movements/{movementId}`.
///
/// `fecha` y `fechaCierre` se guardan como `YYYY-MM-DD` para no correr el día
/// por la zona horaria y para ordenarlas como texto.
class Movement {
  const Movement({
    required this.id,
    required this.fecha,
    required this.tipo,
    required this.cuentaId,
    required this.monto,
    required this.usuarioUids,
    required this.createdByUid,
    this.cuentaDestinoId,
    this.presupuestoId,
    this.concepto = '',
    this.detalles = '',
    this.categoria,
    this.subcategoria,
    this.cuota = '1/1',
    this.cuotaActual = 1,
    this.cuotaTotal = 1,
    this.grupoCuotasId,
    this.fechaCierre,
    this.pagoTarjetaPadreId,
    this.impuestoHijoId,
    this.esImpuestoTarjeta = false,
    this.source = MovementSource.manual,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String fecha;
  final MovementType tipo;
  final String cuentaId;
  final String? cuentaDestinoId;
  final String? presupuestoId;
  final String concepto;
  final String detalles;
  final double monto;
  final String? categoria;
  final String? subcategoria;
  final List<String> usuarioUids;
  final String cuota;
  final int cuotaActual;
  final int cuotaTotal;
  final String? grupoCuotasId;
  final String? fechaCierre;
  final String? pagoTarjetaPadreId;
  final String? impuestoHijoId;
  final bool esImpuestoTarjeta;
  final MovementSource source;
  final String createdByUid;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  Movement withId(String id) {
    return Movement(
      id: id,
      fecha: fecha,
      tipo: tipo,
      cuentaId: cuentaId,
      cuentaDestinoId: cuentaDestinoId,
      presupuestoId: presupuestoId,
      concepto: concepto,
      detalles: detalles,
      monto: monto,
      categoria: categoria,
      subcategoria: subcategoria,
      usuarioUids: usuarioUids,
      cuota: cuota,
      cuotaActual: cuotaActual,
      cuotaTotal: cuotaTotal,
      grupoCuotasId: grupoCuotasId,
      fechaCierre: fechaCierre,
      pagoTarjetaPadreId: pagoTarjetaPadreId,
      impuestoHijoId: impuestoHijoId,
      esImpuestoTarjeta: esImpuestoTarjeta,
      source: source,
      createdByUid: createdByUid,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  factory Movement.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    return Movement.fromMap(doc.id, dataOf(doc));
  }

  factory Movement.fromMap(String id, Map<String, dynamic> data) {
    final sourceRaw = readOptionalString(data['source'], 'source');
    return Movement(
      id: id,
      fecha: readString(data['fecha'], 'fecha'),
      tipo: MovementType.parse(readString(data['tipo'], 'tipo')),
      cuentaId: readString(data['cuentaId'], 'cuentaId'),
      cuentaDestinoId: readOptionalString(data['cuentaDestinoId'], 'cuentaDestinoId'),
      presupuestoId: readOptionalString(data['presupuestoId'], 'presupuestoId'),
      concepto: readOptionalString(data['concepto'], 'concepto') ?? '',
      detalles: readOptionalString(data['detalles'], 'detalles') ?? '',
      monto: readDouble(data['monto'], 'monto'),
      categoria: readOptionalString(data['categoria'], 'categoria'),
      subcategoria: readOptionalString(data['subcategoria'], 'subcategoria'),
      usuarioUids: readStringList(data['usuarioUids'], 'usuarioUids'),
      cuota: readString(data['cuota'], 'cuota'),
      cuotaActual: readOptionalInt(data['cuotaActual'], 'cuotaActual') ?? 1,
      cuotaTotal: readOptionalInt(data['cuotaTotal'], 'cuotaTotal') ?? 1,
      grupoCuotasId: readOptionalString(data['grupoCuotasId'], 'grupoCuotasId'),
      fechaCierre: readOptionalString(data['fechaCierre'], 'fechaCierre'),
      pagoTarjetaPadreId: readOptionalString(
        data['pagoTarjetaPadreId'],
        'pagoTarjetaPadreId',
      ),
      impuestoHijoId: readOptionalString(data['impuestoHijoId'], 'impuestoHijoId'),
      esImpuestoTarjeta: data['esImpuestoTarjeta'] == true,
      source: sourceRaw == null || sourceRaw.isEmpty
          ? MovementSource.manual
          : MovementSource.parse(sourceRaw),
      createdByUid: readString(data['createdByUid'], 'createdByUid'),
      createdAt: readDate(data['createdAt']),
      updatedAt: readDate(data['updatedAt']),
    );
  }

  Map<String, dynamic> toFirestore({required bool isCreate}) {
    final trimmedCuenta = cuentaId.trim();
    requireText(trimmedCuenta, 'La cuenta', max: 80);
    if (!isIsoDate(fecha)) {
      throw DomainException('La fecha tiene que tener formato AAAA-MM-DD.');
    }
    if (!monto.isFinite || monto <= 0) {
      throw DomainException('El monto tiene que ser mayor a cero.');
    }
    final trimmedConcepto = concepto.trim();
    final trimmedDetalles = detalles.trim();
    if (trimmedConcepto.length > 250) {
      throw DomainException('El concepto admite hasta 250 caracteres.');
    }
    if (trimmedDetalles.length > 500) {
      throw DomainException('Los detalles admiten hasta 500 caracteres.');
    }
    final trimmedCategoria = blankToNull(categoria);
    final trimmedSubcategoria = blankToNull(subcategoria);
    if (trimmedCategoria != null && trimmedCategoria.length > 80) {
      throw DomainException('La categoría admite hasta 80 caracteres.');
    }
    if (trimmedSubcategoria != null && trimmedSubcategoria.length > 80) {
      throw DomainException('La subcategoría admite hasta 80 caracteres.');
    }
    if (usuarioUids.isEmpty || usuarioUids.any((uid) => uid.trim().isEmpty)) {
      throw DomainException('El movimiento tiene que estar asignado a alguien.');
    }
    if (cuotaActual < 1 ||
        cuotaTotal < 1 ||
        cuotaActual > cuotaTotal ||
        cuotaTotal > 60) {
      throw DomainException(
        'Las cuotas van de 1 a 60 y la actual no puede pasar el total.',
      );
    }
    if (cuota != '$cuotaActual/$cuotaTotal') {
      throw DomainException(
        'La cuota tiene que coincidir con el número actual y el total.',
      );
    }
    if (cuota.length > 15) {
      throw DomainException('La cuota admite hasta 15 caracteres.');
    }
    final destino = blankToNull(cuentaDestinoId);
    final needsDestino =
        tipo == MovementType.transferencia || tipo == MovementType.pagoTarjeta;
    if (needsDestino) {
      if (destino == null || destino.length > 80) {
        throw DomainException('Elegí una cuenta destino.');
      }
      if (destino == trimmedCuenta) {
        throw DomainException('La cuenta destino tiene que ser distinta de la origen.');
      }
    } else if (destino != null) {
      throw DomainException('Un ingreso o un gasto no llevan cuenta destino.');
    }
    final cierre = blankToNull(fechaCierre);
    if (cierre != null && !isIsoDate(cierre)) {
      throw DomainException('La fecha de cierre tiene que tener formato AAAA-MM-DD.');
    }
    requireText(createdByUid, 'El usuario que crea el movimiento', max: 128);
    return {
      'fecha': fecha,
      'tipo': tipo.firestoreValue,
      'cuentaId': trimmedCuenta,
      'cuentaDestinoId': destino,
      'presupuestoId': _boundedId(presupuestoId, 'El presupuesto'),
      'concepto': trimmedConcepto,
      'detalles': trimmedDetalles,
      'monto': monto,
      'categoria': trimmedCategoria,
      'subcategoria': trimmedSubcategoria,
      'usuarioUids': usuarioUids,
      'cuota': cuota,
      'cuotaActual': cuotaActual,
      'cuotaTotal': cuotaTotal,
      'grupoCuotasId': _boundedId(grupoCuotasId, 'El grupo de cuotas'),
      'fechaCierre': cierre,
      'pagoTarjetaPadreId': _boundedId(pagoTarjetaPadreId, 'El pago de tarjeta'),
      'impuestoHijoId': _boundedId(impuestoHijoId, 'El impuesto'),
      'esImpuestoTarjeta': esImpuestoTarjeta,
      'source': source.firestoreValue,
      'createdByUid': createdByUid.trim(),
      if (isCreate) 'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  static String? _boundedId(String? value, String label) {
    final trimmed = blankToNull(value);
    if (trimmed != null && trimmed.length > 80) {
      throw DomainException('$label admite hasta 80 caracteres.');
    }
    return trimmed;
  }
}
