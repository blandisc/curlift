import Testing
import Foundation
import SwiftData
import SwiftUI
import UIKit
import CenitCore
import CenitTools
import CenitConnect
import CenitConnectTesting
import CryptoKit
import Synchronization
@testable import Cenit

// Claude y ChatGPT dentro de la app: qué se lee, qué propuestas entran, que nada cambie sin el sí de la persona y que lo
// aceptado se cumpla la próxima sesión. Todo en memoria; nada sale a la red.

@MainActor
private struct Lab {
    let context: ModelContext
    let defaults: UserDefaults
    let routine: Routine
    var now = canvasToday

    init() throws {
        context = try makeContext()
        defaults = try #require(UserDefaults(suiteName: "asistentes-\(UUID().uuidString)"))
        routine = try pushRoutine(context)
    }

    var proposals: AssistantProposals { AssistantProposals(context: context, now: now, defaults: defaults) }
    var log: PersistentAgentChangeLog { PersistentAgentChangeLog(context: context) }

    func rows() -> [AssistantPlan.Row] { AssistantPlan(context: context, now: now, leavesPhone: true).rows(of: routine) }
    func position(_ key: String) throws -> Int { try #require(rows().firstIndex { $0.exercise.key == key }) }

    static func id(_ n: UInt8) -> String { AssistantProposal.id(of: UUID(uuid: (n, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15))) }

    /// Lo que mandaría el servicio: las series de hoy con otro peso, otras reps u otro número de series.
    func sets(_ n: UInt8, _ key: String = "bench-press", add: Double = 0, reps: Int? = nil, count: Int? = nil, created: Date? = nil) throws -> AssistantProposal {
        let position = try position(key)
        let before = rows()[position].sets.map(CopyShape.Serie.init)
        var work = before.filter { $0.t != "warmup" }.map { serie in
            var serie = serie
            serie.k += add
            if let reps { serie.r = reps }
            return serie
        }
        if let count { work = (0..<count).map { work[min($0, work.count - 1)] } }
        return proposal(n, .sets(routine: routine.key, exercise: key, position: position + 1, before: before,
                                 after: before.filter { $0.t == "warmup" } + work), created: created)
    }

    func proposal(_ n: UInt8, _ change: AssistantProposal.Change, created: Date? = nil) -> AssistantProposal {
        AssistantProposal(id: Self.id(n), connection: "c", client: .claude, created: created ?? now.addingTimeInterval(-300),
                          expires: now.addingTimeInterval(6 * 86_400), change: change)
    }

    func model() -> AssistantModel {
        AssistantModel(context: context, now: now, connector: ConnectorServices.memorySettings(),
                       link: AssistantServices.memoryLink(base: nil), defaults: defaults)
    }

    func work(_ key: String = "bench-press", at date: Date? = nil) throws -> [SetSpec] {
        var history = TrainingHistory(context: context, before: date ?? now)
        history.lightWeeks = []
        history.accepted = AcceptedLoad.stored(defaults)
        return try #require(Planner.plan(for: routine, history: history, now: date ?? now).exercises.first { $0.exerciseID == key }).sets.filter(\.kind.isWorking)
    }
}

@MainActor
@Suite("Claude y ChatGPT: propuestas", .serialized)
struct AsistentesPropuestasTests {
    @Test("Lo que llega espera el sí: no cambia nada, por chico que sea")
    func waits() throws {
        let lab = try Lab()
        let before = lab.routine.toolItems
        #expect(lab.proposals.review([try lab.sets(1, add: 2.5)]).isEmpty)
        #expect(lab.routine.toolItems == before)
        #expect(lab.log.pending().count == 1 && AcceptedLoad.stored(lab.defaults).isEmpty)
        // Llegar otra vez no la repite.
        #expect(lab.proposals.review([try lab.sets(1, add: 2.5)]).isEmpty)
        #expect(lab.log.pending().count == 1)
    }

    @Test("Aceptar un peso: la próxima sesión sale con ese peso, y al entrenarlo la progresión sigue desde ahí")
    func acceptedWeightIsHonored() throws {
        let lab = try Lab()
        let today = try lab.work()
        let wanted = (today.first?.weight ?? 0) + 5
        #expect(lab.proposals.review([try lab.sets(1, add: 5)]).isEmpty)
        let model = lab.model()
        let row = try #require(model.pending.first)
        #expect(row.compare?.today != row.compare?.after)
        model.apply(row.id)
        #expect(model.problem == nil && model.pending.isEmpty)
        #expect(try lab.work().allSatisfy { abs($0.weight - wanted) < 0.001 })
        #expect(try lab.work().map(\.reps) == today.map(\.reps))
        // Deshacer: vuelve lo de antes, solo.
        model.undo(row.id)
        #expect(try lab.work() == today)
        model.redo(row.id)
        // Se entrena: lo aceptado ya no manda; la progresión parte de lo que se hizo.
        let session = Workout(startedAt: lab.now.addingTimeInterval(3600), routineName: lab.routine.name, routineKey: lab.routine.key, type: lab.routine.trainingType)
        session.endedAt = session.startedAt.addingTimeInterval(3000)
        lab.context.insert(session)
        let bench = try #require(lab.routine.sortedItems.compactMap(\.exercise).first { $0.key == "bench-press" })
        session.sets = try lab.work().enumerated().map { index, spec in
            let set = WorkoutSet(order: index, exercise: bench, log: SetLog(ref: SetRef(slot: "bench-press#0", index: index), exerciseID: "bench-press", kind: spec.kind,
                side: spec.side, performance: spec.performance, seconds: nil, rpe: nil, source: .manual, dropSegments: [], completedAt: session.startedAt), target: spec)
            lab.context.insert(set)
            return set
        }
        try lab.context.save()
        let load = try #require(AcceptedLoad.stored(lab.defaults).first)
        let item = try #require(lab.routine.sortedItems.first { $0.exercise?.key == "bench-press" })
        #expect(!load.holds(routine: lab.routine.key, exercise: "bench-press", specs: item.specs, lastTrained: session.startedAt))
        #expect(try #require(lab.work(at: lab.now.addingTimeInterval(2 * 86_400)).first).weight >= wanted - 0.001)
    }

    @Test("Si propone justo lo que ya te toca, se enseña y no se contesta solo: probando pesos no se adivina el tuyo")
    func alreadyYours() throws {
        let lab = try Lab()
        let item = try #require(lab.routine.sortedItems.first { $0.exercise?.key == "bench-press" })
        item.progressionData = try JSONEncoder().encode(ProgressionRule.reserve(reps: 6, targetRIR: 2, increment: 2.5))
        for set in try lab.context.fetch(FetchDescriptor<WorkoutSet>()) { set.rpe = 6 }
        try lab.context.save()
        let place = try lab.position("bench-press")
        let here = try lab.work(), there = lab.rows()[place].sets.filter(\.kind.isWorking)
        let mine = try #require(here.first), theirs = try #require(there.first)
        try #require(abs(mine.weight - theirs.weight) > 0.1, "Si no son distintos, esta prueba no prueba nada")
        let guess = try lab.sets(1, add: mine.weight - theirs.weight, reps: mine.reps)
        #expect(lab.proposals.review([guess]).isEmpty)
        let row = try #require(lab.model().pending.first)
        #expect(row.compare != nil && row.compare?.today == row.compare?.after)
        // La siguiente vuelta tampoco dice nada: espera lo que conteste la persona.
        #expect(lab.proposals.review([guess]).isEmpty && lab.log.pending().count == 1)
    }

    @Test("Antes de aceptar un peso se ve el que de verdad toca hoy, no el de referencia que leyó el asistente")
    func cardShowsTheRealWeight() throws {
        let lab = try Lab()
        let item = try #require(lab.routine.sortedItems.first { $0.exercise?.key == "bench-press" })
        item.progressionData = try JSONEncoder().encode(ProgressionRule.reserve(reps: 6, targetRIR: 2, increment: 2.5))
        for set in try lab.context.fetch(FetchDescriptor<WorkoutSet>()) { set.rpe = 6 }
        try lab.context.save()
        let place = try lab.position("bench-press")
        let real = AssistantPlan(context: lab.context, now: lab.now, leavesPhone: false).rows(of: lab.routine)[place].sets
        let reference = lab.rows()[place].sets
        let said = { AssistantChangeText.sets($0, bodyweight: false) }
        try #require(said(real) != said(reference), "Si no son distintos, esta prueba no prueba nada")
        // 20 más: con 5 cae justo en el que toca, y entonces «Hoy» y «Quedaría» dicen lo mismo.
        #expect(lab.proposals.review([try lab.sets(1, add: 20)]).isEmpty)
        let compare = try #require(lab.model().pending.first?.compare)
        #expect(compare.today == said(real))
        #expect(compare.after != compare.today)
    }

    @Test("Descartar no toca nada, y se le avisa al servicio como descartado")
    func discard() throws {
        let lab = try Lab()
        let before = lab.routine.toolItems
        let proposal = try lab.sets(1, add: 2.5)
        _ = lab.proposals.review([proposal])
        let model = lab.model()
        model.discard(try #require(model.pending.first?.id))
        #expect(lab.routine.toolItems == before && model.pending.isEmpty)
        #expect(lab.proposals.review([proposal]) == [proposal.id: .discarded])
    }

    @Test("Si lo de hoy ya no es lo que vio el asistente, la propuesta no entra")
    func doesNotFit() throws {
        let lab = try Lab()
        var stale = try lab.sets(1, add: 2.5)
        guard case .sets(let routine, let exercise, let position, var before, let after) = stale.change else { return }
        before[before.count - 1].k -= 10
        stale.change = .sets(routine: routine, exercise: exercise, position: position, before: before, after: after)
        #expect(lab.proposals.review([stale]) == [stale.id: .doesNotFit])
        let other = lab.proposal(2, .sets(routine: routine, exercise: "otro", position: position, before: before, after: after))
        let gone = lab.proposal(3, .sets(routine: "no-existe", exercise: exercise, position: position, before: before, after: after))
        #expect(lab.proposals.review([other, gone]) == [other.id: .doesNotFit, gone.id: .doesNotFit])
        #expect(lab.log.pending().isEmpty)
    }

    @Test("Un peso, unas reps o un número de series imposibles no entran", arguments: [(600.0, nil, nil), (-300, nil, nil), (.nan, nil, nil), (0, 0, nil), (0, 500, nil), (0, nil, 40)] as [(Double, Int?, Int?)])
    func outOfRange(_ add: Double, _ reps: Int?, _ count: Int?) throws {
        let lab = try Lab()
        let proposal = try lab.sets(1, add: add, reps: reps, count: count)
        #expect(lab.proposals.review([proposal]) == [proposal.id: .doesNotFit])
    }

    @Test("Solo cambian peso, reps y número de series: notas, calentamiento, regla y los demás ejercicios siguen iguales")
    func onlyThoseThree() throws {
        let lab = try Lab()
        let before = lab.routine.toolItems
        let position = try lab.position("bench-press")
        _ = lab.proposals.review([try lab.sets(1, add: 5, reps: 5, count: 5)])
        let model = lab.model()
        model.apply(try #require(model.pending.first?.id))
        let after = lab.routine.toolItems
        #expect(after[position].series.filter { $0.tipo != "warmup" }.count == 5)
        #expect(after[position].series.filter { $0.tipo == "warmup" }.map(\.reps) == before[position].series.filter { $0.tipo == "warmup" }.map(\.reps))
        var same = after
        same[position].series = before[position].series
        #expect(same == before)
    }

    @Test("Diez esperando como tope, y lo de más de 7 días se quita aunque no haya internet")
    func limits() throws {
        var lab = try Lab()
        let old = try lab.sets(99, add: 2.5, created: lab.now.addingTimeInterval(-8 * 86_400))
        #expect(lab.proposals.review([old]) == [old.id: .doesNotFit])
        let many = try (1...12).map { try lab.sets(UInt8($0), add: Double($0) * 2.5) }
        #expect(lab.proposals.review(many).count == 2 && lab.log.pending().count == 10)
        let fresh = AssistantChangeText(context: lab.context, now: lab.now)
        let count = lab.log.pending().count { fresh.canReview($0) }
        #expect(count == 10)
        #expect(!fresh.hasCalculatedPlan)
        let first = try #require(lab.log.pending().first)
        #expect(fresh.compare(first) != nil)
        #expect(fresh.hasCalculatedPlan)
        lab.now = lab.now.addingTimeInterval(8 * 86_400)
        let stale = AssistantChangeText(context: lab.context, now: lab.now)
        let visible = lab.log.pending().filter { stale.canReview($0) }
        #expect(visible.isEmpty)
        #expect(lab.log.pending().count == 10)
        let before = lab.routine.toolItems
        let model = lab.model()
        #expect(model.pending.isEmpty && lab.log.pending().isEmpty && lab.routine.toolItems == before)
    }

    @Test("Dos propuestas de la misma rutina se aplican una tras otra")
    func twoInARow() throws {
        let lab = try Lab()
        let keys = lab.rows().filter { row in !row.isFixed && !row.sets.contains { $0.kind == .drop || $0.kind.isTimed } }.map(\.exercise.key)
        try #require(Set(keys).count >= 2)
        _ = lab.proposals.review([try lab.sets(1, keys[0], reps: 5), try lab.sets(2, keys[1], reps: 6)])
        let model = lab.model()
        for id in model.pending.map(\.id) { model.apply(id) }
        #expect(model.problem == nil && model.pending.isEmpty)
        #expect(try lab.work(keys[0]).allSatisfy { $0.reps == 5 } && lab.work(keys[1]).allSatisfy { $0.reps == 6 })
    }

    @Test("Aceptar a media sesión no toca la que está abierta, ni al retomarla: cuenta desde la siguiente")
    func acceptedMidSession() throws {
        var lab = try Lab()
        let clock = TestClock(lab.now)
        let session = SessionModel(routine: lab.routine, context: lab.context, clock: clock)
        session.primaryAction()
        let plan = session.session.exercises, logs = session.session.logs
        let wanted = try #require(lab.work().first).weight + 5
        try #require(plan.first { $0.exerciseID == "bench-press" }?.sets.contains { abs($0.weight - wanted) < 0.001 } == false)
        lab.now = lab.now.addingTimeInterval(600)
        _ = lab.proposals.review([try lab.sets(1, add: 5)])
        let model = lab.model()
        let row = try #require(model.pending.first)
        #expect(row.detail?.contains("desde hoy") == false && row.detail?.contains("from today") == false)
        model.apply(row.id)
        #expect(model.problem == nil)
        #expect(session.session.exercises == plan && session.session.logs == logs)
        let start = session.session.startedAt
        let open = try #require(lab.context.fetch(FetchDescriptor<Workout>()).first { $0.endedAt == nil && $0.startedAt == start })
        let resumed = try #require(SessionModel(resuming: open, context: lab.context, clock: clock))
        #expect(resumed.session.exercises == plan && resumed.session.logs == logs)
        clock.now = lab.now.addingTimeInterval(1200)
        session.finish()
        #expect(open.endedAt != nil)
        #expect(try lab.work(at: lab.now.addingTimeInterval(2 * 86_400)).allSatisfy { abs($0.weight - wanted) < 0.001 })
    }

    @Test("Mover un día enseña los dos lados y también espera")
    func movesADay() throws {
        let lab = try Lab()
        let from = try #require(lab.routine.weekdays.min())
        let taken = Set(try lab.context.fetch(FetchDescriptor<Routine>()).flatMap(\.weekdays))
        let to = try #require((1...7).first { !taken.contains($0) })
        _ = lab.proposals.review([lab.proposal(1, .day(routine: lab.routine.key, from: from, to: to))])
        #expect(lab.routine.weekdays.contains(from))
        let model = lab.model()
        let row = try #require(model.pending.first)
        #expect(row.compare?.today.isEmpty == false && row.compare?.today != row.compare?.after)
        model.apply(row.id)
        #expect(model.problem == nil && lab.routine.weekdays.contains(to) && !lab.routine.weekdays.contains(from))
    }

    @Test("Al desconectar se van las que esperaban; lo que propuso Siri u otro modelo se queda")
    func disconnecting() throws {
        let lab = try Lab()
        AssistantDemo.seedChanges(context: lab.context, today: lab.now)
        let others = lab.log.pending().count
        _ = lab.proposals.review([try lab.sets(1, add: 2.5)])
        #expect(lab.log.pending().count == others + 1)
        _ = lab.proposals.review([])
        #expect(lab.log.pending().count == others)
    }

    @Test("Lo que decide un porcentaje de tu máximo no se puede proponer")
    func percentIsFixed() throws {
        let lab = try Lab()
        let proposal = try lab.sets(1, add: 2.5)
        let item = try #require(lab.routine.sortedItems.first { $0.exercise?.key == "bench-press" })
        item.setProgression(.percentOfTrainingMax(weeks: [], cycleIncrement: 2.5), manual: false)
        try lab.context.save()
        #expect(lab.rows()[try lab.position("bench-press")].isFixed)
        #expect(lab.proposals.review([proposal]) == [proposal.id: .doesNotFit])
    }
}

@MainActor
@Suite("Claude y ChatGPT: la copia y la app", .serialized)
struct AsistentesAppTests {
    /// La copia con todos los permisos, con algo privado sembrado antes. `marks` no puede aparecer por ningún lado.
    private func expectNotCopied(_ marks: [String], _ plant: (ModelContext) throws -> Void) async throws {
        let container = try CenitSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        try Seed.run(in: context, now: canvasToday)
        try plant(context)
        try context.save()
        let source = await AssistantCopyReader.source(container: container, now: canvasToday, historyInPlan: true)
        #expect(!source.workouts.isEmpty && !source.routines.isEmpty && !source.planned.isEmpty)
        let text = CopyBuilder.pieces(source, permissions: Set(AssistantPermission.allCases)).values.map { String(decoding: $0, as: UTF8.self) }.joined()
        for mark in marks { #expect(!text.contains(mark), "\(mark)") }
    }

    private static let secret = "SECRETO"

    @Test("No salen el pulso, las calorías, el identificador de Salud ni la fecha de nacimiento")
    func healthStays() async throws {
        try await expectNotCopied([Self.secret, "987", "1931"]) { context in
            for workout in try context.fetch(FetchDescriptor<Workout>()) {
                workout.averageHeartRate = 987
                workout.peakHeartRate = 9_871
                workout.activeKilocalories = 98_765
                workout.healthWorkoutID = Self.secret
            }
            try profile(context).birthDate = Date(timeIntervalSince1970: -1_220_000_000)
        }
    }

    @Test("El esfuerzo no sale: ni el de la serie, ni el del entrenamiento, ni si se terminó antes")
    func effortStays() async throws {
        try await expectNotCopied([Self.secret, "7.77", "98711"]) { context in
            for workout in try context.fetch(FetchDescriptor<Workout>()) {
                workout.effortRaw = Self.secret
                workout.estimatedEffortScore = 98_711
                workout.endedEarly = true
                for set in workout.sets ?? [] { set.rpe = 7.77 }
            }
        }
    }

    @Test("Las notas no salen: ni las del entrenamiento, la serie, el ejercicio o la rutina, ni la explicación de su programa")
    func notesStay() async throws {
        try await expectNotCopied([Self.secret]) { context in
            for workout in try context.fetch(FetchDescriptor<Workout>()) {
                workout.notes = Self.secret
                for set in workout.sets ?? [] { set.note = Self.secret }
            }
            for exercise in try context.fetch(FetchDescriptor<Exercise>()) { exercise.note = Self.secret }
            for routine in try context.fetch(FetchDescriptor<Routine>()) {
                for item in routine.items ?? [] {
                    item.pinnedNote = Self.secret
                    item.pinnedNoteEN = Self.secret
                }
                // Las nuevas: lo que anota la persona y lo que cambió de la explicación.
                let note = RoutineNote(routineKey: routine.key)
                note.note = Self.secret
                note.editedExplanation = Self.secret
                note.explanationData = Data(Self.secret.utf8)
                context.insert(note)
            }
        }
    }

    @Test("Las fotos no salen: ni la tuya ni las de tus ejercicios")
    func photosStay() async throws {
        let photo = Data(Self.secret.utf8)
        try await expectNotCopied([Self.secret, photo.base64EncodedString()]) { context in
            try profile(context).photoData = photo
            for exercise in try context.fetch(FetchDescriptor<Exercise>()) { exercise.photoData = photo }
        }
    }

    @Test("El peso corporal no sale, ni la estatura, ni tu nombre")
    func bodyStays() async throws {
        try await expectNotCopied([Self.secret, "83.37", "198.7"]) { context in
            context.insert(BodyWeightEntry(date: canvasToday, kilograms: 83.37))
            let profile = try profile(context)
            profile.name = Self.secret
            profile.bodyMassKilograms = 83.37
            profile.heightCentimeters = 198.7
        }
    }

    private func profile(_ context: ModelContext) throws -> UserProfile {
        if let found = try context.fetch(FetchDescriptor<UserProfile>()).first { return found }
        let new = UserProfile()
        context.insert(new)
        return new
    }

    @Test("El esfuerzo no se puede deducir: con esfuerzos distintos la copia es idéntica, aunque en el iPhone toque otro peso")
    func effortCannotBeInferred() async throws {
        let container = try CenitSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        try Seed.run(in: context, now: canvasToday)
        let routine = try pushRoutine(context)
        // La regla que más usa el esfuerzo: por reserva.
        for item in routine.sortedItems { item.progressionData = try JSONEncoder().encode(ProgressionRule.reserve(reps: 6, targetRIR: 2, increment: 2.5)) }
        var copies: [[String: Data]] = []
        var here: [[[SetSpec]]] = []
        for effort in [6.0, 10.0] {
            for set in try context.fetch(FetchDescriptor<WorkoutSet>()) { set.rpe = effort }
            try context.save()
            copies.append(CopyBuilder.pieces(await AssistantCopyReader.source(container: container, now: canvasToday, historyInPlan: true), permissions: Set(AssistantPermission.allCases)))
            here.append(AssistantPlan(context: context, now: canvasToday, leavesPhone: false).rows(of: routine).map(\.sets))
        }
        #expect(here[0] != here[1], "Si aquí no cambia nada, esta prueba no prueba nada")
        #expect(copies[0] == copies[1])
    }

    @Test("Tampoco por lo que tocaba la vez pasada, que se calculó con el esfuerzo", arguments: [
        ProgressionRule.reserve(reps: 6, targetRIR: 2, increment: 2.5), .doubleProgression(minReps: 6, maxReps: 10, increment: 2.5), .linear(increment: 2.5)])
    func effortCannotBeInferredFromLastTarget(rule: ProgressionRule) async throws {
        let container = try CenitSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        try Seed.run(in: context, now: canvasToday)
        let routine = try pushRoutine(context)
        for item in routine.sortedItems { item.progressionData = try JSONEncoder().encode(rule) }
        var copies: [[String: Data]] = []
        var here: [[[SetSpec]]] = []
        for (weight, reps) in [(10.0, 1), (0.0, 0)] {
            for set in try context.fetch(FetchDescriptor<WorkoutSet>()) {
                set.targetWeight += weight
                set.targetReps += reps
            }
            try context.save()
            copies.append(CopyBuilder.pieces(await AssistantCopyReader.source(container: container, now: canvasToday, historyInPlan: true), permissions: Set(AssistantPermission.allCases)))
            here.append(AssistantPlan(context: context, now: canvasToday, leavesPhone: false).rows(of: routine).map(\.sets))
            for set in try context.fetch(FetchDescriptor<WorkoutSet>()) {
                set.targetWeight -= weight
                set.targetReps -= reps
            }
        }
        #expect(here[0] != here[1], "Si aquí no cambia nada, esta prueba no prueba nada")
        #expect(copies[0] == copies[1])
    }

    /// Un programa calcula lo que toca por su lado (`TrainingHistory.outcomes(of:routineKey:program:)`): también sin el esfuerzo.
    @Test("Tampoco siguiendo un programa: ni por el esfuerzo ni por lo que tocaba la vez pasada")
    func effortCannotBeInferredInAProgram() async throws {
        var differs = 0
        for program in ProgramCatalog.all {
            let container = try CenitSchema.makeContainer(inMemory: true)
            let context = container.mainContext
            try Seed.run(in: context, now: canvasToday)
            let keys = Array(Set(ProgramStore.start(program, context: context, now: canvasToday).sortedDays.map(\.routineKey))).sorted()
            // Lo hecho fue con las rutinas del programa: así también cuenta lo de cada día.
            for (index, workout) in try context.fetch(FetchDescriptor<Workout>(sortBy: [SortDescriptor(\.startedAt)])).enumerated() {
                workout.routineKey = keys[index % keys.count]
            }
            let routines = try context.fetch(FetchDescriptor<Routine>()).filter { keys.contains($0.key) }
            var copies: [[String: Data]] = []
            var here: [[[SetSpec]]] = []
            for (effort, weight, reps) in [(6.0, 0.0, 0), (10.0, 10.0, 1)] {
                for set in try context.fetch(FetchDescriptor<WorkoutSet>()) {
                    set.rpe = effort
                    set.targetWeight += weight
                    set.targetReps += reps
                }
                try context.save()
                copies.append(CopyBuilder.pieces(await AssistantCopyReader.source(container: container, now: canvasToday, historyInPlan: true), permissions: Set(AssistantPermission.allCases)))
                here.append(routines.flatMap { AssistantPlan(context: context, now: canvasToday, leavesPhone: false).rows(of: $0).map(\.sets) })
            }
            #expect(copies[0] == copies[1], "\(program.id)")
            if here[0] != here[1] { differs += 1 }
        }
        #expect(differs > 0, "Si aquí no cambia nada, esta prueba no prueba nada")
    }

    @Test("Quien solo ve rutinas no sabe qué días entrenaste: el día hecho sale igual que uno que toca")
    func doneDaysDoNotShow() async throws {
        let container = try CenitSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        try Seed.run(in: context, now: canvasToday)
        let routines = try context.fetch(FetchDescriptor<Routine>())
        let a = try pushRoutine(context)
        let b = try #require(routines.first { $0.key != a.key })
        let today = WeekPlan.mondayBasedWeekday(canvasToday)
        for routine in routines { routine.weekdays = [] }
        a.weekdays = [today]
        try context.save()
        let key = ToolCodec.day(canvasToday, calendar: WeekPlan.calendar)
        let first = await AssistantCopyReader.source(container: container, now: canvasToday, historyInPlan: false)
        #expect(first.planned[key] == a.key)
        let workout = Workout(startedAt: canvasToday.addingTimeInterval(-120), routineName: b.localizedName,
                              routineKey: b.key, type: b.trainingType)
        workout.endedAt = canvasToday.addingTimeInterval(-10)
        context.insert(workout)
        try context.save()
        let second = await AssistantCopyReader.source(container: container, now: canvasToday, historyInPlan: false)
        let before = CopyBuilder.pieces(first, permissions: [.routines])
        let after = CopyBuilder.pieces(second, permissions: [.routines])
        #expect(before == after)
        let monday = try #require(WeekPlan.week(containing: canvasToday).first)
        context.insert(DaySwap(weekStart: monday, from: 0, to: today, routineKey: b.key))
        try context.save()
        let moved = await AssistantCopyReader.source(container: container, now: canvasToday, historyInPlan: false)
        #expect(moved.planned[key] == b.key)
    }

    @Test("El lunes de la segunda semana rota de A a B solo con permiso de historial")
    func rotatingProgramCopy() async throws {
        let container = try CenitSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        Seed.catalog(in: context)
        let program = try #require(ProgramCatalog.program("empezar"))
        let monday = try #require(WeekPlan.week(containing: canvasToday).first)
        let enrolled = ProgramStore.start(program, context: context, now: monday)
        let days = enrolled.sortedDays
        let next = try #require(WeekPlan.calendar.date(byAdding: .day, value: 7, to: monday))
        let key = ToolCodec.day(next, calendar: WeekPlan.calendar)
        let full = await AssistantCopyReader.source(container: container, now: monday, historyInPlan: true)
        let saved = await AssistantCopyReader.source(container: container, now: monday, historyInPlan: false)
        #expect(days[0].routineKey != days[1].routineKey)
        #expect(full.planned[key] == days[1].routineKey)
        #expect(saved.planned[key] == days[0].routineKey)
    }

    @Test("La copia dice las mismas series que verás al empezar")
    func sameAsThePlan() async throws {
        let container = try CenitSchema.makeContainer(inMemory: true)
        try Seed.run(in: container.mainContext, now: canvasToday)
        let source = await AssistantCopyReader.source(container: container, now: canvasToday, historyInPlan: true)
        let routine = try pushRoutine(container.mainContext)
        let rows = AssistantPlan(context: container.mainContext, now: canvasToday, leavesPhone: true).rows(of: routine)
        let copied = try #require(source.routines.first { $0.id == routine.key })
        #expect(copied.items.map(\.exercise) == routine.toolItems.map(\.ejercicioId))
        #expect(copied.items.map(\.sets) == rows.map { $0.sets.map(CopyShape.Serie.init) })
    }

    @Test("Sin dirección no existe: ni fila, ni enlace, ni copia")
    func hiddenWithoutAddress() throws {
        let app = AppModel(clock: FixedClock(now: canvasToday))
        // Como lo arma la app de verdad, no la de pruebas: hoy sale apagado.
        AssistantServices.configure(demo: false, testing: false, clock: FixedClock(now: canvasToday))
        #expect(AssistantServices.link.isAvailable == (AssistantServices.address != nil))
        AssistantServices.use(AssistantServices.memoryLink(base: nil))
        app.open(try #require(URL(string: "cenit://conectar?s=\(Lab.id(1))")))
        #expect(app.assistantRequest == nil)
        AssistantServices.use(AssistantServices.memoryLink(base: URL(string: "https://cenit.example")))
        defer { AssistantServices.use(AssistantServices.memoryLink(base: nil)) }
        app.showsTu = true
        app.open(try #require(URL(string: "cenit://conectar?s=../../x")))
        #expect(app.assistantRequest == nil && app.showsTu)
        app.open(try #require(URL(string: "cenit://conectar?s=\(Lab.id(1))")))
        #expect(app.assistantRequest?.id == Lab.id(1) && !app.showsTu)
    }

    @Test("La dirección del servicio solo sirve si es https y un nombre; con cualquier otra cosa la función no se enseña", arguments: [
        (nil, false), ("", false), ("\n", false), ("http://curlift.example", false), ("https://", false), ("curlift.example", false),
        ("https://curlift.example/mcp", false), ("https://a:b@curlift.example", false), ("https://curlift.example?x=1", false),
        ("https://curlift.example\n", true),
    ] as [(String?, Bool)])
    func address(_ text: String?, _ works: Bool) {
        #expect(AssistantServices.address(from: text)?.absoluteString == (works ? "https://curlift.example" : nil))
    }

    /// La dirección verdadera nunca entra a git: aquí solo va la ruta del archivo.
    @Test("La dirección se lee de un archivo de fuera; el repositorio no trae ninguna")
    func addressIsNotInTheRepository() throws {
        let ios = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        let project = try String(contentsOf: ios.appending(path: "project.yml"), encoding: .utf8)
        #expect(project.contains("CURLIFT_DIRECCION: $("))
        let services = try String(contentsOf: ios.appending(path: "Cenit/Domain/AssistantServices.swift"), encoding: .utf8)
        for text in [project, services] { #expect(!text.contains("workers" + ".dev")) }
        // La carpeta del servicio no viene en la copia pública: donde está, tampoco trae la dirección.
        if let service = try? String(contentsOf: ios.deletingLastPathComponent().appending(path: "servicio/mcp/wrangler.jsonc"), encoding: .utf8) {
            #expect(!service.contains("workers" + ".dev"))
            #expect(service.contains(#""DIRECCION": "http://localhost:8787""#))
        }
    }

    @Test("Mientras un asistente todavía pueda leer, Ajustes lo dice hasta arriba y en su renglón")
    func settingsSayWhoCanStillRead() {
        let link = AssistantServices.memoryLink(base: URL(string: "https://cenit.example"))
        let claude = AssistantConnection(id: "c", client: .claude, permissions: [.routines], created: canvasToday)
        link.show([claude], copiedAt: canvasToday)
        #expect(!link.canStillRead && AssistantText.connected(link) == "Claude")
        for show in [{ link.show([], copiedAt: nil, erasing: true) }, { link.show([claude], copiedAt: nil, leaving: ["c"]) },
                     { link.show([], copiedAt: nil, orphaned: true) }] {
            show()
            #expect(link.canStillRead && AssistantText.connected(link) != "Claude")
        }
        let list = SettingsAttention.list(health: .partial, recovery: .none, recoveryPhase: .ready, workouts: 5, lastBackup: nil, sinceBackup: 0,
                                          planBackupFailed: true, syncs: false, assistantStillReads: true, now: canvasToday)
        #expect(list.first == .assistantStillReads && Set(list.map(\.id)).count == list.count)
    }

    @Test("Mientras no se sepa si quedó conectado, Ajustes dice que se está comprobando y «Borrar todo» lo cuenta")
    func settingsSayItIsChecking() {
        let link = AssistantServices.memoryLink(base: URL(string: "https://cenit.example"))
        link.show([], copiedAt: nil)
        #expect(AssistantText.connected(link) == "Sin conectar" && !link.mayHaveCopy)
        link.show([], copiedAt: nil, checking: .claude)
        #expect(AssistantText.connected(link) == "Comprobando…" && link.mayHaveCopy && !link.canStillRead)
        let chatGPT = AssistantConnection(id: "c", client: .chatgpt, permissions: [.routines], created: canvasToday)
        link.show([chatGPT], copiedAt: nil, checking: .claude)
        #expect(AssistantText.connected(link) == "Comprobando…")
    }

    @Test("Mientras falte cortar o borrar, la hoja del asistente lo dice; nunca enseña cómo conectarlo")
    func detailNeverPretends() {
        let link = AssistantServices.memoryLink(base: URL(string: "https://cenit.example"))
        let claude = AssistantConnection(id: "c", client: .claude, permissions: [.routines], created: canvasToday)
        let stage = { (cutting: Bool) in AssistantDetailSheet.stage(.claude, link: link, isCutting: cutting) }
        link.show([claude], copiedAt: canvasToday)
        #expect(stage(false) == .connected(claude))
        // El único que había: al desconectarlo ya no está en la lista, pero el servicio aún no contesta.
        link.show([], copiedAt: nil, erasing: true)
        #expect(stage(true) == .erasing && stage(false) == .erasing)
        link.show([claude], copiedAt: nil, leaving: ["c"])
        #expect(stage(true) == .leaving(claude))
        link.show([], copiedAt: nil, checking: .claude)
        #expect(stage(false) == .checking)
        link.show([], copiedAt: nil)
        #expect(stage(true) == .gone && stage(false) == .instructions)
    }

    /// Un servicio de mentira para probar la hoja: contesta lo justo y deja esperar una respuesta.
    private final class Service: Sendable {
        struct Store {
            var connections: [String] = []
            var silent = false
            /// Cuánto tarda en contestar cada ruta.
            var slow: [String: Double] = [:]
            var beforeErasing: (@Sendable () -> Void)?
            /// Aprueba y, como si la red lo hubiera mandado dos veces, contesta «caducada».
            var repeats = false
        }
        let store = Mutex(Store())
        let server = FakeProviderServer()
        let secrets = InMemorySecretStore()
        nonisolated(unsafe) let defaults = UserDefaults(suiteName: "asistentes.\(UUID().uuidString)")!
        let request: AssistantRequest

        @MainActor init() {
            let page = P256.KeyAgreement.PrivateKey().publicKey.x963Representation.base64EncodedString()
                .replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
            let id = Lab.id(2), connection = Lab.id(1)
            request = AssistantRequest(id: id, client: .claude, publicKey: page, expires: Date(timeIntervalSince1970: 1_900_000_000))
            server.respond { [self] asked in
                let route = asked.url?.lastPathComponent ?? ""
                let (silent, wait) = store.withLock { ($0.silent, $0.slow[route] ?? 0) }
                if silent { return .failure(.timedOut) }
                if route == "desconectar" {
                    let pause = store.withLock { store in
                        defer { store.beforeErasing = nil }
                        return store.beforeErasing
                    }
                    pause?()
                }
                if route == "aprobar" { store.withLock { $0.connections = [connection] } }
                if wait > 0 { Thread.sleep(forTimeInterval: wait) }
                return store.withLock { store in
                    switch route {
                    case "solicitud":
                        return .http(status: 200, body: #"{"id":"\#(id)","cliente":"claude","publica":"\#(page)","caduca":1900000000000}"#)
                    case "aprobar":
                        return store.repeats ? .http(status: 404, body: #"{"error":"caducada"}"#) : .http(status: 200, body: #"{"conexion":"\#(connection)"}"#)
                    case "estado":
                        guard !store.connections.isEmpty else { return .http(status: 401, body: #"{"error":"sin_aparato"}"#) }
                        return .http(status: 200, body: #"{"al_dia":null,"conexiones":[{"id":"\#(connection)","cliente":"claude","estado":"activa","creada":1798480000000,"usada":null,"permisos":["rutinas"]}],"trozos":{},"propuestas":[]}"#)
                    case "desconectar":
                        store.connections = []
                        return .http(status: 200, body: #"{"quedan":0,"copia_borrada":true}"#)
                    default: return .http(status: 200, body: #"{"ok":true}"#)
                    }
                }
            }
        }

        @MainActor func link() -> AssistantLink {
            AssistantLink(base: URL(string: "https://curlift.example"), secrets: secrets, defaults: defaults, session: server.session)
        }

        func count(_ route: String) -> Int { server.requests.count { $0.url?.lastPathComponent == route } }

        /// Ni aquí ni allá queda nada, y nada subió.
        @MainActor func expectNothing(_ link: AssistantLink) async throws {
            for _ in 0..<50 where link.mayHaveCopy || store.withLock({ !$0.connections.isEmpty }) { try await Task.sleep(for: .milliseconds(100)) }
            #expect(!link.mayHaveCopy && store.withLock { $0.connections.isEmpty } && count("copia") == 0)
        }
    }

    /// La hoja, con Face ID que siempre dice que sí.
    private func asking(_ service: Service, _ link: AssistantLink) async -> ConnectFlow {
        AssistantServices.confirmsOwner = { _ in .yes }
        let flow = ConnectFlow(source: .link(service.request.id), link: link)
        await flow.load()
        #expect(flow.phase == .asking(service.request))
        return flow
    }

    private func wait(_ what: @MainActor () -> Bool) async throws {
        for _ in 0..<100 where !what() { try await Task.sleep(for: .milliseconds(20)) }
        #expect(what())
    }

    @Test("La hoja que se cierra con el sí en camino termina sin conexión, aunque la respuesta llegue mientras se va")
    func answerWhileClosing() async throws {
        let service = Service(), link = service.link(), flow = await asking(service, link)
        service.store.withLock { $0.slow = ["aprobar": 0.3] }
        let connecting = Task { await flow.connect() }
        try await wait { service.count("aprobar") == 1 }
        #expect(flow.isSending)
        flow.closed()
        // Guardado en ese instante: si la app se cierra aquí mismo, al abrir se corta.
        #expect(link.isWaitingToCut && service.link().isWaitingToCut)
        await connecting.value
        #expect(flow.phase == .asking(service.request), "Nunca dice que quedó conectado")
        try await service.expectNothing(link)
    }

    @Test("«No conectar» con el sí en camino: se queda guardado al tocarlo y la hoja dice en qué terminó")
    func declineWhileSending() async throws {
        let service = Service(), link = service.link(), flow = await asking(service, link)
        service.store.withLock { $0.slow = ["aprobar": 0.3] }
        let connecting = Task { await flow.connect() }
        try await wait { service.count("aprobar") == 1 }
        #expect(await flow.decline())
        #expect(flow.phase == .stopped(service.request))
        await connecting.value
        #expect(flow.phase == .stopped(service.request))
        try await service.expectNothing(link)
    }

    @Test("«No conectar» antes de que salga el sí, que esperaba a que terminara un borrado: el sí ya no sale")
    func declineBeforeSending() async throws {
        let service = Service(), old = service.link()
        try await old.approve(service.request, permissions: [.routines], english: false)
        // Termina también la sincronización que lanzó la aprobación anterior.
        await old.sync()
        service.store.withLock { $0.silent = true }
        await #expect(throws: (any Error).self) { try await old.disconnectAll() }
        let arrived = AsyncStream<Void>.makeStream()
        let resume = DispatchSemaphore(value: 0)
        service.store.withLock { store in
            store.silent = false
            store.beforeErasing = {
                arrived.continuation.yield()
                resume.wait()
            }
        }
        let link = service.link(), flow = await asking(service, link)
        #expect(link.isErasing)
        let sent = service.count("aprobar")
        let connecting = Task {
            defer { arrived.continuation.finish() }
            await flow.connect()
        }
        var events = arrived.stream.makeAsyncIterator()
        let erasing: Void? = await events.next()
        try #require(erasing != nil, "El servicio recibió el borrado pendiente")
        #expect(flow.isSending && link.isErasing && !link.isInDoubt(service.request))
        // Ejecuta el «no» hasta su primera suspensión. Su confirmación puede
        // necesitar la misma cola del servicio, así que primero suelta el borrado.
        let declining = Task.immediate { @MainActor in await flow.decline() }
        #expect(flow.phase == .stopping(service.request))
        resume.signal()
        #expect(await declining.value)
        await connecting.value
        #expect(service.count("aprobar") == sent && flow.phase == .stopped(service.request))
        try await service.expectNothing(link)
    }

    @Test("Recién conectado, el toque que iba para «No conectar» no cierra la hoja: «Entendido» sale en su lugar")
    func lateTapIsNotGotIt() async throws {
        let service = Service(), link = service.link(), flow = await asking(service, link)
        let connecting = Task { await flow.connect() }
        try await wait { flow.phase == .done(service.request, reviewed: false) }
        #expect(!flow.canClose && flow.isWorking)
        await connecting.value
        #expect(flow.canClose && !flow.isWorking)
        flow.closed()
        #expect(link.connections.count == 1, "Ya dicho y cerrado, se queda conectado")
    }

    @Test("Un «no» que ya se dijo no se puede volver un sí")
    func noStaysNo() async throws {
        let service = Service(), link = service.link(), flow = await asking(service, link)
        #expect(await flow.decline())
        await flow.connect()
        #expect(service.count("aprobar") == 0)
        flow.closed()
        try await wait { service.count("rechazar") == 1 }
    }

    @Test("«Caducada» al primer intento también se revisa: si sí quedó conectado, lo dice y deja quitarlo ahí")
    func expiredIsReviewed() async throws {
        let service = Service(), link = service.link(), flow = await asking(service, link)
        service.store.withLock { $0.repeats = true }
        await flow.connect()
        #expect(flow.phase == .done(service.request, reviewed: true))
        #expect(await flow.decline())
        #expect(flow.phase == .stopped(service.request) && service.store.withLock { $0.connections.isEmpty })
    }

    /// La bienvenida no monta `AssistantPresence`: aquí tampoco hay ninguna pantalla, y aun así se tiene que pedir.
    @Test("Un borrado pendiente se pide en cuanto abre Curlift, también en la bienvenida")
    func pendingEraseDoesNotNeedAScreen() async throws {
        let service = Service(), link = service.link()
        try await link.approve(service.request, permissions: [.routines], english: false)
        service.store.withLock { $0.silent = true }
        try? await link.disconnectAll()
        #expect(link.isErasing)
        service.store.withLock { $0.silent = false }
        // Curlift se abre otra vez.
        let reopened = service.link()
        #expect(reopened.isErasing)
        AssistantServices.use(reopened)
        defer { AssistantServices.use(AssistantServices.memoryLink(base: nil)) }
        try await wait { !reopened.isErasing }
        #expect(service.store.withLock { $0.connections.isEmpty })
    }

    @Test("«Empezar de nuevo» cuando los datos no abren también desconecta y borra la copia; si no se pudo apartar, no")
    func startingOverDisconnects() async throws {
        let service = Service(), link = service.link()
        try await link.approve(service.request, permissions: [.routines], english: false)
        AssistantServices.use(link)
        defer { AssistantServices.use(AssistantServices.memoryLink(base: nil)) }
        #expect(throws: (any Error).self) { try StoreRecovery.startOver(URL(filePath: "/no-existe/default.store")) }
        #expect(!link.isErasing && !link.connections.isEmpty)
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = folder.appending(path: "default.store")
        try Data("roto".utf8).write(to: store)
        try StoreRecovery.startOver(store)
        #expect(link.isErasing, "Queda apuntado en ese instante")
        try await wait { !link.mayHaveCopy }
        #expect(service.store.withLock { $0.connections.isEmpty })
    }

    @Test("Borrar todo y restaurar un respaldo olvidan lo aceptado")
    func erasing() throws {
        let lab = try Lab()
        AcceptedLoad.add(AcceptedLoad(routineKey: "a", exerciseKey: "b", sets: [.work(100, reps: 5)], date: lab.now), defaults: lab.defaults)
        #expect(AcceptedLoad.stored(lab.defaults).count == 1)
        try DataReset.eraseAll(in: lab.context, defaults: lab.defaults, recordings: emptyTestRecordings())
        #expect(AcceptedLoad.stored(lab.defaults).isEmpty)
    }

    /// La función sale en esta versión: la etiqueta de privacidad de Apple dice que los entrenamientos salen del iPhone.
    @Test("El archivo de privacidad declara lo que sale con un asistente, y Face ID dice para qué")
    func privacyLabel() throws {
        let url = try #require(Bundle.main.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"))
        let plist = try #require(try PropertyListSerialization.propertyList(from: Data(contentsOf: url), format: nil) as? [String: Any])
        let collected = plist["NSPrivacyCollectedDataTypes"] as? [[String: Any]] ?? []
        // Los entrenamientos, el número al azar de este iPhone y los nombres que escribe la persona: ligados a ella y sin rastreo.
        for type in ["Fitness", "UserID", "OtherUserContent"] {
            let entry = try #require(collected.first { $0["NSPrivacyCollectedDataType"] as? String == "NSPrivacyCollectedDataType\(type)" }, "Falta \(type)")
            #expect(entry["NSPrivacyCollectedDataTypeLinked"] as? Bool == true && entry["NSPrivacyCollectedDataTypeTracking"] as? Bool == false)
            #expect(entry["NSPrivacyCollectedDataTypePurposes"] as? [String] == ["NSPrivacyCollectedDataTypePurposeAppFunctionality"])
        }
        #expect((Bundle.main.object(forInfoDictionaryKey: "NSFaceIDUsageDescription") as? String)?.isEmpty == false)
    }
}
