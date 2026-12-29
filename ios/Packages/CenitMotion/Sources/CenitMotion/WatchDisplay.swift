import Foundation
import CenitCore

/// La ficha del iPhone, ya localizada y resumida para la muñeca. El video permanece en el teléfono.
/// CAMBIAR-A: un ejercicio por el que se puede cambiar el de ahora, con el peso que propone el iPhone (kilos).
public struct WatchSwap: Codable, Hashable, Sendable, Identifiable {
    public var key: String
    public var name: String
    /// Nil: no se sabe (se elige con la corona), o es con tu peso.
    public var weight: Double?
    public var reps: Int
    public var isBodyweight: Bool?
    /// La última vez que lo hiciste.
    public var last: WatchLoad?
    public var id: String { key }

    public init(key: String, name: String, weight: Double?, reps: Int, isBodyweight: Bool? = nil, last: WatchLoad? = nil) {
        self.key = key
        self.name = name
        self.weight = weight
        self.reps = reps
        self.isBodyweight = isBodyweight
        self.last = last
    }
}

public struct WatchExerciseDetail: Codable, Hashable, Sendable {
    public var technique: [String]
    public var muscle: String
    public var equipment: String
    public var last: String?
    public var best: String?
    /// Solo el teléfono conoce la carga de ambas series antes de redondear para mostrar.
    public var lastIsRecord: Bool?
    public var note: String?
    public var hasVideo: Bool
    public var alternatives: [String]
    public var history: [String]
    public var figurePNG: Data?
    public var oneRepMax: String?
    public var change30Days: String?
    /// CAMBIAR-A: por cuáles se cambia desde el reloj. Nil: un iPhone de antes (solo sus nombres, en `alternatives`).
    public var swaps: [WatchSwap]?
    /// DISCOS-A: los discos del gimnasio, solo en ejercicios con barra. Con ellos el reloj arma «25 + 20 por lado».
    public var plates: [PlateStock]?
    public var plateUnit: WeightUnit?

    public init(technique: [String], muscle: String, equipment: String, last: String?, best: String?, note: String?,
                hasVideo: Bool, alternatives: [String] = [], history: [String] = [], figurePNG: Data? = nil,
                oneRepMax: String? = nil, change30Days: String? = nil) {
        self.technique = technique
        self.muscle = muscle
        self.equipment = equipment
        self.last = last
        self.best = best
        self.note = note
        self.hasVideo = hasVideo
        self.alternatives = alternatives
        self.history = history
        self.figurePNG = figurePNG
        self.oneRepMax = oneRepMax
        self.change30Days = change30Days
    }
}

/// Peso (kilos, lo guardado) y reps.
public struct WatchLoad: Codable, Hashable, Sendable {
    public var weight: Double
    public var reps: Int

    public init(weight: Double, reps: Int) {
        self.weight = weight
        self.reps = reps
    }

    public init(_ performance: SetPerformance) {
        self.init(weight: performance.weight, reps: performance.reps)
    }
}

/// Lo que dibujan las pantallas del reloj (Apple Watch v1), como datos: el reloj localiza al dibujar.
///
/// Sale igual de la sesión del iPhone (viaja en `WatchSessionState.display`) y de la sesión que el reloj lleva solo, sin
/// iPhone (`OfflineWorkout`): las dos pasan por `make(session:…)`, así que las pantallas no distinguen de dónde vino.
public struct WatchSetDisplay: Codable, Hashable, Sendable {
    public enum Phase: String, Codable, Hashable, Sendable {
        /// En serie: "Serie 3 de 3", el peso y "Hecha".
        case working
        /// Descansando: la cuenta atrás, "+30 s" y "Saltar". La serie y el ejercicio son los que siguen.
        case resting
        /// Ya no queda nada.
        case finished
        /// Libre: no hay serie que toque; se elige el ejercicio que sigue (o se termina).
        case choosing
    }

    /// Un punto de la fila de series del ejercicio.
    public enum Dot: String, Codable, Hashable, Sendable {
        case done, current, pending
    }

    public struct Rest: Codable, Hashable, Sendable {
        public var startedAt: Date
        /// Nil: descanso manual, cuenta hacia arriba.
        public var endsAt: Date?

        public init(startedAt: Date, endsAt: Date?) {
            self.startedAt = startedAt
            self.endsAt = endsAt
        }

        public var total: TimeInterval? { endsAt.map { $0.timeIntervalSince(startedAt) } }

        /// Lo que falta (nunca negativo). Nil sin fin.
        public func remaining(at date: Date) -> TimeInterval? {
            endsAt.map { max(0, $0.timeIntervalSince(date)) }
        }

        /// Qué fracción va (0 a 1). Sin fin, 0.
        public func fraction(at date: Date) -> Double {
            guard let total, total > 0 else { return 0 }
            return min(max(date.timeIntervalSince(startedAt) / total, 0), 1)
        }
    }

    /// El tipo de entrenamiento (`TrainingType.rawValue` de CenitDesign): el color del punto, del tinte y del descanso.
    public var trainingType: String
    public var phase: Phase
    /// El reloj de la sesión corre desde aquí (el inicio más las pausas) y se detiene en `clockPausedAt`.
    public var clockStart: Date
    public var clockPausedAt: Date?
    /// En serie, el ejercicio de ahora; en descanso, el que sigue.
    public var exercise: String
    public var exerciseID: String?
    public var exerciseDetail: WatchExerciseDetail?
    /// La serie (desde 1, con el calentamiento) y cuántas tiene el ejercicio.
    public var setNumber: Int
    public var setCount: Int
    /// El ejercicio (bloque) i de n: "Sin iPhone 2/5".
    public var exerciseNumber: Int
    public var exerciseCount: Int
    public var dots: [Dot]
    /// Lo que toca levantar.
    public var load: WatchLoad
    /// Serie por tiempo: sus segundos (no hay peso ni reps que contar).
    public var seconds: Int?
    /// La mejor serie de la vez pasada: "Antes 32 × 10".
    public var lastTime: WatchLoad?
    public var unit: WeightUnit
    public var rest: Rest?
    /// La serie de la que se habla (la que toca).
    public var ref: SetRef?
    /// El tipo de la serie (`SetKind.rawValue`): calentamiento, drop, AMRAP…. Nil: normal.
    public var setKind: String?
    /// Con lo que hay en la placa, la serie rompería un récord. Lo decide el iPhone (`recordPreview`).
    public var recordPossible: Bool?
    /// La serie que acaba de romper un récord: el reloj lo celebra una vez.
    public var recordSet: SetRef?
    /// Lo que tenía el récord antes («antes 34 × 8»). Un reloj de antes lo ignora.
    public var recordBefore: SetPerformance?
    /// Las zonas de pulso de Salud. Nil sin zonas.
    public var zones: HeartRateZones?
    /// La rutina en la muñeca: cada ejercicio con sus series hechas.
    public var exercises: [ExerciseRow]?
    /// Al terminar: lo hecho.
    public var summary: Summary?

    // MARK: y rework del reloj

    /// «−30» todavía quita algo (`RestPlan.canShorten`: falta tiempo y una pesada no baja de 2:00). Nil: un iPhone de antes
    /// (el reloj lo deja prendido).
    public var canShortenRest: Bool?
    /// La misma regla que usa el iPhone para mostrar el cambio de tiempo en el reloj antes de su confirmación.
    public var restPlan: RestPlan?

    /// Si «−30» quita algo a esta hora. Con iPhone, `canShortenRest` es de cuando mandó el estado y puede haber pasado ya.
    public func shortensRest(at date: Date) -> Bool? {
        guard canShortenRest != false, let restPlan, let rest else { return canShortenRest }
        return clockPausedAt == nil && restPlan.canShorten(elapsed: date.timeIntervalSince(rest.startedAt))
    }
    /// Descanso por pulso: la meta y el mínimo. Nil: por tiempo, abierto o sin iPhone (sin iPhone va por tiempo).
    public var pulseRest: PulseRest?
    /// Drop: los pesos de cada tramo (34, 26, 18) y el tramo de ahora (desde 0). Nil: no es drop.
    public var dropWeights: [Double]?
    public var dropStep: Int?
    /// Un lado (`SetSide.rawValue`): el lado que toca. Nil: no es por lado.
    public var side: String?
    /// Superserie: «A1» y lo que sigue sin descanso. Nil: no es superserie.
    public var superset: Superset?
    /// Libre: los ejercicios para elegir (los que más haces, con su última serie).
    public var freeChoices: [FreeChoice]?
    /// Es una sesión libre (sin rutina).
    public var isFree: Bool?
    /// Falta elegir el peso (un básico de Libre sin carga previa): la pantalla no dice «0 kg» como si fuera un dato. Nil o
    /// falso: el peso es el que se ve.
    public var needsWeight: Bool?
    /// El salto del peso de este ejercicio en el iPhone (kilos): mancuernas de 2 en 2, barra con el disco más chico, máquina
    /// con su placa. La corona salta lo mismo. Nil: 2.5 kg o 5 lb.
    public var weightStep: Double?
    /// El descanso iba por pulso y, sin iPhone, va por su tiempo de respaldo. La pantalla lo dice. Nil: no.
    public var pulseFallback: Bool?
    /// En el descanso, el peso que el iPhone propone para la serie que sigue. Se acepta con `WatchAction.setWeight`. Nil:
    /// nada que proponer, o un iPhone de antes.
    public var offer: Offer?

    public struct Offer: Codable, Hashable, Sendable {
        /// En kilos.
        public var weight: Double
        /// La serie salió más pesada de lo buscado (baja). Si no, sobraron muchas reps (sube).
        public var harder: Bool

        public init(weight: Double, harder: Bool) {
            self.weight = weight
            self.harder = harder
        }
    }

    /// Descanso por pulso: el número es el pulso y el aro se llena al acercarse a la meta.
    public struct PulseRest: Codable, Hashable, Sendable {
        /// La meta, en lpm («baja a 110»).
        public var target: Int
        /// Lo mínimo que se descansa aunque el pulso ya haya bajado.
        public var minimumSeconds: Int
        /// El tope del descanso. Opcional para estados enviados por un iPhone anterior.
        public var maximumSeconds: Int?
        /// El pulso al empezar el descanso (el aro va de ahí a la meta). Nil: se toma el primero que llegue.
        public var peak: Int?

        public init(target: Int, minimumSeconds: Int, maximumSeconds: Int? = nil, peak: Int? = nil) {
            self.target = target
            self.minimumSeconds = minimumSeconds
            self.maximumSeconds = maximumSeconds
            self.peak = peak
        }

        /// Qué tan cerca está el pulso de la meta (0 al empezar, 1 al llegar).
        public func fraction(bpm: Double, peak fallback: Double?) -> Double {
            let top = Double(peak ?? Int((fallback ?? bpm).rounded()))
            let goal = Double(target)
            guard top > goal else { return bpm <= goal ? 1 : 0 }
            return min(max((top - bpm) / (top - goal), 0), 1)
        }
    }

    /// Superserie: «A1 · 2 de 3» y, si sigue sin descanso, «Hecha · a A2».
    public struct Superset: Codable, Hashable, Sendable {
        /// «A1».
        public var label: String
        /// Lo que sigue sin descanso: «A2», el ejercicio y su carga. Nil: después toca descansar.
        public var next: String?
        public var nextName: String?
        public var nextLoad: WatchLoad?

        public init(label: String, next: String? = nil, nextName: String? = nil, nextLoad: WatchLoad? = nil) {
            self.label = label
            self.next = next
            self.nextName = nextName
            self.nextLoad = nextLoad
        }
    }

    /// Un ejercicio para elegir en Libre: su clave, su nombre y la última serie.
    public struct FreeChoice: Codable, Hashable, Sendable, Identifiable {
        public var key: String
        public var name: String
        public var last: WatchLoad?
        /// Propuesta para empezar, separada de la última serie registrada. Nil en versiones anteriores.
        public var target: SetSpec?
        public var exerciseDetail: WatchExerciseDetail?

        public init(key: String, name: String, last: WatchLoad? = nil, target: SetSpec? = nil,
                    exerciseDetail: WatchExerciseDetail? = nil) {
            self.key = key
            self.name = name
            self.last = target?.kind.isTimed == true ? nil : last
            self.target = target
            self.exerciseDetail = exerciseDetail
            self.exerciseDetail?.note = nil
        }

        public var id: String { key }
    }

    /// La clave de la sesión libre (la misma del iPhone: sin rutina).
    public static let freeRoutineKey = ""

    /// El tramo del drop que sigue después del de ahora, si queda («Bajar a 18»).
    public var nextDropWeight: Double? {
        guard let dropWeights, let step = dropStep, step + 1 < dropWeights.count else { return nil }
        return dropWeights[step + 1]
    }

    /// "Terminaste": las series de trabajo, el volumen (kilos) y los récords.
    public struct Summary: Codable, Hashable, Sendable {
        public var sets: Int
        public var volume: Double
        /// Cuántas series rompieron récord (lo cuenta el iPhone; sin iPhone, nil).
        public var records: Int?
        /// Los récords por nombre, con la mejor serie de cada ejercicio («Press banca 36 × 8»). Sin iPhone, nil.
        public var recordLines: [RecordLine]?

        /// Un récord del resumen.
        public struct RecordLine: Codable, Hashable, Sendable {
            public var name: String
            public var load: WatchLoad
            public var exerciseID: String?

            public init(name: String, load: WatchLoad, exerciseID: String? = nil) {
                self.name = name
                self.load = load
                self.exerciseID = exerciseID
            }
        }

        public init(sets: Int, volume: Double, records: Int? = nil) {
            self.sets = sets
            self.volume = volume
            self.records = records
        }

        public init(_ session: WorkoutSession) {
            let volume = session.logs.filter(\.kind.isWorking).reduce(0.0) { $0 + $1.volume }
            self.init(sets: session.logs.filter { $0.kind.isWorking }.count, volume: volume)
        }
    }

    /// Un renglón de la rutina en el reloj: "Press inclinado 2/3".
    public struct ExerciseRow: Codable, Hashable, Sendable, Identifiable {
        public var slot: String
        public var name: String
        public var done: Int
        public var total: Int
        /// Es el de ahora.
        public var isCurrent: Bool

        public var exerciseID: String?

        public init(slot: String, name: String, done: Int, total: Int, isCurrent: Bool, exerciseID: String? = nil) {
            self.slot = slot
            self.exerciseID = exerciseID
            self.name = name
            self.done = done
            self.total = total
            self.isCurrent = isCurrent
        }

        public var id: String { slot }
        public var isComplete: Bool { total > 0 && done >= total }
    }

    public init(trainingType: String, phase: Phase, clockStart: Date, clockPausedAt: Date? = nil, exercise: String,
                exerciseID: String? = nil, setNumber: Int, setCount: Int, exerciseNumber: Int, exerciseCount: Int, dots: [Dot],
                load: WatchLoad, seconds: Int? = nil, lastTime: WatchLoad? = nil, unit: WeightUnit = .kilograms, rest: Rest? = nil,
                ref: SetRef? = nil) {
        self.trainingType = trainingType
        self.phase = phase
        self.clockStart = clockStart
        self.clockPausedAt = clockPausedAt
        self.exercise = exercise
        self.exerciseID = exerciseID
        self.setNumber = setNumber
        self.setCount = setCount
        self.exerciseNumber = exerciseNumber
        self.exerciseCount = exerciseCount
        self.dots = dots
        self.load = load
        self.seconds = seconds
        self.lastTime = lastTime
        self.unit = unit
        self.rest = rest
        self.ref = ref
    }

    /// El tipo de la serie.
    public var kind: SetKind { setKind.flatMap(SetKind.init(rawValue:)) ?? .normal }

    /// La zona (1 a 5) de un pulso, con las zonas de Salud. Nil sin zonas.
    public func zone(of bpm: Double) -> Int? {
        zones?.zone(of: bpm)
    }

    /// Lo que sube respecto a la vez pasada (la misma regla de la Live Activity).
    public enum Delta: Hashable, Sendable {
        case weight(Double)
        case reps(Int)
    }

    /// Sube el peso, o con el mismo peso suben las reps. Si no sube nada, nil.
    public var delta: Delta? {
        guard let lastTime, seconds == nil else { return nil }
        if load.weight > lastTime.weight { return .weight(load.weight - lastTime.weight) }
        if load.weight == lastTime.weight, load.reps > lastTime.reps { return .reps(load.reps - lastTime.reps) }
        return nil
    }

    /// El tiempo de la sesión hasta `date` (sin pausas).
    public func elapsed(at date: Date) -> TimeInterval {
        max(0, (clockPausedAt ?? date).timeIntervalSince(clockStart))
    }

    /// Arma lo que se muestra a partir de la sesión.
    /// - Parameters:
    /// - draft: lo que va a levantar (el iPhone deja editarlo antes de marcar); nil toma lo planeado. En una serie por
    /// tiempo, su peso es el de la serie ("peso y tiempo", el paseo del granjero) y sus reps no cuentan.
    ///   - draftSeconds: en una serie por tiempo, los segundos de la placa del iPhone; nil toma los planeados.
    ///   - rest: el descanso en curso; con él, la fase es `resting` y la serie es la que sigue.
    ///   - lastTimes: la mejor serie de la vez pasada por ejercicio del catálogo.
    public static func make(session: WorkoutSession, trainingType: String, unit: WeightUnit, lastTimes: [String: WatchLoad],
                            draft: WatchLoad? = nil, draftSeconds: Int? = nil, rest: Rest? = nil) -> WatchSetDisplay {
        let clockStart = session.startedAt.addingTimeInterval(session.pausedSeconds)
        let blocks = session.blocks
        let isFree = session.routineID == freeRoutineKey
        if isFree, session.current == nil, session.endedAt == nil {
            // Libre: sin serie que toque, se elige el siguiente ejercicio (o se termina).
            var display = WatchSetDisplay(trainingType: trainingType, phase: .choosing, clockStart: clockStart,
                                          clockPausedAt: session.pausedAt, exercise: session.routineName, setNumber: 0, setCount: 0,
                                          exerciseNumber: blocks.count, exerciseCount: blocks.count, dots: [],
                                          load: WatchLoad(weight: 0, reps: 0), unit: unit)
            display.exercises = rows(session, current: nil)
            display.isFree = true
            return display
        }
        guard let ref = session.current, let exercise = session.exercise(ref.slot), let spec = session.spec(ref) else {
            let last = session.exercises.last
            return WatchSetDisplay(trainingType: trainingType, phase: .finished, clockStart: clockStart,
                                   clockPausedAt: session.endedAt ?? session.pausedAt, exercise: last?.name ?? session.routineName,
                                   exerciseID: last?.exerciseID, setNumber: last?.sets.count ?? 0, setCount: last?.sets.count ?? 0,
                                   exerciseNumber: blocks.count, exerciseCount: blocks.count, dots: [],
                                   load: WatchLoad(weight: 0, reps: 0), unit: unit)
                .with(summary: Summary(session))
        }
        let dots: [Dot] = exercise.sets.indices.map { index in
            let setRef = SetRef(slot: exercise.id, index: index)
            switch session.status(of: setRef) {
            case .done: return .done
            case .current: return .current
            case .pending, .skipped: return .pending
            }
        }
        let block = blocks.firstIndex { $0.contains(ref.slot) } ?? 0
        let load = draft ?? WatchLoad(weight: session.currentWeight ?? spec.weight, reps: spec.reps ?? 0)
        return WatchSetDisplay(trainingType: trainingType, phase: rest == nil ? .working : .resting, clockStart: clockStart,
                               clockPausedAt: session.pausedAt, exercise: exercise.name, exerciseID: exercise.exerciseID,
                               setNumber: ref.index + 1, setCount: exercise.sets.count, exerciseNumber: block + 1,
                               exerciseCount: blocks.count, dots: dots,
                               // Por tiempo, el peso viaja en `load` (con reps en 0) y los segundos aparte. El reloj dibuja
                               // los segundos y no lee `load` en estas series, así que uno de antes no cambia.
                               load: spec.kind.isTimed ? WatchLoad(weight: draft?.weight ?? spec.weight, reps: 0) : load,
                               seconds: spec.kind.isTimed ? (draftSeconds ?? spec.seconds ?? 0) : nil,
                               lastTime: lastTimes[exercise.exerciseID], unit: unit, rest: rest, ref: ref)
            .with(kind: spec.kind, exercises: rows(session, current: ref.slot))
            .with(spec: spec, session: session, ref: ref, lastTimes: lastTimes, isFree: isFree)
    }

    /// Lo que sale de la sesión: el drop, el lado y la superserie.
    private func with(spec: SetSpec, session: WorkoutSession, ref: SetRef, lastTimes: [String: WatchLoad],
                      isFree: Bool) -> WatchSetDisplay {
        var display = self
        if isFree { display.isFree = true }
        if spec.kind == .drop, !spec.dropWeights.isEmpty {
            display.dropWeights = [spec.weight] + spec.dropWeights
            display.dropStep = session.currentSegment
        }
        if spec.kind == .unilateral { display.side = spec.side.rawValue }
        display.superset = Self.superset(session: session, ref: ref, resting: rest != nil)
        return display
    }

    /// «A1» (la letra es la superserie, el número el ejercicio dentro de ella) y lo que sigue sin descanso.
    static func superset(session: WorkoutSession, ref: SetRef, resting: Bool) -> Superset? {
        let blocks = session.blocks
        guard let block = blocks.firstIndex(where: { $0.contains(ref.slot) }), blocks[block].count > 1,
              let member = blocks[block].firstIndex(of: ref.slot) else { return nil }
        let letter = blocks[..<block].filter { $0.count > 1 }.count
        let letters = Array("ABCDEFGHIJ")
        let prefix = String(letters[min(letter, letters.count - 1)])
        var superset = Superset(label: "\(prefix)\(member + 1)")
        guard !resting, case .supersetNoRest(let next) = session.nextStep,
              let nextMember = blocks[block].firstIndex(of: next.ref.slot), let nextExercise = session.exercise(next.ref.slot),
              let nextSpec = session.spec(next.ref) else { return superset }
        superset.next = "\(prefix)\(nextMember + 1)"
        superset.nextName = nextExercise.name
        superset.nextLoad = WatchLoad(weight: nextSpec.weight, reps: nextSpec.reps ?? 0)
        return superset
    }

    /// Los ejercicios de la sesión con lo hecho (las series saltadas no cuentan como hechas).
    static func rows(_ session: WorkoutSession, current: String?) -> [ExerciseRow] {
        session.exercises.map { exercise in
            let done = exercise.sets.indices.filter { session.status(of: SetRef(slot: exercise.id, index: $0)) == .done }.count
            return ExerciseRow(slot: exercise.id, name: exercise.name, done: done, total: exercise.sets.count,
                               isCurrent: exercise.id == current, exerciseID: exercise.exerciseID)
        }
    }

    private func with(summary: Summary) -> WatchSetDisplay {
        var display = self
        display.summary = summary
        return display
    }

    private func with(kind: SetKind, exercises: [ExerciseRow]) -> WatchSetDisplay {
        var display = self
        display.setKind = kind == .normal ? nil : kind.rawValue
        display.exercises = exercises
        return display
    }
}

// MARK: - Reglas de las orillas

extension WatchSetDisplay {
    /// Las series hechas y las de toda la rutina, para "Llevas 12 de 16 series" al confirmar "Terminar". Nil sin la lista.
    public var setsProgress: (done: Int, total: Int)? {
        guard let exercises, !exercises.isEmpty else { return nil }
        return (exercises.reduce(0) { $0 + $1.done }, exercises.reduce(0) { $0 + $1.total })
    }
}

/// Fuera del entrenamiento: qué ofrece el reloj.
public enum WatchIdle {
    /// "Empezar" solo aparece si hay una rutina que empezar: sin rutina, el reloj solo pide abrir el iPhone.
    public static func offersStart(hasRoutine: Bool) -> Bool { hasRoutine }

    /// Cuántas páginas hay para deslizar y cuál es la de ahora: controles, la sesión y, entrenando con lista, la rutina.
    public static func pages(showsRoutine: Bool) -> Int { showsRoutine ? 3 : 2 }
}

/// La corona sobre el peso salta como el iPhone en ese ejercicio y cuenta pasos desde el peso de ahora, así el primer giro
/// siempre es un paso entero (antes, con un peso fuera de la cuadrícula, saltaba en décimas).
public enum CrownWeight {
    static let kilogramsPerPound = 0.45359237

    /// El paso en la unidad que se ve. En libras se redondea a una libra entera (2.27 kg → 5 lb).
    public static func step(kilograms: Double?, pounds: Bool) -> Double {
        guard let kilograms, kilograms > 0 else { return pounds ? 5 : 2.5 }
        if pounds { return max(1, (kilograms / kilogramsPerPound).rounded()) }
        return (kilograms * 100).rounded() / 100
    }

    /// El peso tras `notches` pasos de la corona desde `start` (en la unidad que se ve). No cruza el cero: un peso no se
    /// vuelve ayuda, y la ayuda de la máquina (negativa) llega hasta «sin ayuda».
    public static func value(start: Double, notches: Double, step: Double) -> Double {
        let value = ((start + notches.rounded() * step) * 100).rounded() / 100
        return start < 0 ? min(0, value) : max(0, value)
    }

    /// Hasta dónde gira la corona desde `start`.
    public static func notches(start: Double, step: Double) -> ClosedRange<Double> {
        start < 0 ? -1000...(-start / step).rounded(.up) : -(start / step).rounded(.down)...1000
    }
}
