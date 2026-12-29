import Foundation
import CenitCore

/// Ambos nombres del catálogo, para que el reloj elija su idioma aun sin iPhone.
public struct WatchLocalizedName: Codable, Hashable, Sendable {
    public var spanish: String
    public var english: String

    public init(spanish: String, english: String) {
        self.spanish = spanish
        self.english = english
    }

    public func name(in language: String) -> String {
        language.hasPrefix("en") && !english.isEmpty ? english : spanish
    }
}

public struct WatchWorkoutNames: Codable, Hashable, Sendable {
    public var routine: WatchLocalizedName?
    public var exercises: [String: WatchLocalizedName]

    public init(routine: WatchLocalizedName? = nil, exercises: [String: WatchLocalizedName]) {
        self.routine = routine
        self.exercises = exercises
    }

    public func localized(_ session: WorkoutSession, in language: String) -> WorkoutSession {
        session.withNames(routine: routine?.name(in: language), exercises: exercises.mapValues { $0.name(in: language) })
    }
}

/// Una rutina que bajó al reloj, ya planeada por el iPhone (progresión, calentamiento sugerido y descanso).
public struct WatchPlannedRoutine: Codable, Hashable, Sendable {
    /// `Routine.key`.
    public var key: String
    public var name: String
    /// `TrainingType.rawValue`.
    public var trainingType: String
    /// El día en que toca (a las 0:00 de ese día).
    public var day: Date
    /// La sesión lista para empezar, sin historial de récords (pesa menos y el reloj no los muestra). Al empezar sin
    /// iPhone se arranca de nuevo con la hora real (`OfflineWorkout`).
    public var session: WorkoutSession
    /// La mejor serie de la vez pasada por ejercicio del catálogo ("Antes 32 × 10").
    public var lastTimes: [String: WatchLoad]
    public var exerciseDetails: [String: WatchExerciseDetail]?
    public var names: WatchWorkoutNames?
    /// Los ejercicios que piden elegir el peso antes de marcar (sin peso planeado y que no son con tu peso). Nil: ninguno, o
    /// un iPhone de antes.
    public var weightless: Set<String>?

    public func localized(in language: String) -> Self {
        guard let names else { return self }
        var result = self
        result.name = names.routine?.name(in: language) ?? name
        result.session = names.localized(session, in: language)
        return result
    }

    /// Libre usa la medida del ejercicio y su ficha, sin arrastrar instrucciones específicas de la rutina.
    public func freeChoice(for exercise: SessionExercise) -> WatchSetDisplay.FreeChoice {
        let key = exercise.exerciseID
        let planned = exercise.sets.first { $0.kind.isWorking }
        if let planned, planned.kind.isTimed {
            return WatchSetDisplay.FreeChoice(key: key, name: exercise.name,
                                              target: .timed(seconds: planned.seconds ?? 45, weight: planned.weight),
                                              exerciseDetail: exerciseDetails?[key])
        }
        // La propuesta orienta la primera serie. Solo lo ya registrado puede figurar como «La vez pasada».
        let last = lastTimes[key]
        let target = planned.map { spec in
            // Libre empieza con tres series por ambos lados, igual que Exercise.defaultSpec en el iPhone.
            SetSpec(kind: spec.kind == .unilateral ? .unilateral : .normal,
                    weight: last?.weight ?? spec.weight, reps: max(last?.reps ?? spec.reps ?? 10, 1))
        }
        return WatchSetDisplay.FreeChoice(key: key, name: exercise.name, last: last, target: target, exerciseDetail: exerciseDetails?[key])
    }

    public init(key: String, name: String, trainingType: String, day: Date, session: WorkoutSession, lastTimes: [String: WatchLoad]) {
        self.key = key
        self.name = name
        self.trainingType = trainingType
        self.day = day
        self.session = session
        self.lastTimes = lastTimes
    }
}

/// Lo que el iPhone baja al reloj para que funcione sin iPhone: la rutina de hoy y la siguiente.
///
/// Viaja por WatchConnectivity como contexto de la app (`updateApplicationContext`): el sistema guarda solo el último y lo
/// entrega aunque el reloj esté apagado o la app cerrada. El reloj lo guarda en un archivo (`WatchPlanStore`). Lo que el
/// reloj aprende, elegido en el iPhone: ya no vive en los controles de la sesión.
public struct WatchOptions: Codable, Hashable, Sendable {
    /// Las claves en el iPhone y en el reloj (las mismas que usaba el reloj).
    public static let marksAloneKey = "cenit.reloj.marcarSolo"
    public static let recordsMotionKey = "cenit.debug.grabarMovimiento"

    /// Marcar las series solo.
    public var marksAlone: Bool
    /// Grabar el movimiento para que el reloj aprenda.
    public var recordsMotion: Bool
    /// Contar las reps en los ejercicios donde se puede y proponerlas al marcar «Hecha».
    public var countsReps: Bool
    public static let countsRepsKey = "cenit.reloj.contarReps"

    public init(marksAlone: Bool, recordsMotion: Bool, countsReps: Bool = true) {
        self.countsReps = countsReps
        self.marksAlone = marksAlone
        self.recordsMotion = recordsMotion
    }

    /// Un iPhone de antes no manda `countsReps`: queda encendido.
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        marksAlone = try values.decode(Bool.self, forKey: .marksAlone)
        recordsMotion = try values.decode(Bool.self, forKey: .recordsMotion)
        countsReps = try values.decodeIfPresent(Bool.self, forKey: .countsReps) ?? true
    }

    /// Lo guardado en este aparato. Por defecto no marca solo ni graba (grabar gasta batería y se acumula en el iPhone; solo
    /// si alguien lo prende).
    public static func stored(_ defaults: UserDefaults = .standard) -> WatchOptions {
        WatchOptions(marksAlone: defaults.bool(forKey: marksAloneKey), recordsMotion: defaults.bool(forKey: recordsMotionKey),
                     countsReps: defaults.object(forKey: countsRepsKey) as? Bool ?? true)
    }

    public func store(_ defaults: UserDefaults = .standard) {
        defaults.set(marksAlone, forKey: Self.marksAloneKey)
        defaults.set(recordsMotion, forKey: Self.recordsMotionKey)
        defaults.set(countsReps, forKey: Self.countsRepsKey)
    }
}

public struct WatchPlan: Codable, Hashable, Sendable {
    public static let contextKey = "cenit.plan"

    public var createdAt: Date
    public var unit: WeightUnit
    public var today: WatchPlannedRoutine?
    public var next: WatchPlannedRoutine?
    /// "Tu reloj aprende": se elige en el iPhone (Ajustes › Apple Watch) y baja con el plan. Nil: un iPhone de antes; el
    /// reloj deja lo que tenía.
    public var options: WatchOptions?
    /// La zona horaria con la que el iPhone armó los días (m9). Nil: un iPhone de antes (la del reloj).
    public var timeZoneID: String?

    public init(createdAt: Date, unit: WeightUnit, today: WatchPlannedRoutine?, next: WatchPlannedRoutine?,
                options: WatchOptions? = nil, timeZoneID: String? = nil) {
        self.createdAt = createdAt
        self.unit = unit
        self.today = today
        self.next = next
        self.options = options
        self.timeZoneID = timeZoneID
    }

    /// El calendario de los días del plan: el del iPhone, aunque el reloj haya cambiado de zona en un viaje (m9).
    public var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        if let timeZoneID, let zone = TimeZone(identifier: timeZoneID) { calendar.timeZone = zone }
        return calendar
    }

    /// La rutina que toca el día de `date`: la de hoy si es de ese día; si no, la siguiente si ya llegó su día. Si el plan
    /// es viejo (no se abrió el iPhone en días), la de hoy del plan sigue valiendo: es lo último que se sabe. Los días se
    /// cuentan con el calendario del plan (m9).
    public func routine(on date: Date, calendar: Calendar? = nil) -> WatchPlannedRoutine? {
        switch Self.pick(today: today?.day, next: next?.day, on: date, calendar: calendar ?? self.calendar) {
        case .today: today
        case .next: next
        case nil: nil
        }
    }

    public func encoded() throws -> Data { try WatchJSON.encoder().encode(self) }
    public static func decode(_ data: Data) throws -> WatchPlan { try WatchJSON.decoder().decode(WatchPlan.self, from: data) }
}

// MARK: - Todas tus rutinas en el reloj

/// Todas tus rutinas, ya planeadas por el iPhone (con la progresión y los pesos de la vez pasada), para elegir cualquiera en
/// el reloj, con o sin iPhone.
///
/// Viaja junto al plan en el contexto de la app, en otra clave (`contextKey`) y comprimido (LZFSE): con varias rutinas el
/// JSON pesa decenas de kilobytes y comprimido baja a pocos. Un reloj de antes no lo lee y sigue con la de hoy.
public struct WatchRoutineCatalog: Codable, Hashable, Sendable {
    public static let contextKey = "cenit.rutinas"

    public var createdAt: Date
    /// En el orden de la app (el de Rutinas y programas).
    public var routines: [WatchPlannedRoutine]

    public init(createdAt: Date, routines: [WatchPlannedRoutine]) {
        self.createdAt = createdAt
        self.routines = routines
    }

    public func routine(key: String) -> WatchPlannedRoutine? { routines.first { $0.key == key } }

    /// JSON comprimido (lo que viaja y lo que se guarda en el reloj).
    public func compressed() throws -> Data {
        try (WatchJSON.encoder().encode(self) as NSData).compressed(using: .lzfse) as Data
    }

    public static func decompress(_ data: Data) throws -> WatchRoutineCatalog {
        let json = try (data as NSData).decompressed(using: .lzfse) as Data
        return try WatchJSON.decoder().decode(WatchRoutineCatalog.self, from: json)
    }
}

/// La lista de rutinas del reloj («Tus rutinas»): la de hoy primero, marcada «hoy», y luego las demás en su orden.
public enum WatchRoutineList {
    public struct Row: Hashable, Sendable, Identifiable {
        public var key: String
        public var name: String
        /// `TrainingType.rawValue`: el tinte de la fila es el del tipo de la rutina.
        public var trainingType: String
        public var isToday: Bool
        public var id: String { key }
    }

    /// Las filas. Sin catálogo (un iPhone de antes), las del plan: la de hoy y la siguiente.
    public static func rows(plan: WatchPlan?, catalog: WatchRoutineCatalog?, now: Date, language: String? = nil) -> [Row] {
        let today = plan.flatMap { plan in plan.today.flatMap { plan.calendar.isDate($0.day, inSameDayAs: now) ? $0 : nil } }
        var routines: [WatchPlannedRoutine] = []
        if let today { routines.append(today) }
        routines += catalog?.routines ?? [plan?.today, plan?.next].compactMap { $0 }
        var seen = Set<String>()
        return routines.compactMap { routine in
            guard seen.insert(routine.key).inserted else { return nil }
            let name = language.flatMap { routine.names?.routine?.name(in: $0) } ?? routine.name
            return Row(key: routine.key, name: name, trainingType: routine.trainingType, isToday: routine.key == today?.key)
        }
    }

    /// La rutina que se empieza: la elegida (la del plan si es la misma, que es la más fresca; si no, la del catálogo) o,
    /// sin elegir, la que toca hoy (`WatchPlan.routine(on)`). `done` son las rutinas que el reloj ya hizo solo (clave y
    /// cuándo). Si la que toca es de un día anterior y ya se hizo, sigue la siguiente del plan (si la trae y no se hizo
    /// también).
    public static func routine(chosen key: String?, plan: WatchPlan?, catalog: WatchRoutineCatalog?, on date: Date,
                               done: [String: Date] = [:]) -> WatchPlannedRoutine? {
        if let key {
            if let today = plan?.today, today.key == key { return today }
            if let next = plan?.next, next.key == key { return next }
            if let found = catalog?.routine(key: key) { return found }
        }
        guard let picked = plan?.routine(on: date) ?? catalog?.routines.first else { return nil }
        if let plan, isDone(picked, done: done), let next = plan.next, next.key != picked.key, !isDone(next, done: done) {
            return next
        }
        return picked
    }

    /// La rutina es de un día anterior a `date` (el plan es viejo: no se abrió el iPhone en días).
    public static func isStale(_ routine: WatchPlannedRoutine, on date: Date, calendar: Calendar = .current) -> Bool {
        !calendar.isDate(routine.day, inSameDayAs: date) && routine.day < date
    }

    /// El reloj ya la hizo solo desde el día en que tocaba.
    public static func isDone(_ routine: WatchPlannedRoutine, done: [String: Date]) -> Bool {
        guard let at = done[routine.key] else { return false }
        return at >= routine.day
    }
}
