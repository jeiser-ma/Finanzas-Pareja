import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../core/dates.dart';
import '../core/ids.dart';
import '../models/domain_enums.dart';
import '../models/movement.dart';
import '../repositories/account_repository.dart';
import '../repositories/movement_repository.dart';

class CyclePreview {
  const CyclePreview({
    required this.fechaCierre,
    required this.cierreAnterior,
    required this.cicloInicio,
    required this.consumosCiclo,
    required this.impuestoEstimado,
    required this.fuenteCierreAnterior,
  });

  final String fechaCierre;
  final String? cierreAnterior;
  final String? cicloInicio;
  final double consumosCiclo;
  final double impuestoEstimado;
  final String fuenteCierreAnterior; // 'pago' | 'sugerido' | ''
}

class CycleDetails {
  const CycleDetails({
    required this.pagoTarjeta,
    required this.tarjetaNombre,
    required this.cicloInicio,
    required this.fechaCierre,
    required this.montoPagado,
    required this.totalConsumos,
    required this.impuesto,
    required this.consumos,
  });

  final Movement pagoTarjeta;
  final String? tarjetaNombre;
  final String? cicloInicio;
  final String? fechaCierre;
  final double montoPagado;
  final double totalConsumos;
  final double impuesto;
  final List<Movement> consumos;
}

class CardPaymentService {
  CardPaymentService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _movementRepo = MovementRepository(firestore: firestore),
      _accountRepo = AccountRepository(firestore: firestore);

  final FirebaseFirestore _firestore;
  final MovementRepository _movementRepo;
  final AccountRepository _accountRepo;

  /// Sugiere fecha de cierre según el día de cierre de la tarjeta y la fecha de pago.
  /// Desplaza fin de semana al lunes siguiente.
  String suggestFechaCierre(String paymentDateIso, int? diaCierre) {
    if (diaCierre == null || diaCierre <= 0) return paymentDateIso;
    final payDate = parseIsoDate(paymentDateIso) ?? DateTime.now();
    int year = payDate.year;
    int month = payDate.month;
    int day = diaCierre;

    int lastDay = DateTime(year, month + 1, 0).day;
    if (day > lastDay) day = lastDay;

    DateTime candidate = DateTime(year, month, day);
    if (candidate.isAfter(payDate)) {
      if (month == 1) {
        year--;
        month = 12;
      } else {
        month--;
      }
      lastDay = DateTime(year, month + 1, 0).day;
      if (day > lastDay) day = lastDay;
      candidate = DateTime(year, month, day);
    }

    if (candidate.weekday == DateTime.saturday) {
      candidate = candidate.add(const Duration(days: 2));
    } else if (candidate.weekday == DateTime.sunday) {
      candidate = candidate.add(const Duration(days: 1));
    }

    return toIsoDate(candidate);
  }

  /// Encuentra el cierre anterior para esta tarjeta (pago anterior con fechaCierre < currentCloseKey).
  Future<String?> findPreviousClose(
    String householdId,
    String cardAccountId,
    String currentCloseKey, {
    String? excludeId,
  }) async {
    try {
      final snapshot = await _firestore
          .collection('households')
          .doc(householdId)
          .collection('movements')
          .where('cuentaDestinoId', isEqualTo: cardAccountId)
          .where('tipo', isEqualTo: MovementType.pagoTarjeta.firestoreValue)
          .get();

      String? bestMatch;
      for (final doc in snapshot.docs) {
        if (excludeId != null && doc.id == excludeId) continue;
        final data = doc.data();
        final fc = data['fechaCierre'] as String?;
        if (fc != null && fc.isNotEmpty && fc.compareTo(currentCloseKey) < 0) {
          if (bestMatch == null || fc.compareTo(bestMatch) > 0) {
            bestMatch = fc;
          }
        }
      }
      return bestMatch;
    } catch (e) {
      debugPrint('findPreviousClose error: $e');
    }
    return null;
  }

  /// Suma consumos (Gastos) en la cuenta Pasivo entre prevClose (exclusivo) y closeKey (inclusivo).
  Future<double> sumCycleConsumptions(
    String householdId,
    String cardAccountId,
    String? prevCloseKey,
    String closeKey, {
    String? excludeMovementId,
  }) async {
    try {
      final snapshot = await _firestore
          .collection('households')
          .doc(householdId)
          .collection('movements')
          .where('cuentaId', isEqualTo: cardAccountId)
          .where('tipo', isEqualTo: MovementType.gasto.firestoreValue)
          .get();

      double total = 0;
      for (final doc in snapshot.docs) {
        if (excludeMovementId != null && doc.id == excludeMovementId) continue;
        final data = doc.data();
        if (data['esImpuestoTarjeta'] == true) continue;
        final fecha = data['fecha'] as String? ?? '';
        if (fecha.isEmpty) continue;
        if (prevCloseKey != null &&
            prevCloseKey.isNotEmpty &&
            fecha.compareTo(prevCloseKey) <= 0) {
          continue;
        }
        if (fecha.compareTo(closeKey) > 0) {
          continue;
        }
        final monto = (data['monto'] as num?)?.toDouble() ?? 0.0;
        total += monto;
      }
      return total;
    } catch (e) {
      debugPrint('sumCycleConsumptions error: $e');
      return 0.0;
    }
  }

  /// Preview del ciclo en tiempo real (sin guardar).
  Future<CyclePreview> previewCycle(
    String householdId, {
    required String? cardAccountId,
    required String paymentDateIso,
    required String? closeDateIso,
    required double monto,
    String? excludeId,
  }) async {
    if (cardAccountId == null || cardAccountId.isEmpty) {
      return CyclePreview(
        fechaCierre: closeDateIso ?? paymentDateIso,
        cierreAnterior: null,
        cicloInicio: null,
        consumosCiclo: 0,
        impuestoEstimado: 0,
        fuenteCierreAnterior: '',
      );
    }

    try {
      final account = await _accountRepo.getById(householdId, cardAccountId);
      final diaCierre = account?.diaCierre;

      final effectiveClose = (closeDateIso != null && closeDateIso.isNotEmpty)
          ? closeDateIso
          : suggestFechaCierre(paymentDateIso, diaCierre);

      final prevClose = await findPreviousClose(
        householdId,
        cardAccountId,
        effectiveClose,
        excludeId: excludeId,
      );

      String? effectivePrevClose = prevClose;
      String fuenteCierreAnterior = '';
      if (effectivePrevClose != null && effectivePrevClose.isNotEmpty) {
        fuenteCierreAnterior = 'pago';
      } else if (diaCierre != null && diaCierre > 0) {
        final dtClose = parseIsoDate(effectiveClose) ?? DateTime.now();
        int y = dtClose.year;
        int m = dtClose.month - 1;
        if (m == 0) {
          m = 12;
          y--;
        }
        int lastDay = DateTime(y, m + 1, 0).day;
        int d = diaCierre > lastDay ? lastDay : diaCierre;
        effectivePrevClose = toIsoDate(DateTime(y, m, d));
        fuenteCierreAnterior = 'sugerido';
      }

      String? cicloInicio;
      if (effectivePrevClose != null && effectivePrevClose.isNotEmpty) {
        final dt = parseIsoDate(effectivePrevClose);
        if (dt != null) {
          cicloInicio = toIsoDate(dt.add(const Duration(days: 1)));
        }
      }

      final consumos = await sumCycleConsumptions(
        householdId,
        cardAccountId,
        effectivePrevClose,
        effectiveClose,
        excludeMovementId: excludeId,
      );

      final tax = monto > consumos ? monto - consumos : 0.0;

      return CyclePreview(
        fechaCierre: effectiveClose,
        cierreAnterior: effectivePrevClose,
        cicloInicio: cicloInicio,
        consumosCiclo: consumos,
        impuestoEstimado: tax,
        fuenteCierreAnterior: fuenteCierreAnterior,
      );
    } catch (e) {
      final effectiveClose = closeDateIso ?? paymentDateIso;
      return CyclePreview(
        fechaCierre: effectiveClose,
        cierreAnterior: null,
        cicloInicio: null,
        consumosCiclo: 0.0,
        impuestoEstimado: monto,
        fuenteCierreAnterior: '',
      );
    }
  }

  /// Sincroniza el gasto hijo `esImpuestoTarjeta: true` para un pago de tarjeta dado.
  Future<void> syncTaxChild(
    String householdId,
    String pagoTarjetaId, {
    required String cardAccountId,
    required String closeKey,
    required double pagoMonto,
    required String pagoFecha,
    required String pagoUsuarioUid,
    String? prevCloseKey,
  }) async {
    final prev =
        prevCloseKey ??
        await findPreviousClose(
          householdId,
          cardAccountId,
          closeKey,
          excludeId: pagoTarjetaId,
        );

    final consumos = await sumCycleConsumptions(
      householdId,
      cardAccountId,
      prev,
      closeKey,
      excludeMovementId: pagoTarjetaId,
    );

    final tax = pagoMonto > consumos ? pagoMonto - consumos : 0.0;

    final pagoMov = await _movementRepo.getById(householdId, pagoTarjetaId);
    if (pagoMov == null) return;

    final existingHijoId = pagoMov.impuestoHijoId;

    if (tax > 0) {
      if (existingHijoId != null && existingHijoId.isNotEmpty) {
        final hijo = await _movementRepo.getById(householdId, existingHijoId);
        if (hijo != null) {
          // Solo actualizar el monto del hijo, preservando el resto de campos.
          final updatedHijo = Movement(
            id: hijo.id,
            fecha: hijo.fecha,
            tipo: hijo.tipo,
            cuentaId: hijo.cuentaId,
            cuentaDestinoId: hijo.cuentaDestinoId,
            presupuestoId: hijo.presupuestoId,
            concepto: hijo.concepto,
            detalles: hijo.detalles,
            monto: tax,
            categoria: hijo.categoria,
            subcategoria: hijo.subcategoria,
            usuarioUids: hijo.usuarioUids,
            cuota: hijo.cuota,
            cuotaActual: hijo.cuotaActual,
            cuotaTotal: hijo.cuotaTotal,
            grupoCuotasId: hijo.grupoCuotasId,
            fechaCierre: hijo.fechaCierre,
            pagoTarjetaPadreId: hijo.pagoTarjetaPadreId,
            impuestoHijoId: hijo.impuestoHijoId,
            esImpuestoTarjeta: hijo.esImpuestoTarjeta,
            source: hijo.source,
            createdByUid: hijo.createdByUid,
            createdAt: hijo.createdAt,
            updatedAt: hijo.updatedAt,
          );
          await _movementRepo.update(householdId, updatedHijo);
          // Asegurar que el padre apunte al hijo existente.
          if (pagoMov.impuestoHijoId != existingHijoId) {
            final parentWithHijo = Movement(
              id: pagoMov.id,
              fecha: pagoMov.fecha,
              tipo: pagoMov.tipo,
              cuentaId: pagoMov.cuentaId,
              cuentaDestinoId: pagoMov.cuentaDestinoId,
              presupuestoId: pagoMov.presupuestoId,
              concepto: pagoMov.concepto,
              detalles: pagoMov.detalles,
              monto: pagoMov.monto,
              categoria: pagoMov.categoria,
              subcategoria: pagoMov.subcategoria,
              usuarioUids: pagoMov.usuarioUids,
              cuota: pagoMov.cuota,
              cuotaActual: pagoMov.cuotaActual,
              cuotaTotal: pagoMov.cuotaTotal,
              grupoCuotasId: pagoMov.grupoCuotasId,
              fechaCierre: pagoMov.fechaCierre,
              pagoTarjetaPadreId: pagoMov.pagoTarjetaPadreId,
              impuestoHijoId: existingHijoId,
              esImpuestoTarjeta: pagoMov.esImpuestoTarjeta,
              source: pagoMov.source,
              createdByUid: pagoMov.createdByUid,
            );
            await _movementRepo.update(householdId, parentWithHijo);
          }
        } else {
          // El hijo referenciado ya no existe: crear uno nuevo.
          await _createTaxChild(
            householdId,
            pagoTarjetaId,
            cardAccountId,
            tax,
            pagoFecha,
            pagoUsuarioUid,
          );
        }
      } else {
        await _createTaxChild(
          householdId,
          pagoTarjetaId,
          cardAccountId,
          tax,
          pagoFecha,
          pagoUsuarioUid,
        );
      }
    } else {
      if (existingHijoId != null && existingHijoId.isNotEmpty) {
        await _movementRepo.delete(householdId, existingHijoId);
        // Limpiar la referencia impuestoHijoId en el padre.
        if (pagoMov.impuestoHijoId != null) {
          final updatedParent = Movement(
            id: pagoMov.id,
            fecha: pagoMov.fecha,
            tipo: pagoMov.tipo,
            cuentaId: pagoMov.cuentaId,
            cuentaDestinoId: pagoMov.cuentaDestinoId,
            presupuestoId: pagoMov.presupuestoId,
            concepto: pagoMov.concepto,
            detalles: pagoMov.detalles,
            monto: pagoMov.monto,
            categoria: pagoMov.categoria,
            subcategoria: pagoMov.subcategoria,
            usuarioUids: pagoMov.usuarioUids,
            cuota: pagoMov.cuota,
            cuotaActual: pagoMov.cuotaActual,
            cuotaTotal: pagoMov.cuotaTotal,
            grupoCuotasId: pagoMov.grupoCuotasId,
            fechaCierre: pagoMov.fechaCierre,
            pagoTarjetaPadreId: pagoMov.pagoTarjetaPadreId,
            impuestoHijoId: null,
            esImpuestoTarjeta: pagoMov.esImpuestoTarjeta,
            source: pagoMov.source,
            createdByUid: pagoMov.createdByUid,
          );
          await _movementRepo.update(householdId, updatedParent);
        }
      }
    }

    await recalculateNextCardPaymentCascading(
      householdId,
      cardAccountId,
      closeKey,
    );
  }

  Future<void> _createTaxChild(
    String householdId,
    String pagoTarjetaId,
    String cardAccountId,
    double tax,
    String pagoFecha,
    String pagoUsuarioUid,
  ) async {
    final hijoId = newUuidV4();
    final hijo = Movement(
      id: hijoId,
      fecha: pagoFecha,
      tipo: MovementType.gasto,
      cuentaId: cardAccountId,
      concepto: 'Cargos bancarios',
      detalles: 'Impuesto automático pago tarjeta',
      monto: tax,
      categoria: 'Impuestos',
      subcategoria: 'Bancarios',
      usuarioUids: [pagoUsuarioUid],
      esImpuestoTarjeta: true,
      pagoTarjetaPadreId: pagoTarjetaId,
      createdByUid: pagoUsuarioUid,
    );
    await _movementRepo.create(householdId, hijo);

    final parent = await _movementRepo.getById(householdId, pagoTarjetaId);
    if (parent != null) {
      final updatedParent = Movement(
        id: parent.id,
        fecha: parent.fecha,
        tipo: parent.tipo,
        cuentaId: parent.cuentaId,
        cuentaDestinoId: parent.cuentaDestinoId,
        presupuestoId: parent.presupuestoId,
        concepto: parent.concepto,
        detalles: parent.detalles,
        monto: parent.monto,
        categoria: parent.categoria,
        subcategoria: parent.subcategoria,
        usuarioUids: parent.usuarioUids,
        cuota: parent.cuota,
        cuotaActual: parent.cuotaActual,
        cuotaTotal: parent.cuotaTotal,
        grupoCuotasId: parent.grupoCuotasId,
        fechaCierre: parent.fechaCierre,
        pagoTarjetaPadreId: parent.pagoTarjetaPadreId,
        impuestoHijoId: hijoId,
        esImpuestoTarjeta: parent.esImpuestoTarjeta,
        source: parent.source,
        createdByUid: parent.createdByUid,
      );
      await _movementRepo.update(householdId, updatedParent);
    }
  }

  Future<void> recalculateNextCardPaymentCascading(
    String householdId,
    String cardAccountId,
    String currentCloseKey,
  ) async {
    final snapshot = await _firestore
        .collection('households')
        .doc(householdId)
        .collection('movements')
        .where('cuentaDestinoId', isEqualTo: cardAccountId)
        .where('tipo', isEqualTo: MovementType.pagoTarjeta.firestoreValue)
        .where('fechaCierre', isGreaterThan: currentCloseKey)
        .orderBy('fechaCierre')
        .limit(1)
        .get();

    if (snapshot.docs.isEmpty) return;
    final nextDoc = snapshot.docs.first;
    final nextMovement = Movement.fromDoc(nextDoc);
    if (nextMovement.fechaCierre != null &&
        nextMovement.cuentaDestinoId != null) {
      await syncTaxChild(
        householdId,
        nextMovement.id,
        cardAccountId: nextMovement.cuentaDestinoId!,
        closeKey: nextMovement.fechaCierre!,
        pagoMonto: nextMovement.monto,
        pagoFecha: nextMovement.fecha,
        pagoUsuarioUid: nextMovement.usuarioUids.isNotEmpty
            ? nextMovement.usuarioUids.first
            : '',
      );
    }
  }

  Future<Movement?> findCoveringPagoTarjeta(
    String householdId,
    String cardAccountId,
    String dateIso,
  ) async {
    try {
      final snapshot = await _firestore
          .collection('households')
          .doc(householdId)
          .collection('movements')
          .where('cuentaDestinoId', isEqualTo: cardAccountId)
          .where('tipo', isEqualTo: MovementType.pagoTarjeta.firestoreValue)
          .get();

      for (final doc in snapshot.docs) {
        final pago = Movement.fromDoc(doc);
        final closeKey = pago.fechaCierre ?? pago.fecha;
        if (closeKey.isEmpty) continue;

        final prevClose = await findPreviousClose(
          householdId,
          cardAccountId,
          closeKey,
          excludeId: pago.id,
        );

        if (dateIso.compareTo(closeKey) <= 0) {
          if (prevClose == null ||
              prevClose.isEmpty ||
              dateIso.compareTo(prevClose) > 0) {
            return pago;
          }
        }
      }
    } catch (e) {
      debugPrint('findCoveringPagoTarjeta error: $e');
    }
    return null;
  }

  /// Verifica si un gasto pertenece al ciclo de un pago de tarjeta ya realizado/cerrado.
  Future<bool> isExpenseInClosedCycle(
    String householdId,
    Movement movement,
  ) async {
    if (movement.tipo != MovementType.gasto || movement.esImpuestoTarjeta) {
      return false;
    }
    final account = await _accountRepo.getById(householdId, movement.cuentaId);
    if (account == null || account.tipo != AccountType.pasivo) return false;

    final pago = await findCoveringPagoTarjeta(
      householdId,
      movement.cuentaId,
      movement.fecha,
    );
    return pago != null;
  }

  /// Recalcula el pago de tarjeta cuyo ciclo cubre la fecha de un gasto/movimiento.
  Future<void> syncCardPaymentForExpense(
    String householdId,
    String cardAccountId,
    String expenseDateIso, {
    double? deletedAmount,
  }) async {
    // Validar que cardAccountId sea realmente una tarjeta (tipo pasivo)
    final account = await _accountRepo.getById(householdId, cardAccountId);
    if (account == null || account.tipo != AccountType.pasivo) {
      return;
    }

    final pago = await findCoveringPagoTarjeta(
      householdId,
      cardAccountId,
      expenseDateIso,
    );

    if (pago != null &&
        pago.fechaCierre != null &&
        pago.cuentaDestinoId != null) {
      await syncTaxChild(
        householdId,
        pago.id,
        cardAccountId: pago.cuentaDestinoId!,
        closeKey: pago.fechaCierre!,
        pagoMonto: pago.monto,
        pagoFecha: pago.fecha,
        pagoUsuarioUid: pago.usuarioUids.isNotEmpty
            ? pago.usuarioUids.first
            : '',
      );
    }
  }

  /// Devuelve los detalles completos del ciclo de un pago de tarjeta (pagado, consumos, impuestos y lista de gastos).
  Future<CycleDetails?> getCycleDetails(
    String householdId,
    String pagoTarjetaId,
  ) async {
    final pago = await _movementRepo.getById(householdId, pagoTarjetaId);
    if (pago == null || pago.tipo != MovementType.pagoTarjeta) return null;

    final cardAccountId = pago.cuentaDestinoId;
    if (cardAccountId == null || cardAccountId.isEmpty) return null;

    final account = await _accountRepo.getById(householdId, cardAccountId);
    final tarjetaNombre = account?.nombre;

    final closeKey = pago.fechaCierre;
    final effectiveClose = (closeKey != null && closeKey.isNotEmpty)
        ? closeKey
        : pago.fecha;

    final prevClose = await findPreviousClose(
      householdId,
      cardAccountId,
      effectiveClose,
      excludeId: pagoTarjetaId,
    );

    String? effectivePrevClose = prevClose;
    if ((effectivePrevClose == null || effectivePrevClose.isEmpty) &&
        account?.diaCierre != null &&
        account!.diaCierre! > 0) {
      final dtClose = parseIsoDate(effectiveClose) ?? DateTime.now();
      int y = dtClose.year;
      int m = dtClose.month - 1;
      if (m == 0) {
        m = 12;
        y--;
      }
      int lastDay = DateTime(y, m + 1, 0).day;
      int d = account.diaCierre! > lastDay ? lastDay : account.diaCierre!;
      effectivePrevClose = toIsoDate(DateTime(y, m, d));
    }

    String? cicloInicio;
    if (effectivePrevClose != null && effectivePrevClose.isNotEmpty) {
      final dt = parseIsoDate(effectivePrevClose);
      if (dt != null) {
        cicloInicio = toIsoDate(dt.add(const Duration(days: 1)));
      }
    }

    final snapshot = await _firestore
        .collection('households')
        .doc(householdId)
        .collection('movements')
        .where('cuentaId', isEqualTo: cardAccountId)
        .where('tipo', isEqualTo: MovementType.gasto.firestoreValue)
        .get();

    final List<Movement> consumos = [];
    double totalConsumos = 0;

    for (final doc in snapshot.docs) {
      final m = Movement.fromDoc(doc);
      if (m.id == pagoTarjetaId) continue;
      if (m.esImpuestoTarjeta) continue;
      final fecha = m.fecha;
      if (fecha.isEmpty) continue;
      if (effectivePrevClose != null &&
          effectivePrevClose.isNotEmpty &&
          fecha.compareTo(effectivePrevClose) <= 0) {
        continue;
      }
      if (fecha.compareTo(effectiveClose) > 0) {
        continue;
      }
      consumos.add(m);
      totalConsumos += m.monto;
    }

    consumos.sort((a, b) => b.fecha.compareTo(a.fecha));

    final impuesto = pago.monto > totalConsumos
        ? pago.monto - totalConsumos
        : 0.0;

    return CycleDetails(
      pagoTarjeta: pago,
      tarjetaNombre: tarjetaNombre,
      cicloInicio: cicloInicio,
      fechaCierre: effectiveClose,
      montoPagado: pago.monto,
      totalConsumos: totalConsumos,
      impuesto: impuesto,
      consumos: consumos,
    );
  }
}
