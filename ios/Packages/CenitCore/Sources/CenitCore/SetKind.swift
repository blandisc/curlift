import Foundation

/// Tipo de serie. Todos son primitivas del modelo de datos desde la fase 1, aunque su UI llegue después.
/// Los valores crudos son el esquema estable: se guardan en la base y los usan las herramientas de agentes.
public enum SetKind: String, Codable, CaseIterable, Sendable {
    /// Calentamiento o aproximación. No cuenta para volumen, progreso ni récords.
    case warmup
    /// Serie de trabajo normal.
    case normal
    /// Al fallo.
    case failure
    /// Drop set: la serie sigue con pesos menores sin descanso (los tramos van en `SetSpec.dropWeights`).
    case drop
    /// Tantas reps como puedas; `reps` es el mínimo a superar.
    case amrap
    case restPause
    case myoReps
    case cluster
    case emom
    /// Unilateral: el lado va en `SetSide` (izquierda, derecha o ambos, uno tras otro).
    case unilateral
    /// Por tiempo (plancha, colgarse): se registra en segundos, no en reps.
    case timed

    /// Las series de trabajo cuentan para volumen, progreso y récords. El calentamiento no.
    public var isWorking: Bool { self != .warmup }

    /// Cuenta para récords de peso × reps. Las series por tiempo no tienen reps.
    public var countsForRecords: Bool { isWorking && self != .timed }

    /// Se registra en segundos en vez de reps.
    public var isTimed: Bool { self == .timed }
}

/// Lado de una serie. En un ejercicio bilateral es `.both`; en uno unilateral, `.both` significa "cada lado".
public enum SetSide: String, Codable, CaseIterable, Sendable {
    case both, left, right
}

/// De dónde salió el conteo de reps. Cada serie registrada guarda su origen,
/// para medir la precisión del conteo automático y ser honestos con la persona.
public enum RepSource: String, Codable, CaseIterable, Sendable {
    /// Capturado a mano.
    case manual
    /// El reloj detectó la serie y nadie la revisó todavía.
    case watchAutomatic = "watchAuto"
    /// El reloj la detectó y la persona la confirmó (o venció la confirmación implícita).
    case watchConfirmed = "autoConfirmed"
    /// El reloj la detectó y la persona corrigió el número.
    case watchCorrected = "autoCorrected"
    /// Vino de un archivo o de otra app (CSV, `cenit-1`, Salud).
    case imported
    /// La registró un agente (modelo local o externo) por medio de las herramientas.
    case agent

    /// El conteo salió del reloj, con o sin revisión.
    public var isFromWatch: Bool {
        switch self {
        case .watchAutomatic, .watchConfirmed, .watchCorrected: true
        case .manual, .imported, .agent: false
        }
    }

    /// Pendiente de "confirmar o corregir".
    public var needsReview: Bool { self == .watchAutomatic }

    @available(*, deprecated, renamed: "watchConfirmed")
    public static var autoConfirmed: RepSource { .watchConfirmed }
    @available(*, deprecated, renamed: "watchCorrected")
    public static var autoCorrected: RepSource { .watchCorrected }
}

/// "Eran N±1": el atajo de "Editar una serie hecha" para una serie que contó el reloj (Agregados v1). Ofrece el valor
/// más probable del otro lado de lo que contó el reloj.
///
/// La regla, en orden:
/// 1. Si el reloj contó menos que lo planeado, "una más" (el motor pierde la primera o la última rep cuando la pesa se
///    toma o se suelta despacio, y lo planeado es lo que la persona iba a hacer).
/// 2. Si contó más que lo planeado, "una menos".
/// 3. Si contó justo lo planeado (o no hay plan), "una menos": en las señales sintéticas el motor se pasa de una rep más
///    seguido de lo que se queda corto (14 % con una de más), y cuando no confía en sus reps ya registra las planeadas
///    (`DetectedSet.repsToLog`), así que el error probable es que la persona no llegó.
/// Nunca baja de 1.
public enum WatchRepAlternative {
    public static func likely(counted: Int, planned: Int?) -> Int {
        let up = counted + 1, down = counted - 1
        guard down >= 1 else { return up }
        guard let planned, planned > 0 else { return down }
        return counted < planned ? up : down
    }
}

/// Estado de una serie dentro de la sesión.
public enum SetStatus: String, Codable, CaseIterable, Sendable {
    /// Falta. Al terminar la sesión, lo pendiente queda como no hecho.
    case pending
    /// Es la que toca ahora.
    case current
    case done
    /// La persona la saltó a propósito.
    case skipped
}
