import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../core/dates.dart';
import '../core/domain_exception.dart';
import '../core/ids.dart';
import '../models/concept_rule.dart';
import '../models/domain_enums.dart';
import '../models/movement.dart';
import '../services/card_payment_service.dart';
import 'concept_rule_repository.dart';
import 'firestore_paths.dart';

class MovementRepository {
  MovementRepository({FirebaseFirestore? firestore})
    : _paths = FirestorePaths(firestore ?? FirebaseFirestore.instance);

  final FirestorePaths _paths;

  CollectionReference<Map<String, dynamic>> _collection(String householdId) {
    return _paths.movements(householdId);
  }

  Stream<List<Movement>> watchAll(String householdId) {
    return mapSnapshots(
      _collection(householdId).orderBy('fecha', descending: true),
      Movement.fromDoc,
    );
  }

  Stream<List<Movement>> watchRecent(String householdId, {int limit = 100}) {
    return mapSnapshots(
      _collection(householdId).orderBy('fecha', descending: true).limit(limit),
      Movement.fromDoc,
    );
  }

  Stream<List<Movement>> watchByTipo(
    String householdId,
    MovementType tipo, {
    int limit = 100,
  }) {
    return mapSnapshots(
      _collection(householdId)
          .where('tipo', isEqualTo: tipo.firestoreValue)
          .orderBy('fecha', descending: true)
          .limit(limit),
      Movement.fromDoc,
    );
  }

  Stream<List<Movement>> watchByCuenta(
    String householdId,
    String cuentaId, {
    int limit = 100,
  }) {
    return mapSnapshots(
      _collection(householdId)
          .where('cuentaId', isEqualTo: cuentaId)
          .orderBy('fecha', descending: true)
          .limit(limit),
      Movement.fromDoc,
    );
  }

  Stream<List<Movement>> watchByCuentaAndTipo(
    String householdId, {
    required String cuentaId,
    required MovementType tipo,
    int limit = 100,
  }) {
    return mapSnapshots(
      _collection(householdId)
          .where('cuentaId', isEqualTo: cuentaId)
          .where('tipo', isEqualTo: tipo.firestoreValue)
          .orderBy('fecha', descending: true)
          .limit(limit),
      Movement.fromDoc,
    );
  }

  Stream<List<Movement>> watchPagosTarjeta(
    String householdId,
    String cuentaDestinoId, {
    int limit = 100,
  }) {
    return mapSnapshots(
      _collection(householdId)
          .where('cuentaDestinoId', isEqualTo: cuentaDestinoId)
          .where('tipo', isEqualTo: MovementType.pagoTarjeta.firestoreValue)
          .orderBy('fechaCierre', descending: true)
          .limit(limit),
      Movement.fromDoc,
    );
  }

  Stream<List<Movement>> watchByPresupuesto(
    String householdId,
    String presupuestoId, {
    int limit = 100,
  }) {
    return mapSnapshots(
      _collection(householdId)
          .where('presupuestoId', isEqualTo: presupuestoId)
          .orderBy('fecha', descending: true)
          .limit(limit),
      Movement.fromDoc,
    );
  }

  Stream<List<Movement>> watchByCategoria(
    String householdId,
    String categoria, {
    int limit = 100,
  }) {
    return mapSnapshots(
      _collection(householdId)
          .where('categoria', isEqualTo: categoria)
          .orderBy('fecha', descending: true)
          .limit(limit),
      Movement.fromDoc,
    );
  }

  Stream<List<Movement>> watchByUsuario(
    String householdId,
    String uid, {
    int limit = 100,
  }) {
    return mapSnapshots(
      _collection(householdId)
          .where('usuarioUids', arrayContains: uid)
          .orderBy('fecha', descending: true)
          .limit(limit),
      Movement.fromDoc,
    );
  }

  Stream<List<Movement>> watchInstallments(
    String householdId,
    String grupoCuotasId,
  ) {
    return mapSnapshots(
      _collection(
        householdId,
      ).where('grupoCuotasId', isEqualTo: grupoCuotasId).orderBy('cuotaActual'),
      Movement.fromDoc,
    );
  }

  Future<Movement?> getById(String householdId, String movementId) async {
    final snapshot = await _collection(householdId).doc(movementId).get();
    if (!snapshot.exists) return null;
    return Movement.fromDoc(snapshot);
  }

  /// Si [draft.id] viene vacío, genera un UUID v4. Para Gmail pasá `gmail_{msgId}`.
  Future<Movement> create(String householdId, Movement draft) async {
    final id = draft.id.trim().isEmpty ? newUuidV4() : draft.id.trim();
    final movement = draft.withId(id);
    await _collection(
      householdId,
    ).doc(id).set(movement.toFirestore(isCreate: true));

    if (movement.tipo == MovementType.pagoTarjeta &&
        movement.cuentaDestinoId != null &&
        movement.fechaCierre != null) {
      try {
        await CardPaymentService(firestore: _paths.firestore).syncTaxChild(
          householdId,
          movement.id,
          cardAccountId: movement.cuentaDestinoId!,
          closeKey: movement.fechaCierre!,
          pagoMonto: movement.monto,
          pagoFecha: movement.fecha,
          pagoUsuarioUid: movement.usuarioUids.isNotEmpty
              ? movement.usuarioUids.first
              : '',
        );
      } catch (e) {
        if (kDebugMode) {
          debugPrint('Error syncTaxChild in create: $e');
        }
      }
    } else if (movement.tipo == MovementType.gasto &&
        !movement.esImpuestoTarjeta) {
      try {
        await CardPaymentService(
          firestore: _paths.firestore,
        ).syncCardPaymentForExpense(
          householdId,
          movement.cuentaId,
          movement.fecha,
        );
      } catch (e) {
        if (kDebugMode) {
          debugPrint('Error syncCardPaymentForExpense in create: $e');
        }
      }
    }

    await _learnConceptIfNeeded(householdId, movement);

    return movement;
  }

  Future<void> update(String householdId, Movement movement) async {
    // Leer el movimiento original para detectar cambios
    final originalMovement = await getById(householdId, movement.id);

    final firestoreData = movement.toFirestore(isCreate: false);

    if (movement.grupoCuotasId != null && movement.grupoCuotasId!.isNotEmpty) {
      try {
        final groupSnapshot = await _collection(
          householdId,
        ).where('grupoCuotasId', isEqualTo: movement.grupoCuotasId).get();

        final batch = _paths.firestore.batch();
        for (final doc in groupSnapshot.docs) {
          if (doc.id == movement.id) {
            batch.update(doc.reference, firestoreData);
          } else {
            batch.update(doc.reference, {
              'cuentaId': firestoreData['cuentaId'],
              'presupuestoId': firestoreData['presupuestoId'],
              'concepto': firestoreData['concepto'],
              'detalles': firestoreData['detalles'],
              'categoria': firestoreData['categoria'],
              'subcategoria': firestoreData['subcategoria'],
              'usuarioUids': firestoreData['usuarioUids'],
              'updatedAt': firestoreData['updatedAt'],
            });
          }
        }
        await batch.commit();
      } catch (e) {
        if (kDebugMode) {
          debugPrint('Error propagating installment updates: $e');
        }
        await _collection(householdId).doc(movement.id).update(firestoreData);
      }
    } else {
      await _collection(householdId).doc(movement.id).update(firestoreData);
    }

    if (movement.tipo == MovementType.pagoTarjeta &&
        movement.cuentaDestinoId != null &&
        movement.fechaCierre != null) {
      try {
        // Verificar si cambió cuentaDestinoId
        final oldCardAccountId = originalMovement?.cuentaDestinoId;
        final newCardAccountId = movement.cuentaDestinoId;

        if (oldCardAccountId != null && oldCardAccountId != newCardAccountId) {
          // Recalcular tarjeta ANTIGUA (siguiente pago después del ciclo antiguo)
          await CardPaymentService(
            firestore: _paths.firestore,
          ).recalculateNextCardPaymentCascading(
            householdId,
            oldCardAccountId,
            originalMovement!.fechaCierre!,
          );
        }

        // Recalcular tarjeta NUEVA
        await CardPaymentService(firestore: _paths.firestore).syncTaxChild(
          householdId,
          movement.id,
          cardAccountId: movement.cuentaDestinoId!,
          closeKey: movement.fechaCierre!,
          pagoMonto: movement.monto,
          pagoFecha: movement.fecha,
          pagoUsuarioUid: movement.usuarioUids.isNotEmpty
              ? movement.usuarioUids.first
              : '',
        );
      } catch (e) {
        if (kDebugMode) {
          debugPrint('Error syncTaxChild in update: $e');
        }
      }
    } else if (movement.tipo == MovementType.gasto &&
        !movement.esImpuestoTarjeta) {
      try {
        // Verificar si cambió cuentaId
        final oldCuentaId = originalMovement?.cuentaId;
        final newCuentaId = movement.cuentaId;

        if (oldCuentaId != null && oldCuentaId != newCuentaId) {
          // Recalcular Pago Tarjeta para cuenta ANTIGUA
          await CardPaymentService(
            firestore: _paths.firestore,
          ).syncCardPaymentForExpense(householdId, oldCuentaId, movement.fecha);
        }

        // Recalcular Pago Tarjeta para cuenta NUEVA
        await CardPaymentService(
          firestore: _paths.firestore,
        ).syncCardPaymentForExpense(
          householdId,
          movement.cuentaId,
          movement.fecha,
        );
      } catch (e) {
        if (kDebugMode) {
          debugPrint('Error syncCardPaymentForExpense in update: $e');
        }
      }
    }

    await _learnConceptIfNeeded(householdId, movement);
  }

  Future<void> delete(String householdId, String movementId) async {
    final mov = await getById(householdId, movementId);
    List<Movement> movementsToDelete = [];
    if (mov != null) {
      if (mov.grupoCuotasId != null && mov.grupoCuotasId!.isNotEmpty) {
        try {
          final groupSnapshot = await _collection(
            householdId,
          ).where('grupoCuotasId', isEqualTo: mov.grupoCuotasId).get();
          movementsToDelete = groupSnapshot.docs.map(Movement.fromDoc).toList();
        } catch (e) {
          if (kDebugMode) {
            debugPrint('Error fetching installment group for deletion: $e');
          }
          movementsToDelete = [mov];
        }
      } else {
        movementsToDelete = [mov];
      }
    } else {
      movementsToDelete = [];
    }

    final batch = _paths.firestore.batch();
    for (final m in movementsToDelete) {
      if (m.impuestoHijoId != null && m.impuestoHijoId!.isNotEmpty) {
        batch.delete(_collection(householdId).doc(m.impuestoHijoId));
      }
      batch.delete(_collection(householdId).doc(m.id));
    }

    if (movementsToDelete.isEmpty) {
      batch.delete(_collection(householdId).doc(movementId));
    }

    await batch.commit();

    for (final m in movementsToDelete) {
      if (m.tipo == MovementType.pagoTarjeta &&
          m.cuentaDestinoId != null &&
          m.fechaCierre != null) {
        try {
          await CardPaymentService(
            firestore: _paths.firestore,
          ).recalculateNextCardPaymentCascading(
            householdId,
            m.cuentaDestinoId!,
            m.fechaCierre!,
          );
        } catch (e) {
          if (kDebugMode) {
            debugPrint(
              'Error recalculateNextCardPaymentCascading in delete: $e',
            );
          }
        }
      } else if (m.tipo == MovementType.gasto && !m.esImpuestoTarjeta) {
        try {
          await CardPaymentService(
            firestore: _paths.firestore,
          ).syncCardPaymentForExpense(
            householdId,
            m.cuentaId,
            m.fecha,
            deletedAmount: m.monto,
          );
        } catch (e) {
          if (kDebugMode) {
            debugPrint('Error syncCardPaymentForExpense in delete: $e');
          }
        }
      }
    }
  }

  Future<void> splitIntoInstallments(
    String householdId,
    Movement original,
    int totalInstallments,
    double totalAmount,
    String firstDateIso,
  ) async {
    if (totalInstallments < 2 || totalInstallments > 60) {
      throw DomainException('Las cuotas deben ser entre 2 y 60.');
    }
    if (totalAmount <= 0) {
      throw DomainException('El monto total debe ser mayor a cero.');
    }

    final grupoCuotasId = newUuidV4();
    final baseAmount = double.parse(
      (totalAmount / totalInstallments).toStringAsFixed(2),
    );
    final lastAmount = double.parse(
      (totalAmount - (baseAmount * (totalInstallments - 1))).toStringAsFixed(2),
    );

    final batch = _paths.firestore.batch();

    // 1. Update original movement as installment 1
    final updatedOriginal = Movement(
      id: original.id,
      fecha: firstDateIso,
      tipo: original.tipo,
      cuentaId: original.cuentaId,
      cuentaDestinoId: original.cuentaDestinoId,
      presupuestoId: original.presupuestoId,
      concepto: original.concepto,
      detalles: original.detalles,
      monto: baseAmount,
      categoria: original.categoria,
      subcategoria: original.subcategoria,
      usuarioUids: original.usuarioUids,
      cuota: '1/$totalInstallments',
      cuotaActual: 1,
      cuotaTotal: totalInstallments,
      grupoCuotasId: grupoCuotasId,
      fechaCierre: original.fechaCierre,
      pagoTarjetaPadreId: original.pagoTarjetaPadreId,
      impuestoHijoId: original.impuestoHijoId,
      esImpuestoTarjeta: original.esImpuestoTarjeta,
      source: original.source,
      createdByUid: original.createdByUid,
    );

    batch.set(
      _collection(householdId).doc(original.id),
      updatedOriginal.toFirestore(isCreate: false),
    );

    // 2. Create installments 2 to N
    for (var i = 2; i <= totalInstallments; i++) {
      final newId = newUuidV4();
      final date = addMonthsIso(firstDateIso, i - 1);
      final amount = (i == totalInstallments) ? lastAmount : baseAmount;

      final inst = Movement(
        id: newId,
        fecha: date,
        tipo: original.tipo,
        cuentaId: original.cuentaId,
        cuentaDestinoId: original.cuentaDestinoId,
        presupuestoId: null, // solo la cuota 1 lleva presupuesto
        concepto: original.concepto,
        detalles: original.detalles,
        monto: amount,
        categoria: original.categoria,
        subcategoria: original.subcategoria,
        usuarioUids: original.usuarioUids,
        cuota: '$i/$totalInstallments',
        cuotaActual: i,
        cuotaTotal: totalInstallments,
        grupoCuotasId: grupoCuotasId,
        fechaCierre: null,
        pagoTarjetaPadreId: null,
        impuestoHijoId: null,
        esImpuestoTarjeta: false,
        source: original.source,
        createdByUid: original.createdByUid,
      );

      batch.set(
        _collection(householdId).doc(newId),
        inst.toFirestore(isCreate: true),
      );
    }

    await batch.commit();

    if (original.tipo == MovementType.gasto && !original.esImpuestoTarjeta) {
      try {
        await CardPaymentService(
          firestore: _paths.firestore,
        ).syncCardPaymentForExpense(
          householdId,
          original.cuentaId,
          original.fecha,
        );
      } catch (e) {
        if (kDebugMode) {
          debugPrint(
            'Error syncCardPaymentForExpense in splitIntoInstallments: $e',
          );
        }
      }
    }
  }

  Future<void> _learnConceptIfNeeded(
    String householdId,
    Movement movement,
  ) async {
    if (movement.tipo != MovementType.gasto) return;
    final cat = movement.categoria;
    final concepto = movement.concepto;
    if (cat == null ||
        cat.trim().isEmpty ||
        cat == 'Ninguna' ||
        concepto.trim().isEmpty) {
      return;
    }

    final cleanKey = concepto
        .replaceAll(
          RegExp(r'\s*-\s*Nro\. tarjeta.*$', caseSensitive: false),
          '',
        )
        .replaceAll(RegExp(r'^Compra en\s+', caseSensitive: false), '')
        .trim()
        .toUpperCase();

    if (cleanKey.length < 3 || cleanKey.length > 80) return;

    try {
      final conceptRepo = ConceptRuleRepository(firestore: _paths.firestore);
      final rulesSnapshot = await _paths.conceptRules(householdId).get();
      final rules = rulesSnapshot.docs.map(ConceptRule.fromDoc).toList();

      final existingMatch = ConceptRule.match(rules, cleanKey);
      final newCat = cat.trim();
      final newSub = movement.subcategoria?.trim();

      if (existingMatch != null) {
        if (existingMatch.categoria != newCat ||
            existingMatch.subcategoria != newSub) {
          await conceptRepo.update(
            householdId,
            ConceptRule(
              id: existingMatch.id,
              clave: existingMatch.clave,
              categoria: newCat,
              subcategoria: newSub,
            ),
          );
        }
        return;
      }

      await conceptRepo.create(
        householdId,
        ConceptRule(
          id: '',
          clave: cleanKey,
          categoria: newCat,
          subcategoria: newSub,
        ),
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error learning concept rule: $e');
      }
    }
  }
}
