import Testing
import Foundation
import CenitCore
import CenitMotion
@testable import CenitWatch

@MainActor
@Suite(.serialized)
struct MotionRecorderTests {
    private let folder = FileManager.default.temporaryDirectory.appending(path: "grabadora-\(UUID().uuidString)", directoryHint: .isDirectory)
    private var parts: URL { folder.appending(path: "partes", directoryHint: .isDirectory) }

    /// Tres minutos a 200 por segundo, como el sensor, con una serie marcada en el iPhone en el minuto 1.
    private func record(_ recorder: MotionRecorder) {
        recorder.begin(sensor: .synthetic, sampleRate: 200, clockOffset: 1_000)
        for second in 0..<180 {
            recorder.append((0..<200).map { i in
                MotionSample(time: 50 + Double(second) + Double(i) / 200, acceleration: Vector3(0.1, 0, 0), rotation: .zero, gravity: Vector3(0, 0, -1))
            })
            if second == 90 {
                recorder.sync([SetLog(ref: SetRef(slot: "a", index: 0), exerciseID: "bench-press", kind: .normal, side: .both,
                                      performance: .init(weight: 60, reps: 9),
                                      completedAt: Date(timeIntervalSinceReferenceDate: 1_050 + 85))]) { _ in 10 }
            }
        }
    }

    private func recordings() async throws -> [MotionRecording] {
        // Con la Mac ocupada el disco puede tardar más que un plazo fijo: se espera a que acabe.
        await MotionRecorder.waitForDisk()
        for _ in 0..<100 {
            let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
            let done = files.filter { MotionRecordingOutbox.isRecording($0.lastPathComponent) }
            if !done.isEmpty { return try done.compactMap { try MotionRecordingParts.read($0) } }
            try await Task.sleep(for: .milliseconds(50))
        }
        return []
    }

    private func enabled(_ body: () async throws -> Void) async throws {
        let before = MotionRecorder.isEnabled
        MotionRecorder.isEnabled = true
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer {
            MotionRecorder.isEnabled = before
            try? FileManager.default.removeItem(at: folder)
        }
        try await body()
    }

    @Test("Al terminar: 50 muestras por segundo y la serie del iPhone con sus reps, las del plan, su peso y su hora")
    func finished() async throws {
        try await enabled {
            let recorder = MotionRecorder(partsFolder: parts, outputFolder: folder)
            record(recorder)
            recorder.finish()
            let recording = try #require(try await recordings().first)
            #expect(recording.sampleRate == 50)
            #expect(recording.sampleCount == 9_000)
            let set = try #require(recording.sets?.first)
            #expect(set.reps == 9 && set.plannedReps == 10 && set.weight == 60 && set.exerciseKey == "bench-press")
            #expect(abs(set.at - 85) < 0.1)
            #expect(MotionRecordingParts.leftovers(in: parts).isEmpty)
        }
    }

    @Test("Tras una pausa, lo grabado sigue siendo lo mismo que promedia el conteo")
    func pauseKeepsTheAverageAligned() async throws {
        try await enabled {
            func batch(_ from: Double, _ count: Int) -> [MotionSample] {
                (0..<count).map { MotionSample(time: from + Double($0) / 200, acceleration: Vector3(Double($0) / 1_000, 0, 0), rotation: .zero) }
            }
            // La pausa llega a medio grupo de cuatro.
            let before = batch(0, 402), after = batch(10, 400)
            let recorder = MotionRecorder(partsFolder: parts, outputFolder: folder)
            recorder.begin(sensor: .synthetic, sampleRate: 200, clockOffset: 0)
            recorder.append(before)
            recorder.sensorRestarted()
            recorder.append(after)
            recorder.finish()
            var first = Decimator(from: 200, to: 50), second = Decimator(from: 200, to: 50)
            let live = before.compactMap { first.push($0) } + after.compactMap { second.push($0) }
            var expected = MotionRecording.Columns()
            expected.append(live, origin: live[0].time)
            let saved = try await recordings()
            #expect(saved.first?.columns == expected)
        }
    }

    @Test("Cada serie dice cómo se cerró su pregunta: botón, corona o tiempo", arguments: MotionRecording.Answer.Closing.allCases)
    func howItClosed(_ closing: MotionRecording.Answer.Closing) async throws {
        try await enabled {
            let now = Date.now
            let recorder = MotionRecorder(partsFolder: parts, outputFolder: folder)
            let manager = WorkoutManager.shared
            let workout = OfflineWorkout(routine: WatchDemo.push(day: now), unit: .kilograms, startedAt: now.addingTimeInterval(-60))
            manager.loadDemo(phone: nil, offline: workout, prompt: nil, heartRate: nil)
            manager.recorder = recorder
            defer {
                manager.recorder = MotionRecorder()
                for item in WatchConnector.shared.queue.items { WatchConnector.shared.queue.acknowledge(item.id) }
            }
            recorder.begin(sensor: .synthetic, sampleRate: 200, clockOffset: now.timeIntervalSinceReferenceDate)
            recorder.append((0..<200).map { MotionSample(time: Double($0) / 200, acceleration: Vector3(0, 0, 0), rotation: .zero) })
            manager.primaryChanged(at: .distantPast)
            manager.completeManually()
            manager.primaryChanged(at: .distantPast)
            let shown = try #require(manager.prompt).logged
            switch closing {
            case .button: manager.primaryAction()
            case .crown:
                manager.turnCrown(to: shown - 2)
                manager.tick(at: .now.addingTimeInterval(60))
            case .timeout: manager.tick(at: .now.addingTimeInterval(60))
            case .interrupted: manager.resolve(try #require(manager.prompt).review)
            }
            #expect(manager.prompt == nil)
            recorder.sync(try #require(manager.offline).session.logs)
            recorder.finish()
            let saved = try await recordings()
            let set = try #require(saved.first?.sets?.first)
            let answer = try #require(set.answer)
            #expect(answer.closing == closing)
            // El toque, no el cierre de la pregunta; y hasta dónde tenía lecturas el motor.
            #expect(set.taps?.count == 1 && set.taps.map { abs($0[0].lastSample - 0.99) < 0.02 && $0[0].at < 30 } == true)
            #expect(answer.crownTurned == (closing == .crown))
            #expect(answer.shown == shown && answer.shownFrom == .plan)
            #expect(answer.final == (closing == .crown ? shown - 2 : shown) && set.reps == answer.final)
        }
    }

    @Test("El conteo que llega tarde queda en su serie, con lo que tardó, aunque la grabación ya haya terminado", arguments: [false, true])
    func lateCount(finishedBefore: Bool) async throws {
        try await enabled {
            let recorder = MotionRecorder(partsFolder: parts, outputFolder: folder)
            recorder.begin(sensor: .synthetic, sampleRate: 200, clockOffset: 1_000)
            recorder.append((0..<8_000).map { MotionSample(time: Double($0) / 200, acceleration: Vector3(0, 0, 0), rotation: .zero) })
            var sets = (0..<2).map { DetectedSet(start: 2 + Double($0) * 15, end: 14 + Double($0) * 15, estimatedReps: nil, confidence: 0.9,
                                                 repConfidence: nil, mobility: .moving) }
            for set in sets { recorder.label(set, exerciseKey: "db-curl", weight: 12, counting: true) }
            // La primera se corrigió a 7 y la segunda se confirmó en las 10 del plan, las dos antes de su conteo.
            recorder.review(sets[0].id, review: .corrected(reps: 7), shown: 10)
            recorder.review(sets[1].id, review: .confirmed, shown: 10)
            if finishedBefore { recorder.finish() }
            for i in [1, 0] {
                sets[i].estimatedReps = 9 + i
                sets[i].legacyReps = 8
                recorder.counted(sets[i], milliseconds: 640.04)
            }
            if !finishedBefore { recorder.finish() }
            let labels = try #require(try await recordings().first).labels
            #expect(labels.map(\.detectedReps) == [9, 10] && labels.map(\.legacyReps) == [8, 8])
            #expect(labels.map(\.loggedReps) == [7, 10] && labels.map(\.repSource) == [.watchCorrected, .watchConfirmed])
            #expect(labels.map(\.countMilliseconds) == [640, 640])
        }
    }

    @Test("Una serie trae el lugar de la que vio el motor, con sus reps crudas; si se repite en ese lugar, no hereda la respuesta")
    func labelOfTheSet() async throws {
        try await enabled {
            let recorder = MotionRecorder(partsFolder: parts, outputFolder: folder)
            recorder.begin(sensor: .synthetic, sampleRate: 200, clockOffset: 1_000)
            recorder.append((0..<8_000).map { MotionSample(time: Double($0) / 200, acceleration: Vector3(0, 0, 0), rotation: .zero) })
            let seen = DetectedSet(start: 5, end: 30, estimatedReps: 11, confidence: 0.9, repConfidence: 0.3, mobility: .fixed,
                                   legacyReps: 9, tapCount: TapRepCount(reps: 11, confidence: 0.3, proposes: true, closedByTap: true))
            recorder.label(seen, exerciseKey: "bench-press", weight: 60)
            func log(_ index: Int, at second: Double) -> SetLog {
                SetLog(ref: SetRef(slot: "a", index: index), exerciseID: "bench-press", kind: .normal, side: .both,
                       performance: .init(weight: 60, reps: 10), completedAt: Date(timeIntervalSinceReferenceDate: 1_000 + second))
            }
            let first = log(0, at: 32), second = log(1, at: 38)
            let prompt = RepsPrompt(setID: seen.id, ref: first.ref, logged: 10, weight: 60, setEnd: first.completedAt, setNumber: 1,
                                    shownAt: first.completedAt, isManual: true)
            recorder.tapped(first.ref, at: first.completedAt.addingTimeInterval(-0.4))
            recorder.answered(first.ref, setID: seen.id, at: prompt.setEnd, .init(prompt, review: .confirmed, closing: .button))
            // Una respuesta de otra hora en el lugar de la segunda: era de una serie que ya se quitó.
            recorder.answered(second.ref, setID: UUID(), at: second.completedAt.addingTimeInterval(-600), .init(prompt, review: .confirmed, closing: .button))
            // «Deshacer»: la tercera se tocó y ya no está.
            recorder.tapped(SetRef(slot: "a", index: 2), at: first.completedAt.addingTimeInterval(5))
            recorder.sync([first, second])
            recorder.finish()
            let recording = try #require(try await recordings().first)
            let sets = try #require(recording.sets)
            #expect(sets[0].answer?.closing == .button && sets[0].label == 0)
            #expect(recording.labels[0].legacyReps == 9 && recording.labels[0].tapCount == seen.tapCount)
            #expect(recording.labels[0].detectedReps == 11 && abs(recording.labels[0].end - 30) < 0.1)
            let tap = try #require(sets[0].taps?.first)
            #expect(abs(tap.at - 31.6) < 0.1)
            #expect(sets[1].taps == nil)
            #expect(recording.undoneTaps?.count == 1)
            #expect(sets[1].answer == nil && sets[1].label == nil)
            #expect(recording.marksAlone != nil && recording.appVersion != nil)
            #expect(recording.counterVersion == WorkoutManager.counter.version)
        }
    }

    @Test("La grabación dice cada vez que el detector empezó limpio: al empezar, al cambiar de muñeca, de perfil y tras una pausa")
    func resets() async throws {
        try await enabled {
            let recorder = MotionRecorder(partsFolder: parts, outputFolder: folder)
            recorder.begin(sensor: .synthetic, sampleRate: 200, clockOffset: 0)
            var level = 0.8
            recorder.battery = { level }
            let moving = MotionProfile.standard(for: .moving, sampleRate: 50), fixed = MotionProfile.standard(for: .fixed, sampleRate: 50)
            var other = fixed
            other.accelerationReference *= 2
            @MainActor func second(_ n: Int, _ usesModel: Bool, _ profile: MotionProfile) {
                recorder.willRun(usesModel: usesModel, profile: profile)
                recorder.append((0..<200).map { MotionSample(time: Double(n) + Double($0) / 200, acceleration: Vector3(0, 0, 0), rotation: .zero) })
            }
            second(0, true, moving)
            second(1, true, moving)
            second(2, false, fixed)
            second(3, false, other)
            recorder.sensorRestarted()
            second(20, false, other)
            level = 0.76
            recorder.finish()
            let saved = try await recordings()
            #expect(saved.first?.batteryStart == 0.8 && saved.first?.batteryEnd == 0.76)
            let resets = try #require(saved.first?.resets)
            #expect(resets.map(\.reason) == [.sensor, .detector, .profile, .sensor])
            #expect(resets.map(\.usesModel) == [true, false, false, false])
            #expect(zip(resets, [0, 2, 3, 4]).allSatisfy { abs($0.at - $1) < 0.03 }, "\(resets.map(\.at))")
        }
    }

    @Test("La app se cierra a medias: al abrirla se arma lo grabado; la que se está grabando no se toca")
    func recoveredAfterACrash() async throws {
        try await enabled {
            let recorder = MotionRecorder(partsFolder: parts, outputFolder: folder)
            record(recorder)
            // Lo que quedaría en disco si la app se cerrara aquí.
            MotionRecorder.recover(partsFolder: parts, outputFolder: folder)
            await MotionRecorder.waitForDisk()
            #expect(MotionRecordingParts.leftovers(in: parts).count == 1, "Sigue grabando")
            let after = folder.appending(path: "tras-cerrarse", directoryHint: .isDirectory)
            try FileManager.default.copyItem(at: parts, to: after)
            MotionRecorder.recover(partsFolder: after, outputFolder: folder)
            let recording = try #require(try await recordings().first)
            #expect(recording.sampleCount >= 6_000, "Se pierde cuando mucho el último minuto")
            #expect(recording.sets?.first?.reps == 9)
        }
    }

    @Test("El reloj borra una grabación solo cuando el iPhone avisa que guardó esa")
    func deletedWithTheReceipt() async throws {
        try await enabled {
            let mine = folder.appending(path: "a.cenitmotion.json"), other = folder.appending(path: "cola.json")
            try Data("{}".utf8).write(to: mine)
            try Data("{}".utf8).write(to: other)
            MotionOutbox.delivered("a.cenitmotion.json")
            #expect(FileManager.default.fileExists(atPath: mine.path), "Entregada no es guardada")
            MotionOutbox.saved("cola.json", in: folder)
            MotionOutbox.saved("a.cenitmotion.json", in: folder)
            #expect(!FileManager.default.fileExists(atPath: mine.path))
            #expect(FileManager.default.fileExists(atPath: other.path))
        }
    }
}
