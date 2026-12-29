import ActivityKit
import CenitDesign
import Foundation

/// La Live Activity de una sesión en curso (pantalla bloqueada y Dynamic Island).
///
/// Lo fijo de la sesión va en los atributos; lo que cambia con cada serie, en `ContentState`.
/// Todo son datos, nunca textos armados: la extensión localiza al dibujar (es base, en).
/// ActivityKit limita atributos más estado a 4 KB; `ContentState` se mantiene chico (ver `maxPulseSamples`).
public struct CenitActivityAttributes: ActivityAttributes, Sendable {
    /// "Empuje B".
    public var routineName: String
    /// El color de la actividad es el tipo de entrenamiento.
    public var trainingType: TrainingType
    /// Cuándo empezó la sesión. El reloj de la cabecera corre desde aquí, o desde `ContentState.clockStart` si hubo pausas.
    public var startedAt: Date
    /// Unidad de peso de la persona al empezar. La que manda es la del estado (`ContentState.weightUnit`), que sigue a los
    /// ajustes si cambian a media sesión.
    public var weightUnit: WeightUnit

    public init(routineName: String, trainingType: TrainingType, startedAt: Date, weightUnit: WeightUnit = .kilograms) {
        self.routineName = routineName
        self.trainingType = trainingType
        self.startedAt = startedAt
        self.weightUnit = weightUnit
    }

    public enum WeightUnit: String, Codable, Hashable, Sendable {
        case kilograms, pounds

        public var unit: UnitMass { self == .pounds ? .pounds : .kilograms }
    }

    public struct ContentState: Codable, Hashable, Sendable {
        /// Lo que se está haciendo: la serie o el descanso que le sigue.
        public enum Phase: String, Codable, Hashable, Sendable {
            /// En serie: el botón principal es "Hecha · 34 × 10".
            case working
            /// En descanso: el botón principal es "Saltar descanso".
            case resting
        }

        /// Cómo termina el descanso.
        public enum RestKind: String, Codable, Hashable, Sendable {
            /// Por tiempo: cuenta regresiva hasta `Rest.endsAt`.
            case time
            /// Por pulso: termina cuando el pulso baja a la meta (o al máximo, `Rest.endsAt`).
            case heartRate
        }

        /// Peso y reps. **El peso va en kilos** (lo guardado); la placa lo muestra en `weightUnit`.
        public struct Load: Codable, Hashable, Sendable {
            public var weight: Double
            public var reps: Int
            public init(weight: Double, reps: Int) {
                self.weight = weight
                self.reps = reps
            }
        }

        public struct Rest: Codable, Hashable, Sendable {
            public var kind: RestKind
            public var startedAt: Date
            /// Fin del descanso por tiempo; con pulso, el máximo. `nil`: descanso manual, cuenta hacia arriba.
            public var endsAt: Date?
            /// Pulso actual, meta y pico de la serie (lpm).
            public var heartRate: Int?
            public var heartRateGoal: Int?
            public var heartRatePeak: Int?
            /// El pulso desde el pico hasta ahora, para la curva. Máximo `maxPulseSamples`.
            public var heartRateSamples: [Int]
            public var minimumSeconds: Int?
            /// La última actualización ya cruzó el mínimo, aunque la lectura de pulso siga igual.
            public var minimumReached: Bool?
            public var usesPulseFallback: Bool?
            public var canShorten: Bool?

            public init(kind: RestKind, startedAt: Date, endsAt: Date?, heartRate: Int? = nil, heartRateGoal: Int? = nil,
                        heartRatePeak: Int? = nil, heartRateSamples: [Int] = [], minimumSeconds: Int? = nil,
                        usesPulseFallback: Bool? = nil, canShorten: Bool? = nil, minimumReached: Bool? = nil) {
                self.kind = kind
                self.startedAt = startedAt
                self.endsAt = endsAt
                self.heartRate = heartRate
                self.heartRateGoal = heartRateGoal
                self.heartRatePeak = heartRatePeak
                self.heartRateSamples = ContentState.downsample(heartRateSamples)
                self.minimumSeconds = minimumSeconds
                self.minimumReached = minimumReached
                self.usesPulseFallback = usesPulseFallback
                self.canShorten = canShorten
            }

            /// El intervalo del temporizador, si tiene fin.
            public var interval: ClosedRange<Date>? {
                guard let endsAt, endsAt > startedAt else { return nil }
                return startedAt...endsAt
            }
        }

        /// Lo que sigue ("Sigue").
        public enum Next: Codable, Hashable, Sendable {
            /// Otra serie del mismo ejercicio: "Serie 3 · Press inclinado", "34 × 10".
            case set(number: Int, exercise: String, load: Load)
            /// Otro ejercicio: "Elevaciones laterales", "3 × 12 · 8 kg".
            case exercise(name: String, sets: Int, load: Load)
            /// Es lo último de la sesión.
            case finish
        }

        /// Puntos de pulso que se guardan como máximo (la curva no necesita más y el estado debe pesar poco).
        public static let maxPulseSamples = 16

        public var exercise: String
        /// La clave del ejercicio (`Exercise.key`): la Live Activity dibuja su figura (encuadre cerrado). Nil en un estado
        /// viejo o en un ejercicio propio: el pictograma de respaldo.
        public var exerciseKey: String?
        /// La serie i de k (desde 1). En descanso, la que se acaba de hacer.
        public var set: Int
        public var setCount: Int
        /// Lo que toca levantar en esta serie (o, en descanso, lo que se hizo).
        public var load: Load
        public var rir: Int?
        /// La vez pasada, para "La vez pasada 32 × 10 · sube +2 kg".
        public var lastTime: Load?
        public var phase: Phase
        /// Solo en descanso.
        public var rest: Rest?
        public var next: Next
        /// Series hechas de la sesión: "7 de 19 series".
        public var setsDone: Int
        public var setsTotal: Int
        /// La barra de avance por ejercicio, y cuál es el de ahora.
        public var exercises: [ActivityExerciseProgress]
        public var currentExercise: Int
        /// El ancla del reloj de la sesión: el inicio más lo que duraron las pausas. Así `Text(timerInterval:)` corre solo
        /// sin contar las pausas y sin actualizar cada segundo. Nil: `startedAt` de los atributos.
        public var clockStart: Date?
        /// En pausa desde aquí: el reloj se detiene en `clockPausedAt − clockStart`.
        public var clockPausedAt: Date?
        /// Kilos o libras: cómo se muestran los pesos (que vienen en kilos). Nil: la de los atributos.
        public var weightUnit: WeightUnit?
        /// La serie que toca pide peso y no tiene (primera vez): "Hecha" no puede marcar un 0, así que el botón abre la
        /// app en esa serie con el teclado del peso ("Elige el peso"). Nil en un estado viejo: no hace falta.
        public var needsWeight: Bool?
        /// El descanso acaba de terminar solo y esta serie aún no se hace: la placa lo dice primero («Se acabó el descanso»).
        /// Nil en un estado viejo.
        public var restEnded: Bool?
        /// Ejercicio de peso corporal: 0 es «Tu peso», más es lastre y menos es ayuda (no «0 kg»). Nil en un estado viejo.
        public var isBodyweight: Bool?

        public init(exercise: String, exerciseKey: String? = nil, set: Int, setCount: Int, load: Load, rir: Int? = nil, lastTime: Load? = nil,
                    phase: Phase, rest: Rest? = nil, next: Next, setsDone: Int, setsTotal: Int,
                    exercises: [ActivityExerciseProgress], currentExercise: Int, clockStart: Date? = nil,
                    clockPausedAt: Date? = nil, weightUnit: WeightUnit? = nil, needsWeight: Bool = false,
                    restEnded: Bool = false, isBodyweight: Bool = false) {
            self.exercise = exercise
            self.exerciseKey = exerciseKey
            self.set = set
            self.setCount = setCount
            self.load = load
            self.rir = rir
            self.lastTime = lastTime
            self.phase = phase
            self.rest = phase == .resting ? rest : nil
            self.next = next
            self.setsDone = setsDone
            self.setsTotal = setsTotal
            self.exercises = exercises
            self.currentExercise = currentExercise
            self.clockStart = clockStart
            self.clockPausedAt = clockPausedAt
            self.weightUnit = weightUnit
            self.needsWeight = phase == .working && needsWeight ? true : nil
            self.restEnded = phase == .working && restEnded ? true : nil
            self.isBodyweight = isBodyweight ? true : nil
        }

        /// El botón principal abre la app para elegir el peso en lugar de marcar la serie.
        public var opensWeightKeypad: Bool { phase == .working && needsWeight == true }

        /// La unidad con que se muestran los pesos.
        public func shownUnit(_ attributes: CenitActivityAttributes) -> WeightUnit { weightUnit ?? attributes.weightUnit }

        /// Desde dónde corre el reloj de la sesión.
        public func sessionClockStart(_ attributes: CenitActivityAttributes) -> Date { clockStart ?? attributes.startedAt }

        /// Tiempo de la sesión en `date`, sin las pausas.
        public func sessionElapsed(_ attributes: CenitActivityAttributes, at date: Date) -> TimeInterval {
            max(0, (clockPausedAt ?? date).timeIntervalSince(sessionClockStart(attributes)))
        }

        /// Series hechas del ejercicio de ahora (los puntos y el anillo): en serie, las anteriores; en descanso, incluida esta.
        public var exerciseSetsDone: Int {
            min(max(phase == .resting ? set : set - 1, 0), setCount)
        }

        /// Lo que cambia respecto a la vez pasada.
        public enum Delta: Hashable, Sendable {
            case weight(Double)
            case reps(Int)
        }

        /// Sube el peso, o con el mismo peso suben las reps. Si no sube nada, `nil`.
        public var delta: Delta? {
            guard let lastTime else { return nil }
            if load.weight > lastTime.weight { return .weight(load.weight - lastTime.weight) }
            if load.weight == lastTime.weight, load.reps > lastTime.reps { return .reps(load.reps - lastTime.reps) }
            return nil
        }

        /// Deja como mucho `maxPulseSamples` puntos, repartidos de forma pareja y siempre con el primero y el último.
        static func downsample(_ samples: [Int]) -> [Int] {
            let limit = maxPulseSamples
            guard samples.count > limit else { return samples }
            return (0..<limit).map { i in
                samples[Int((Double(i) * Double(samples.count - 1) / Double(limit - 1)).rounded())]
            }
        }
    }
}

// MARK: - Ejemplos

extension CenitActivityAttributes {
    /// Empuje B, empezada hace 31:05.
    public static func sample(now: Date = .now) -> CenitActivityAttributes {
        CenitActivityAttributes(routineName: "Empuje B", trainingType: .empuje, startedAt: now.addingTimeInterval(-(31 * 60 + 5)))
    }
}

extension CenitActivityAttributes.ContentState {
    private static let sampleExercises: (working: [ActivityExerciseProgress], resting: [ActivityExerciseProgress]) = (
        [.init(sets: 4, done: 4), .init(sets: 3, done: 1)] + Array(repeating: ActivityExerciseProgress(sets: 3, done: 0), count: 4),
        [.init(sets: 4, done: 4), .init(sets: 3, done: 2)] + Array(repeating: ActivityExerciseProgress(sets: 3, done: 0), count: 4)
    )

    /// En serie: 34 × 10, RIR 2; la vez pasada 32 × 10; sigue Elevaciones laterales.
    public static var sampleWorking: Self {
        Self(exercise: "Press inclinado", exerciseKey: "incline-db-press", set: 2, setCount: 3, load: .init(weight: 34, reps: 10), rir: 2,
             lastTime: .init(weight: 32, reps: 10), phase: .working,
             next: .exercise(name: "Elevaciones laterales", sets: 3, load: .init(weight: 8, reps: 12)),
             setsDone: 7, setsTotal: 19, exercises: sampleExercises.working, currentExercise: 1)
    }

    /// Descanso por tiempo: pasaron 1:12 de 2:00 (quedan 0:48), pulso 118.
    public static func sampleTimeRest(now: Date = .now) -> Self {
        Self(exercise: "Press inclinado", exerciseKey: "incline-db-press", set: 2, setCount: 3, load: .init(weight: 34, reps: 10), rir: 2,
             lastTime: .init(weight: 32, reps: 10), phase: .resting,
             rest: .init(kind: .time, startedAt: now.addingTimeInterval(-72), endsAt: now.addingTimeInterval(48), heartRate: 118),
             next: .set(number: 3, exercise: "Press inclinado", load: .init(weight: 34, reps: 10)),
             setsDone: 8, setsTotal: 19, exercises: sampleExercises.resting, currentExercise: 1)
    }

    /// Descanso por pulso: baja de 160 a 118, meta 112.
    public static func samplePulseRest(now: Date = .now) -> Self {
        Self(exercise: "Press inclinado", exerciseKey: "incline-db-press", set: 2, setCount: 3, load: .init(weight: 34, reps: 10), rir: 2,
             lastTime: .init(weight: 32, reps: 10), phase: .resting,
             rest: .init(kind: .heartRate, startedAt: now.addingTimeInterval(-64), endsAt: now.addingTimeInterval(176),
                         heartRate: 118, heartRateGoal: 112, heartRatePeak: 160,
                         heartRateSamples: [160, 159, 155, 147, 138, 130, 124, 120, 118], minimumSeconds: 120),
             next: .set(number: 3, exercise: "Press inclinado", load: .init(weight: 34, reps: 10)),
             setsDone: 8, setsTotal: 19, exercises: sampleExercises.resting, currentExercise: 1)
    }
}
