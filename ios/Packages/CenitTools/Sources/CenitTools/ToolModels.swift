import Foundation
import CenitCore

// Las entradas y salidas de las herramientas. Son el contrato estable con los agentes (documentado en
// `docs/agentes-herramientas.md`): las llaves salen en snake_case (`ToolCodec`), los pesos en kilos (`*_kg`) con la unidad
// que eligió la persona aparte (`unidad`), las fechas en ISO 8601 y los días de la semana como número (1 = lunes … 7 =
// domingo). Las salidas no traen texto armado para la UI: solo datos.
//
// Los valores de las enumeraciones son los crudos de CenitCore (`SetKind`, `SetSide`, `RepSource`, `EffortLevel`) y los de
// `TrainingType` (CenitDesign): no cambian sin cambiar el formato.

// MARK: - Comunes

/// La unidad que eligió la persona (Ajustes → Unidades). Los pesos siempre van en kilos; esto dice cómo los ve.
public enum ToolUnit: String, Codable, Sendable, CaseIterable {
    case kg, lb
}

/// Tipo de entrenamiento (`TrainingType.rawValue`).
public enum ToolTrainingType: String, Codable, Sendable, CaseIterable {
    case empuje, tiron, pierna, full, rapido
}

/// Una serie planeada o hecha.
public struct ToolSet: Codable, Hashable, Sendable {
    /// `SetKind.rawValue`: warmup, normal, failure, drop, amrap, restPause, myoReps, cluster, emom, unilateral, timed.
    public var tipo: String
    /// `SetSide.rawValue`: both, left, right.
    public var lado: String
    public var pesoKg: Double
    public var reps: Int?
    public var segundos: Int?
    public var rpe: Double?
    /// Tramos del drop después del primero, en kilos.
    public var dropsKg: [Double]?

    public init(spec: SetSpec) {
        tipo = spec.kind.rawValue
        lado = spec.side.rawValue
        pesoKg = spec.weight
        reps = spec.kind.isTimed ? nil : spec.reps
        segundos = spec.seconds
        rpe = spec.targetRPE
        dropsKg = spec.dropWeights.isEmpty ? nil : spec.dropWeights
    }

    public var spec: SetSpec {
        let kind = SetKind(rawValue: tipo) ?? .normal
        return SetSpec(kind: kind, weight: pesoKg, reps: kind.isTimed ? nil : reps, side: SetSide(rawValue: lado) ?? .both,
                       seconds: segundos, targetRPE: rpe, dropWeights: dropsKg ?? [])
    }
}

/// Un ejercicio de la biblioteca, para empatar nombres (es/en) con su clave.
public struct ToolExercise: Codable, Hashable, Sendable {
    public var id: String
    public var nombre: String
    public var nombreEn: String
    /// `LoadKind.rawValue`: barbell, dumbbells, cable, machine, bodyweight.
    public var carga: String
    /// `MuscleGroup.rawValue`.
    public var musculo: String
    public var oculto: Bool

    public init(id: String, nombre: String, nombreEn: String, carga: String, musculo: String, oculto: Bool = false) {
        self.id = id
        self.nombre = nombre
        self.nombreEn = nombreEn
        self.carga = carga
        self.musculo = musculo
        self.oculto = oculto
    }
}

// MARK: - Rutinas (el contenido que se guarda y se deshace)

/// Un ejercicio de una rutina, sin nombres (lo que se aplica y se compara al deshacer).
public struct ToolRoutineItem: Codable, Hashable, Sendable {
    public var ejercicioId: String
    /// Los ejercicios seguidos con el mismo número forman una superserie.
    public var superserie: Int?
    /// La nota fijada (español y, si hay, inglés).
    public var nota: String?
    public var notaEn: String?
    public var repsMin: Int?
    public var repsMax: Int?
    public var series: [ToolSet]
    /// Cómo sube (la regla guardada, tal cual) y el Training Max que puso la persona: viajan en la foto para que deshacer los
    /// regrese. Nil en las fotos de antes del 23 dic 2026.
    public var regla: String?
    public var trainingMax: Double?

    public init(ejercicioId: String, superserie: Int? = nil, nota: String? = nil, notaEn: String? = nil, repsMin: Int? = nil,
                repsMax: Int? = nil, series: [ToolSet], regla: String? = nil, trainingMax: Double? = nil) {
        self.regla = regla
        self.trainingMax = trainingMax
        self.ejercicioId = ejercicioId
        self.superserie = superserie
        self.nota = nota
        self.notaEn = notaEn
        self.repsMin = repsMin
        self.repsMax = repsMax
        self.series = series
    }
}

/// Una rutina completa: la foto que se crea, se modifica y se restaura.
public struct ToolRoutine: Codable, Hashable, Sendable {
    public var id: String
    public var nombre: String
    public var nombreEn: String
    public var tipo: String
    public var minutos: Int
    /// 1 = lunes … 7 = domingo.
    public var dias: [Int]
    public var ejercicios: [ToolRoutineItem]

    public init(id: String, nombre: String, nombreEn: String, tipo: String, minutos: Int, dias: [Int], ejercicios: [ToolRoutineItem]) {
        self.id = id
        self.nombre = nombre
        self.nombreEn = nombreEn
        self.tipo = tipo
        self.minutos = minutos
        self.dias = dias.sorted()
        self.ejercicios = ejercicios
    }
}

/// Una rutina para leer: la foto con los nombres de cada ejercicio.
public struct RutinaOut: Codable, Hashable, Sendable {
    public struct Ejercicio: Codable, Hashable, Sendable {
        public var ejercicioId: String
        public var nombre: String
        public var nombreEn: String
        public var superserie: Int?
        public var nota: String?
        public var notaEn: String?
        public var repsMin: Int?
        public var repsMax: Int?
        public var series: [ToolSet]
    }

    public var id: String
    public var nombre: String
    public var nombreEn: String
    public var tipo: String
    public var minutos: Int
    public var dias: [Int]
    public var seriesDeTrabajo: Int
    public var ejercicios: [Ejercicio]
}

// MARK: - Sesiones

/// Una serie hecha.
public struct SerieHechaOut: Codable, Hashable, Sendable {
    public var tipo: String
    public var lado: String
    public var pesoKg: Double
    public var reps: Int
    public var segundos: Int?
    public var rpe: Double?
    public var dropsKg: [Double]?
    /// Los kilos que sumó, como en la app: con sus tramos, las dos mancuernas y la mitad si fue de un solo lado.
    public var volumenKg: Double?
    /// `RepSource.rawValue`: manual, watchAuto, autoConfirmed, autoCorrected, imported, agent.
    public var origen: String

    public init(tipo: String, lado: String, pesoKg: Double, reps: Int, segundos: Int? = nil, rpe: Double? = nil,
                dropsKg: [Double]? = nil, volumenKg: Double? = nil, origen: String) {
        self.volumenKg = volumenKg
        self.tipo = tipo
        self.lado = lado
        self.pesoKg = pesoKg
        self.reps = reps
        self.segundos = segundos
        self.rpe = rpe
        self.dropsKg = dropsKg
        self.origen = origen
    }
}

/// Una sesión del historial.
public struct SesionOut: Codable, Hashable, Sendable {
    public struct Ejercicio: Codable, Hashable, Sendable {
        public var ejercicioId: String
        public var nombre: String
        public var nombreEn: String
        public var series: [SerieHechaOut]

        public init(ejercicioId: String, nombre: String, nombreEn: String, series: [SerieHechaOut]) {
            self.ejercicioId = ejercicioId
            self.nombre = nombre
            self.nombreEn = nombreEn
            self.series = series
        }
    }

    /// Estable: "sesion-" y el segundo en que empezó (segundos desde 1970).
    public var id: String
    public var rutinaId: String?
    public var rutina: String
    public var tipo: String
    public var inicio: Date
    public var fin: Date?
    public var minutos: Int
    public var terminadaAntes: Bool
    /// `EffortLevel.rawValue`: easy, good, hard, veryHard, maxEffort.
    public var esfuerzo: String?
    public var kcal: Double?
    public var pulsoMedio: Double?
    public var nota: String?
    /// app (en la sesión), importado (otra app o archivo) o agente (registrada por una herramienta).
    public var origen: String
    public var ejercicios: [Ejercicio]

    public init(id: String, rutinaId: String?, rutina: String, tipo: String, inicio: Date, fin: Date?, minutos: Int,
                terminadaAntes: Bool, esfuerzo: String?, kcal: Double?, pulsoMedio: Double?, nota: String?, origen: String,
                ejercicios: [Ejercicio]) {
        self.id = id
        self.rutinaId = rutinaId
        self.rutina = rutina
        self.tipo = tipo
        self.inicio = inicio
        self.fin = fin
        self.minutos = minutos
        self.terminadaAntes = terminadaAntes
        self.esfuerzo = esfuerzo
        self.kcal = kcal
        self.pulsoMedio = pulsoMedio
        self.nota = nota
        self.origen = origen
        self.ejercicios = ejercicios
    }

    /// El id estable de una sesión que empezó en `date`.
    public static func id(startedAt date: Date) -> String { "sesion-\(Int(date.timeIntervalSince1970.rounded(.down)))" }

    /// El inicio que dice un id ("sesion-1792683660" → esa fecha).
    public static func start(of id: String) -> Date? {
        guard id.hasPrefix("sesion-"), let seconds = Int(id.dropFirst("sesion-".count)) else { return nil }
        return Date(timeIntervalSince1970: TimeInterval(seconds))
    }
}

/// La sesión registrada por una herramienta, tal como se guarda (la foto de `registrar_sesion` y su deshacer).
public struct ToolLoggedSession: Codable, Hashable, Sendable {
    public struct Ejercicio: Codable, Hashable, Sendable {
        public var ejercicioId: String
        public var series: [ToolSet]

        public init(ejercicioId: String, series: [ToolSet]) {
            self.ejercicioId = ejercicioId
            self.series = series
        }
    }

    public var id: String
    public var rutinaId: String?
    public var rutina: String
    public var tipo: String
    public var inicio: Date
    public var fin: Date
    public var esfuerzo: String?
    public var nota: String?
    public var ejercicios: [Ejercicio]
}

/// La sesión abierta (en curso o en pausa).
public struct SesionAbiertaOut: Codable, Hashable, Sendable {
    public var id: String
    public var rutinaId: String
    public var rutina: String
    public var tipo: String
    public var inicio: Date
    public var enPausa: Bool
    public var seriesHechas: Int
    public var seriesTotales: Int
    /// El ejercicio y la serie que tocan ahora (1 = la primera). Nil si ya no queda nada.
    public var ejercicioActual: String?
    public var serieActual: Int?
    public var descansando: Bool

    public init(id: String, rutinaId: String, rutina: String, tipo: String, inicio: Date, enPausa: Bool, seriesHechas: Int,
                seriesTotales: Int, ejercicioActual: String? = nil, serieActual: Int? = nil, descansando: Bool = false) {
        self.id = id
        self.rutinaId = rutinaId
        self.rutina = rutina
        self.tipo = tipo
        self.inicio = inicio
        self.enPausa = enPausa
        self.seriesHechas = seriesHechas
        self.seriesTotales = seriesTotales
        self.ejercicioActual = ejercicioActual
        self.serieActual = serieActual
        self.descansando = descansando
    }
}

// MARK: - Semana y programa

public struct DiaOut: Codable, Hashable, Sendable {
    public struct Toca: Codable, Hashable, Sendable {
        public var rutinaId: String
        public var rutina: String
        public var tipo: String
        public var minutos: Int

        public init(rutinaId: String, rutina: String, tipo: String, minutos: Int) {
            self.rutinaId = rutinaId
            self.rutina = rutina
            self.tipo = tipo
            self.minutos = minutos
        }
    }

    public struct Hecha: Codable, Hashable, Sendable {
        public var sesionId: String
        public var rutinaId: String?
        public var rutina: String
        public var tipo: String
        public var minutos: Int

        public init(sesionId: String, rutinaId: String?, rutina: String, tipo: String, minutos: Int) {
            self.sesionId = sesionId
            self.rutinaId = rutinaId
            self.rutina = rutina
            self.tipo = tipo
            self.minutos = minutos
        }
    }

    /// "2026-10-22".
    public var fecha: String
    /// 1 = lunes … 7 = domingo.
    public var diaSemana: Int
    /// hecho (se entrenó), hoy (toca hoy y no se ha hecho), planeado (toca otro día), descanso (no toca nada).
    public var estado: String
    public var toca: Toca?
    public var hechas: [Hecha]

    public init(fecha: String, diaSemana: Int, estado: String, toca: Toca?, hechas: [Hecha]) {
        self.fecha = fecha
        self.diaSemana = diaSemana
        self.estado = estado
        self.toca = toca
        self.hechas = hechas
    }
}

public struct SemanaResumen: Codable, Hashable, Sendable {
    public var entrenamientos: Int
    public var minutos: Int
    public var seriesDeTrabajo: Int
    public var kcal: Double
    public var metaEntrenamientos: Int
    public var metaMinutos: Int
    public var metaKcal: Int

    public init(entrenamientos: Int, minutos: Int, seriesDeTrabajo: Int, kcal: Double, metaEntrenamientos: Int, metaMinutos: Int,
                metaKcal: Int) {
        self.entrenamientos = entrenamientos
        self.minutos = minutos
        self.seriesDeTrabajo = seriesDeTrabajo
        self.kcal = kcal
        self.metaEntrenamientos = metaEntrenamientos
        self.metaMinutos = metaMinutos
        self.metaKcal = metaKcal
    }
}

public struct ProgramaOut: Codable, Hashable, Sendable {
    public struct Dia: Codable, Hashable, Sendable {
        public var id: String
        public var nombre: String
        public var nombreEn: String
        public var tipo: String
        public var rutinaId: String?
        public var diaPreferido: Int?

        public init(id: String, nombre: String, nombreEn: String, tipo: String, rutinaId: String?, diaPreferido: Int?) {
            self.id = id
            self.nombre = nombre
            self.nombreEn = nombreEn
            self.tipo = tipo
            self.rutinaId = rutinaId
            self.diaPreferido = diaPreferido
        }
    }

    /// La corrida (`EnrolledProgram.runID`).
    public var id: String
    /// El programa del catálogo o importado (`Program.id`).
    public var programaId: String
    public var nombre: String
    public var nombreEn: String
    public var inicio: Date
    public var enPausa: Bool
    public var terminado: Bool
    public var semanaActual: Int
    public var semanas: Int
    /// normal, deload o test.
    public var tipoSemana: String
    public var siguienteDiaId: String?
    public var sesionesCompletadas: Int
    public var sesionesATiempo: Int
    /// De 0 a 1.
    public var cumplimiento: Double
    public var dias: [Dia]

    public init(id: String, programaId: String, nombre: String, nombreEn: String, inicio: Date, enPausa: Bool, terminado: Bool,
                semanaActual: Int, semanas: Int, tipoSemana: String, siguienteDiaId: String?, sesionesCompletadas: Int,
                sesionesATiempo: Int, cumplimiento: Double, dias: [Dia]) {
        self.id = id
        self.programaId = programaId
        self.nombre = nombre
        self.nombreEn = nombreEn
        self.inicio = inicio
        self.enPausa = enPausa
        self.terminado = terminado
        self.semanaActual = semanaActual
        self.semanas = semanas
        self.tipoSemana = tipoSemana
        self.siguienteDiaId = siguienteDiaId
        self.sesionesCompletadas = sesionesCompletadas
        self.sesionesATiempo = sesionesATiempo
        self.cumplimiento = cumplimiento
        self.dias = dias
    }
}

// MARK: - Registro de cambios

/// Un cambio del registro de agentes, para leer.
public struct CambioOut: Codable, Hashable, Sendable {
    public var id: String
    public var fecha: Date
    public var herramienta: String
    /// user, localModel o externalModel.
    public var actor: String
    /// El modelo o el proveedor ("Apple Foundation Models", "deepseek/deepseek-chat"). Nil si fue la persona.
    public var actorNombre: String?
    /// small (se aplica solo) o large (pide confirmación).
    public var magnitud: String
    /// proposed (espera confirmación), applied, rejected o undone.
    public var estado: String
    public var requiereConfirmacion: Bool
    public var ediciones: Int
    public var nota: String?

    public init(_ change: AgentChange) {
        id = change.id.uuidString
        fecha = change.date
        herramienta = change.tool
        switch change.actor {
        case .user: actor = "user"; actorNombre = nil
        case .localModel(let name): actor = "localModel"; actorNombre = name
        case .externalModel(let provider, let model): actor = "externalModel"; actorNombre = "\(provider)/\(model)"
        }
        magnitud = change.magnitude.rawValue
        estado = change.status.rawValue
        requiereConfirmacion = change.status == .proposed
        ediciones = change.edits.count
        nota = change.note
    }
}

// MARK: - Entradas

/// Una serie que escribe un agente. Peso en kilos (`peso_kg`) o en libras (`peso_lb`); se guarda en kilos exactos.
public struct SerieIn: Codable, Hashable, Sendable {
    public var tipo: String?
    public var lado: String?
    public var pesoKg: Double?
    public var pesoLb: Double?
    public var reps: Int?
    public var segundos: Int?
    public var rpe: Double?
    public var dropsKg: [Double]?
    /// Repite esta serie (3 = tres series iguales). Por omisión, 1.
    public var veces: Int?

    public init(tipo: String? = nil, lado: String? = nil, pesoKg: Double? = nil, pesoLb: Double? = nil, reps: Int? = nil,
                segundos: Int? = nil, rpe: Double? = nil, dropsKg: [Double]? = nil, veces: Int? = nil) {
        self.tipo = tipo
        self.lado = lado
        self.pesoKg = pesoKg
        self.pesoLb = pesoLb
        self.reps = reps
        self.segundos = segundos
        self.rpe = rpe
        self.dropsKg = dropsKg
        self.veces = veces
    }
}

public struct EjercicioIn: Codable, Hashable, Sendable {
    /// La clave del ejercicio o su nombre en español o inglés.
    public var ejercicio: String
    public var series: [SerieIn]
    public var superserie: Int?
    public var nota: String?
    public var repsMin: Int?
    public var repsMax: Int?

    public init(ejercicio: String, series: [SerieIn], superserie: Int? = nil, nota: String? = nil, repsMin: Int? = nil,
                repsMax: Int? = nil) {
        self.ejercicio = ejercicio
        self.series = series
        self.superserie = superserie
        self.nota = nota
        self.repsMin = repsMin
        self.repsMax = repsMax
    }
}

public struct LeerHistorialInput: Codable, Hashable, Sendable {
    public var desde: String?
    public var hasta: String?
    /// Id o nombre de la rutina.
    public var rutina: String?
    /// Id o nombre del ejercicio (es/en).
    public var ejercicio: String?
    public var limite: Int?

    public init(desde: String? = nil, hasta: String? = nil, rutina: String? = nil, ejercicio: String? = nil, limite: Int? = nil) {
        self.desde = desde
        self.hasta = hasta
        self.rutina = rutina
        self.ejercicio = ejercicio
        self.limite = limite
    }
}

public struct LeerHistorialOutput: Codable, Hashable, Sendable {
    public var unidad: String
    /// Sesiones que cumplen el filtro (antes del límite).
    public var total: Int
    /// De la más reciente a la más vieja.
    public var sesiones: [SesionOut]
}

public struct LeerRecordsInput: Codable, Hashable, Sendable {
    public var ejercicio: String?
    public init(ejercicio: String? = nil) { self.ejercicio = ejercicio }
}

public struct RecordOut: Codable, Hashable, Sendable {
    public struct Marca: Codable, Hashable, Sendable {
        public var pesoKg: Double
        public var reps: Int
        public var fecha: Date
    }

    public struct Volumen: Codable, Hashable, Sendable {
        public var volumenKg: Double
        public var fecha: Date
    }

    /// e1RM como banda.
    public struct Estimado: Codable, Hashable, Sendable {
        public var minimoKg: Double
        public var centralKg: Double
        public var maximoKg: Double
    }

    public var ejercicioId: String
    public var nombre: String
    public var nombreEn: String
    public var sesiones: Int
    public var ultimaVez: Date?
    public var pesoMaximo: Marca?
    public var masReps: Marca?
    public var mejorVolumen: Volumen?
    public var unoRm: Estimado?
}

public struct LeerRecordsOutput: Codable, Hashable, Sendable {
    public var unidad: String
    public var records: [RecordOut]
}

public struct LeerRutinasInput: Codable, Hashable, Sendable {
    public var rutina: String?
    public var tipo: String?
    public init(rutina: String? = nil, tipo: String? = nil) {
        self.rutina = rutina
        self.tipo = tipo
    }
}

public struct LeerRutinasOutput: Codable, Hashable, Sendable {
    public var unidad: String
    public var rutinas: [RutinaOut]
}

public struct EmptyInput: Codable, Hashable, Sendable {
    public init() {}
}

public struct LeerProgramaOutput: Codable, Hashable, Sendable {
    public var activo: Bool
    public var programa: ProgramaOut?
}

public struct LeerSemanaInput: Codable, Hashable, Sendable {
    /// Cualquier día de la semana que se quiere ("2026-10-22"). Por omisión, hoy.
    public var fecha: String?
    public init(fecha: String? = nil) { self.fecha = fecha }
}

public struct LeerSemanaOutput: Codable, Hashable, Sendable {
    public var unidad: String
    /// El lunes de esa semana.
    public var inicio: String
    public var hoy: String
    public var dias: [DiaOut]
    public var resumen: SemanaResumen
    public var sesionAbierta: SesionAbiertaOut?

    public init(unidad: String, inicio: String, hoy: String, dias: [DiaOut], resumen: SemanaResumen, sesionAbierta: SesionAbiertaOut?) {
        self.unidad = unidad
        self.inicio = inicio
        self.hoy = hoy
        self.dias = dias
        self.resumen = resumen
        self.sesionAbierta = sesionAbierta
    }
}

public struct LeerCambiosInput: Codable, Hashable, Sendable {
    public var estado: String?
    public var limite: Int?
    public init(estado: String? = nil, limite: Int? = nil) {
        self.estado = estado
        self.limite = limite
    }
}

public struct LeerCambiosOutput: Codable, Hashable, Sendable {
    public var cambios: [CambioOut]
}

public struct CrearRutinaInput: Codable, Hashable, Sendable {
    public var nombre: String
    public var nombreEn: String?
    public var tipo: String
    public var dias: [Int]?
    public var minutos: Int?
    public var ejercicios: [EjercicioIn]
    /// Una frase del agente para el registro ("Te armé una rutina corta para el viaje").
    public var nota: String?

    public init(nombre: String, nombreEn: String? = nil, tipo: String, dias: [Int]? = nil, minutos: Int? = nil,
                ejercicios: [EjercicioIn], nota: String? = nil) {
        self.nombre = nombre
        self.nombreEn = nombreEn
        self.tipo = tipo
        self.dias = dias
        self.minutos = minutos
        self.ejercicios = ejercicios
        self.nota = nota
    }
}

public struct CambioEjercicioIn: Codable, Hashable, Sendable {
    /// agregar, quitar, series, mover, reemplazar o nota.
    public var accion: String
    public var ejercicio: String
    public var series: [SerieIn]?
    /// Desde 1.
    public var posicion: Int?
    /// En `reemplazar`: el ejercicio nuevo.
    public var por: String?
    public var nota: String?
    public var superserie: Int?

    public init(accion: String, ejercicio: String, series: [SerieIn]? = nil, posicion: Int? = nil, por: String? = nil,
                nota: String? = nil, superserie: Int? = nil) {
        self.accion = accion
        self.ejercicio = ejercicio
        self.series = series
        self.posicion = posicion
        self.por = por
        self.nota = nota
        self.superserie = superserie
    }
}

public struct ModificarRutinaInput: Codable, Hashable, Sendable {
    public var rutina: String
    public var nombre: String?
    public var nombreEn: String?
    public var tipo: String?
    public var dias: [Int]?
    public var minutos: Int?
    public var cambios: [CambioEjercicioIn]?
    public var nota: String?

    public init(rutina: String, nombre: String? = nil, nombreEn: String? = nil, tipo: String? = nil, dias: [Int]? = nil,
                minutos: Int? = nil, cambios: [CambioEjercicioIn]? = nil, nota: String? = nil) {
        self.rutina = rutina
        self.nombre = nombre
        self.nombreEn = nombreEn
        self.tipo = tipo
        self.dias = dias
        self.minutos = minutos
        self.cambios = cambios
        self.nota = nota
    }
}

public struct CambioRutinaOutput: Codable, Hashable, Sendable {
    public var cambio: CambioOut
    /// La rutina como queda (si está propuesto: como quedaría al confirmar).
    public var rutina: RutinaOut
}

public struct MoverPlanInput: Codable, Hashable, Sendable {
    /// El día de la semana que se mueve (1 = lunes … 7 = domingo). Con `rutina` y sin `desde`: su único día (o el de hoy).
    public var desde: Int?
    public var hasta: Int
    /// Id o nombre de la rutina que se mueve. Sin ella: la que toca el día `desde`.
    public var rutina: String?
    /// Si `hasta` ya es de otra rutina: intercambiar (por omisión), quitar (la otra pierde ese día) o error.
    public var siOcupado: String?
    public var nota: String?

    public init(desde: Int? = nil, hasta: Int, rutina: String? = nil, siOcupado: String? = nil, nota: String? = nil) {
        self.desde = desde
        self.hasta = hasta
        self.rutina = rutina
        self.siOcupado = siOcupado
        self.nota = nota
    }
}

public struct MoverPlanOutput: Codable, Hashable, Sendable {
    public struct Rutina: Codable, Hashable, Sendable {
        public var id: String
        public var nombre: String
        public var dias: [Int]
    }

    public var cambio: CambioOut
    /// Las rutinas que cambian de días, como quedan.
    public var rutinas: [Rutina]
}

public struct EjercicioHechoIn: Codable, Hashable, Sendable {
    public var ejercicio: String
    public var series: [SerieIn]

    public init(ejercicio: String, series: [SerieIn]) {
        self.ejercicio = ejercicio
        self.series = series
    }
}

public struct RegistrarSesionInput: Codable, Hashable, Sendable {
    /// Id o nombre de la rutina que se hizo. Sin `ejercicios`, se registra como estaba planeada.
    public var rutina: String?
    /// Nombre de la sesión cuando no es de una rutina ("Pesas en el hotel").
    public var nombre: String?
    public var tipo: String?
    /// Cuándo empezó: "2026-10-21T18:30:00-06:00" o "2026-10-21" (a las 9:00).
    public var inicio: String
    public var minutos: Int?
    public var esfuerzo: String?
    public var nota: String?
    public var ejercicios: [EjercicioHechoIn]?

    public init(rutina: String? = nil, nombre: String? = nil, tipo: String? = nil, inicio: String, minutos: Int? = nil,
                esfuerzo: String? = nil, nota: String? = nil, ejercicios: [EjercicioHechoIn]? = nil) {
        self.rutina = rutina
        self.nombre = nombre
        self.tipo = tipo
        self.inicio = inicio
        self.minutos = minutos
        self.esfuerzo = esfuerzo
        self.nota = nota
        self.ejercicios = ejercicios
    }
}

public struct RegistrarSesionOutput: Codable, Hashable, Sendable {
    public var cambio: CambioOut
    public var sesion: SesionOut
}

public struct EmpezarSesionInput: Codable, Hashable, Sendable {
    /// Id o nombre de la rutina. Sin ella: la que toca hoy.
    public var rutina: String?
    public init(rutina: String? = nil) { self.rutina = rutina }
}

public struct EmpezarSesionOutput: Codable, Hashable, Sendable {
    public var cambio: CambioOut
    public var sesion: SesionAbiertaOut
}

public struct DeshacerCambioInput: Codable, Hashable, Sendable {
    public var cambioId: String
    public init(cambioId: String) { self.cambioId = cambioId }
}

public struct DeshacerCambioOutput: Codable, Hashable, Sendable {
    public var cambio: CambioOut
}
