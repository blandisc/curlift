import Testing
import Foundation
import CenitCore
@testable import CenitMotion

@Suite("Fin de serie")
struct SetDetectorTests {
    func events(_ session: SyntheticSession, _ mobility: WristMobility = .moving) -> [DetectedSet] {
        var detector = SetDetector(profile: .standard(for: mobility))
        var found: [DetectedSet] = []
        for sample in session.samples { for case .setEnded(let set) in detector.process(sample) { found.append(set) } }
        for case .setEnded(let set) in detector.finish() { found.append(set) }
        return found
    }

    @Test("Una serie de 10: un solo fin, cerca de cuando se suelta la pesa, y sus reps")
    func singleSet() throws {
        let session = SyntheticMotion.singleSet(seed: 7, reps: 10)
        let truth = try #require(session.sets.first)
        let found = events(session)
        #expect(found.count == 1)
        let set = try #require(found.first)
        #expect(abs(set.end - truth.end) < 1.5)
        #expect(abs(set.start - truth.start) < 2)
        #expect(set.estimatedReps.map { abs($0 - 10) <= 1 } == true)
        #expect(set.repSource == .watchAutomatic)
        #expect(set.confidence > 0.5)
    }

    @Test("Una pausa de 2 s a media serie no la parte en dos", arguments: [3, 5, 7])
    func pauseDoesNotSplit(afterRep: Int) {
        let session = SyntheticMotion.singleSet(seed: UInt64(20 + afterRep), reps: 10, pauseAfterRep: afterRep, pauseSeconds: 2)
        #expect(events(session).count == 1)
    }

    @Test("Una pausa larga (15 s) sí corta: son dos tramos")
    func longPauseSplits() {
        let session = SyntheticMotion.singleSet(seed: 31, reps: 12, pauseAfterRep: 6, pauseSeconds: 15)
        #expect(events(session).count == 2)
    }

    @Test("Caminar media hora no es una serie", arguments: [WristMobility.moving, .fixed])
    func walkingIsNotASet(mobility: WristMobility) {
        let walking = (1...3).map { SyntheticMotion.distractors(seed: $0, seconds: 600, kind: .walk) }
        let total = walking.map { events($0, mobility).count }.reduce(0, +)
        print("Caminar 30 min, muñeca \(mobility): \(total) falsos positivos")
        #expect(total == 0)
    }

    @Test("Tomar agua y ver el teléfono no son series (muñeca móvil)", arguments: [SyntheticEvent.Kind.drink, .phone])
    func drinkingIsNotASet(kind: SyntheticEvent.Kind) {
        let total = (1...3).map { events(SyntheticMotion.distractors(seed: $0 + 40, seconds: 600, kind: kind)).count }.reduce(0, +)
        print("\(kind) 30 min: \(total) falsos positivos")
        #expect(total <= 1)
    }

    /// El peor caso a propósito: una hora seguida de cargar discos (movimientos lentos y grandes, como una rep). Es la
    /// trampa más difícil; en las sesiones completas pasa casi nunca (ver las métricas).
    @Test("Cargar discos sin parar una hora: pocas series falsas (menos de 8)")
    func platesRarelyPass() {
        let sessions = (1...4).map { SyntheticMotion.distractors(seed: $0 + 60, seconds: 900, kind: .plates) }
        let total = sessions.map { events($0).count }.reduce(0, +)
        print("Cargar discos 60 min: \(total) falsos positivos")
        #expect(total <= 8)
    }

    @Test("El perfil no cambia a media serie")
    func profileWaitsForSetEnd() throws {
        let session = SyntheticMotion.singleSet(seed: 3, reps: 10)
        var detector = SetDetector(profile: .standard(for: .moving))
        let truth = try #require(session.sets.first)
        var changedMidSet = false
        for sample in session.samples {
            _ = detector.process(sample)
            if detector.isInSet, sample.time > truth.start + 15, !changedMidSet {
                detector.setProfile(.standard(for: .fixed))
                changedMidSet = true
                #expect(detector.profile.mobility == .moving)
            }
        }
        #expect(changedMidSet)
        detector.setProfile(.standard(for: .fixed))
        #expect(detector.profile.mobility == .fixed)
    }

    @Test("Muñeca fija: detecta el fin pero no cuenta reps")
    func fixedHasNoReps() throws {
        let session = SyntheticMotion.singleSet(seed: 11, reps: 12, mobility: .fixed)
        let set = try #require(events(session, .fixed).first)
        #expect(set.estimatedReps == nil)
        #expect(set.repConfidence == nil)
        #expect(set.mobility == .fixed)
    }
}

@Suite("Reps v1")
struct RepCounterTests {
    /// Una señal limpia de `n` ciclos: el contador debe dar exacto y con confianza alta.
    @Test("Senoidal limpia", arguments: [5, 8, 10, 12, 15])
    func cleanSine(n: Int) {
        let rate = 50.0, period = 2.5
        let samples = (0..<Int(Double(n) * period * rate)).map { i -> MotionSample in
            let t = Double(i) / rate
            let d = (1 - cos(2 * .pi * t / period)) / 2
            return MotionSample(time: t, acceleration: Vector3(0.2 * cos(2 * .pi * t / period), 0.02 * d, 0),
                                rotation: Vector3(0, 0, 1.5 * sin(2 * .pi * t / period)))
        }
        let result = RepCounter.count(samples, sampleRate: rate)
        #expect(result.reps == n)
        #expect(result.confidence >= 0.8)
        #expect(result.period.map { abs($0 - period) < 0.1 } == true)
    }

    @Test("Ruido sin ciclos: confianza baja")
    func noise() {
        var rng = SeededGenerator(seed: 5)
        let samples = (0..<1000).map { i in
            MotionSample(time: Double(i) / 50, acceleration: Vector3(0.02 * rng.gaussian(), 0.02 * rng.gaussian(), 0.02 * rng.gaussian()),
                         rotation: Vector3(0.05 * rng.gaussian(), 0.05 * rng.gaussian(), 0.05 * rng.gaussian()))
        }
        #expect(RepCounter.count(samples, sampleRate: 50).confidence < 0.6)
    }

    @Test("Muy corto: cero")
    func tooShort() {
        let samples = (0..<20).map { MotionSample(time: Double($0) / 50, acceleration: .zero, rotation: .zero) }
        #expect(RepCounter.count(samples, sampleRate: 50).reps == 0)
    }
}

@Suite("Filtros")
struct FilterTests {
    func amplitude(frequency: Double, cutoff: Double) -> Double {
        let rate = 50.0
        let x = (0..<2000).map { sin(2 * .pi * frequency * Double($0) / rate) }
        let y = LowPassFilter.zeroPhase(x, cutoff: cutoff, sampleRate: rate)
        return y[500..<1500].map(abs).max() ?? 0
    }

    @Test("El paso bajo deja pasar las reps y baja los pasos")
    func lowPass() {
        #expect(amplitude(frequency: 0.4, cutoff: 0.7) > 0.85)
        #expect(amplitude(frequency: 2.0, cutoff: 0.7) < 0.05)
    }

    @Test("De 200 a 50 Hz: una de cada cuatro, promediada")
    func decimator() {
        var d = Decimator(from: 200, to: 50)
        var out: [MotionSample] = []
        for i in 0..<400 {
            if let s = d.push(MotionSample(time: Double(i) / 200, acceleration: Vector3(1, 0, 0), rotation: .zero)) { out.append(s) }
        }
        #expect(out.count == 100)
        #expect(out.allSatisfy { abs($0.acceleration.x - 1) < 1e-9 })
    }
}

@Suite("Origen y revisión")
struct ReviewTests {
    @Test("Confirmar o corregir cambia el origen; lo manual sigue manual")
    func reviewed() {
        #expect(RepSource.watchAutomatic.reviewed(changed: false) == .watchConfirmed)
        #expect(RepSource.watchAutomatic.reviewed(changed: true) == .watchCorrected)
        #expect(RepSource.watchConfirmed.reviewed(changed: true) == .watchCorrected)
        #expect(RepSource.watchCorrected.reviewed(changed: false) == .watchCorrected)
        #expect(RepSource.manual.reviewed(changed: true) == .manual)
    }

    @Test("Las reps del motor solo se usan si está seguro")
    func repsToLog() {
        let sure = DetectedSet(start: 0, end: 30, estimatedReps: 11, confidence: 0.8, repConfidence: 0.8, mobility: .moving)
        let unsure = DetectedSet(start: 0, end: 30, estimatedReps: 11, confidence: 0.8, repConfidence: 0.4, mobility: .moving)
        let fixed = DetectedSet(start: 0, end: 30, estimatedReps: nil, confidence: 0.8, repConfidence: nil, mobility: .fixed)
        #expect(sure.repsToLog(planned: 10) == 11)
        #expect(unsure.repsToLog(planned: 10) == 10)
        #expect(fixed.repsToLog(planned: 10) == 10)
    }

    @Test("Muñeca por ejercicio")
    func mobility() {
        #expect(WristMobility.guess(exerciseKey: "barbell-curl") == .moving)
        #expect(WristMobility.guess(exerciseKey: "leg-press") == .fixed)
        #expect(WristMobility.guess(exerciseKey: "seated-leg-curl") == .fixed)
        #expect(WristMobility.guess(exerciseKey: "goblet-squat") == .moving)
        #expect(WristMobility.guess(exerciseKey: "deadlift") == .moving)
    }
}

@Suite("Grabación y mensajes")
struct RecordingTests {
    @Test("Una grabación va y vuelve igual, y reproducirla da lo mismo que en vivo")
    func roundTrip() throws {
        let session = SyntheticMotion.singleSet(seed: 9, reps: 9)
        let recording = session.recording(exerciseKey: "barbell-curl")
        let decoded = try MotionRecording.decode(recording.encoded())
        #expect(decoded == recording)
        #expect(decoded.sampleCount == session.samples.count)
        #expect(decoded.groundTruth.count == 1)
        let ended = decoded.replay(profile: .standard(for: .moving)).compactMap { item -> DetectedSet? in
            if case .setEnded(let set) = item.event { return set }
            return nil
        }
        #expect(ended.count == 1)
        #expect(ended.first?.estimatedReps.map { abs($0 - 9) <= 1 } == true)
    }

    @Test("Una etiqueta sin revisar no es verdad")
    func groundTruth() {
        let auto = MotionRecording.Label(start: 0, end: 30, mobility: .moving, detectedReps: 10, loggedReps: 10, repSource: .watchAutomatic)
        let confirmed = MotionRecording.Label(start: 0, end: 30, mobility: .moving, detectedReps: 10, loggedReps: 10, repSource: .watchConfirmed)
        #expect(!auto.isGroundTruth)
        #expect(confirmed.isGroundTruth)
    }

    @Test("Los mensajes del reloj van y vuelven")
    func messages() throws {
        let report = WatchSetReport(ref: SetRef(slot: "bench-press", index: 1), start: .now, end: .now.addingTimeInterval(30),
                                    estimatedReps: 10, confidence: 0.7, repConfidence: 0.8, mobility: .moving)
        let state = WatchSessionState(routineName: "Empuje B", current: SetRef(slot: "bench-press", index: 2), exerciseKey: "bench-press",
                                      exerciseName: "Press de banca", mobility: .moving, weight: 60, plannedReps: 8, isTimed: false,
                                      isResting: true, isFinished: false)
        for message in [WatchMessage.setDetected(report), .state(state), .review(setID: report.id, review: .corrected(reps: 9)),
                        .startRequested(), .stateRequested(), .sessionEnded(saved: true), .startDeclined] {
            #expect(try WatchMessage.decode(message.encoded()) == message)
        }
        #expect(state.detects)
    }
}

/// Las grabaciones reales (o sintéticas) que se agreguen a `Fixtures/` se prueban solas.
@Suite("Grabaciones del dataset")
struct FixtureTests {
    @Test("Cada grabación de Fixtures: el motor encuentra sus series revisadas")
    func fixtures() throws {
        let urls = Bundle.module.urls(forResourcesWithExtension: "json", subdirectory: "Fixtures") ?? []
        #expect(!urls.isEmpty)
        for url in urls where url.lastPathComponent.hasSuffix(MotionRecording.fileExtension) {
            let recording = try MotionRecording.decode(Data(contentsOf: url))
            var report = MotionEvaluation.Report(matches: [], falsePositives: [], minutes: 0)
            for mobility in WristMobility.allCases {
                let truth = recording.groundTruth.filter { $0.mobility == mobility }
                guard !truth.isEmpty else { continue }
                let detected = recording.replay(profile: .standard(for: mobility, sampleRate: recording.sampleRate))
                    .compactMap { item -> (set: DetectedSet, at: TimeInterval)? in
                        if case .setEnded(let set) = item.event { return (set, item.at) }
                        return nil
                    }
                report = report + MotionEvaluation.match(truth: truth, detected: detected, minutes: recording.duration / 60)
            }
            print("── \(url.lastPathComponent)\n\(report.summary)")
            #expect(report.recall >= 0.8, "\(url.lastPathComponent)")
        }
    }
}
