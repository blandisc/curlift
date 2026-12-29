import Foundation

/// Los nombres estables de las herramientas. No cambian: un agente externo los guarda.
public enum CenitToolName: String, CaseIterable, Codable, Sendable {
    case leerHistorial = "leer_historial"
    case leerRecords = "leer_records"
    case leerRutinas = "leer_rutinas"
    case leerPrograma = "leer_programa"
    case leerSemana = "leer_semana"
    case leerCambios = "leer_cambios"
    case crearRutina = "crear_rutina"
    case modificarRutina = "modificar_rutina"
    case moverPlan = "mover_plan"
    case registrarSesion = "registrar_sesion"
    case empezarSesion = "empezar_sesion"
    case deshacerCambio = "deshacer_cambio"
}

/// Cuándo pide confirmación una herramienta que escribe.
public enum ToolConfirmation: String, Codable, Sendable {
    /// Solo lee.
    case never
    /// Se aplica sola y queda en el registro.
    case small
    /// Siempre es grande (crea una rutina): queda propuesta hasta que la persona la confirme.
    case always
    /// Depende de lo que pida: quitar un ejercicio o más de 3 cambios la vuelven grande.
    case whenLarge
}

/// Una herramienta: nombre, descripción en los dos idiomas, esquemas de entrada y salida, y lo que hace al escribir.
public struct CenitToolDefinition: Sendable, Hashable {
    public var name: CenitToolName
    public var descriptionES: String
    public var descriptionEN: String
    public var input: JSONSchema
    public var output: JSONSchema
    public var writes: Bool
    public var confirmation: ToolConfirmation
    /// Cómo se deshace (para el contrato).
    public var undo: String?

    public func description(english: Bool) -> String { english ? descriptionEN : descriptionES }
}

/// El catálogo: el contrato que leen los modelos (y `docs/agentes-herramientas.md`).
public enum CenitToolCatalog {
    public static let version = "cenit-tools-1.1"

    public static func definition(_ name: CenitToolName) -> CenitToolDefinition {
        all.first { $0.name == name }!
    }

    public static let all: [CenitToolDefinition] = [
        CenitToolDefinition(
            name: .leerHistorial,
            descriptionES: "Lee las sesiones terminadas, de la más reciente a la más vieja, con sus series. Filtra por fechas (inclusive), rutina o ejercicio. Los pesos van en kilos; `unidad` dice cómo los ve la persona.",
            descriptionEN: "Reads finished sessions, newest first, with their sets. Filters by dates (inclusive), routine or exercise. Weights are in kilograms; `unidad` says how the person sees them.",
            input: .object([
                ("desde", .string(description: "Primer día, AAAA-MM-DD.", format: "date")),
                ("hasta", .string(description: "Último día, AAAA-MM-DD.", format: "date")),
                ("rutina", .string(description: "Id o nombre de la rutina.")),
                ("ejercicio", .string(description: "Id o nombre del ejercicio, en español o inglés.")),
                ("limite", .integer(description: "Cuántas sesiones (por omisión 20).", minimum: 1, maximum: 200)),
            ]),
            output: .object([
                ("unidad", Schemas.unit),
                ("total", .integer(description: "Sesiones que cumplen el filtro, antes del límite.")),
                ("sesiones", .array(Schemas.session)),
            ], required: ["unidad", "total", "sesiones"]),
            writes: false, confirmation: .never),
        CenitToolDefinition(
            name: .leerRecords,
            descriptionES: "Lee tus marcas por ejercicio: peso máximo, más reps, mejor volumen y el 1RM estimado como banda. Salen del historial; sin `ejercicio`, todos los que tienen historial.",
            descriptionEN: "Reads personal records per exercise: heaviest, most reps, best volume and the estimated 1RM as a band. Computed from history; without `ejercicio`, every exercise with history.",
            input: .object([("ejercicio", .string(description: "Id o nombre del ejercicio, en español o inglés."))]),
            output: .object([("unidad", Schemas.unit), ("records", .array(Schemas.record))], required: ["unidad", "records"]),
            writes: false, confirmation: .never),
        CenitToolDefinition(
            name: .leerRutinas,
            descriptionES: "Lee las rutinas con sus días (1 = lunes … 7 = domingo), ejercicios y series planeadas.",
            descriptionEN: "Reads routines with their days (1 = Monday … 7 = Sunday), exercises and planned sets.",
            input: .object([
                ("rutina", .string(description: "Id o nombre de una rutina.")),
                ("tipo", Schemas.trainingType),
            ]),
            output: .object([("unidad", Schemas.unit), ("rutinas", .array(Schemas.routine))], required: ["unidad", "rutinas"]),
            writes: false, confirmation: .never),
        CenitToolDefinition(
            name: .leerPrograma,
            descriptionES: "Lee el programa activo (semana actual, día que sigue, cumplimiento y días con su rutina). `activo` es false si no hay.",
            descriptionEN: "Reads the active program (current week, next day, compliance and days with their routine). `activo` is false when there is none.",
            input: .object([]),
            output: .object([("activo", .boolean()), ("programa", .nullable(Schemas.program))], required: ["activo"]),
            writes: false, confirmation: .never),
        CenitToolDefinition(
            name: .leerSemana,
            descriptionES: "Lee una semana de lunes a domingo: qué toca cada día (con programa, lo que dice el programa), qué se hizo, el resumen contra las metas y la sesión abierta.",
            descriptionEN: "Reads a Monday-to-Sunday week: what's planned each day (with a program, what the program says), what was done, the summary against goals and the open session.",
            input: .object([("fecha", .string(description: "Cualquier día de la semana, AAAA-MM-DD. Por omisión, hoy.", format: "date"))]),
            output: Schemas.week,
            writes: false, confirmation: .never),
        CenitToolDefinition(
            name: .leerCambios,
            descriptionES: "Lee el registro de cambios hechos con estas herramientas, del más reciente al más viejo. Los `proposed` esperan que la persona los confirme en Curlift.",
            descriptionEN: "Reads the log of changes made with these tools, newest first. `proposed` ones wait for the person to confirm them in Curlift.",
            input: .object([
                ("estado", .string(values: ["proposed", "applied", "rejected", "undone"])),
                ("limite", .integer(minimum: 1, maximum: 200)),
            ]),
            output: .object([("cambios", .array(Schemas.change))], required: ["cambios"]),
            writes: false, confirmation: .never),
        CenitToolDefinition(
            name: .crearRutina,
            descriptionES: "Crea una rutina. Siempre es un cambio grande: queda propuesta (estado proposed) hasta que la persona la confirme en Curlift. Si toma días de otra rutina, la otra los pierde (un día es de una sola rutina).",
            descriptionEN: "Creates a routine. Always a large change: it stays proposed until the person confirms it in Curlift. If it takes days from another routine, that one loses them (a day belongs to one routine).",
            input: .object([
                ("nombre", .string(description: "Nombre en español (60 letras como mucho).")),
                ("nombre_en", .string(description: "Nombre en inglés. Por omisión, el mismo.")),
                ("tipo", Schemas.trainingType),
                ("dias", Schemas.weekdays),
                ("minutos", .integer(description: "Minutos estimados. Por omisión se calculan de las series.", minimum: 5, maximum: 300)),
                ("ejercicios", .array(Schemas.exerciseInput, minItems: 1)),
                ("nota", Schemas.note),
            ], required: ["nombre", "tipo", "ejercicios"]),
            output: Schemas.routineChange,
            writes: true, confirmation: .always,
            undo: "deshacer_cambio borra la rutina creada y devuelve sus días a las rutinas que los tenían."),
        CenitToolDefinition(
            name: .modificarRutina,
            descriptionES: "Cambia una rutina: nombre, tipo, días, minutos y ejercicios (agregar, quitar, cambiar series, mover, reemplazar o nota). Quitar un ejercicio o más de 3 cambios es grande y queda propuesto; lo demás se aplica y se puede deshacer.",
            descriptionEN: "Changes a routine: name, type, days, minutes and exercises (add, remove, change sets, move, replace or note). Removing an exercise or more than 3 changes is large and stays proposed; the rest is applied and can be undone.",
            input: .object([
                ("rutina", .string(description: "Id o nombre de la rutina.")),
                ("nombre", .string()),
                ("nombre_en", .string()),
                ("tipo", Schemas.trainingType),
                ("dias", Schemas.weekdays),
                ("minutos", .integer(minimum: 5, maximum: 300)),
                ("cambios", .array(.object([
                    ("accion", .string(values: ["agregar", "quitar", "series", "mover", "reemplazar", "nota"])),
                    ("ejercicio", .string(description: "Id o nombre del ejercicio (en agregar, el nuevo).")),
                    ("series", .array(Schemas.setInput, description: "En agregar, series y reemplazar: las series nuevas.")),
                    ("posicion", .integer(description: "Desde 1, en agregar y mover.", minimum: 1)),
                    ("por", .string(description: "En reemplazar: el ejercicio nuevo.")),
                    ("nota", .string(description: "En nota y agregar: la nota fijada.")),
                    ("superserie", .integer(description: "En agregar: el grupo de superserie.")),
                ], required: ["accion", "ejercicio"]))),
                ("nota", Schemas.note),
            ], required: ["rutina"]),
            output: Schemas.routineChange,
            writes: true, confirmation: .whenLarge,
            undo: "deshacer_cambio devuelve la rutina como estaba (si la persona no la cambió después)."),
        CenitToolDefinition(
            name: .moverPlan,
            descriptionES: "Mueve una rutina de un día de la semana a otro (1 = lunes … 7 = domingo). Si el día nuevo es de otra rutina, por omisión se intercambian. Con programa activo también cambia el día preferido del programa.",
            descriptionEN: "Moves a routine from one weekday to another (1 = Monday … 7 = Sunday). If the new day belongs to another routine, by default they swap. With an active program it also changes the program's preferred day.",
            input: .object([
                ("desde", .integer(description: "El día que se mueve. Con `rutina` y sin `desde`: su único día o el de hoy.", minimum: 1, maximum: 7)),
                ("hasta", .integer(description: "El día nuevo.", minimum: 1, maximum: 7)),
                ("rutina", .string(description: "Id o nombre de la rutina. Sin ella, la que toca `desde`.")),
                ("si_ocupado", .string(description: "Si `hasta` ya es de otra rutina.", values: ["intercambiar", "quitar", "error"])),
                ("nota", Schemas.note),
            ], required: ["hasta"]),
            output: .object([
                ("cambio", Schemas.change),
                ("rutinas", .array(.object([("id", .string()), ("nombre", .string()), ("dias", Schemas.weekdays)],
                                           required: ["id", "nombre", "dias"]))),
            ], required: ["cambio", "rutinas"]),
            writes: true, confirmation: .whenLarge,
            undo: "deshacer_cambio devuelve los días de cada rutina (y del programa) como estaban."),
        CenitToolDefinition(
            name: .registrarSesion,
            descriptionES: "Registra una sesión que ya se hizo, con sus series (origen agent). Sin `ejercicios` y con `rutina`, se registra como estaba planeada. Se aplica sola y se puede deshacer.",
            descriptionEN: "Logs a session that already happened, with its sets (source agent). Without `ejercicios` and with `rutina`, it's logged as planned. Applied right away and can be undone.",
            input: .object([
                ("rutina", .string(description: "Id o nombre de la rutina que se hizo.")),
                ("nombre", .string(description: "Nombre de la sesión cuando no es de una rutina.")),
                ("tipo", Schemas.trainingType),
                ("inicio", .string(description: "Cuándo empezó: ISO 8601 (2026-10-21T18:30:00-06:00) o AAAA-MM-DD (a las 9:00).")),
                ("minutos", .integer(minimum: 1, maximum: 600)),
                ("esfuerzo", Schemas.effort),
                ("nota", .string()),
                ("ejercicios", .array(.object([
                    ("ejercicio", .string(description: "Id o nombre del ejercicio.")),
                    ("series", .array(Schemas.setInput, minItems: 1)),
                ], required: ["ejercicio", "series"]))),
            ], required: ["inicio"]),
            output: .object([("cambio", Schemas.change), ("sesion", Schemas.session)], required: ["cambio", "sesion"]),
            writes: true, confirmation: .small,
            undo: "deshacer_cambio borra la sesión registrada."),
        CenitToolDefinition(
            name: .empezarSesion,
            descriptionES: "Empieza la sesión de una rutina en el teléfono (como tocar Empezar). Sin `rutina`, la que toca hoy. Falla si ya hay una sesión abierta.",
            descriptionEN: "Starts a routine's session on the phone (like tapping Start). Without `rutina`, today's. Fails if a session is already open.",
            input: .object([("rutina", .string(description: "Id o nombre de la rutina."))]),
            output: .object([("cambio", Schemas.change), ("sesion", Schemas.openSession)], required: ["cambio", "sesion"]),
            writes: true, confirmation: .small,
            undo: "deshacer_cambio descarta la sesión si todavía no tiene series hechas."),
        CenitToolDefinition(
            name: .deshacerCambio,
            descriptionES: "Deshace un cambio aplicado (estado applied) aplicando su inverso. No pisa lo que la persona cambió después (error conflicto).",
            descriptionEN: "Undoes an applied change by applying its inverse. It never overwrites what the person changed afterwards (error conflicto).",
            input: .object([("cambio_id", .string(description: "El id del cambio (de su respuesta o de leer_cambios)."))], required: ["cambio_id"]),
            output: .object([("cambio", Schemas.change)], required: ["cambio"]),
            writes: true, confirmation: .small),
    ]
}

/// Piezas de esquema que se repiten.
enum Schemas {
    static let unit = JSONSchema.string(description: "La unidad que eligió la persona. Los pesos siempre van en kilos.", values: ["kg", "lb"])
    static let trainingType = JSONSchema.string(description: "Tipo de entrenamiento.", values: ["empuje", "tiron", "pierna", "full", "rapido"])
    static let weekdays = JSONSchema.array(.integer(minimum: 1, maximum: 7), description: "Días de la semana: 1 = lunes … 7 = domingo.")
    static let note = JSONSchema.string(description: "Una frase tuya para el registro de cambios.")
    static let effort = JSONSchema.string(description: "¿Qué tan dura fue?", values: ["easy", "good", "hard", "veryHard", "maxEffort"])
    static let setKind = JSONSchema.string(description: "Tipo de serie (por omisión normal).",
                                           values: ["warmup", "normal", "failure", "drop", "amrap", "restPause", "myoReps", "cluster",
                                                    "emom", "unilateral", "timed"])
    static let side = JSONSchema.string(description: "Lado (por omisión both).", values: ["both", "left", "right"])
    static let date = JSONSchema.string(description: "ISO 8601.", format: "date-time")
    static let day = JSONSchema.string(description: "AAAA-MM-DD.", format: "date")

    static let setInput = JSONSchema.object([
        ("tipo", setKind),
        ("lado", side),
        ("peso_kg", .number(description: "Peso en kilos (lastre en peso corporal).", minimum: 0, maximum: 1000)),
        ("peso_lb", .number(description: "O en libras; se guarda en kilos exactos.", minimum: 0)),
        ("reps", .integer(description: "Reps (no en series por tiempo).", minimum: 0, maximum: 100)),
        ("segundos", .integer(description: "Segundos (series por tiempo).", minimum: 1, maximum: 3600)),
        ("rpe", .number(minimum: 1, maximum: 10)),
        ("drops_kg", .array(.number(minimum: 0), description: "Solo en drop: los tramos después del primero.")),
        ("veces", .integer(description: "Repite esta serie (por omisión 1).", minimum: 1, maximum: 20)),
    ])

    static let exerciseInput = JSONSchema.object([
        ("ejercicio", .string(description: "Id o nombre del ejercicio, en español o inglés.")),
        ("series", .array(setInput, minItems: 1)),
        ("superserie", .integer(description: "Los ejercicios seguidos con el mismo número forman una superserie.")),
        ("nota", .string(description: "Nota fijada al ejercicio en esta rutina.")),
        ("reps_min", .integer(minimum: 1, maximum: 100)),
        ("reps_max", .integer(minimum: 1, maximum: 100)),
    ], required: ["ejercicio", "series"])

    static let setOutput = JSONSchema.object([
        ("tipo", setKind), ("lado", side), ("peso_kg", .number()), ("reps", .nullable(.integer())),
        ("segundos", .nullable(.integer())), ("rpe", .nullable(.number())), ("drops_kg", .nullable(.array(.number()))),
    ], required: ["tipo", "lado", "peso_kg"])

    static let doneSet = JSONSchema.object([
        ("tipo", setKind), ("lado", side), ("peso_kg", .number()), ("reps", .integer()), ("segundos", .nullable(.integer())),
        ("rpe", .nullable(.number())), ("drops_kg", .nullable(.array(.number()))), ("volumen_kg", .nullable(.number())),
        ("origen", .string(description: "De dónde salió la serie.",
                           values: ["manual", "watchAuto", "autoConfirmed", "autoCorrected", "imported", "agent"])),
    ], required: ["tipo", "lado", "peso_kg", "reps", "origen"])

    static let session = JSONSchema.object([
        ("id", .string(description: "Estable: sesion-<segundos desde 1970 del inicio>.")),
        ("rutina_id", .nullable(.string())), ("rutina", .string()), ("tipo", trainingType), ("inicio", date),
        ("fin", .nullable(date)), ("minutos", .integer()), ("terminada_antes", .boolean()), ("esfuerzo", .nullable(effort)),
        ("kcal", .nullable(.number())), ("pulso_medio", .nullable(.number())), ("nota", .nullable(.string())),
        ("origen", .string(values: ["app", "importado", "agente"])),
        ("ejercicios", .array(.object([
            ("ejercicio_id", .string()), ("nombre", .string()), ("nombre_en", .string()), ("series", .array(doneSet)),
        ], required: ["ejercicio_id", "nombre", "nombre_en", "series"]))),
    ], required: ["id", "rutina", "tipo", "inicio", "minutos", "terminada_antes", "origen", "ejercicios"])

    static let mark = JSONSchema.object([("peso_kg", .number()), ("reps", .integer()), ("fecha", date)], required: ["peso_kg", "reps", "fecha"])

    static let record = JSONSchema.object([
        ("ejercicio_id", .string()), ("nombre", .string()), ("nombre_en", .string()), ("sesiones", .integer()),
        ("ultima_vez", .nullable(date)), ("peso_maximo", .nullable(mark)), ("mas_reps", .nullable(mark)),
        ("mejor_volumen", .nullable(.object([("volumen_kg", .number()), ("fecha", date)], required: ["volumen_kg", "fecha"]))),
        ("uno_rm", .nullable(.object([("minimo_kg", .number()), ("central_kg", .number()), ("maximo_kg", .number())],
                                     required: ["minimo_kg", "central_kg", "maximo_kg"], description: "1RM estimado como banda."))),
    ], required: ["ejercicio_id", "nombre", "nombre_en", "sesiones"])

    static let routine = JSONSchema.object([
        ("id", .string()), ("nombre", .string()), ("nombre_en", .string()), ("tipo", trainingType), ("minutos", .integer()),
        ("dias", weekdays), ("series_de_trabajo", .integer()),
        ("ejercicios", .array(.object([
            ("ejercicio_id", .string()), ("nombre", .string()), ("nombre_en", .string()), ("superserie", .nullable(.integer())),
            ("nota", .nullable(.string())), ("nota_en", .nullable(.string())), ("reps_min", .nullable(.integer())),
            ("reps_max", .nullable(.integer())), ("series", .array(setOutput)),
        ], required: ["ejercicio_id", "nombre", "nombre_en", "series"]))),
    ], required: ["id", "nombre", "nombre_en", "tipo", "minutos", "dias", "series_de_trabajo", "ejercicios"])

    static let change = JSONSchema.object([
        ("id", .string()), ("fecha", date), ("herramienta", .string()),
        ("actor", .string(values: ["user", "localModel", "externalModel"])), ("actor_nombre", .nullable(.string())),
        ("magnitud", .string(values: ["small", "large"])),
        ("estado", .string(description: "proposed espera que la persona confirme en Curlift.", values: ["proposed", "applied", "rejected", "undone"])),
        ("requiere_confirmacion", .boolean()), ("ediciones", .integer()), ("nota", .nullable(.string())),
    ], required: ["id", "fecha", "herramienta", "actor", "magnitud", "estado", "requiere_confirmacion", "ediciones"])

    static let routineChange = JSONSchema.object([
        ("cambio", change),
        ("rutina", routine),
    ], required: ["cambio", "rutina"])

    static let openSession = JSONSchema.object([
        ("id", .string()), ("rutina_id", .string()), ("rutina", .string()), ("tipo", trainingType), ("inicio", date),
        ("en_pausa", .boolean()), ("series_hechas", .integer()), ("series_totales", .integer()),
        ("ejercicio_actual", .nullable(.string())), ("serie_actual", .nullable(.integer())), ("descansando", .boolean()),
    ], required: ["id", "rutina_id", "rutina", "tipo", "inicio", "en_pausa", "series_hechas", "series_totales", "descansando"])

    static let program = JSONSchema.object([
        ("id", .string()), ("programa_id", .string()), ("nombre", .string()), ("nombre_en", .string()), ("inicio", date),
        ("en_pausa", .boolean()), ("terminado", .boolean()), ("semana_actual", .integer()), ("semanas", .integer()),
        ("tipo_semana", .string(values: ["normal", "deload", "test"])), ("siguiente_dia_id", .nullable(.string())),
        ("sesiones_completadas", .integer()), ("sesiones_a_tiempo", .integer()), ("cumplimiento", .number(minimum: 0, maximum: 1)),
        ("dias", .array(.object([
            ("id", .string()), ("nombre", .string()), ("nombre_en", .string()), ("tipo", trainingType),
            ("rutina_id", .nullable(.string())), ("dia_preferido", .nullable(.integer(minimum: 1, maximum: 7))),
        ], required: ["id", "nombre", "nombre_en", "tipo"]))),
    ], required: ["id", "programa_id", "nombre", "nombre_en", "inicio", "en_pausa", "terminado", "semana_actual", "semanas",
                  "tipo_semana", "sesiones_completadas", "sesiones_a_tiempo", "cumplimiento", "dias"])

    static let week = JSONSchema.object([
        ("unidad", unit), ("inicio", day), ("hoy", day),
        ("dias", .array(.object([
            ("fecha", day), ("dia_semana", .integer(minimum: 1, maximum: 7)),
            ("estado", .string(values: ["hecho", "hoy", "planeado", "descanso"])),
            ("toca", .nullable(.object([("rutina_id", .string()), ("rutina", .string()), ("tipo", trainingType), ("minutos", .integer())],
                                       required: ["rutina_id", "rutina", "tipo", "minutos"]))),
            ("hechas", .array(.object([("sesion_id", .string()), ("rutina_id", .nullable(.string())), ("rutina", .string()),
                                       ("tipo", trainingType), ("minutos", .integer())],
                                      required: ["sesion_id", "rutina", "tipo", "minutos"]))),
        ], required: ["fecha", "dia_semana", "estado", "hechas"]))),
        ("resumen", .object([
            ("entrenamientos", .integer()), ("minutos", .integer()), ("series_de_trabajo", .integer()), ("kcal", .number()),
            ("meta_entrenamientos", .integer()), ("meta_minutos", .integer()), ("meta_kcal", .integer()),
        ], required: ["entrenamientos", "minutos", "series_de_trabajo", "kcal", "meta_entrenamientos", "meta_minutos", "meta_kcal"])),
        ("sesion_abierta", .nullable(openSession)),
    ], required: ["unidad", "inicio", "hoy", "dias", "resumen"])
}
