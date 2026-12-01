# Modelo de Datos Firestore — Finanzas Pareja (Multi-Hogar)

Diseño de la Fase 1 de migración desde Google Sheets (`AppScripts/Finanzas/Código.js`) a Cloud Firestore, preparado para uso multi-usuario / Play Store mediante aislamiento por hogar (`households/{householdId}`).

---

## 1. Mapeo general Sheets → Firestore

| Hoja en Google Sheets | Ruta en Firestore | Alcance |
|---|---|---|
| `Users` | `users/{uid}` + `households/{householdId}.members` | Global + por hogar |
| *(nuevo)* | `households/{householdId}` | Multi-hogar (1 o más miembros) |
| *(nuevo)* | `invites/{inviteId}` | Invitaciones por correo |
| `Accounts` | `households/{householdId}/accounts/{accountId}` | Por hogar |
| `Presupuestos` | `households/{householdId}/budgets/{budgetId}` | Por hogar |
| `Movimientos` | `households/{householdId}/movements/{movementId}` | Por hogar |
| `MapeoConcepto` | `households/{householdId}/concept_rules/{ruleId}` | Por hogar |
| `MailRules` | `households/{householdId}/mail_rules/{ruleId}` | Por hogar |
| `Config` | `households/{householdId}/config/general` | Por hogar (1 documento) |

---

## 2. Esquema detallado por colección

### 2.1 `users/{uid}`
Perfil global del usuario autenticado (Firebase Auth / Google Sign-In). El ID del documento es `request.auth.uid`.

```json
{
  "uid": "firebase-auth-uid",
  "email": "usuario@gmail.com",
  "nombre": "Jeise",
  "avatar": "https://lh3.googleusercontent.com/...",
  "color": "#2563EB",
  "defaultHouseholdId": "hh_abc123",
  "createdAt": "Timestamp",
  "updatedAt": "Timestamp"
}
```

### 2.2 `households/{householdId}`
Espacio financiero compartido (puede ser individual o compartido por una pareja/familia).

```json
{
  "nombre": "Finanzas Pareja",
  "ownerUid": "uid_1",
  "memberUids": ["uid_1", "uid_2"],
  "members": {
    "uid_1": {
      "nombre": "Jeise",
      "email": "jeise@gmail.com",
      "avatar": "https://...",
      "color": "#2563EB",
      "role": "owner",
      "joinedAt": "Timestamp"
    },
    "uid_2": {
      "nombre": "Pareja",
      "email": "pareja@gmail.com",
      "avatar": "https://...",
      "color": "#EC4899",
      "role": "member",
      "joinedAt": "Timestamp"
    }
  },
  "monedaDefault": "UYU",
  "createdAt": "Timestamp",
  "updatedAt": "Timestamp"
}
```

- `memberUids` permite validar pertenencia en `firestore.rules` con una sola lectura y consultar los hogares del usuario con `where('memberUids', arrayContains: uid)`.
- `members` denormaliza `nombre`, `avatar` y `color` para renderizar filtros, chips y repartos sin lecturas extra.

### 2.3 `invites/{inviteId}`
Invitaciones para sumar a otra persona a un hogar.

```json
{
  "householdId": "hh_abc123",
  "householdNombre": "Finanzas Pareja",
  "invitedEmail": "pareja@gmail.com",
  "createdByUid": "uid_1",
  "status": "pending",
  "createdAt": "Timestamp",
  "expiresAt": "Timestamp"
}
```
Estados: `'pending' | 'accepted' | 'declined'`.

### 2.4 `households/{householdId}/accounts/{accountId}`
Equivalente a `Accounts`.

```json
{
  "nombre": "OCA",
  "tipo": "Pasivo",
  "banco": "OCA",
  "titularUids": ["uid_1"],
  "cardNro": "1234",
  "diaCierre": 15,
  "activa": true,
  "createdAt": "Timestamp",
  "updatedAt": "Timestamp"
}
```
- `tipo`: `'Activo' | 'Pasivo'`.
- `titularUids`: reemplaza `Titular` separado por comas.
- `cardNro`: `""` o exactamente 4 dígitos (`^\d{4}$`), usado por `mail_rules` para matchear `{cardnro}`.
- `diaCierre`: entero `1..31` solo cuando `tipo == 'Pasivo'`, si no `null`.
- `activa`: permite archivar cuentas sin romper el historial de movimientos.

### 2.5 `households/{householdId}/budgets/{budgetId}`
Equivalente a `Presupuestos`.

```json
{
  "nombre": "Noviembre 2026",
  "monto": 60000,
  "detalles": "Presupuesto mensual del hogar",
  "activo": true,
  "createdAt": "Timestamp",
  "updatedAt": "Timestamp"
}
```
- Solo puede haber **un presupuesto activo** por hogar a la vez (al activar uno se desactivan los demás en un `WriteBatch`).

### 2.6 `households/{householdId}/movements/{movementId}`
Equivalente a `Movimientos`.
- **Document ID**: UUID v4 para movimientos manuales/hijos, o `gmail_{msgId}` para importados desde Gmail (deduplicación idempotente).

```json
{
  "fecha": "2026-11-30",
  "tipo": "Gasto",
  "cuentaId": "acc_oca",
  "cuentaDestinoId": null,
  "presupuestoId": "bud_nov2026",
  "concepto": "Supermercado Tienda Inglesa",
  "detalles": "",
  "monto": 2450.50,
  "categoria": "Alimentación",
  "subcategoria": "Supermercado",
  "usuarioUids": ["uid_1", "uid_2"],
  "cuota": "1/1",
  "cuotaActual": 1,
  "cuotaTotal": 1,
  "grupoCuotasId": null,
  "fechaCierre": null,
  "pagoTarjetaPadreId": null,
  "impuestoHijoId": null,
  "esImpuestoTarjeta": false,
  "source": "manual",
  "createdByUid": "uid_1",
  "createdAt": "Timestamp",
  "updatedAt": "Timestamp"
}
```

#### Decisiones clave en `movements` respecto a `Código.js`:
1. **`fecha` y `fechaCierre` como `'YYYY-MM-DD'`**: igual que `dateKey_()` en `Código.js`, evita corrimientos por zona horaria (UTC-3) y ordena cronológicamente de forma lexicográfica.
2. **Referencias por ID (`cuentaId`, `cuentaDestinoId`, `presupuestoId`, `usuarioUids`)**: permite renombrar cuentas, presupuestos o usuarios sin migrar movimientos históricos.
3. **Separación de `Vinculados`**:
   - En Sheets, `Vinculados` se usaba tanto para cuotas fraccionadas como para el gasto hijo de impuestos de `Pago Tarjeta`.
   - En Firestore se separan en `grupoCuotasId` (para cuotas `1/N..N/N`), `pagoTarjetaPadreId` / `impuestoHijoId` y el booleano explícito `esImpuestoTarjeta`.
4. **Reglas de negocio preservadas**:
   - `Transferencia`: `cuentaId` (Activo) → `cuentaDestinoId` (Activo), sin presupuesto ni categoría.
   - `Pago Tarjeta`: `cuentaId` (Activo) → `cuentaDestinoId` (Pasivo), calcula `fechaCierre` sugerida desde `diaCierre` (corriendo fin de semana al lunes), suma consumos del ciclo `(prevClose, fechaCierre]` y crea/actualiza/elimina el movimiento hijo `esImpuestoTarjeta: true` (`Impuestos` / `Bancarios`) por `max(0, monto - consumosCiclo)` usando un `WriteBatch`.
   - `splitMovementIntoInstallments`: divide un `Gasto` en `2..60` cuotas en un `WriteBatch` compartiendo `grupoCuotasId`.

### 2.7 `households/{householdId}/concept_rules/{ruleId}`
Equivalente a `MapeoConcepto`.

```json
{
  "clave": "TIENDA INGLESA",
  "categoria": "Alimentación",
  "subcategoria": "Supermercado",
  "presupuestoId": null,
  "createdAt": "Timestamp",
  "updatedAt": "Timestamp"
}
```
- `clave` en mayúsculas (3–80 chars). En cliente/backend se ordenan por longitud descendente para priorizar coincidencias más específicas.

### 2.8 `households/{householdId}/mail_rules/{ruleId}`
Equivalente a `MailRules`.

```json
{
  "nombre": "OCA - Aviso de compra",
  "ownerUid": "uid_1",
  "fromGmail": "oca.com.uy",
  "subjectGmail": "Aviso de compra",
  "regexGmail": "La compra con OCA Nro. {cardnro} por {monto} pesos en {comercio} - fue autorizada",
  "tagGmail": "CompraRegistrada",
  "tipoMov": "Gasto",
  "cuentaId": null,
  "activo": true,
  "excludeFrom": [],
  "excludeSubject": [],
  "excludeBody": [],
  "createdAt": "Timestamp",
  "updatedAt": "Timestamp"
}
```
- `excludeFrom`, `excludeSubject`, `excludeBody` pasan de strings CSV a arrays de strings.
- `ownerUid` identifica qué miembro sincroniza esa regla con su casilla de Gmail.

### 2.9 `households/{householdId}/config/general`
Equivalente a `Config` (un único documento por hogar).

```json
{
  "categorias": ["Alimentación", "Transporte", "Hogar", "Impuestos"],
  "subcategorias": ["Supermercado", "Combustible", "Bancarios"],
  "tiposMovimiento": ["Gasto", "Ingreso", "Transferencia", "Pago Tarjeta"],
  "updatedAt": "Timestamp"
}
```
- Se actualiza atómicamente con `FieldValue.arrayUnion` / `FieldValue.arrayRemove`.

---

## 3. Despliegue de reglas e índices

Desde la raíz del proyecto (`finanzas-pareja`):

```bash
firebase deploy --only firestore:rules,firestore:indexes
```
