import Foundation

/// Un ejercicio en su lugar dentro de la sesión de hoy.
public struct SessionExercise: Codable, Hashable, Sendable, Identifiable {
    /// Id del lugar, único en la sesión. Por defecto es el id del ejercicio.
    public var id: String
    /// Id del ejercicio en el catálogo.
    public var exerciseID: String
    public var name: String
    public var sets: [SetSpec]
    /// Los ejercicios adyacentes con el mismo grupo forman una superserie.
    public var supersetGroup: Int?
    /// Si reemplaza a otro ejercicio, el id del original.
    public var replacedExerciseID: String?
    /// Se agregó para guardar series que el reloj hizo sin conexión de un ejercicio que aquí ya se había cambiado.
    public var lateFromWatch: Bool?

    public init(id: String? = nil, exerciseID: String, name: String, sets: [SetSpec], supersetGroup: Int? = nil,
                replacedExerciseID: String? = nil, lateFromWatch: Bool? = nil) {
        self.lateFromWatch = lateFromWatch
        self.id = id ?? exerciseID
        self.exerciseID = exerciseID
        self.name = name
        self.sets = sets
        self.supersetGroup = supersetGroup
        self.replacedExerciseID = replacedExerciseID
    }

    public var workingSetCount: Int { sets.filter(\.kind.isWorking).count }

    /// El número que se dice de una serie: los calentamientos se cuentan entre ellos ("Calentamiento 1 de 2") y las de
    /// trabajo entre ellas ("Serie 1 de 4"). Nil si la serie no existe.
    public func number(of index: Int) -> SetNumbering? {
        guard sets.indices.contains(index) else { return nil }
        let warmup = sets[index].kind == .warmup
        let same = sets.indices.filter { (sets[$0].kind == .warmup) == warmup }
        return SetNumbering(number: (same.firstIndex(of: index) ?? 0) + 1, count: same.count, isWarmup: warmup)
    }
}

/// "Serie 2 de 4" o "Calentamiento 1 de 2": el calentamiento no empuja la numeración de las series de trabajo.
public struct SetNumbering: Codable, Hashable, Sendable {
    public var number: Int
    public var count: Int
    public var isWarmup: Bool

    public init(number: Int, count: Int, isWarmup: Bool) {
        self.number = number
        self.count = count
        self.isWarmup = isWarmup
    }
}

/// Un descanso en curso, guardado en la foto de la sesión: si iOS cierra la app a media pausa, al volver sigue contando.
public struct OpenRest: Codable, Hashable, Sendable {
    public var plan: RestPlan
    public var startedAt: Date
    public var after: SetRef
    public var then: Upcoming

    public init(plan: RestPlan, startedAt: Date, after: SetRef, then: Upcoming) {
        self.plan = plan
        self.startedAt = startedAt
        self.after = after
        self.then = then
    }
}

/// Un peso que una serie hecha le pasó a una pendiente (`carryWeight`): con qué peso estaba planeada y cuál recibió. Al
/// deshacer o borrar esa serie, la pendiente regresa a su peso planeado.
public struct CarriedWeight: Codable, Hashable, Sendable {
    public var from: SetRef
    public var index: Int
    public var original: Double
    public var carried: Double
}

/// Lo que viene después de una serie, como datos. La UI lo localiza ("Después descansas 2:00 y haces la serie 2").
public enum NextStep: Codable, Hashable, Sendable {
    /// Descansar y luego seguir.
    case rest(RestPlan, then: Upcoming)
    /// Superserie A → B: sin descanso.
    case supersetNoRest(next: Upcoming)
    /// Siguiente tramo de un drop, sin descanso.
    case dropNoRest(weight: Double)
    /// Con esta terminas.
    case finish
}

/// La serie que sigue.
public enum Upcoming: Codable, Hashable, Sendable {
    /// Otra serie del mismo ejercicio ("haces la serie 2"). `number` y `count` son desde 1 y cuentan aparte el
    /// calentamiento y las series de trabajo (`SessionExercise.number(of:)`): la primera de trabajo es la 1.
    case set(SetRef, number: Int, count: Int, kind: SetKind)
    /// Otro ejercicio ("pasas a press inclinado").
    case exercise(SetRef, exerciseID: String, name: String)

    public var ref: SetRef {
        switch self {
        case .set(let ref, _, _, _), .exercise(let ref, _, _): ref
        }
    }
}

/// "Ejercicio 3 de 5 · superserie · serie 2 de 3".
public struct SessionPosition: Codable, Hashable, Sendable {
    /// Bloque (ejercicio suelto o superserie), desde 1.
    public var block: Int
    public var blockCount: Int
    public var isSuperset: Bool
    /// Serie dentro del ejercicio, desde 1, contando el calentamiento.
    public var set: Int
    public var setCount: Int
    /// Serie de trabajo, desde 1; nil en calentamiento.
    public var workingSet: Int?
    public var workingSetCount: Int
}

/// "6 de 21": pasos hechos sobre pasos de la sesión (con calentamiento; sin lo saltado).
public struct SessionProgress: Codable, Hashable, Sendable {
    public var done: Int
    public var total: Int
    public var fraction: Double { total == 0 ? 0 : Double(done) / Double(total) }
}

/// Reemplazo de un ejercicio: solo hoy o siempre en la rutina.
public enum ReplaceScope: String, Codable, CaseIterable, Sendable {
    case today, always
}

/// Por qué se cambió. Cambia qué alternativas se ofrecen.
public enum ReplaceReason: String, Codable, CaseIterable, Sendable {
    case busy, bored, discomfort, noEquipment
}

public struct ExerciseReplacement: Codable, Hashable, Sendable {
    /// Lugar original en la sesión.
    public var slot: String
    /// Lugar donde quedó el nuevo (el mismo si no había series hechas).
    public var newSlot: String
    public var fromExerciseID: String
    public var toExerciseID: String
    public var toName: String
    public var scope: ReplaceScope
    public var reason: ReplaceReason?
}

/// Un récord roto en la sesión, con la serie que lo rompió.
public struct SessionRecord: Codable, Hashable, Sendable {
    public var ref: SetRef
    public var record: RecordBreak
}

/// Resultado de marcar una serie.
public struct LogOutcome: Codable, Hashable, Sendable {
    /// La serie registrada. Nil si fue un tramo intermedio de un drop (la serie sigue abierta).
    public var log: SetLog?
    public var records: [RecordBreak]
    public var next: NextStep
}

/// El cronómetro de una serie por tiempo: la hora en que empezó, no un contador, para que siga bien al salir y volver a la
/// app (o si iOS la cierra: viaja en la foto de la sesión).
public struct SetStopwatch: Codable, Hashable, Sendable {
    public var ref: SetRef
    public var startedAt: Date

    public init(ref: SetRef, startedAt: Date) {
        self.ref = ref
        self.startedAt = startedAt
    }
}
