import Foundation

/// El modelo de series: un bosque de árboles de decisión entrenado con las sesiones de RecoFit (Microsoft,
/// CDLA-Permissive-2.0) que dice, cada segundo, qué tan probable es que estés en una serie. Va como JSON en el paquete
/// (`Resources/set-model.json`, lo escribe `ios/Tools/DatosReales/entrenar.py`) y se evalúa aquí, sin Core ML: así corre
/// igual en el reloj y en `swift test`.
public struct SetModel: Codable, Sendable {
    /// Un árbol en arreglos: en el nodo `i`, si `feature[i] < 0` es una hoja con `value[i]`; si no, se va a `left[i]`
    /// cuando la medida es ≤ `threshold[i]`, y a `right[i]` si no.
    public struct Tree: Codable, Sendable {
        public var feature: [Int]
        public var threshold: [Double]
        public var left: [Int]
        public var right: [Int]
        public var value: [Double]

        func predict(_ x: [Double]) -> Double {
            var node = 0
            while feature[node] >= 0 { node = x[feature[node]] <= threshold[node] ? left[node] : right[node] }
            return value[node]
        }
    }

    /// Los nombres de las medidas, en orden (deben ser `SetFeatures.names`).
    public var features: [String]
    public var trees: [Tree]
    /// De dónde salió y cómo le fue en la prueba (texto libre).
    public var notes: String?

    /// La probabilidad (0 a 1) de estar en una serie.
    public func probability(_ x: [Double]) -> Double {
        guard !trees.isEmpty else { return 0 }
        return trees.reduce(0) { $0 + $1.predict(x) } / Double(trees.count)
    }

    /// El modelo que viene con el paquete. Nil si no está o no coincide con las medidas de hoy.
    public static let bundled: SetModel? = {
        guard let url = Bundle.module.url(forResource: "set-model", withExtension: "json"),
              let data = try? Data(contentsOf: url), let model = try? JSONDecoder().decode(SetModel.self, from: data),
              model.features == SetFeatures.names else { return nil }
        return model
    }()
}

/// Fin de serie con el modelo: cada segundo calcula las medidas (`SetFeatures`) y la probabilidad de estar en una serie; la
/// serie empieza tras `startHold` segundos arriba de `startThreshold` y termina tras `endHold` abajo de `endThreshold`. Al
/// cerrar cuenta las reps con `RepCounter` sobre el tramo, como el detector de reglas, y entrega los mismos eventos
/// (`MotionEvent`): `WorkoutManager` puede usar uno u otro.
public struct LearnedSetDetector: Sendable {
    public struct Settings: Hashable, Sendable {
        public var startThreshold = 0.6
        public var endThreshold = 0.4
        public var startHold = 3
        /// 5 s: con 3, las reps lentas con pausa partían la serie en dos (Kaggle: 23 series de más; con 5, 15).
        public var endHold = 5
        public var minSetDuration: TimeInterval = 8
        public var maxSetDuration: TimeInterval = 240

        public init() {}
    }

    public let model: SetModel
    public var settings: Settings
    public let sampleRate: Double
    public var countsReps: Bool
    /// El interruptor interno: con cuál contador se llenan `estimatedReps` y `repConfidence` de cada serie. Los dos
    /// conteos van siempre en la serie (`legacyReps` y `tapCount`), para poder compararlos.
    public var counter: RepCounter.Kind = .tap
    /// Contar tarda: con esto prendido la serie sale en cuanto se cierra, sin reps, y su conteo queda en `takeCount` para
    /// correrlo fuera del hilo de la pantalla. Apagado, sale ya contada. Es el mismo conteo.
    public var countsLater = false
    private var waiting: [UUID: SetCount] = [:]

    private var buffer: [MotionSample] = []
    /// Lo que `buffer` va soltando: el contador por ciclos mira `TapRepCounter.lookback` antes de la serie. La detección
    /// no lo usa.
    private var older: [MotionSample] = []
    /// El final de la última serie reportada (una rechazada por corta no cuenta): el contador no mira más atrás.
    private var lastReportedEnd: TimeInterval?
    private var lastEvaluation: TimeInterval?
    private var history: [(time: TimeInterval, p: Double)] = []
    private var inSet = false
    private var setStart: TimeInterval = 0
    private var probabilities: [Double] = []
    public private(set) var lastProbability = 0.0

    public init(model: SetModel, sampleRate: Double = 50, countsReps: Bool = true, settings: Settings = Settings()) {
        self.model = model
        self.sampleRate = sampleRate
        self.countsReps = countsReps
        self.settings = settings
    }

    public var isInSet: Bool { inSet }

    public mutating func process(_ sample: MotionSample) -> [MotionEvent] {
        buffer.append(sample)
        // Fuera de serie basta la ventana larga; en serie se guarda todo para contar las reps.
        let keepFrom = inSet ? setStart - SetFeatures.longWindow : sample.time - SetFeatures.longWindow - 1
        if let first = buffer.first, first.time < keepFrom - 5 { drop(before: keepFrom) }
        guard let first = buffer.first, sample.time - first.time >= SetFeatures.longWindow * 0.9 else { return [] }
        if let last = lastEvaluation, sample.time - last < SetFeatures.hop { return [] }
        lastEvaluation = sample.time
        let p = model.probability(SetFeatures.compute(buffer[...], sampleRate: sampleRate))
        lastProbability = p
        history.append((sample.time, p))
        if history.count > 12 { history.removeFirst(history.count - 12) }
        return evaluate(at: sample.time)
    }

    /// El conteo de una serie que acaba de salir sin contar (`countsLater`). Se entrega una sola vez.
    public mutating func takeCount(of id: UUID) -> SetCount? { waiting.removeValue(forKey: id) }

    public mutating func finish() -> [MotionEvent] {
        guard inSet, let last = buffer.last else { return [] }
        return close(at: last.time, byTap: true)
    }

    /// Suelta de `buffer` lo anterior a `time` y lo guarda aparte, solo lo que el contador por ciclos podría mirar.
    private mutating func drop(before time: TimeInterval) {
        older.append(contentsOf: buffer.filter { $0.time < time })
        buffer.removeAll { $0.time < time }
        // Fuera de serie, la que venga empieza a lo más 6 s antes de su aviso; el resto es margen.
        let keepFrom = (inSet ? setStart : (buffer.last?.time ?? time) - 10) - TapRepCounter.lookback - 1
        if let first = older.first, first.time < keepFrom - 5 { older.removeAll { $0.time < keepFrom } }
    }

    private mutating func evaluate(at t: TimeInterval) -> [MotionEvent] {
        let recent = history.suffix(inSet ? settings.endHold : settings.startHold).map(\.p)
        if !inSet {
            guard recent.count == settings.startHold, recent.allSatisfy({ $0 > settings.startThreshold }) else { return [] }
            inSet = true
            // La ventana corta mira atrás: la serie empezó al principio de la primera ventana que ya decía "serie".
            setStart = (history.suffix(settings.startHold).first?.time ?? t) - SetFeatures.window
            probabilities = recent
            return [.setStarted(at: setStart)]
        }
        probabilities.append(recent.last ?? 0)
        if recent.count == settings.endHold, recent.allSatisfy({ $0 < settings.endThreshold }) {
            // Terminó en la última evaluación que todavía decía "serie" (menos media ventana: la ventana mira atrás).
            let lastIn = history.last(where: { $0.p >= settings.endThreshold })?.time ?? t
            return close(at: max(setStart + 1, lastIn - SetFeatures.window / 2))
        }
        if t - setStart > settings.maxSetDuration { return close(at: t) }
        return []
    }

    private mutating func close(at end: TimeInterval, byTap: Bool = false) -> [MotionEvent] {
        inSet = false
        history.removeAll()
        let start = setStart
        defer { drop(before: end) }
        let confidence = probabilities.isEmpty ? 0 : probabilities.reduce(0, +) / Double(probabilities.count)
        probabilities = []
        guard end - start >= settings.minSetDuration else { return [.rejected(start: start, end: end, reason: .tooShort)] }
        let set = DetectedSet(start: start, end: end, estimatedReps: nil, confidence: (confidence * 100).rounded() / 100,
                              repConfidence: nil, mobility: countsReps ? .moving : .fixed)
        let count = SetCount(set, samples: older + buffer, sampleRate: sampleRate, countsReps: countsReps, counter: counter,
                             previousEnd: lastReportedEnd, closedByTap: byTap)
        lastReportedEnd = end
        guard countsLater else { return [.setEnded(count.run())] }
        waiting = [set.id: count]
        return [.setEnded(set)]
    }
}

/// El conteo de una serie ya cerrada, con sus propias lecturas: no depende del detector, que mientras tanto sigue con la
/// que viene. `run()` es lo que tarda.
public struct SetCount: Sendable {
    /// La serie, todavía sin reps.
    public let set: DetectedSet
    /// Desde lo que mira el contador por ciclos antes de la serie hasta la última lectura al cerrarla.
    private let samples: [MotionSample]
    private let sampleRate: Double
    private let countsReps: Bool
    private let counter: RepCounter.Kind
    private let previousEnd: TimeInterval?
    private let closedByTap: Bool

    public init(_ set: DetectedSet, samples: [MotionSample], sampleRate: Double = 50, countsReps: Bool = true,
                counter: RepCounter.Kind = .tap, previousEnd: TimeInterval? = nil, closedByTap: Bool = false) {
        self.set = set
        self.samples = samples
        self.sampleRate = sampleRate
        self.countsReps = countsReps
        self.counter = counter
        self.previousEnd = previousEnd
        self.closedByTap = closedByTap
    }

    /// La misma serie (mismo `id`), con lo que dio cada contador.
    public func run() -> DetectedSet {
        var set = set
        let counted = RepCounter.count(samples.filter { $0.time >= set.start && $0.time <= set.end }, sampleRate: sampleRate)
        let legacyReps = countsReps && counted.reps > 0 ? counted.reps : nil
        set.legacyReps = legacyReps
        if countsReps, sampleRate == 50, let model = TapRepCounter.Model.bundled, let last = samples.last {
            let found = TapRepCounter.Found(start: set.start, end: set.end, closedAt: last.time, legacyReps: legacyReps ?? 0,
                                            confidence: set.confidence)
            set.tapCount = TapRepCounter(model: model).count(samples, found: found, previousEnd: previousEnd, closedByTap: closedByTap)
        }
        let said = set.tapCount.flatMap { $0.proposes ? $0 : nil }
        set.estimatedReps = counter == .tap ? said?.reps : legacyReps
        set.repConfidence = counter == .tap ? said?.confidence : legacyReps == nil ? nil : counted.confidence
        return set
    }
}
