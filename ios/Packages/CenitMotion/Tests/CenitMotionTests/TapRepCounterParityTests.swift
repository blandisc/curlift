import Foundation
import Testing
@testable import CenitMotion

/// El contador por ciclos en Swift da lo mismo que en Python, serie por serie y etapa por etapa.
///
/// Los datos (RecoFit) no van en git: los deja `ios/Tools/DatosReales/igualdad_contador.py` en una carpeta que llega en
/// `CENIT_IGUALDAD`. Sin ella, la prueba no corre.
@Suite(.enabled(if: ProcessInfo.processInfo.environment["CENIT_IGUALDAD"] != nil))
struct TapRepCounterParityTests {
    struct Row: Decodable {
        struct Candidate: Decodable {
            struct Track: Decodable {
                var q: Int
                var bloque: [Double]
                var seg: [[Double]]
            }

            var nombre: String
            var T: Double
            var r: Double
            var pistas: [Track]
        }

        var clave: String
        var brazo: Bool
        var toque: Double
        var estado: String?
        var hallada: [Double?]?
        var hoy: Int?
        var t0: Double?
        var fase: [Double]?
        var cand: [Candidate]?
        var n: Int?
        var regla: Int?
        var nombre: String?
        var votos: [Int]?
        var opiniones: [String: Int?]?
        var rasgos: [Double]?
        var confianza: Double?
        var confianza_toque: Double?
        var propone: Bool?
    }

    static func samples(_ url: URL) throws -> [MotionSample] {
        let values = try Data(contentsOf: url).withUnsafeBytes { Array($0.bindMemory(to: Double.self)) }
        return stride(from: 0, to: values.count, by: 10).map { i in
            MotionSample(time: values[i], acceleration: Vector3(values[i + 4], values[i + 5], values[i + 6]),
                         rotation: Vector3(values[i + 1], values[i + 2], values[i + 3]),
                         gravity: Vector3(values[i + 7], values[i + 8], values[i + 9]))
        }
    }

    /// La primera etapa en la que difieren, o nil si todo es igual.
    static func difference(_ row: Row, _ set: DetectedSet?, closedAt: Double, previousEnd: Double?, samples: [MotionSample]) throws -> String? {
        guard let found = row.hallada else { return set == nil ? nil : "detector: Python no tomó serie" }
        guard let set else { return "detector: Swift no tomó serie" }
        guard set.start == found[0], set.end == found[1], closedAt == found[2], set.confidence == found[4] else {
            return "detector: \(set.start) \(set.end) \(closedAt) \(set.confidence) contra \(found)"
        }
        guard set.legacyReps == row.hoy else { return "contador de hoy: \(set.legacyReps ?? -1) contra \(row.hoy ?? -1)" }
        // Por dentro, con todas las lecturas del entrenamiento: la etapa en la que se separan.
        let model = try #require(TapRepCounter.Model.bundled)
        let around = samples.filter { $0.time >= set.start - 31 && $0.time <= closedAt }
        let from = TapRepCounter.Found(start: set.start, end: set.end, closedAt: closedAt, legacyReps: set.legacyReps ?? 0, confidence: set.confidence)
        let window = try #require(TapRepCounter.Window(around, found: from, limit: previousEnd.map { $0 + 0.5 }))
        let analysis = TapRepCounter.Analysis(window), theirs = row.cand ?? []
        guard analysis.origin == row.t0 else { return "señal: empieza en \(analysis.origin) contra \(row.t0 ?? -1)" }
        guard analysis.candidates.map(\.name.rawValue) == theirs.map(\.nombre), analysis.candidates.map(\.period) == theirs.map(\.T),
              analysis.candidates.map(\.correlation) == theirs.map(\.r) else {
            return "periodo: \(analysis.candidates.map { ($0.name.rawValue, $0.period, $0.correlation) }) contra \(theirs.map { ($0.nombre, $0.T, $0.r) })"
        }
        for (mine, other) in zip(analysis.candidates, theirs) {
            guard mine.tracks.count == other.pistas.count else { return "pistas de \(other.nombre): \(mine.tracks.count) contra \(other.pistas.count)" }
            for (i, (a, b)) in zip(mine.tracks, other.pistas).enumerated() {
                guard a.seed == b.q, a.cycles.count == b.seg.count else { return "pista \(other.nombre) \(i): \(a.cycles.count) ciclos contra \(b.seg.count)" }
                for (c, (x, y)) in zip(a.cycles, b.seg).enumerated() {
                    let flat = [x.start, x.length, x.likeness, x.size] + x.halves + x.groups + [x.posture]
                    if flat != y { return "pista \(other.nombre) \(i), ciclo \(c) (semilla \(a.seed)): \(flat) contra \(y)" }
                }
                guard [Double(a.first), Double(a.last), a.points] == b.bloque else {
                    return "bloque de \(other.nombre) \(i): \(a.first) \(a.last) \(a.points) contra \(b.bloque)"
                }
            }
        }
        if let phase = row.fase, phase.count > 1, Array(phase[..<2]) != analysis.phase { return "fase: \(analysis.phase) contra \(phase)" }
        let details = TapRepCounter(model: model).details(around, found: from, previousEnd: previousEnd)
        guard details?.count.reps == row.n, set.tapCount?.reps == row.n else {
            return "conteo: \(details?.count.reps ?? -1), en el detector \(set.tapCount?.reps ?? -1), contra \(row.n ?? -1)"
        }
        guard let details, let tap = set.tapCount, let features = row.rasgos else { return nil }
        guard details.count.votes == row.votos, details.count.candidate.name.rawValue == row.nombre else { return "elección" }
        guard details.rule == row.regla else { return "regla: \(details.rule ?? -1) contra \(row.regla ?? -1)" }
        let opinions = row.opiniones ?? [:]
        guard details.phase == opinions["fase"] ?? nil, details.peaksA == opinions["picos A"] ?? nil,
              details.peaksB == opinions["picos B"] ?? nil else {
            return "opiniones: \(details.phase ?? -1) \(details.peaksA ?? -1) \(details.peaksB ?? -1) contra \(opinions)"
        }
        if let i = features.indices.first(where: { abs(features[$0] - details.features[$0]) > 1e-9 }) {
            return "dato \(i) de la confianza: \(details.features[i]) contra \(features[i])"
        }
        let confidences = [model.confidence, model.tapConfidence].map { $0.probability(details.features) }
        for (mine, (other, line)) in zip(confidences, [(row.confianza, model.confidence.threshold), (row.confianza_toque, model.tapConfidence.threshold)]) {
            guard let other, abs(mine - other) <= 1e-6 else { return "confianza: \(mine) contra \(other ?? -1)" }
            guard abs(mine - line) > 1e-6 else { return "confianza pegada a su raya: \(mine)" }
        }
        guard tap.closedByTap == (row.estado == "toque") else { return "quién cerró" }
        guard tap.confidence == confidences[tap.closedByTap ? 1 : 0] else { return "confianza en el detector" }
        guard tap.proposes == row.propone, set.estimatedReps == (tap.proposes ? tap.reps : nil) else { return "si propone" }
        return nil
    }

    @Test func equalToPython() async throws {
        let folder = URL(filePath: try #require(ProcessInfo.processInfo.environment["CENIT_IGUALDAD"]))
        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "json" }.sorted { $0.path < $1.path }
        let sets = try #require(SetModel.bundled)
        let results = try await withThrowingTaskGroup(of: [(String, String?)].self) { group in
            for lane in 0..<4 {
                group.addTask {
                    var out: [(String, String?)] = []
                    for file in stride(from: lane, to: files.count, by: 4).map({ files[$0] }) {
                        let rows = try JSONDecoder().decode([Row].self, from: Data(contentsOf: file))
                        let samples = try Self.samples(file.deletingPathExtension().appendingPathExtension("f64"))
                        var detector = LearnedSetDetector(model: sets), next = 0, lastEnd: Double?
                        var seen: (set: DetectedSet, closedAt: Double, previousEnd: Double?)?
                        func take(_ events: [MotionEvent], at time: Double) {
                            for case .setEnded(let set) in events {
                                seen = (set, time, lastEnd)
                                lastEnd = set.end
                            }
                        }
                        for row in rows {
                            while next < samples.count, samples[next].time <= row.toque {
                                take(detector.process(samples[next]), at: samples[next].time)
                                next += 1
                            }
                            if next > 0 { take(detector.finish(), at: samples[next - 1].time) }
                            // Lo que tomaría `WorkoutManager.takeSeenSet`: la última serie vista, si sigue fresca.
                            if let set = seen?.set, !(-1...25).contains(row.toque - set.end) { seen = nil }
                            if row.brazo {
                                out.append((row.clave, try Self.difference(row, seen?.set, closedAt: seen?.closedAt ?? 0,
                                                                          previousEnd: seen?.previousEnd, samples: samples)))
                            }
                            seen = nil
                        }
                    }
                    return out
                }
            }
            return try await group.reduce(into: []) { $0 += $1 }
        }
        let different = results.filter { $0.1 != nil }.sorted { $0.0 < $1.0 }
        for (key, why) in different { print("DISTINTA \(key): \(why ?? "")") }
        print("IGUALDAD: \(results.count - different.count) de \(results.count) series iguales")
        #expect(!results.isEmpty)
        #expect(different.isEmpty)
    }

    /// Lo que cuesta contar al toque de «Hecha»: solo mide e imprime. Sirve en optimizado y corriendo sola.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["CENIT_COSTO"] != nil)) func cost() throws {
        let folder = URL(filePath: try #require(ProcessInfo.processInfo.environment["CENIT_IGUALDAD"]))
        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "json" }.sorted { $0.path < $1.path }.prefix(30)
        let sets = try #require(SetModel.bundled)
        var all: [(whole: Double, legacy: Double, memory: Double, seconds: Double)] = []
        func measure(_ detector: inout LearnedSetDetector, _ samples: ArraySlice<MotionSample>) {
            // Tiempo de procesador de este hilo: no cuenta lo que se esperó por otros programas.
            func now() -> Double { Double(clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)) / 1e6 }
            let before = Self.footprint(), peak = Peak()
            peak.start()
            let start = now()
            let events = detector.finish()
            let whole = now() - start
            let top = peak.stop()
            guard case .setEnded(let set)? = events.first else { return }
            let own = samples.filter { $0.time >= set.start && $0.time <= set.end }
            let again = now()
            let counted = RepCounter.count(own, sampleRate: 50)
            let legacy = now() - again
            #expect(counted.reps == set.legacyReps ?? 0)
            all.append((whole, legacy, max(0, top - before), set.duration))
        }
        for file in files {
            let rows = try JSONDecoder().decode([Row].self, from: Data(contentsOf: file))
            let samples = try Self.samples(file.deletingPathExtension().appendingPathExtension("f64"))
            var detector = LearnedSetDetector(model: sets), next = 0
            for row in rows {
                while next < samples.count, samples[next].time <= row.toque {
                    _ = detector.process(samples[next])
                    next += 1
                }
                measure(&detector, samples[..<next])
            }
        }
        report("series reales", all)
        // Lo peor: una serie que sigue abierta casi los 240 s que se permiten.
        let short = all
        all = []
        for _ in 0..<5 {
            var detector = LearnedSetDetector(model: sets)
            let samples = TapRepCounterTests.curls(reps: 90, period: 2.5, before: 40, after: 0)
            for sample in samples { _ = detector.process(sample) }
            measure(&detector, samples[...])
        }
        report("la más larga posible", all)
        print("COSTO una lectura guardada: \(MemoryLayout<MotionSample>.stride) bytes")
        #expect(!short.isEmpty)
    }

    private func report(_ name: String, _ all: [(whole: Double, legacy: Double, memory: Double, seconds: Double)]) {
        func spread(_ values: [Double]) -> String {
            let sorted = values.sorted()
            guard !sorted.isEmpty else { return "nada" }
            return String(format: "mediana %.1f, 95 %% %.1f, máximo %.1f", sorted[sorted.count / 2], sorted[Int(Double(sorted.count - 1) * 0.95)], sorted[sorted.count - 1])
        }
        print("COSTO \(name): \(all.count) series; duran (s) \(spread(all.map(\.seconds)))")
        print("COSTO   al toque, los dos contadores (ms de procesador): \(spread(all.map(\.whole)))")
        print("COSTO   solo el de hoy (ms de procesador): \(spread(all.map(\.legacy)))")
        print("COSTO   memoria de más mientras cuenta (MB): \(spread(all.map(\.memory)))")
    }

    static func footprint() -> Double {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count) }
        }
        return result == KERN_SUCCESS ? Double(info.phys_footprint) / 1_048_576 : 0
    }

    /// Lo más que llegó a ocupar el proceso, mirado cada medio milisegundo desde otro hilo.
    final class Peak: @unchecked Sendable {
        private let lock = NSLock()
        private var running = false
        private var top = 0.0

        func start() {
            lock.withLock { running = true; top = TapRepCounterParityTests.footprint() }
            Thread.detachNewThread { [self] in
                while lock.withLock({ running }) {
                    let now = TapRepCounterParityTests.footprint()
                    lock.withLock { top = max(top, now) }
                    usleep(500)
                }
            }
        }

        func stop() -> Double { lock.withLock { running = false; return max(top, TapRepCounterParityTests.footprint()) } }
    }
}
