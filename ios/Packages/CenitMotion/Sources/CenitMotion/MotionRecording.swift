import Foundation
import CenitCore

/// Una sesión de movimiento grabada en el reloj, con lo que pasó en cada serie. Es el formato del dataset propio: se graba
/// en el reloj con «Grabar el movimiento», se pasa a la Mac y se suma a `Tests/CenitMotionTests/Fixtures` para probar el
/// motor con datos reales (y, después, entrenar el v2 en Core ML).
///
/// Las muestras van en columnas de `Float` (la mitad de tamaño que `Double`, y sobra precisión para un sensor de 16 bits).
public struct MotionRecording: Codable, Hashable, Sendable {
    /// 2: con la gravedad (`rx`, `ry`, `rz`). Las de la versión 1 se leen igual, sin ella.
    public static let formatVersion = 2
    /// Extensión de los archivos: `<id>.cenitmotion.json`.
    public static let fileExtension = "cenitmotion.json"

    /// La versión de la app («1.0 (2612.24)») y si «Marcar las series solo» estaba prendido al empezar. Nil en las de antes.
    public var appVersion: String?
    public var marksAlone: Bool?
    /// Con qué contador salieron las reps de `labels` (`RepCounter.Kind.version`). Nil en las de antes.
    public var counterVersion: Int?

    /// De dónde salieron las muestras.
    public enum Sensor: String, Codable, Sendable {
        /// `CMBatchedSensorManager.deviceMotionUpdates` (200 Hz, Series 8 en adelante), bajado a `sampleRate`.
        case batchedDeviceMotion
        /// `CMMotionManager.startDeviceMotionUpdates` (respaldo).
        case motionManager
        /// `SyntheticMotion` (pruebas y simulador).
        case synthetic
    }

    /// Lo que pasó en una serie: lo que dijo el motor y lo que registró (y revisó) la persona.
    public struct Label: Codable, Hashable, Sendable {
        /// En segundos desde el inicio de la grabación.
        public var start: TimeInterval
        public var end: TimeInterval
        public var exerciseKey: String?
        public var mobility: WristMobility
        /// Reps que dijo el motor.
        public var detectedReps: Int?
        /// Lo que dio cada contador, lo usara la app o no (`DetectedSet`). Nil en las de antes.
        public var legacyReps: Int?
        public var tapCount: TapRepCount?
        /// Los milisegundos que tardó el conteo de esta serie en el reloj, fuera del hilo de la pantalla. Nil si no se contó, si
        /// la app se cerró antes y en las de antes.
        public var countMilliseconds: Double?
        /// Reps que quedaron registradas (la verdad, si `repSource` está revisado o es manual).
        public var loggedReps: Int?
        public var repSource: RepSource?
        public var weight: Double?
        /// Si la serie la detectó el motor (false: la marcó la persona y el motor no la vio).
        public var detected: Bool
        /// La persona dijo "No fue una serie": un falso positivo del motor.
        public var notASet: Bool?

        public init(start: TimeInterval, end: TimeInterval, exerciseKey: String? = nil, mobility: WristMobility,
                    detectedReps: Int? = nil, loggedReps: Int? = nil, repSource: RepSource? = nil, weight: Double? = nil,
                    detected: Bool = true) {
            self.start = start
            self.end = end
            self.exerciseKey = exerciseKey
            self.mobility = mobility
            self.detectedReps = detectedReps
            self.loggedReps = loggedReps
            self.repSource = repSource
            self.weight = weight
            self.detected = detected
        }

        /// Se puede usar como verdad: la persona lo vio (confirmó, corrigió o lo marcó a mano).
        public var isGroundTruth: Bool {
            if notASet == true { return true }
            guard let repSource, loggedReps != nil else { return false }
            return repSource != .watchAutomatic
        }
    }

    /// Una serie como quedó en el entrenamiento, se haya marcado en el reloj o en el iPhone: la verdad para contar.
    public struct LoggedSet: Codable, Hashable, Sendable {
        /// En segundos desde el inicio de la grabación (negativo: se marcó antes de que empezara). Es cuando se marcó.
        public var at: TimeInterval
        public var exerciseKey: String
        /// La serie del ejercicio, desde 1.
        public var number: Int
        /// Nil en una serie por tiempo.
        public var reps: Int?
        /// Las reps que tocaban según el plan, si las había. No cambia ningún conteo.
        public var plannedReps: Int?
        public var weight: Double
        public var seconds: Int?
        public var side: SetSide
        /// Los tramos de un drop después del primero.
        public var drops: [SetPerformance]
        /// `watchAutomatic`: la contó el reloj y nadie la revisó.
        public var source: RepSource

        /// Cómo se cerró la pregunta de las reps en el reloj. Nil si no hubo (por tiempo, o marcada en el iPhone).
        public var answer: Answer?
        /// La serie que vio el motor y el reloj juntó con esta: su lugar en `labels` (ahí van sus reps crudas, `detectedReps`, y su
        /// inicio y fin). Nil: el motor no la vio.
        public var label: Int?
        /// Los toques de «Hecha» en el reloj: uno por serie, o uno por tramo en un drop (el último la cierra). Nil: no se marcó con
        /// «Hecha» en el reloj, o es por tiempo.
        public var taps: [Tap]?
        /// Se corrigió después en el iPhone.
        public var editedOnPhone: Bool?

        public init(_ log: SetLog, start: Date, plannedReps: Int? = nil, answer: Answer? = nil, label: Int? = nil,
                    taps: [Tap]? = nil) {
            self.taps = taps
            self.answer = answer
            self.label = label
            editedOnPhone = log.phoneEditedAt == nil ? nil : true
            self.plannedReps = plannedReps
            at = (log.completedAt.timeIntervalSince(start) * 1000).rounded() / 1000
            exerciseKey = log.exerciseID
            number = log.ref.index + 1
            reps = log.seconds == nil ? log.performance.reps : nil
            weight = log.performance.weight
            seconds = log.seconds
            side = log.side
            drops = log.dropSegments
            source = log.source
        }
    }

    /// El detector empezó limpio, en el tiempo de las muestras.
    public struct Reset: Codable, Hashable, Sendable {
        public enum Reason: String, Codable, Sendable {
            /// El sensor se prendió: al empezar o tras una pausa.
            case sensor
            /// Cambió entre el modelo (muñeca que se mueve) y las reglas (muñeca fija).
            case detector
            /// Otro perfil en las reglas.
            case profile
        }
        /// La última muestra antes de empezar limpio (0 al comienzo).
        public var at: TimeInterval
        public var reason: Reason
        /// El que queda corriendo: el modelo, o las reglas.
        public var usesModel: Bool

        public init(at: TimeInterval, reason: Reason, usesModel: Bool) {
            self.at = (at * 1000).rounded() / 1000
            self.reason = reason
            self.usesModel = usesModel
        }
    }

    /// Un toque de «Hecha», en el tiempo de las muestras (`columns.t`). Con esto se repite en la Mac lo que vio el reloj.
    public struct Tap: Codable, Hashable, Sendable {
        /// Cuándo se tocó.
        public var at: TimeInterval
        /// La última muestra que el motor ya tenía: el sensor las entrega por tandas, así que va un poco antes del toque.
        public var lastSample: TimeInterval

        public init(at: TimeInterval, lastSample: TimeInterval) {
            self.at = (at * 1000).rounded() / 1000
            self.lastSample = (lastSample * 1000).rounded() / 1000
        }
    }

    /// «¿Cuántas reps?»: qué se enseñó y qué hizo la persona. Distingue una serie revisada de una que se quedó sola con el
    /// número del plan. Solo para la grabación.
    public struct Answer: Codable, Hashable, Sendable {
        public enum Closing: String, Codable, Sendable, CaseIterable {
            /// «Sí», «Listo», elegir la otra opción o «Cambiar».
            case button
            /// Movió la corona y dejó que se cerrara sola.
            case crown
            /// No tocó nada y se acabó el tiempo.
            case timeout
            /// La cerró otra cosa antes de tiempo (terminar, la serie siguiente, un corte): nadie la contestó.
            case interrupted
        }
        public enum Origin: String, Codable, Sendable { case plan, counted }

        public var closing: Closing
        /// Movió la corona, aunque después haya apretado el botón.
        public var crownTurned: Bool
        /// El primer número que se enseñó y de dónde salió.
        public var shown: Int
        public var shownFrom: Origin
        /// La otra opción, si el reloj dudaba («¿10 o 9 reps?»): lo que contó.
        public var alternative: Int?
        /// La pantalla enseñó lo que contó el reloj, aunque fuera igual al plan: esa respuesta pudo dejarse llevar por él. Nil en
        /// las de antes.
        public var showedCount: Bool?
        /// El número con que se cerró.
        public var final: Int

        /// `closing`: qué la cerró. Si se acabó el tiempo después de mover la corona, cuenta como `crown`.
        public init(_ prompt: RepsPrompt, review: SetReview, closing: Closing) {
            self.closing = closing == .timeout && prompt.crownTurned ? .crown : closing
            crownTurned = prompt.crownTurned
            shown = prompt.logged
            shownFrom = !prompt.isManual && prompt.quality == .sure ? .counted : .plan
            alternative = prompt.quality == .unsure ? prompt.alternative : nil
            showedCount = prompt.showsCount || (!prompt.isManual && prompt.quality != .notCounted)
            final = review.reps ?? prompt.logged
        }
    }

    public struct Columns: Codable, Hashable, Sendable {
        public var t: [Float] = []
        public var ax: [Float] = [], ay: [Float] = [], az: [Float] = []
        public var gx: [Float] = [], gy: [Float] = [], gz: [Float] = []
        /// La gravedad (hacia dónde apunta la muñeca). Nil en las grabaciones de antes.
        public var rx: [Float]?, ry: [Float]?, rz: [Float]?

        public init() {}

        /// Agrega muestras con el tiempo desde `origin`.
        public mutating func append(_ samples: [MotionSample], origin: TimeInterval) {
            // Se redondea a lo que mide el sensor (milésimas de segundo; diezmilésimas de g y de rad/s): el JSON queda corto.
            func q(_ x: Double, _ step: Double = 1e-4) -> Float { Float((x / step).rounded() * step) }
            for s in samples {
                t.append(q(s.time - origin, 1e-3))
                ax.append(q(s.acceleration.x)); ay.append(q(s.acceleration.y)); az.append(q(s.acceleration.z))
                gx.append(q(s.rotation.x)); gy.append(q(s.rotation.y)); gz.append(q(s.rotation.z))
                // La gravedad va si llega desde la primera muestra (todas o ninguna).
                if let g = s.gravity {
                    if t.count == 1 { rx = []; ry = []; rz = [] }
                    rx?.append(q(g.x)); ry?.append(q(g.y)); rz?.append(q(g.z))
                }
            }
        }

        /// Agrega las que siguen (otra parte de la misma grabación).
        public mutating func append(_ next: Columns) {
            guard !t.isEmpty else { self = next; return }
            t += next.t
            ax += next.ax; ay += next.ay; az += next.az
            gx += next.gx; gy += next.gy; gz += next.gz
            if rx != nil, let x = next.rx, let y = next.ry, let z = next.rz { rx? += x; ry? += y; rz? += z } else { rx = nil; ry = nil; rz = nil }
        }
    }

    public var version: Int
    public var id: UUID
    public var recordedAt: Date
    public var sampleRate: Double
    public var sensor: Sensor
    /// Modelo del reloj y versión de watchOS, si se saben.
    public var device: String?
    public var systemVersion: String?
    /// La muñeca y el lado de la corona ("izquierda, corona a la derecha"), si se saben.
    public var wrist: String?
    /// El tiempo de la primera muestra en el reloj de las muestras (para pasar a fechas).
    public var timeOrigin: TimeInterval
    public var columns: Columns
    public var labels: [Label]
    public var notes: String?
    /// Todas las series del entrenamiento. Nil en las grabaciones de antes.
    public var sets: [LoggedSet]?
    /// Los toques de «Hecha» de series que se quitaron («Deshacer»): el motor también se cerró ahí. Nil: ninguno.
    public var undoneTaps: [Tap]?
    /// Cada vez que el detector empezó limpio, además de en los toques. El primero es el comienzo. Nil en las de antes.
    public var resets: [Reset]?
    /// La batería del reloj, de 0 a 1, en la primera muestra y al terminar. Nil si el reloj no la dio, o el final si la app se cerró a medias.
    public var batteryStart: Double?
    public var batteryEnd: Double?

    public init(id: UUID = UUID(), recordedAt: Date = .now, sampleRate: Double, sensor: Sensor, device: String? = nil,
                systemVersion: String? = nil, wrist: String? = nil, samples: [MotionSample] = [], labels: [Label] = [],
                notes: String? = nil) {
        version = Self.formatVersion
        self.id = id
        // Al segundo: el JSON guarda la fecha en ISO 8601, sin fracciones.
        self.recordedAt = Date(timeIntervalSince1970: recordedAt.timeIntervalSince1970.rounded(.down))
        self.sampleRate = sampleRate
        self.sensor = sensor
        self.device = device
        self.systemVersion = systemVersion
        self.wrist = wrist
        timeOrigin = samples.first?.time ?? 0
        columns = Columns()
        self.labels = labels
        self.notes = notes
        append(samples)
    }

    /// `<fecha>.cenitmotion.json`.
    public var fileName: String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withFullDate, .withTime]
        return "\(formatter.string(from: recordedAt)).\(Self.fileExtension)"
    }

    public var sampleCount: Int { columns.t.count }
    public var duration: TimeInterval { Double(columns.t.last ?? 0) }

    /// El tiempo de la última muestra, en el reloj de las muestras. Nil sin muestras.
    public var lastSampleTime: TimeInterval? { columns.t.last.map { timeOrigin + Double($0) } }

    /// Agrega muestras (en el reloj de las muestras; se guardan desde `timeOrigin`).
    public mutating func append(_ samples: [MotionSample]) {
        if columns.t.isEmpty, let first = samples.first { timeOrigin = first.time }
        columns.append(samples, origin: timeOrigin)
    }

    /// Las muestras, con el tiempo desde 0.
    public var samples: [MotionSample] {
        columns.t.indices.map { i in
            MotionSample(time: Double(columns.t[i]),
                         acceleration: Vector3(Double(columns.ax[i]), Double(columns.ay[i]), Double(columns.az[i])),
                         rotation: Vector3(Double(columns.gx[i]), Double(columns.gy[i]), Double(columns.gz[i])),
                         gravity: gravity(at: i))
        }
    }

    private func gravity(at i: Int) -> Vector3? {
        guard let x = columns.rx, let y = columns.ry, let z = columns.rz, x.indices.contains(i), y.indices.contains(i),
              z.indices.contains(i) else { return nil }
        return Vector3(Double(x[i]), Double(y[i]), Double(z[i]))
    }

    /// Reproduce la grabación en un detector nuevo. Devuelve los eventos con el tiempo de la muestra que los causó.
    public func replay(profile: MotionProfile) -> [(event: MotionEvent, at: TimeInterval)] {
        var detector = SetDetector(profile: profile)
        var events: [(MotionEvent, TimeInterval)] = []
        for sample in samples { for event in detector.process(sample) { events.append((event, sample.time)) } }
        let end = Double(columns.t.last ?? 0)
        for event in detector.finish() { events.append((event, end)) }
        return events
    }

    /// Las series revisadas como verdad para `MotionEvaluation`.
    public var groundTruth: [SyntheticSet] {
        labels.filter(\.isGroundTruth).map { SyntheticSet(start: $0.start, end: $0.end, reps: $0.loggedReps ?? 0, mobility: $0.mobility) }
    }

    public func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(self)
    }

    public static func decode(_ data: Data) throws -> MotionRecording {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(MotionRecording.self, from: data)
    }
}

extension SyntheticSession {
    /// La sesión sintética como grabación, con su verdad como etiquetas revisadas.
    public func recording(exerciseKey: String? = nil) -> MotionRecording {
        MotionRecording(sampleRate: sampleRate, sensor: .synthetic, samples: samples,
                        labels: sets.map { MotionRecording.Label(start: $0.start, end: $0.end, exerciseKey: exerciseKey,
                                                                 mobility: $0.mobility, loggedReps: $0.reps,
                                                                 repSource: .manual) })
    }
}
