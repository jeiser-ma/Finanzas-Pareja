# Gap Analysis & Roadmap — finanzas-pareja Flutter
> Generado: 2026-12-03 | Basado en análisis de Apps Script vs. Flutter app

---

## 1. Contexto del Proyecto

**Proyecto**: `finanzas-pareja` — Flutter + Firebase app de finanzas personales para parejas/hogares.

**Repositorio**: `c:/Users/jeise/OneDrive/Documents/DEV/finanzas-pareja`

**Apps Script de referencia** (versión original en Google Sheets):
- `C:/Users/jeise/OneDrive/Documents/DEV/AppScripts/Finanzas/Código.js` (~3.221 líneas)
- `C:/Users/jeise/OneDrive/Documents/DEV/AppScripts/Finanzas/JavaScript.html` (~2.611 líneas)
- `C:/Users/jeise/OneDrive/Documents/DEV/AppScripts/Finanzas/Index.html` (~661 líneas)

**Esquema de datos Firestore**: ver `docs/firestore-schema.md`

---

## 2. Estado Actual de la Flutter App

### ✅ YA IMPLEMENTADO

| Área | Archivos clave |
|---|---|
| Auth Google + Firebase | `app/lib/services/auth_service.dart`, `app/lib/session/` |
| Multi-hogar / Households | `app/lib/models/household.dart`, `app/lib/repositories/household_repository.dart` |
| Modelo Movement completo | `app/lib/models/movement.dart` |
| Modelo Account | `app/lib/models/account.dart` |
| Modelo Budget | `app/lib/models/budget.dart` |
| Modelo ConceptRule | `app/lib/models/concept_rule.dart` |
| Modelo MailRule | `app/lib/models/mail_rule.dart` |
| Modelo HouseholdConfig | `app/lib/models/household_config.dart` |
| Repositorios CRUD todos | `app/lib/repositories/` |
| Formulario movimiento | `app/lib/ui/movements/movement_form_screen.dart` |
| Config: Cuentas, Presupuestos, Cats/Subcats | `app/lib/ui/config/config_screen.dart` y tabs |
| Login screen | `app/lib/ui/login_screen.dart` |
| Home screen (estructura) | `app/lib/ui/home_screen.dart` |
| Theme + widgets base | `app/lib/theme/`, `app/lib/widgets/` |

### ❌ AÚN NO IMPLEMENTADO

| Feature | Prioridad |
|---|---|
| Dashboard con datos reales | 🔴 CRÍTICO |
| Filtros de movimientos completos | 🔴 CRÍTICO |
| Lógica impuesto Pago Tarjeta (auto) | 🔴 CRÍTICO |
| Sugerencia fechaCierre + preview ciclo | 🔴 CRÍTICO |
| Fraccionar en cuotas | 🟠 ALTO |
| Modal consumos del ciclo Pago Tarjeta | 🟠 ALTO |
| Clonar movimiento (repo ya existe, falta UI) | 🟠 ALTO |
| Eliminar grupo de cuotas vinculadas | 🟠 ALTO |
| Ecuación de control patrimonial (cuadre) | 🟠 ALTO |
| UI MailRules (modelo/repo OK, falta UI completa) | 🟠 ALTO |
| UI Mapeos de concepto (solo lectura) | 🟡 MEDIO |
| Auto-aprendizaje de concepto al guardar | 🟡 MEDIO |
| Edición masiva cuotas vinculadas | 🟡 MEDIO |
| OCR scanner facturas | 🟡 MEDIO |
| Saldo ciclo abierto Pasivo en Dashboard | 🟡 MEDIO |
| Sistema de Invites (UI + lógica) | 🟢 NUEVO |
| Gemini para parsear correos bancarios | 🟢 NUEVO |
| Push notifications Firebase | 🟢 NUEVO |

---

## 3. Roadmap por Fases

```
Fase 1 → Core funcional (Dashboard + Filtros + Pago Tarjeta)
Fase 2 → Gestión avanzada (Cuotas + Ciclo modal + Cuadre)
Fase 3 → Config avanzada (MailRules UI + Mapeos + Auto-aprendizaje)
Fase 4 → Invites (UI + lógica unirse a hogar)
Fase 5 → Gemini + IA (parseo de correos + push notifications)
Fase 6 → UX premium (OCR + Saldo ciclo Pasivo)
```

---

## 4. FASE 1 — Core Funcional

### 1A · Dashboard Real

**Objetivo**: Reemplazar `_DashboardPlaceholder` en `app/lib/ui/home_screen.dart` (línea 92) con datos reales calculados desde Firestore.

**Referencia Apps Script**: función `getDashboardData()` en `Código.js` línea 2011. Contiene toda la lógica de cálculo.

**Archivo a reemplazar**: `app/lib/ui/home_screen.dart` — clase `_DashboardPlaceholder` (líneas 92–306)

**Crear nuevo archivo**: `app/lib/services/dashboard_service.dart`

**Lógica de cálculo a portar** (desde `Código.js` líneas 2041–2308):

```
Para cada movimiento:
  Ingreso  → totalIncome +=, accountBalances[cuenta] +=, si esMes → monthIncome
  Gasto    → totalExpense +=, accountBalances[cuenta] -=, si esMes → monthExpense + categoryExpenses
  Pago Tarjeta/Transferencia → accountBalances[cuenta] -=, accountBalances[cuentaDestino] +=

Para cuentas Pasivo:
  mostrar solo deuda del ciclo abierto (computePasivoOpenCycleBalance)
  = sum de Gastos en esa cuenta desde el último Pago Tarjeta hasta hoy

Patrimonio neto = sum(accountBalances activos) - sum(deuda_ciclo_abierto pasivos)

Ecuación de cuadre:
  saldoLedger = sum(todos los accountBalances históricos incluyendo Pasivo)
  flujoNeto = totalIncome - totalExpense
  diferencia = saldoLedger - flujoNeto  → debe ser ~0

Balance por usuario (mes actual):
  Solo cuentas con un único titular
  Ingreso en cuenta con titular único → userBalance[titular] +=
  Gasto en cuenta con titular único → userBalance[titular] -=

Presupuesto:
  gastado = sum(movimientos Gasto con ese presupuestoId)
  ingresos = sum(movimientos Ingreso con ese presupuestoId)
  realGastado = gastado - ingresos
  restante = monto - gastado
  porcentaje = (gastado / monto) * 100
  porUsuario = sum de gastos del presupuesto por usuarioUid
```

**UI a crear** (`app/lib/ui/dashboard/`):
- `dashboard_screen.dart` — reemplaza `_DashboardPlaceholder`
- `dashboard_service.dart` en `app/lib/services/`
- `account_balance_card.dart`
- `budget_balance_card.dart`
- `expense_category_chart.dart` (donut con `fl_chart` package)

**Datos que el DashboardService debe exponer**:
```dart
class DashboardData {
  final double patrimonioNeto;       // Activos - Deuda Pasivo ciclo abierto
  final double totalIngresosHistorico;
  final double totalEgresosHistorico;
  final double ingresosMes;
  final double gastosMes;
  final double flujoNetoMes;         // ingresosMes - gastosMes
  final bool cuadreOk;               // abs(diferencia) < 0.01
  final double diferenciaCuadre;
  final Map<String, String> cuadreDetalle; // causas del descuadre
  final List<AccountBalance> saldoPorCuenta;
  final List<BudgetBalance> presupuestosDetalle;
  final List<UserBalance> saldoPorUsuario;  // solo mes actual
  final List<CategoryExpense> topGastos;    // top 4 por categoría mes
}
```

**Dependencias Flutter a agregar en `pubspec.yaml`**:
- `fl_chart` (gráfico donut top categorías)

---

### 1B · Filtros de Movimientos Completos

**Objetivo**: Expandir los filtros en `app/lib/ui/movements/movement_filters.dart` para soportar todos los filtros de la Apps Script.

**Referencia Apps Script**: función `filterMovements_()` en `Código.js` línea 1947 y `getMovFilterPayload()` en `JavaScript.html` línea 298.

**Filtros a implementar**:
```
- Búsqueda texto (concepto + detalles, case insensitive)
- Tipo movimiento (chips multi-select: Gasto, Ingreso, Transferencia, Pago Tarjeta)
- Usuario (chips multi-select por miembro del hogar)
- Fecha desde / hasta (DatePicker, default: mes actual)
- Cuenta (dropdown: todas las cuentas)
- Presupuesto (dropdown)
- Categoría (dropdown)
- Subcategoría (dropdown)
```

**Estado del filtro** (ya tiene estructura base):
- Ver `app/lib/ui/movements/movement_filters.dart`

**Totales filtrados a mostrar**: ingresos y gastos de los movimientos que matchean los filtros actuales.

**Implementación**: Query Firestore con composición de filtros. Usar `where` para fechas y otros campos indexados. Los filtros de texto hacer en cliente (no Firestore).

**Índices Firestore requeridos**: ver `firestore.indexes.json` — agregar composite index `(fecha DESC, tipo)` si no existe.

---

### 1C · Lógica Pago Tarjeta (impuesto automático)

**Objetivo**: Al guardar/editar/eliminar un Pago Tarjeta, calcular automáticamente el impuesto bancario y crear/actualizar/eliminar el movimiento hijo `esImpuestoTarjeta: true`.

**Referencia Apps Script**: función `syncCardPaymentTaxChild_()` en `Código.js` línea 869.

**Crear**: `app/lib/services/card_payment_service.dart`

**Funciones a implementar**:

```dart
class CardPaymentService {
  // Calcula fecha de cierre sugerida desde diaCierre de la cuenta Pasivo
  // Desplaza fin de semana al lunes siguiente
  String suggestFechaCierre(String paymentDateIso, int diaCierre);

  // Encuentra el cierre anterior para esta tarjeta (pago anterior en Firestore)
  Future<String?> findPreviousClose(String householdId, String cardAccountId, String currentCloseKey, {String? excludeId});

  // Suma consumos (Gastos) en la cuenta Pasivo entre prevClose y closeKey
  Future<double> sumCycleConsumptions(String householdId, String cardAccountId, String? prevCloseKey, String closeKey);

  // WriteBatch: crear/actualizar/eliminar gasto hijo esImpuestoTarjeta
  Future<void> syncTaxChild(String householdId, String pagoTarjetaId, {
    required String cardAccountId,
    required String closeKey,
    required double pagoMonto,
    required double consumosCiclo,
    required String pagoFecha,
    required String pagoUsuarioUid,
  });

  // Preview (sin guardar): devuelve ciclo estimado para mostrar en el form
  Future<CyclePreview> previewCycle(String householdId, {
    required String? cardAccountId,
    required String paymentDateIso,
    required String? closeDateIso,
    required double monto,
    String? excludeId,
  });
}

class CyclePreview {
  final String fechaCierre;
  final String? cierreAnterior;
  final String? cicloInicio;
  final double consumosCiclo;
  final double impuestoEstimado;
  final String fuenteCierreAnterior; // 'pago' | 'sugerido' | ''
}
```

**Lógica clave** (desde `Código.js` línea 687–988):
```
suggestFechaCierre(payDate, diaCierre):
  candidate = mismo mes que payDate, día = diaCierre (clampado al último día del mes)
  si candidate > payDate → ir al mes anterior
  si candidate cae sábado → +2 días (lunes)
  si candidate cae domingo → +1 día (lunes)

syncTaxChild:
  tax = max(0, pagoMonto - consumosCiclo)
  si tax > 0 y no hay hijo → crear Gasto con:
    categoria='Impuestos', subcategoria='Bancarios', concepto='Cargos bancarios'
    esImpuestoTarjeta=true, pagoTarjetaPadreId=pagoId
    monto=tax, fecha=pagoFecha, cuentaId=cardAccountId
  si tax > 0 y hay hijo → actualizar monto del hijo
  si tax = 0 y hay hijo → eliminar hijo
  después de sync, recalcular el SIGUIENTE Pago Tarjeta de esa tarjeta (cascada)
```

**Integrar en**: `app/lib/repositories/movement_repository.dart` — llamar a `CardPaymentService.syncTaxChild()` en `create()`, `update()`, `delete()` cuando `tipo == pagoTarjeta`.

---

### 1D · Preview Ciclo en Tiempo Real (Form Pago Tarjeta)

**Objetivo**: En `app/lib/ui/movements/movement_form_screen.dart`, cuando el tipo es `pagoTarjeta`, mostrar en tiempo real el ciclo estimado.

**Referencia Apps Script**: función `refreshPagoTarjetaCyclePreview()` en `JavaScript.html` línea 1326.

**Cambios en `movement_form_screen.dart`**:

1. Al seleccionar `tipo = pagoTarjeta` y cambiar `cuentaDestinoId` (tarjeta):
   - Llamar a `CardPaymentService.suggestFechaCierre()` para pre-rellenar `_fechaCierre`
   - Mostrar `_fechaCierreAnterior` (readonly) para visualizar inicio del ciclo

2. Widget `CyclePreviewWidget` a mostrar debajo del campo monto:
   ```
   Ciclo [cicloInicio] → [fechaCierre] (pago anterior / sugerido por DíaCierre)
   Consumos: $ X.XXX  ·  Impuestos estimados: $ Y.YYY
   ```

3. Debounce de 500ms al cambiar monto, fechaCierre o cuentaDestinoId → llamar a `CardPaymentService.previewCycle()`

4. Nuevo campo readonly `Cierre anterior` (visualiza inicio del ciclo).

---

## 5. FASE 2 — Gestión Avanzada

### 2A · Fraccionar en Cuotas

**Referencia Apps Script**: `splitMovementIntoInstallments()` en `Código.js` línea 3098.

**Trigger**: Botón "Fraccionar en cuotas" en `app/lib/ui/movements/movement_card.dart` — solo visible si `tipo == gasto && cuota == '1/1'`.

**Bottom sheet modal** con:
- Cantidad de cuotas (2–60, NumberInput)
- Monto total (pre-rellenado con el monto del movimiento)
- Fecha primera cuota (DatePicker, pre-rellenado con la fecha del movimiento)
- Preview: valor cuota base × (N-1), última cuota ajustada, rango fechas proyectado

**Implementación** (WriteBatch en `MovementRepository`):
```
base = floor((montoTotal / N) * 100) / 100
last = round((montoTotal - base * (N-1)) * 100) / 100
grupoCuotasId = UUID nuevo

cuota 1 (reescribir el movimiento original):
  monto = base, cuotaActual = 1, cuotaTotal = N, cuota = '1/N'
  grupoCuotasId = grupoId, fecha = fechaPrimeraCuota

cuotas 2..N (append):
  monto = base (o last para N), cuotaActual = i, cuotaTotal = N
  grupoCuotasId = grupoId, fecha = fechaPrimeraCuota + (i-1) meses
  presupuesto = null (solo la cuota 1 lleva presupuesto)
```

**Archivo a crear**: `app/lib/ui/movements/installment_modal.dart`
**Método a agregar**: `MovementRepository.splitIntoInstallments()`

---

### 2B · Modal Consumos del Ciclo

**Referencia Apps Script**: `getCardPaymentCycleDetails()` en `Código.js` línea 1029.

**Trigger**: Botón "Consumos" en `movement_card.dart` cuando `tipo == pagoTarjeta`.

**Bottom sheet** mostrando:
- Header: cuenta tarjeta, ciclo inicio → fin
- 3 cards: Pagado / Consumos / Impuestos
- Lista de Gastos de esa cuenta en el período del ciclo (fecha, concepto, categoría, cuota, monto)

**Implementar**: `CardPaymentService.getCycleDetails(householdId, pagoTarjetaId)`

---

### 2C · Clonar Movimiento

**Referencia Apps Script**: `cloneMovement()` en `Código.js` línea 2636.

**Estado actual**: el repo no tiene `clone()`. La UI en `movement_card.dart` puede tener botón de clonar.

**Reglas de clonación**:
- `detalles = "CLONE - ${original.detalles}"` (truncado a 500)
- `cuota = '1/1'`, `cuotaActual = 1`, `cuotaTotal = 1`
- `grupoCuotasId = null`, `pagoTarjetaPadreId = null`, `impuestoHijoId = null`
- `esImpuestoTarjeta = false`
- `createdByUid = currentUserUid`
- NO clonar si `esImpuestoTarjeta == true`

**Método a agregar**: `MovementRepository.clone(householdId, movementId, currentUid)`

---

### 2D · Eliminar Grupo de Cuotas

**Referencia Apps Script**: `deleteMovement()` en `Código.js` línea 2716.

**Lógica** al eliminar un movimiento con `grupoCuotasId != null`:
- Confirmar: "¿Eliminar todas las cuotas vinculadas?"
- WriteBatch: eliminar todos los movimientos que tengan el mismo `grupoCuotasId`

**Al eliminar Pago Tarjeta**:
- Eliminar el hijo `esImpuestoTarjeta` si existe (`impuestoHijoId`)
- Recalcular el SIGUIENTE Pago Tarjeta de esa tarjeta (cascada)

**Modificar**: `MovementRepository.delete()` para incluir esta lógica.

---

### 2E · Ecuación de Control Patrimonial

**Referencia Apps Script**: `renderCuadre()` en `JavaScript.html` línea 525.

**Widget colapsible** en Dashboard (dentro de la card de Patrimonio):
- Si `abs(diferenciaCuadre) < 0.01` → no mostrar nada
- Si hay diferencia → mostrar alerta amber colapsible con:
  - Patrimonio en cuentas vs. Ingresos − Gastos
  - Diferencia
  - Causas: "Hay gastos sin cuenta real ($ X)", "Hay transferencias sin cuenta destino ($ Y)", etc.

**Causas a detectar** (desde `getDashboardData` líneas 2228–2240):
```
ingresoSinCuenta: Ingresos donde cuentaId == null o vacío
gastoSinCuenta: Gastos donde cuentaId == null o vacío
trasladoSinDestino: Transferencia/PagoTarjeta sin cuentaDestinoId
trasladoSinOrigen: Transferencia/PagoTarjeta sin cuentaId
```

---

## 6. FASE 3 — Configuración Avanzada

### 3A · UI MailRules Completa

**Estado actual**: `app/lib/models/mail_rule.dart` y `app/lib/repositories/mail_rule_repository.dart` existen. La UI de config no muestra tab de MailRules.

**Referencia Apps Script**:
- Listado: `renderConfig()` en `JavaScript.html` línea 1773 (tab `mailrule`)
- Formulario: elemento `mailRuleExtraFields` en `Index.html` líneas 463–576
- Tokens disponibles: `MAIL_TOKEN_CATALOG_` en `Código.js` línea 391
- Test/Preview: `testMailRulePreview()` en `Código.js` línea 1539

**Tab "Reglas Mail"** a agregar en `app/lib/ui/config/config_screen.dart`.

**Nueva pantalla/modal**: `app/lib/ui/config/mail_rule_form.dart` con:
```
- Toggle Activa/Inactiva
- RemitentGmail (From)
- AsuntoGmail (Subject)
- TipoMovimiento (dropdown)
- CuentaFija (dropdown, opcional — "Auto por CardNro/Banco")
- EtiquetaGmail (default: "CompraRegistrada")
- Sección exclusiones (From / Subject / Body) — chips removibles
- Plantilla/Patrón: textarea + token chips insertables:
  {cardnro} {monto} {comercio} {concepto} {cuotas} {moneda} {banco} {fecha} {ignorar}
- Test: pegar texto de correo de ejemplo → mostrar resultado del match
```

**Tokens (MAIL_TOKEN_CATALOG_)** con sus regex internos:
```
{cardnro}  → (\d+)             — terminación tarjeta
{monto}    → ([\d.,]+)         — importe
{comercio} → (.+?)             — nombre comercio
{concepto} → (.+?)             — alias de comercio
{cuotas}   → (\d+(?:\/\d+)?)  — ej. 3 o 1/6
{moneda}   → (UYU|USD|\$U|U\$S|\$) — código moneda
{banco}    → (.+?)             — banco/emisor
{fecha}    → (\d{1,2}[\/\-]\d{1,2}[\/\-]\d{2,4}) — fecha explícita
{ignorar}  → (?:.*?)           — descarta texto variable
```

---

### 3B · UI Mapeos de Concepto (Solo Lectura)

**Estado actual**: `app/lib/models/concept_rule.dart` y repo existen, no hay UI.

**Tab "Mapeos"** en config (readonly):
```
Clave: "TIENDA INGLESA"  →  Alimentación / Supermercado
```
Ordenado alfabéticamente por clave. Info: "Se aprende automáticamente al guardar gastos con categoría."

---

### 3C · Auto-Aprendizaje de Concepto

**Referencia Apps Script**: `learnConceptRule_()` en `Código.js` línea 358.

**Trigger**: Al guardar/actualizar un Gasto con `categoria != null && concepto.trim().isNotEmpty`

**Lógica**:
```
cleanKey = concepto
  .replaceAll(RegExp(r'\s*-\s*Nro\. tarjeta.*$', caseSensitive: false), '')
  .replaceAll(RegExp(r'^Compra en\s+', caseSensitive: false), '')
  .trim().toUpperCase()

si cleanKey.length < 3 || > 80 → ignorar
buscar si ya existe ConceptRule con clave que sea substring de cleanKey → si sí, ignorar
si no existe → crear ConceptRule { clave: cleanKey, categoria, subcategoria }
```

**Implementar en**: `MovementRepository.create()` y `update()` como efecto secundario opcional.

---

### 3D · Edición Masiva de Cuotas Vinculadas

**Referencia Apps Script**: `updateMovement()` líneas 2569–2601 en `Código.js`.

**Cuando se edita una cuota** (movimiento con `grupoCuotasId != null`):
- Propagar a todas las cuotas del grupo los campos: `cuentaId`, `presupuestoId`, `concepto`, `detalles`, `categoria`, `subcategoria`, `usuarioUids`
- NO propagar: `monto`, `fecha`, `cuota`, `cuotaActual`, `cuotaTotal`
- Implementar con WriteBatch en `MovementRepository.update()`

---

## 7. FASE 4 — Sistema de Invites

**Esquema Firestore** ya diseñado en `docs/firestore-schema.md` sección 2.3:
```json
invites/{inviteId}: {
  householdId, householdNombre, invitedEmail,
  createdByUid, status: 'pending'|'accepted'|'declined',
  createdAt, expiresAt
}
```

**Crear**: `app/lib/repositories/invite_repository.dart`

**Flujo**:
1. Owner envía invite → pantalla en Config → `InviteRepository.create(householdId, invitedEmail)`
2. Al login del invitado → buscar `invites` donde `invitedEmail == user.email && status == 'pending'`
3. Si hay invite pendiente → prompt "Te invitaron a unirte a [hogar]"
4. Aceptar → WriteBatch:
   - `invites/{id}.status = 'accepted'`
   - `households/{hid}.memberUids = FieldValue.arrayUnion([uid])`
   - `households/{hid}.members.{uid} = { nombre, email, avatar, color, role: 'member', joinedAt }`
   - `users/{uid}.defaultHouseholdId = hid` (si no tiene uno)

**UI a crear**:
- `app/lib/ui/config/invite_tab.dart` — enviar invitaciones, ver pendientes
- `app/lib/ui/household_invite_screen.dart` — pantalla para aceptar/rechazar

---

## 8. FASE 5 — Gemini + IA para Leer Mails

### 5A · Gmail OAuth en Flutter

**Google Sign-In** ya configurado en `app/lib/core/google_auth_config.dart`.

Ampliar scopes:
```dart
// Agregar a GoogleAuthConfig:
static const gmailScopes = [
  'https://www.googleapis.com/auth/gmail.readonly',
  'https://www.googleapis.com/auth/gmail.labels',
];
```

**Dependencias a agregar**:
- `googleapis` package para Gmail API
- `google_sign_in` ya existe

### 5B · Parseo con Gemini API

**Ventaja sobre regex de Apps Script**: Gemini maneja variaciones de formato, HTML, multilínea, sin plantilla exacta.

**Prompt a Gemini** (por cada correo):
```
Eres un asistente de finanzas. Analiza este correo bancario y extrae en JSON:
{ "monto": number, "comercio": string, "cardnro": string, "cuotas": string, "moneda": string, "fecha": string }
Si no puedes extraer el monto, devuelve null.
Correo: [plainBody del mensaje]
```

**Crear**: `app/lib/services/gmail_sync_service.dart` y `app/lib/services/gemini_service.dart`

**Dependencias**:
- `google_generative_ai` package (Gemini Flutter SDK)

### 5C · UI Sync Gmail

**Pantalla**: "Gmail pendientes" — correos que matchean alguna MailRule activa pero no fueron procesados.

```
Lista de correos con:
  - Asunto, remitente, fecha
  - Preview del movimiento extraído por Gemini: monto, comercio, cuenta
  - Botón "Registrar" (crea movimiento) o "Descartar"
  - Botón "Registrar todo"
```

### 5D · Push Notifications

**Firebase Cloud Messaging** (FCM):
- Cuando Gmail sync crea nuevos movimientos → notificar a todos los miembros del hogar
- Topic: `household_{householdId}`
- Crear Cloud Function o usar `firebase_messaging` en cliente

---

## 6. FASE 6 — UX Premium

### 6A · OCR Scanner de Facturas

**Referencia Apps Script**: `scanReceiptImage()` en `JavaScript.html` línea 1510 (usa Tesseract.js).

**Equivalente Flutter**:
- `image_picker` → tomar foto o galería
- `google_ml_kit_text_recognition` → OCR del texto
- Buscar patrón `TOTAL|A PAGAR|IMPORTE` seguido de número → pre-rellenar monto

**Agregar en** `movement_form_screen.dart`: icono de cámara junto al campo monto.

### 6B · Saldo Ciclo Abierto Pasivo en Dashboard

**Referencia Apps Script**: `computePasivoOpenCycleBalance_()` en `Código.js` línea 787.

**Para cuentas Pasivo (tarjetas de crédito)**:
```
En lugar de mostrar el saldo ledger histórico, mostrar solo la deuda del ciclo abierto:
  = sum(Gastos en la cuenta desde el último Pago Tarjeta hasta hoy)
  excluyendo movimientos esImpuestoTarjeta
Mostrar también "Ciclo desde [fecha]"
```

---

## 9. Prompts Listos para Iniciar Cada Fase

### Prompt Fase 1A — Dashboard Real

```
Leé los archivos:
- docs/gap-analysis.md (sección 4, subsección 1A)
- docs/firestore-schema.md
- app/lib/ui/home_screen.dart
- app/lib/session/session_scope.dart
- app/lib/models/ (todos los modelos)
- app/lib/repositories/ (todos los repos)

Implementá la Fase 1A del roadmap: Dashboard Real.

Reemplazá _DashboardPlaceholder en app/lib/ui/home_screen.dart con un dashboard funcional.
Creá app/lib/services/dashboard_service.dart con la lógica de cálculo.
Creá app/lib/ui/dashboard/ con los widgets necesarios.

La lógica de referencia está en getDashboardData() en:
C:/Users/jeise/OneDrive/Documents/DEV/AppScripts/Finanzas/Código.js línea 2011

Usá streams de Firestore para reactivity. Considerá que:
- accounts, budgets y config se leen del hogar seleccionado (session.selected)
- movements se lee con query por householdId
- Para cuentas Pasivo mostrar solo deuda del ciclo abierto (sum de gastos desde último PagoTarjeta)
```

### Prompt Fase 1B — Filtros de Movimientos

```
Leé los archivos:
- docs/gap-analysis.md (sección 4, subsección 1B)
- app/lib/ui/movements/movement_filters.dart
- app/lib/ui/movements/movements_screen.dart
- app/lib/repositories/movement_repository.dart

Implementá la Fase 1B: Filtros de movimientos completos.

Expandí movement_filters.dart para incluir:
búsqueda texto, chips tipo/usuario (multi-select), rango fecha, dropdowns de cuenta/presupuesto/categoría/subcategoría.

La lógica de referencia está en filterMovements_() en:
C:/Users/jeise/OneDrive/Documents/DEV/AppScripts/Finanzas/Código.js línea 1947

Usá queries Firestore para fechas (where fecha >= from, fecha <= to).
El filtro de texto hacelo en cliente.
Mostrá totales de ingresos/gastos filtrados.
```

### Prompt Fase 1C — Lógica Pago Tarjeta

```
Leé los archivos:
- docs/gap-analysis.md (sección 4, subsecciones 1C y 1D)
- app/lib/models/movement.dart
- app/lib/models/account.dart
- app/lib/repositories/movement_repository.dart
- app/lib/ui/movements/movement_form_screen.dart

Implementá las Fases 1C y 1D: lógica de Pago Tarjeta con impuesto automático y preview del ciclo.

Creá app/lib/services/card_payment_service.dart con las funciones descriptas en el gap-analysis.

La lógica de referencia está en:
- syncCardPaymentTaxChild_() en Código.js línea 869
- suggestFechaCierreForPayment_() en Código.js línea 687
- previewPagoTarjetaCycle() en Código.js línea 991
- refreshPagoTarjetaCyclePreview() en JavaScript.html línea 1326

Archivo de referencia: C:/Users/jeise/OneDrive/Documents/DEV/AppScripts/Finanzas/Código.js
```

### Prompt Fase 2 — Gestión Avanzada

```
Leé los archivos:
- docs/gap-analysis.md (sección 5, subsecciones 2A a 2E)
- app/lib/ui/movements/movement_card.dart
- app/lib/repositories/movement_repository.dart
- app/lib/services/card_payment_service.dart (si ya existe de Fase 1C)

Implementá la Fase 2 completa: fraccionar cuotas, modal consumos ciclo, clonar, eliminar grupo, ecuación de cuadre.

Referencias en Código.js:
- splitMovementIntoInstallments() línea 3098
- getCardPaymentCycleDetails() línea 1029
- cloneMovement() línea 2636
- deleteMovement() línea 2716
- renderCuadre() en JavaScript.html línea 525

Archivo de referencia: C:/Users/jeise/OneDrive/Documents/DEV/AppScripts/Finanzas/Código.js
```

### Prompt Fase 3 — Config Avanzada

```
Leé los archivos:
- docs/gap-analysis.md (sección 6, subsecciones 3A a 3D)
- app/lib/ui/config/config_screen.dart
- app/lib/models/mail_rule.dart
- app/lib/repositories/mail_rule_repository.dart
- app/lib/models/concept_rule.dart

Implementá la Fase 3: UI completa de MailRules, UI de Mapeos, auto-aprendizaje y edición masiva de cuotas.

Referencias:
- UI MailRules: renderConfig() tab mailrule en JavaScript.html línea 1773
- Formulario mail rule: Index.html líneas 463-576
- Tokens: MAIL_TOKEN_CATALOG_ en Código.js línea 391
- Test preview: testMailRulePreview() en Código.js línea 1539
- learnConceptRule_() en Código.js línea 358
- updateMovement() cuotas en Código.js líneas 2569-2601
```

### Prompt Fase 4 — Invites

```
Leé los archivos:
- docs/gap-analysis.md (sección 7)
- docs/firestore-schema.md (sección 2.3)
- app/lib/models/household.dart
- app/lib/session/session_controller.dart
- firestore.rules

Implementá la Fase 4: sistema de invitaciones para sumarse a un hogar.

Creá:
- app/lib/models/invite.dart
- app/lib/repositories/invite_repository.dart
- app/lib/ui/config/invite_tab.dart
- app/lib/ui/household_invite_screen.dart

Flujo: owner envía invite por email → al login del invitado aparece prompt → aceptar hace WriteBatch actualizando household.members y users.defaultHouseholdId.
```

### Prompt Fase 5 — Gemini + Gmail

```
Leé los archivos:
- docs/gap-analysis.md (sección 8)
- app/lib/core/google_auth_config.dart
- app/lib/models/mail_rule.dart
- app/lib/repositories/mail_rule_repository.dart

Implementá la Fase 5: integración Gmail + Gemini para parseo automático de correos bancarios.

Creá:
- app/lib/services/gmail_sync_service.dart
- app/lib/services/gemini_service.dart
- app/lib/ui/gmail_sync/gmail_pending_screen.dart

Ampliá los scopes de Google Sign-In para incluir gmail.readonly y gmail.labels.
Usá google_generative_ai package para Gemini API.
Usá googleapis package para Gmail API.
```

---

## 10. Dependencias Flutter a Agregar

Según las fases que se implementen, agregar en `app/pubspec.yaml`:

```yaml
dependencies:
  # Fase 1A — Dashboard chart
  fl_chart: ^0.69.0

  # Fase 5 — Gemini + Gmail
  google_generative_ai: ^0.4.6
  googleapis: ^13.2.0
  googleapis_auth: ^1.6.0

  # Fase 6A — OCR
  image_picker: ^1.1.2
  google_mlkit_text_recognition: ^0.13.1
```

---

## 11. Archivos de Referencia en Apps Script

| Función | Archivo | Línea | Descripción |
|---|---|---|---|
| `getDashboardData()` | Código.js | 2011 | Lógica completa del dashboard |
| `filterMovements_()` | Código.js | 1947 | Filtrar movimientos |
| `syncCardPaymentTaxChild_()` | Código.js | 869 | Impuesto automático Pago Tarjeta |
| `suggestFechaCierreForPayment_()` | Código.js | 687 | Sugerir fecha cierre |
| `previewPagoTarjetaCycle()` | Código.js | 991 | Preview ciclo sin guardar |
| `computePasivoOpenCycleBalance_()` | Código.js | 787 | Saldo ciclo abierto Pasivo |
| `resolveCardCycleBounds_()` | Código.js | 745 | Bounds del ciclo de tarjeta |
| `sumCardCycleConsumptions_()` | Código.js | 845 | Suma consumos del ciclo |
| `splitMovementIntoInstallments()` | Código.js | 3098 | Fraccionar en cuotas |
| `getCardPaymentCycleDetails()` | Código.js | 1029 | Detalle consumos ciclo |
| `cloneMovement()` | Código.js | 2636 | Clonar movimiento |
| `deleteMovement()` | Código.js | 2716 | Eliminar con cascada |
| `learnConceptRule_()` | Código.js | 358 | Auto-aprendizaje mapeo |
| `getAllMailRules_()` | Código.js | 1100 | Leer reglas mail |
| `saveMailRule()` | Código.js | 1573 | Crear/editar regla mail |
| `testMailRulePreview()` | Código.js | 1539 | Test regex/template |
| `MAIL_TOKEN_CATALOG_` | Código.js | 391 | Tokens disponibles |
| `compileMailPattern_()` | Código.js | 447 | Compilar template → regex |
| `renderDashboard()` | JavaScript.html | 485 | UI dashboard |
| `renderCuadre()` | JavaScript.html | 525 | Alerta ecuación de cuadre |
| `refreshPagoTarjetaCyclePreview()` | JavaScript.html | 1326 | Preview ciclo en form |
| `openInstallmentModal()` | JavaScript.html | 997 | Modal fraccionar cuotas |
| `updateInstallmentPreview()` | JavaScript.html | 1022 | Preview cuotas |
| `openCycleDetailsModal()` | JavaScript.html | 920 | Modal consumos ciclo |
| `renderConfig()` tab mailrule | JavaScript.html | 1773 | UI lista reglas mail |
| Form mailrule HTML | Index.html | 463 | Campos del formulario |
