import Testing
import Foundation
@testable import CenitMotion

/// El motor contra grabaciones reales de otros (no van al repo): solo corre si la variable apunta a la carpeta.
///
/// `CENIT_REAL_DIR`: una carpeta de series en CSV con las columnas de `CMDeviceMotion` (`wristMotion_*`), `reps` y
/// `activity`. Probado con:
/// - "Gym Workout IMU" de Kaggle (licencia MIT): Apple Watch SE en la muñeca izquierda, 100 Hz, una
///   serie por archivo con sus reps en el nombre (`..._R10-...csv`) y en la columna `reps`. Las columnas `wristMotion_*`
///   son las de `CMDeviceMotion` (aceleración del usuario en g y rotación en rad/s), lo mismo que lee el reloj.
/// - RecoFit de Microsoft (CDLA-Permissive-2.0): brazalete en el antebrazo derecho, 50 Hz, solo el tramo del ejercicio,
///   convertido al mismo formato (gravedad separada con un paso bajo de 0.3 Hz; el giro de grados a radianes).
///
/// Cada serie se rodea de 8 s de reposo (ruido del sensor) y pasa por el motor como en el reloj: a 50 Hz, con el perfil
/// de muñeca móvil, o con el modelo (`CENIT_DETECTOR=modelo`). Imprime, por ejercicio, si encontró la serie, si inventó otras y qué tan bien contó las reps.
@Suite("Grabaciones reales (fuera del repo)")
struct RealDatasetTests {
    struct Result {
        var exercise: String
        var truth: Int
        var found: Int
        var detectedReps: Int?
        var repConfidence: Double?
        var counterReps: Int
    }

    @Test func kaggleAppleWatch() throws {
        guard let path = ProcessInfo.processInfo.environment["CENIT_REAL_DIR"] else { return }
        let files = try FileManager.default.contentsOfDirectory(atPath: path).filter { $0.hasSuffix(".csv") }.sorted()
        var results: [Result] = []
        for file in files {
            guard let (samples, reps, exercise) = try Self.load(URL(filePath: path).appending(path: file)) else { continue }
            results.append(Self.evaluate(samples, truth: reps, exercise: exercise))
        }
        print(Self.report(results))
    }

    // MARK: Leer

    /// Las muestras a 100 Hz, las reps de verdad y el ejercicio. Las filas sin sensor (el principio) se saltan.
    static func load(_ url: URL) throws -> ([MotionSample], Int, String)? {
        let text = try String(contentsOf: url, encoding: .utf8)
        var lines = text.split(whereSeparator: \.isNewline)
        guard !lines.isEmpty else { return nil }
        let header = lines.removeFirst().split(separator: ",").map(String.init)
        func column(_ name: String) -> Int? { header.firstIndex(of: name) }
        guard let t = column("secondsElapsed"), let ax = column("wristMotion_accelerationX"),
              let ay = column("wristMotion_accelerationY"), let az = column("wristMotion_accelerationZ"),
              let gx = column("wristMotion_rotationRateX"), let gy = column("wristMotion_rotationRateY"),
              let gz = column("wristMotion_rotationRateZ"), let r = column("reps"), let a = column("activity") else { return nil }
        let rx = column("wristMotion_gravityX"), ry = column("wristMotion_gravityY"), rz = column("wristMotion_gravityZ")
        var samples: [MotionSample] = []
        var reps = 0
        var exercise = ""
        for line in lines {
            let f = line.split(separator: ",", omittingEmptySubsequences: false).map(String.init)
            guard f.count == header.count else { continue }
            reps = Int(Double(f[r]) ?? 0)
            exercise = f[a]
            guard let time = Double(f[t]), let x = Double(f[ax]), let y = Double(f[ay]), let z = Double(f[az]),
                  let u = Double(f[gx]), let v = Double(f[gy]), let w = Double(f[gz]) else { continue }
            let gravity = rx.flatMap { rx in ry.flatMap { ry in rz.flatMap { rz in
                Double(f[rx]).flatMap { a in Double(f[ry]).flatMap { b in Double(f[rz]).map { Vector3(a, b, $0) } } } } } }
            samples.append(MotionSample(time: time, acceleration: Vector3(x, y, z), rotation: Vector3(u, v, w), gravity: gravity))
        }
        guard reps > 0, samples.count > 200 else { return nil }
        return (samples, reps, exercise)
    }

    // MARK: Evaluar

    static func evaluate(_ samples: [MotionSample], truth: Int, exercise: String) -> Result {
        let steps = zip(samples.dropFirst(), samples).map { $0.time - $1.time }.sorted()
        let rate = (1 / steps[steps.count / 2]).rounded()
        // 8 s de reposo antes y después (ruido del sensor quieto), como en el gimnasio entre series.
        var rng = SystemRandomNumberGenerator()
        func noise() -> Double { Double.random(in: -0.004...0.004, using: &rng) }
        let first = samples.first?.time ?? 0, last = samples.last?.time ?? 0
        let pad = Int(8 * rate)
        let before = (0..<pad).map { i in
            MotionSample(time: first - Double(pad - i) / rate, acceleration: Vector3(noise(), noise(), noise()),
                         rotation: Vector3(noise(), noise(), noise()))
        }
        let after = (1...pad).map { i in
            MotionSample(time: last + Double(i) / rate, acceleration: Vector3(noise(), noise(), noise()),
                         rotation: Vector3(noise(), noise(), noise()))
        }
        var decimator = Decimator(from: rate, to: 50)
        let at50 = (before + samples + after).compactMap { decimator.push($0) }
        var sets: [DetectedSet] = []
        if ProcessInfo.processInfo.environment["CENIT_DETECTOR"] == "modelo", let model = SetModel.bundled {
            var detector = LearnedSetDetector(model: model, settings: RealDatasetTests.learnedSettings)
            for sample in at50 { for case .setEnded(let set) in detector.process(sample) { sets.append(set) } }
            for case .setEnded(let set) in detector.finish() { sets.append(set) }
        } else {
            var detector = SetDetector(profile: Self.profile)
            for sample in at50 { for case .setEnded(let set) in detector.process(sample) { sets.append(set) } }
            for case .setEnded(let set) in detector.finish() { sets.append(set) }
        }
        // El contador solo, sobre la serie entera (sin el detector): separa "no la encontró" de "contó mal".
        var plain = Decimator(from: rate, to: 50)
        let set50 = samples.compactMap { plain.push($0) }
        let counted = RepCounter.count(set50, sampleRate: 50)
        let main = sets.max { $0.duration < $1.duration }
        return Result(exercise: exercise, truth: truth, found: sets.count, detectedReps: main?.estimatedReps,
                      repConfidence: main?.repConfidence, counterReps: counted.reps)
    }

    /// El perfil a probar: el estándar, o con `CENIT_SLOWFRAC` y `CENIT_SLOWCUT` para buscar ajustes.
    static var profile: MotionProfile {
        var profile = MotionProfile.standard(for: .moving)
        let env = ProcessInfo.processInfo.environment
        if let v = env["CENIT_SLOWFRAC"].flatMap(Double.init) { profile.minSlowFraction = v }
        if let v = env["CENIT_SLOWCUT"].flatMap(Double.init) { profile.slowCutoff = v }
        if let v = env["CENIT_MINCONF"].flatMap(Double.init) { profile.minConfidence = v }
        return profile
    }

    /// El detector con modelo, con `CENIT_ENDHOLD` y `CENIT_ENDTHRESHOLD` para buscar ajustes.
    static var learnedSettings: LearnedSetDetector.Settings {
        var settings = LearnedSetDetector.Settings()
        let env = ProcessInfo.processInfo.environment
        if let v = env["CENIT_ENDHOLD"].flatMap(Int.init) { settings.endHold = v }
        if let v = env["CENIT_ENDTHRESHOLD"].flatMap(Double.init) { settings.endThreshold = v }
        return settings
    }

    static func report(_ results: [Result]) -> String {
        func pct(_ a: Int, _ b: Int) -> String { b == 0 ? "—" : String(format: "%.0f %%", Double(a) / Double(b) * 100) }
        var lines = ["ejercicio | series | encontradas | inventadas | reps exactas (motor) | ±1 | contador solo exactas | ±1 | seguro≥0.6 exactas"]
        let groups = Dictionary(grouping: results, by: \.exercise).sorted { $0.value.count > $1.value.count }
        func line(_ name: String, _ rs: [Result]) -> String {
            let found = rs.filter { $0.found >= 1 }
            let extra = rs.reduce(0) { $0 + max(0, $1.found - 1) }
            let withReps = found.compactMap { r in r.detectedReps.map { ($0, r.truth, r.repConfidence ?? 0) } }
            let exact = withReps.filter { $0.0 == $0.1 }.count
            let near = withReps.filter { abs($0.0 - $0.1) <= 1 }.count
            let plainExact = rs.filter { $0.counterReps == $0.truth }.count
            let plainNear = rs.filter { abs($0.counterReps - $0.truth) <= 1 }.count
            let sure = withReps.filter { $0.2 >= DetectedSet.trustedRepConfidence }
            let sureExact = sure.filter { $0.0 == $0.1 }.count
            return "\(name) | \(rs.count) | \(pct(found.count, rs.count)) | \(extra) | \(pct(exact, withReps.count)) | "
                + "\(pct(near, withReps.count)) | \(pct(plainExact, rs.count)) | \(pct(plainNear, rs.count)) | "
                + "\(pct(sureExact, sure.count)) de \(sure.count)"
        }
        for (name, rs) in groups { lines.append(line(name, rs)) }
        lines.append(line("TOTAL", results))
        let errors = results.compactMap { r in r.detectedReps.map { $0 - r.truth } }
        lines.append("error medio de reps (motor): \(String(format: "%.2f", errors.isEmpty ? 0 : Double(errors.map(abs).reduce(0, +)) / Double(errors.count)))"
                     + " · por debajo: \(errors.filter { $0 < 0 }.count) · por encima: \(errors.filter { $0 > 0 }.count)")
        return lines.joined(separator: "\n")
    }
}

/// Sesiones completas de RecoFit (`exercise_data.50.0000_multionly.mat`, convertidas con `recofit_sesiones.py`): todo lo
/// que pasa en el gimnasio, con el inicio, el fin y las reps de cada ejercicio. `CENIT_SESSIONS_DIR`: `pNNN-MMMM.sesion.csv`
/// (t, giro, aceleración, gravedad; NNN es la persona) y `pNNN-MMMM.series.csv` (ejercicio, inicio, fin, reps).
///
/// - Mide cuántas series encuentra, cuántas inventa por hora, la demora del aviso y las reps. Con `CENIT_DETECTOR=modelo`
/// usa el modelo en lugar de las reglas, y solo con las personas de prueba (las que el modelo no vio).
/// - Con `CENIT_EXPORT_FEATURES=archivo.csv` escribe las medidas de cada segundo y si era serie, para entrenar.
@Suite("Sesiones reales (fuera del repo)")
struct RealSessionTests {
    struct Session {
        var person: Int
        var samples: [MotionSample]
        var truth: [SyntheticSet]
        var ignored: [ClosedRange<Double>]
    }

    /// Las personas de prueba: una de cada cinco. El modelo se entrena con las demás.
    static func isTest(_ person: Int) -> Bool { person % 5 == 0 }

    static func sessions(_ path: String) throws -> [Session] {
        let dir = URL(filePath: path)
        let files = try FileManager.default.contentsOfDirectory(atPath: path).filter { $0.hasSuffix(".sesion.csv") }.sorted()
        return try files.map { file in
            let id = file.replacingOccurrences(of: ".sesion.csv", with: "")
            let person = Int(id.dropFirst().prefix(3)) ?? 0
            let samples = try String(contentsOf: dir.appending(path: file), encoding: .utf8).split(whereSeparator: \.isNewline)
                .compactMap { line -> MotionSample? in
                    let f = line.split(separator: ",").compactMap { Double($0) }
                    guard f.count == 7 || f.count == 10 else { return nil }
                    return MotionSample(time: f[0], acceleration: Vector3(f[4], f[5], f[6]), rotation: Vector3(f[1], f[2], f[3]),
                                        gravity: f.count == 10 ? Vector3(f[7], f[8], f[9]) : nil)
                }
            // Las series de verdad son los ejercicios con reps. Los de tiempo (plancha) y otros sin reps no se cuentan ni a
            // favor ni en contra; lo demás (llegar, acomodarse, caminar, "<Initial Activity>") sí: ahí no debe haber series.
            var truth: [SyntheticSet] = []
            var ignored: [ClosedRange<Double>] = []
            for line in try String(contentsOf: dir.appending(path: "\(id).series.csv"), encoding: .utf8).split(whereSeparator: \.isNewline) {
                let f = line.split(separator: ",").map(String.init)
                guard f.count == 4, let start = Double(f[1]), let end = Double(f[2]), let reps = Int(f[3]), end > start else { continue }
                if reps > 0 {
                    truth.append(SyntheticSet(start: start, end: end, reps: reps, mobility: .moving))
                } else if !f[0].hasPrefix("<"), !f[0].hasPrefix("Tap") {
                    ignored.append(start...end)
                }
            }
            return Session(person: person, samples: samples, truth: truth, ignored: ignored)
        }
    }

    @Test func recofitSessions() throws {
        let env = ProcessInfo.processInfo.environment
        guard let path = env["CENIT_SESSIONS_DIR"], env["CENIT_EXPORT_FEATURES"] == nil else { return }
        let learned = env["CENIT_DETECTOR"] == "modelo"
        let model = learned ? try #require(SetModel.bundled, "No hay modelo en Resources/set-model.json") : nil
        var total = MotionEvaluation.Report(matches: [], falsePositives: [], minutes: 0)
        var count = 0
        for session in try Self.sessions(path) where !(learned || env["CENIT_ONLY_TEST"] != nil) || Self.isTest(session.person) {
            guard let first = session.samples.first, let last = session.samples.last else { continue }
            count += 1
            var detected: [(set: DetectedSet, at: TimeInterval)] = []
            if let model {
                var detector = LearnedSetDetector(model: model, settings: RealDatasetTests.learnedSettings)
                for sample in session.samples {
                    for case .setEnded(let set) in detector.process(sample) { detected.append((set, sample.time)) }
                }
                for case .setEnded(let set) in detector.finish() { detected.append((set, last.time)) }
            } else {
                var detector = SetDetector(profile: RealDatasetTests.profile)
                for sample in session.samples {
                    for case .setEnded(let set) in detector.process(sample) { detected.append((set, sample.time)) }
                }
                for case .setEnded(let set) in detector.finish() { detected.append((set, last.time)) }
            }
            var report = MotionEvaluation.match(truth: session.truth, detected: detected, minutes: (last.time - first.time) / 60)
            report.falsePositives.removeAll { set in session.ignored.contains { $0.overlaps(set.start...set.end) } }
            total = total + report
        }
        // Las reps, solo de los ejercicios que las tienen (los de tiempo vienen con -1).
        let errors = total.found.filter { $0.truth.reps > 0 }.compactMap { m in m.detected?.estimatedReps.map { $0 - m.truth.reps } }
        let exact = Double(errors.filter { $0 == 0 }.count) / Double(max(1, errors.count))
        let near = Double(errors.filter { abs($0) <= 1 }.count) / Double(max(1, errors.count))
        print("SESIONES \(count) (\(learned ? "modelo, personas de prueba" : "reglas"))\n" + total.summary
              + String(format: "\nREPS (con reps): %d series · exactas %.0f %% · ±1 %.0f %%", errors.count, exact * 100, near * 100))
    }

    /// Las medidas de cada segundo con su etiqueta: 1 si a la mitad de la ventana corta se estaba en una serie, 0 si no;
    /// lo que cae en un ejercicio sin reps no se escribe.
    @Test func exportFeatures() throws {
        let env = ProcessInfo.processInfo.environment
        guard let path = env["CENIT_SESSIONS_DIR"], let out = env["CENIT_EXPORT_FEATURES"] else { return }
        var lines = ["person,time,label," + SetFeatures.names.joined(separator: ",")]
        for session in try Self.sessions(path) {
            let samples = session.samples
            guard let first = samples.first else { continue }
            var next = first.time + SetFeatures.longWindow
            var start = 0
            for (i, sample) in samples.enumerated() where sample.time >= next {
                next = sample.time + SetFeatures.hop
                while samples[start].time < sample.time - SetFeatures.longWindow - 0.5 { start += 1 }
                let mid = sample.time - SetFeatures.window / 2
                if session.ignored.contains(where: { $0.contains(mid) }) { continue }
                let label = session.truth.contains { $0.start <= mid && mid <= $0.end } ? 1 : 0
                let x = SetFeatures.compute(samples[start...i], sampleRate: 50)
                lines.append("\(session.person),\(String(format: "%.1f", sample.time)),\(label)," + x.map { String(format: "%.5g", $0) }.joined(separator: ","))
            }
        }
        try lines.joined(separator: "\n").write(toFile: out, atomically: true, encoding: .utf8)
        print("MEDIDAS \(lines.count - 1) segundos → \(out)")
    }
}
