# Curlift para agentes: el contrato de las herramientas

Este documento explica cómo un agente puede leer y cambiar los datos de Curlift sin leer el código. Ese agente puede ser
el modelo del teléfono (Foundation Models), un modelo externo con la clave de la persona (DeepSeek u otro con API tipo
OpenAI) o Siri y Atajos. 

- **Versión del contrato:** `cenit-tools-1` (`CenitToolCatalog.version`).
- **Código:** `ios/Packages/CenitTools`, que es la capa pura. Su backend sobre SwiftData vive en `ios/Cenit/Agents`.
- **Esquema exacto:** `ios/Packages/CenitTools/Tests/CenitToolsTests/__Snapshots__/contrato.json` (entradas y salidas) y
  `openai-tools.es.json` (el arreglo `tools`, listo para mandar). Una prueba de snapshot falla si cambian sin querer. Si el
  cambio es a propósito, sube la versión y vuelve a grabar con `CENIT_TOOLS_RECORD=1 swift test`.

## Reglas comunes

- **Llaves en `snake_case`** y en español: `peso_kg`, `rutina_id`, `cambio_id`.
- **Pesos siempre en kilos** (`*_kg`). Las lecturas traen `unidad`, que dice en qué unidad ve los pesos la persona (`kg` o
  `lb`). Para escribir se puede mandar `peso_lb` en lugar de `peso_kg`; Curlift lo guarda en kilos exactos (1 lb =
  0.45359237 kg).
- **Fechas:** los momentos van en ISO 8601 (`2026-10-21T18:30:00-06:00`) y los días como `AAAA-MM-DD`. Los días de la semana
  son números: 1 = lunes … 7 = domingo.
- **Ids estables:**
  - Rutina: su clave (`empuje-b` o un UUID).
  - Ejercicio: su clave (`bench-press`).
  - Sesión: `sesion-<segundos desde 1970 del inicio>`.
  - Cambio: un UUID.
- **Nombres en lugar de ids:** donde se pide un ejercicio o una rutina, se acepta el id o el nombre en español o en inglés.
  Los ejercicios se empatan con sinónimos y erratas (`ExerciseMatcher`, el mismo de Importar y la Biblioteca).
- **Valores de enumeración** (son los crudos de CenitCore):
  - Tipo de rutina: `empuje`, `tiron`, `pierna`, `full`, `rapido`.
  - Tipo de serie: `warmup`, `normal`, `failure`, `drop`, `amrap`, `restPause`, `myoReps`, `cluster`, `emom`, `unilateral`,
    `timed`.
  - Lado: `both`, `left`, `right`.
  - Esfuerzo: `easy`, `good`, `hard`, `veryHard`, `maxEffort`.
  - Origen de una serie: `manual`, `watchAuto`, `autoConfirmed`, `autoCorrected`, `imported`, `agent`.
- **Las lecturas no traen texto armado para la pantalla**, solo datos.

### Respuesta

Cada llamada responde una de estas dos formas:

```json
{"ok": true, "resultado": { … }}
{"ok": false, "error": {"codigo": "ejercicio_desconocido", "mensaje": "No hay un ejercicio \"press de troncos\" en la biblioteca.",
 "message": "There's no exercise \"press de troncos\" in the library.", "campo": "ejercicios[0].ejercicio",
 "opciones": ["Press banca", "Press inclinado"]}}
```

Estos son los códigos de error:

| Código | Qué significa |
| --- | --- |
| `entrada_invalida` | La entrada no cumple las reglas. |
| `json_invalido` | El JSON no se pudo leer o le falta un campo. |
| `herramienta_desconocida` | No existe una herramienta con ese nombre. |
| `ejercicio_desconocido`, `ejercicio_ambiguo` | No se encontró el ejercicio, o se parece a varios. `opciones` trae sugerencias. |
| `rutina_desconocida` | No se encontró la rutina. |
| `no_encontrado` | El dato pedido no existe. |
| `dia_ocupado` | El día ya es de otra rutina. |
| `sesion_abierta` | Ya hay una sesión abierta. |
| `sin_rutina_hoy` | Hoy no toca ninguna rutina. |
| `conflicto` | La persona cambió los datos después del agente. No se tocó nada. |
| `no_se_puede_deshacer` | Ese cambio no se puede deshacer. |

`campo` dice qué parte de la entrada falló, y `opciones` sugiere cómo corregirla.

## Cambios, confirmación y deshacer

Toda herramienta que escribe deja un cambio en el registro (`AgentChangeRecord`). Cada cambio guarda:

- El actor: la persona, el modelo local o el externo.
- La fecha.
- La herramienta que lo hizo.
- Una nota opcional del agente.
- Las ediciones, con su antes y su después.

La respuesta de una herramienta que escribe trae el `cambio`:

```json
{"id": "6F9619FF-8B86-D011-B42D-00C04FC964FF", "fecha": "2026-10-22T15:41:00Z", "herramienta": "modificar_rutina",
 "actor": "externalModel", "actor_nombre": "deepseek/deepseek-chat", "magnitud": "small", "estado": "applied",
 "requiere_confirmacion": false, "ediciones": 2, "nota": "Subí el press banca"}
```

- **Cambio chico (`small`):** se aplica de inmediato y queda en el registro.
- **Cambio grande (`large`):** queda `proposed` y **no se aplica hasta que la persona lo confirme en Curlift.** Un agente no
  puede confirmar sus propios cambios: confirmar y rechazar no son herramientas. Un cambio es grande cuando hace alguna de
  estas cosas (`AgentChange.classify`):
  - Borra algo; por ejemplo, quitar un ejercicio.
  - Crea una rutina o un programa.
  - Hace más de 3 ediciones.
- **Deshacer:** `deshacer_cambio` aplica el inverso de cada edición, de la última a la primera. Antes revisa que lo que hay
  siga siendo lo que dejó el agente. Si la persona lo cambió después, responde `conflicto` y no toca nada.
- Lo que hace la persona desde Siri o Atajos queda con el actor `localModel` y el nombre `Siri`. Así aparece en "Esto
  cambió tu asistente".

## Las herramientas

| Herramienta | ¿Escribe? | ¿Pide confirmación? | ¿Cómo se deshace? |
| --- | --- | --- | --- |
| `leer_historial` | No | — | — |
| `leer_records` | No | — | — |
| `leer_rutinas` | No | — | — |
| `leer_programa` | No | — | — |
| `leer_semana` | No | — | — |
| `leer_cambios` | No | — | — |
| `crear_rutina` | Sí | Siempre: queda `proposed` | Borra la rutina y devuelve sus días a quien los tenía |
| `modificar_rutina` | Sí | Si quita un ejercicio o pide más de 3 cambios | Devuelve la rutina como estaba |
| `mover_plan` | Sí | Si toca más de 3 cosas (por ejemplo, un intercambio con programa activo) | Devuelve los días de cada rutina y del programa |
| `registrar_sesion` | Sí | No | Borra la sesión registrada |
| `empezar_sesion` | Sí | No | Descarta la sesión si todavía no tiene series hechas |
| `deshacer_cambio` | Sí | No | — |

### `leer_historial`

Lee las sesiones terminadas, de la más reciente a la más vieja, con sus series. Puede filtrar por fechas (inclusive), por
rutina o por ejercicio.

- **Entrada (todo es opcional):** `desde`, `hasta`, `rutina`, `ejercicio` y `limite` (de 1 a 200; por omisión, 20).
- **Salida:** `unidad`, `total` (antes del límite) y `sesiones`.

```json
{"desde": "2026-10-01", "ejercicio": "press banca", "limite": 5}
```

```json
{"unidad": "kg", "total": 4, "sesiones": [{"id": "sesion-1792683660", "rutina_id": "empuje-b", "rutina": "Empuje B",
  "tipo": "empuje", "inicio": "2026-10-15T15:41:00Z", "fin": "2026-10-15T16:37:00Z", "minutos": 56, "terminada_antes": false,
  "esfuerzo": "hard", "kcal": 410, "pulso_medio": 128, "nota": null, "origen": "app",
  "ejercicios": [{"ejercicio_id": "bench-press", "nombre": "Press banca", "nombre_en": "Bench press",
    "series": [{"tipo": "normal", "lado": "both", "peso_kg": 97.5, "reps": 6, "rpe": 8, "origen": "manual"}]}]}]}
```

`origen` dice de dónde salió la sesión:

- `app`: se hizo en la sesión de Curlift.
- `importado`: viene de otra app o de un archivo.
- `agente`: la registró una herramienta.

### `leer_records`

Lee tus marcas: peso máximo, más reps, mejor volumen y el 1RM estimado como banda. No se guardan: salen del
historial cada vez.

- **Entrada:** `ejercicio` (opcional). Sin él, lee todos los ejercicios con historial, del más reciente al más viejo.

```json
{"unidad": "kg", "records": [{"ejercicio_id": "bench-press", "nombre": "Press banca", "nombre_en": "Bench press", "sesiones": 6,
  "ultima_vez": "2026-10-15T15:41:00Z", "peso_maximo": {"peso_kg": 97.5, "reps": 6, "fecha": "2026-10-15T15:41:00Z"},
  "mas_reps": {"peso_kg": 90, "reps": 9, "fecha": "2026-09-24T15:41:00Z"},
  "mejor_volumen": {"volumen_kg": 2340, "fecha": "2026-10-15T15:41:00Z"},
  "uno_rm": {"minimo_kg": 111.2, "central_kg": 114.3, "maximo_kg": 117.4}}]}
```

### `leer_rutinas`

Lee las rutinas: días, minutos, series de trabajo y ejercicios con sus series planeadas.

- **Entrada:** `rutina` y `tipo`, los dos opcionales.

```json
{"unidad": "kg", "rutinas": [{"id": "empuje-b", "nombre": "Empuje B", "nombre_en": "Push B", "tipo": "empuje", "minutos": 55,
  "dias": [4], "series_de_trabajo": 19, "ejercicios": [{"ejercicio_id": "bench-press", "nombre": "Press banca",
  "nombre_en": "Bench press", "nota": "agarre a un puño del anillo", "series": [{"tipo": "warmup", "lado": "both",
  "peso_kg": 60, "reps": 10}, {"tipo": "normal", "lado": "both", "peso_kg": 100, "reps": 6}]}]}]}
```

### `leer_programa`

Lee el programa activo.

- **Entrada:** `{}`.
- **Salida:** `activo` y `programa`. El programa trae:
  - `id` (la corrida) y `programa_id`.
  - `semana_actual`, `semanas` y `tipo_semana` (`normal`, `deload` o `test`).
  - `siguiente_dia_id`.
  - `sesiones_completadas`, `sesiones_a_tiempo` y `cumplimiento` (de 0 a 1).
  - `dias`, cada uno con su `rutina_id` y su `dia_preferido`.

### `leer_semana`

Lee una semana de lunes a domingo. Con programa activo, lo que toca sale del programa, igual que en Hoy.

- **Entrada:** `fecha`, cualquier día de esa semana (opcional; por omisión, hoy).
- **Salida:**
  - `inicio`, el lunes de esa semana.
  - `hoy`.
  - `dias`: cada uno con su `estado` (`hecho`, `hoy`, `planeado` o `descanso`), `toca` y `hechas`. `planeado` puede ser un
    día que ya pasó sin entrenar.
  - `resumen`: lo hecho contra las metas.
  - `sesion_abierta`.

```json
{"unidad": "kg", "inicio": "2026-10-19", "hoy": "2026-10-22", "dias": [
  {"fecha": "2026-10-19", "dia_semana": 1, "estado": "hecho", "toca": {"rutina_id": "pierna", "rutina": "Pierna", "tipo": "pierna", "minutos": 60},
   "hechas": [{"sesion_id": "sesion-1792418460", "rutina_id": "pierna", "rutina": "Pierna", "tipo": "pierna", "minutos": 61}]},
  {"fecha": "2026-10-22", "dia_semana": 4, "estado": "hoy", "toca": {"rutina_id": "empuje-b", "rutina": "Empuje B", "tipo": "empuje", "minutos": 55}, "hechas": []}],
 "resumen": {"entrenamientos": 3, "minutos": 155, "series_de_trabajo": 52, "kcal": 1240, "meta_entrenamientos": 5,
  "meta_minutos": 250, "meta_kcal": 2000}}
```

### `leer_cambios`

Lee el registro de cambios, del más reciente al más viejo.

- **Entrada:** `estado` y `limite`, los dos opcionales.
- **Salida:** `cambios`, con la misma forma del `cambio` de arriba.

### `crear_rutina`

Crea una rutina. **Siempre queda `proposed`.**

- **Entrada:**
  - `nombre`, `tipo` y `ejercicios` (obligatorios).
  - `nombre_en`, `dias`, `minutos` y `nota` (opcionales).
- **Cada ejercicio:** `ejercicio` y `series` (obligatorios); `superserie`, `nota`, `reps_min` y `reps_max` (opcionales).
- **Cada serie:** `tipo`, `lado`, `peso_kg` o `peso_lb`, `reps` (de 1 a 100), `segundos` (en las de `timed`), `rpe` (de 1 a
  10), `drops_kg` (solo en `drop`) y `veces` (repite la serie; por omisión, 1).
- **Minutos:** si no los mandas, se calculan como en Editar rutina. Cada serie de trabajo cuenta 2:40 y cada calentamiento
  1:30, y el total se redondea a 5.
- **Días:** si la rutina toma un día de otra, la otra lo pierde, porque un día es de una sola rutina.

```json
{"nombre": "Viaje", "tipo": "full", "dias": [2, 5], "ejercicios": [
  {"ejercicio": "sentadilla con copa", "series": [{"peso_kg": 20, "reps": 12, "veces": 3}]},
  {"ejercicio": "plank", "series": [{"tipo": "timed", "segundos": 45, "veces": 3}]}],
 "nota": "Rutina corta para el hotel"}
```

La salida trae el `cambio` (con `estado` en `proposed`) y la `rutina` como quedaría al confirmarla.

### `modificar_rutina`

Cambia una rutina.

- **Entrada:**
  - `rutina` (obligatoria).
  - `nombre`, `nombre_en`, `tipo`, `dias` y `minutos` (opcionales).
  - `cambios`: una lista de acciones sobre los ejercicios, que se aplican en orden.
- **Acciones:**

| `accion` | Campos | Qué hace |
| --- | --- | --- |
| `agregar` | `ejercicio`, `series`; opcionales `posicion` (desde 1), `nota` y `superserie` | Agrega un ejercicio que no está en la rutina |
| `quitar` | `ejercicio` | Quita el ejercicio. **Es un cambio grande.** |
| `series` | `ejercicio`, `series` | Cambia todas sus series |
| `mover` | `ejercicio`, `posicion` | Lo cambia de lugar |
| `reemplazar` | `ejercicio`, `por`; opcional `series` | Cambia el ejercicio y conserva sus series si no mandas otras |
| `nota` | `ejercicio`, `nota` | Cambia la nota fijada |

- **Tamaño del cambio:** cada campo cambiado y cada acción cuentan como una edición. Con más de 3, el cambio es grande.
- **Minutos:** si cambian las series y no mandas `minutos`, el estimado se ajusta solo.
- **Regla de progresión:** los ejercicios que se quedan conservan la suya.

```json
{"rutina": "Empuje B", "cambios": [{"accion": "series", "ejercicio": "press banca", "series": [{"peso_kg": 102.5, "reps": 5, "veces": 4}]}],
 "nota": "Subí el press banca"}
```

### `mover_plan`

Mueve una rutina de un día de la semana a otro.

- **Entrada:**
  - `hasta` (obligatorio).
  - `desde`: el día que se mueve.
  - `rutina`: la que se mueve. Si no la mandas, se mueve la que toca el día `desde`. Si la mandas sin `desde`, se mueve su
    único día (o el de hoy).
  - `si_ocupado`: qué hacer si `hasta` ya es de otra rutina.
    - `intercambiar` (por omisión): las dos rutinas cambian de día.
    - `quitar`: la otra rutina pierde ese día.
    - `error`: responde `dia_ocupado` y no mueve nada.
- **Con programa activo:** también cambia el día preferido del día del programa. Ese caso puede pasar de 3 ediciones; entonces
  el cambio es grande y queda propuesto.

```json
{"desde": 4, "hasta": 5}
```

```json
{"cambio": {"estado": "applied", …}, "rutinas": [{"id": "empuje-b", "nombre": "Empuje B", "dias": [5]}]}
```

### `registrar_sesion`

Registra una sesión que ya se hizo. Sus series quedan con origen `agent`, cuentan para los récords y se aplican de
inmediato.

- **Entrada:**
  - `inicio` (obligatorio): ISO 8601 o `AAAA-MM-DD`. Con solo el día, la hora es las 9:00. No puede ser en el futuro.
  - `rutina` o `nombre`.
  - `tipo`, `minutos`, `esfuerzo`, `nota` y `ejercicios` (opcionales).
- **Sin `ejercicios`:** si mandas `rutina`, la sesión se registra como estaba planeada.
- **Errores:** si ya hay una sesión que empezó en ese mismo segundo, responde `conflicto`.

```json
{"rutina": "Pierna", "inicio": "2026-10-21T18:30:00-06:00", "minutos": 50, "esfuerzo": "hard",
 "ejercicios": [{"ejercicio": "squat", "series": [{"peso_kg": 110, "reps": 5, "veces": 3}]}]}
```

### `empezar_sesion`

Abre la sesión de una rutina en el teléfono, como tocar Empezar.

- **Entrada:** `rutina` (opcional; sin ella, la que toca hoy).
- **Salida:** `cambio` y `sesion`. La sesión trae `id`, `rutina`, `series_hechas`, `series_totales`, `ejercicio_actual`,
  `serie_actual` y `descansando`.
- **Errores:** `sesion_abierta` si ya hay una sesión abierta; `sin_rutina_hoy` si no mandas `rutina` y hoy no toca nada.

### `deshacer_cambio`

Deshace un cambio aplicado.

- **Entrada:** `cambio_id`.
- **Salida:** el `cambio`, con `estado` en `undone`.

## Cómo usarlas desde un modelo

- **OpenAI y compatibles (DeepSeek, OpenRouter):**
  - `OpenAITools.tools()` da el arreglo `tools` de la petición.
  - `OpenAITools.toolCalls(fromMessage:)` lee los `tool_calls` de la respuesta.
  - `OpenAITools.run(_:on:)` los ejecuta en orden y devuelve los mensajes `role: "tool"`.
  - El conector de red es `CenitConnect` (abajo, "Un modelo externo con tu clave").
- **Foundation Models:**
  - `CenitFoundationModelsTools.tools(toolbox, only:)` da `Tool` con argumentos `@Generable`. Cada argumento se vuelve la
    entrada estable y pasa por la misma capa.
  - El modelo local tiene poco contexto: dale solo las herramientas que la tarea necesita.
- **Dentro de la app:** `CenitAgents.toolbox(actor:)` arma la caja de herramientas sobre el almacén.
- **Confirmar y rechazar:** solo los llama la persona, con `CenitToolbox.confirmar(_:)` y `rechazar(_:)`.

## Un modelo externo con tu clave

> En esta versión está apagado (`externalEnabled` en `ConnectorServices.swift`): la app no enseña esta opción.

`ios/Packages/CenitConnect`. La llamada va **del iPhone al proveedor** con la clave de la persona; Curlift no tiene servidor
en medio. Nada sale sin el permiso de ese tipo de dato.

```
CenitConnect
  ConnectorProvider          DeepSeek (https://api.deepseek.com/v1, deepseek-chat), OpenAI (https://api.openai.com/v1,
                             gpt-5-mini) y "Otro" (URL base y modelo; solo HTTPS, o HTTP a un servidor en el mismo equipo)
  OpenAICompatibleClient     POST <base>/chat/completions con URLSession efímera: tools, tool_choice, streaming (SSE),
                             tiempo límite, reintento con espera (Retry-After, 5xx, tiempo agotado) y ConnectError
  KeychainStore              La clave: kSecClassGenericPassword, después del primer desbloqueo, solo este dispositivo, sin
                             sincronizar. Nunca en SwiftData, UserDefaults ni bitácoras (InMemorySecretStore en pruebas)
  ConsentLedger              Qué aceptó la persona, por proveedor y tipo de dato, con su historial
  DataRedactor               Qué herramientas se ofrecen y qué llaves se quitan de cada respuesta
  ConsentedChat              La única puerta de salida: si un mensaje o una herramienta no tiene permiso, no manda nada
  ExternalModelReader        (CenitImport) Importar con el modelo externo: pide el bloque cenit-1 y lo valida igual
  ExternalInsights           Los textos de ayuda (InsightsProvider) cuando el modelo del iPhone no está y se pidió
  ExternalToolRunner         El bucle de herramientas con tope de pasos y el actor externalModel
  ConnectorSettings          Lo que usa la pantalla Tu asistente → "Un modelo externo"
CenitConnectTesting          El proveedor falso (URLProtocol) de las pruebas
```

### Con DeepSeek, paso a paso

1. Crea una clave en `platform.deepseek.com/api_keys` y recarga saldo (DeepSeek cobra por uso; sin saldo responde 402).
2. En Curlift: Tú → Tu asistente → Un modelo externo → DeepSeek → pega la clave → Probar. "Funciona: respondió en 0.8 s"
   quiere decir que la clave sirve; Probar manda solo "Contesta solo: ok", sin datos tuyos.
3. Enciende lo que el modelo puede ver (abajo). Sin ningún permiso no sale nada.
4. Ya se usa en: Importar (texto libre sin bloque cenit-1, si el modelo del iPhone no está o lo apagaste en "El del
   iPhone"), los textos de ayuda (solo si los pides: `ConnectorSettings.useForInsights`) y el bucle de herramientas
   (`ConnectorSettings.toolRunner(toolbox:)`; el chat todavía no tiene diseño).

En código:

```swift
let settings = ConnectorServices.settings                 // Llavero + permisos de la app
settings.select(.deepseek)
try settings.saveKey("sk-…")
try settings.setAllowed(.routines, true)
let toolbox = CenitAgents.toolbox(actor: settings.actor!)  // .externalModel(provider: "DeepSeek", model: "deepseek-chat")
let result = try await settings.toolRunner(toolbox: toolbox)!.run("Sube el press banca 2.5 kg")
result.appliedChanges   // lo chico, ya aplicado y con deshacer
result.proposedChanges  // lo grande: espera a la persona en Tu asistente
```

Errores (`ConnectError`, con `message(english:)` para la pantalla): `invalidKey` (401/403), `noCredit` (402 de DeepSeek,
`insufficient_quota` de OpenAI), `rateLimited` (429, con `Retry-After`), `offline`, `timeout`, `server` (5xx),
`rejected` (400/404/422: por ejemplo, el modelo no existe), `consentRequired`, `notConfigured`, `insecureURL`. Se
reintentan solos, con espera al doble (1 s, 2 s… hasta 8 s), el 429 de límite, los 5xx, el tiempo agotado y la conexión
perdida; nunca la clave mala ni la falta de saldo.

### Qué sale con cada permiso

Cada permiso es por proveedor (DeepSeek, OpenAI y cada servidor "Otro" por separado). **Salud pide un permiso aparte y
explícito**: el interruptor muestra el texto (`HealthConsentStatement`) y solo con "Aceptar" se enciende; si el texto
cambia de versión, hay que volver a aceptarlo.

| Permiso | Qué sale | Herramientas que se ofrecen |
| --- | --- | --- |
| Siempre (sin permiso de datos) | Las instrucciones fijas de Curlift, lo que la persona escribe para mandar y la prueba de "Probar" | Ninguna |
| Rutinas y planes (`routines`) | Rutinas (nombre, tipo, días, ejercicios, series planeadas con peso, reps y RPE meta, notas fijadas), el programa y lo que toca, lo que pegas en Importar, nombres de la biblioteca | `leer_rutinas`, `leer_programa`, `leer_cambios`, `crear_rutina`, `modificar_rutina`, `mover_plan`, `empezar_sesion`, `deshacer_cambio` |
| Tu historial (`history`) | Sesiones hechas (fecha, rutina, duración, peso y reps de cada serie), récords y 1RM estimado, las sesiones que registre | `leer_historial`, `leer_records`, `registrar_sesion`; con rutinas también `leer_semana` |
| Datos de salud (`health`) | Dentro del historial: pulso promedio y máximo, calorías (`kcal`, `meta_kcal`), esfuerzo de la sesión y del reloj, el RPE de cada serie hecha, peso corporal | Ninguna propia |

- Sin salud, `DataRedactor` quita `esfuerzo`, `kcal`, `meta_kcal`, `pulso_medio`, `pulso_maximo`, `peso_corporal_kg` y el
  `rpe` de lo hecho de cada respuesta, y de los textos de ayuda el pulso, las calorías, el esfuerzo y el RPE.
- Una herramienta sin permiso **no se ofrece ni se ejecuta**: si el modelo la llama igual, recibe `sin_permiso` y nada cambia.
- Si la persona quita un permiso a media conversación, esa conversación ya no puede volver a salir (cada mensaje guarda
  qué datos lleva).
- "Quitar la conexión" borra la clave del Llavero y todos los permisos de ese proveedor.

Pruebas: `(cd ios/Packages/CenitConnect && swift test)` (cliente contra el servidor falso que contesta como OpenAI y
DeepSeek: texto, herramientas, errores, reintentos y streaming; permisos; el filtro; una prueba exhaustiva con las ocho
combinaciones de permisos; Importar; textos de ayuda; ConnectorSettings) y en la app `-only-testing:CenitTests/KeychainTests
-only-testing:CenitTests/ConnectorToolLoopAppTests -only-testing:CenitTests/ConnectorImportAppTests` (el Llavero de verdad
pide la app firmada: sin `CODE_SIGNING_ALLOWED=NO`; si no, esas dos pruebas se saltan). Ninguna prueba sale a la red.

## App Intents (Siri, Atajos, Spotlight y Apple Intelligence)

Los intents usan esta misma capa con el actor "Siri". Lo grande pasa por `requestConfirmation`: si la persona dice que sí, el
cambio se confirma; si cancela, se rechaza.

| Intent | Qué hace | Herramienta |
| --- | --- | --- |
| Empezar una rutina (`StartRoutineIntent`) | Abre la sesión de la rutina elegida | `empezar_sesion` |
| Empezar la sesión de hoy (`StartTodayIntent`) | Abre la sesión de lo que toca hoy; si ya hay una abierta, la retoma. También es el control "Empezar la de hoy" del Centro de control (`CenitStartTodayIntent` en `CenitActivity`, sin App Group: abre la app y corre ahí) | `empezar_sesion` |
| Marcar la serie hecha (`CompleteSetIntent`, `LiveActivityIntent`) | Marca la serie de la sesión abierta, igual que "Hecha" en la Live Activity; con peso (kilos o libras) y reps opcionales se anotan esos | La sesión |
| Anotar la serie con peso y reps (`LogSetIntent`, `LiveActivityIntent`) | Lo mismo, pero Siri pregunta "¿Cuánto peso?" y "¿Cuántas reps?": una frase de Siri no puede traer números | La sesión |
| Saltar el descanso (`SkipRestIntent`, `LiveActivityIntent`) | Termina el descanso | La sesión |
| Qué me toca hoy (`TodayPlanIntent`) | Responde con un diálogo | `leer_semana`, `leer_rutinas` |
| Mi récord en un ejercicio (`ExerciseRecordIntent`) | Responde con un diálogo | `leer_records` |
| Cuánto entrené esta semana (`WeekSummaryIntent`) | Responde con un diálogo | `leer_semana` |
| Registrar una sesión (`LogSessionIntent`) | Registra una rutina como estaba planeada | `registrar_sesion` |
| Mover la rutina de hoy (`MoveTodayIntent`) | La pasa a otro día de esta semana | `mover_plan` |

- **Entidades:** `RoutineEntity`, `ExerciseEntity` y `SessionEntity`. Sus consultas buscan por nombre en español e inglés;
  los ejercicios se buscan con `ExerciseMatcher`.
- **Frases de Siri:** viven en `CenitShortcuts`. El español está en el código y el inglés en `Resources/AppShortcuts.xcstrings`.
- **Assistant schemas:** el SDK de iOS 26 y 27 (Xcode 27.0) no tiene uno para entrenamientos. Sus dominios son libros,
  navegador, cámara, archivos, diario, correo, fotos, presentaciones, lector, hojas de cálculo, pizarrón y procesador de
  textos. Por eso estos intents son App Intents normales. Existe `StartWorkoutIntent` (un *system intent* para apps de
  entrenamiento y el botón de acción), pero pide un estilo de entrenamiento fijo (`AppEnum`) y encaja mejor con el reloj.
  Queda pendiente.
