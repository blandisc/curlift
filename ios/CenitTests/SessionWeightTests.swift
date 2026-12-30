import SwiftUI
import UIKit
import Testing
import Foundation
import SwiftData
import CenitCore
@testable import Cenit

/// Un almacén con el catálogo, sin historial, y Full body A del Primer día (sin pesos).
@MainActor
private func freshStarter() throws -> (ModelContext, Routine) {
    let context = try makeFreshContext()
    let routine = try #require(StarterRoutine(goal: .muscle).materialize(weekdays: [5], in: context))
    return (context, routine)
}

/// Escribe un peso con el teclado de la placa ("12.5").
@MainActor
private func type(_ text: String, in model: SessionModel) {
    if model.editor != .keypad { model.toggle(.keypad) }
    for ch in text {
        if ch == "." { model.key(.decimal, decimalSeparator: ".") } else { model.key(.digit(Int(String(ch))!), decimalSeparator: ".") }
    }
}

@MainActor
@Suite("El peso de cada serie")
struct SessionWeightTests {
    @Test(arguments: [",", "."])
    func cancelAfterSwitchingFields(separator: String) throws {
        try WeightDisplay.$scope.withValue(WeightDisplay.Box(.kilograms)) {
            let (context, routine) = try freshStarter()
            let model = SessionModel(routine: routine, context: context, clock: TestClock(canvasToday))
            let original = (model.current, model.draftWeight, model.draftReps)
            model.openKeypad()
            model.key(.digit(1), decimalSeparator: separator)
            model.key(.digit(2), decimalSeparator: separator)
            model.key(.decimal, decimalSeparator: separator)
            model.key(.digit(5), decimalSeparator: separator)
            #expect(model.draftWeight == 12.5)
            model.toggle(.reps)
            model.setReps(original.2 + 1)
            #expect(model.draftReps == original.2 + 1)
            model.toggle(.weight)
            model.openKeypad()
            model.cancelEdit()
            #expect(model.editor == nil && model.current == original.0)
            #expect(model.needsWeight && model.draftWeight == original.1)
            #expect(model.draftReps == original.2 && model.session.logs.isEmpty)
            model.openKeypad()
            model.key(.digit(9), decimalSeparator: separator)
            model.toggle(.keypad)
            #expect(model.editor == nil && model.draftWeight == 9)
            model.openKeypad()
            model.key(.digit(5), decimalSeparator: separator)
            #expect(model.draftWeight == 5)
            model.cancelEdit()
            #expect(model.draftWeight == 9 && model.session.logs.isEmpty)
        }
    }

    @Test func removingEarlierExerciseLogPreservesCurrentInputAndRest() throws {
        let (context, routine) = try freshStarter()
        let model = SessionModel(routine: routine, context: context, clock: TestClock(canvasToday))
        let first = try #require(model.current)
        model.setWeight(15)
        for _ in 0..<3 {
            model.primaryAction()
            model.endRest(ready: false)
        }
        let next = try #require(model.current)
        #expect(first.slot != next.slot)
        type("12.5", in: model)
        let input = model.draftWeight
        #expect(model.session.log(first) != nil)
        model.deleteDoneSet(first)
        #expect(model.session.log(first) == nil && model.keypadText == "12.5")
        #expect(model.current == next && model.draftWeight == input && model.editor == .keypad)
        model.primaryAction()
        let prompt = try #require(model.effortPrompt)
        let second = SetRef(slot: first.slot, index: 1)
        #expect(model.session.log(second) != nil)
        model.deleteDoneSet(second)
        #expect(model.session.log(second) == nil)
        #expect(model.effortPrompt == prompt && model.rest?.after == prompt)
    }

    @Test func changingUnitsDoesNotConcatenateTwoWeights() throws {
        let units = WeightDisplay.Box(.kilograms)
        try WeightDisplay.$scope.withValue(units) {
            let (context, routine) = try freshStarter()
            let model = SessionModel(routine: routine, context: context, clock: TestClock(canvasToday))
            type("12.5", in: model)
            units.set(.pounds)
            #expect(model.draftWeight == 12.5)
            type("35", in: model)
            #expect(model.draftWeight == Weight.clean(MassText.kilograms(35, unit: .pounds)))
            model.cancelEdit()
            #expect(model.needsWeight && model.session.logs.isEmpty)
        }
    }

    @Test("Sin historial, la primera serie pide el peso y no registra un 0")
    func firstTimeAsksForWeight() throws {
        let (context, routine) = try freshStarter()
        let model = SessionModel(routine: routine, context: context, clock: TestClock(canvasToday))
        #expect(model.needsWeight)
        #expect(SessionText.primary(model: model) == String(localized: "Elige el peso"))
        var opened = false
        SessionBar(model: model, onOpen: { opened = true }).miniBar.onDone()
        #expect(opened)
        #expect(model.editor == .keypad)
        #expect(model.session.logs.isEmpty)
        // Tocarlo otra vez no cierra el teclado ni registra nada.
        model.primaryAction()
        #expect(model.editor == .keypad && model.session.logs.isEmpty)
    }

    @Test("El peso anotado sigue en las series que faltan del ejercicio")
    func loggedWeightCarriesToNextSets() throws {
        let (context, routine) = try freshStarter()
        let clock = TestClock(canvasToday)
        let model = SessionModel(routine: routine, context: context, clock: clock)
        let slot = try #require(model.current?.slot)
        type("12.5", in: model)
        #expect(!model.needsWeight)
        model.primaryAction()
        #expect(model.session.logs.first?.performance.weight == 12.5)
        model.endRest(ready: false)
        // La serie 2 llega con 12.5 y la 3 (pendiente) también lo dice.
        #expect(model.current == SetRef(slot: slot, index: 1))
        #expect(model.draftWeight == 12.5)
        #expect(model.session.exercise(slot)?.sets[2].weight == 12.5)
        #expect(!model.needsWeight)
        // Un ajuste a media sesión también sigue.
        model.setWeight(15)
        model.primaryAction()
        model.endRest(ready: false)
        #expect(model.draftWeight == 15)
        // El siguiente ejercicio (primera vez) vuelve a pedir su peso.
        model.primaryAction()
        model.endRest(ready: false)
        #expect(model.current?.slot != slot)
        #expect(model.needsWeight)
    }

    @Test("La segunda sesión propone lo de la vez pasada, no 0")
    func secondSessionUsesLastTime() throws {
        let (context, routine) = try freshStarter()
        let clock = TestClock(canvasToday)
        let first = SessionModel(routine: routine, context: context, clock: clock)
        let slot = try #require(first.current?.slot)
        let squat = try #require(first.session.exercise(slot)?.exerciseID)
        // 12.5 × 8, 12.5 × 10, 12.5 × 10: no completó las reps, así que se queda igual.
        type("12.5", in: first)
        first.setReps(8)
        first.primaryAction()
        for _ in 0..<2 {
            first.endRest(ready: false)
            first.setReps(10)
            first.primaryAction()
        }
        first.finish()
        first.save()
        clock.advance(2 * 86_400)

        let second = SessionModel(routine: routine, context: context, clock: clock)
        #expect(second.current?.slot != nil)
        let proposed = try #require(second.session.exercises.first { $0.exerciseID == squat })
        // Igual que la vez pasada, ajustado a las mancuernas que existen.
        let exercise = try #require(try context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.key == squat })).first)
        let expected = exercise.loadKind.equipment.rounded(12.5)
        #expect(expected > 0)
        #expect(proposed.sets.allSatisfy { $0.weight == expected }, "\(proposed.sets.map(\.weight))")
        #expect(second.draftWeight == expected)
        #expect(!second.needsWeight)
    }

    @Test("El peso de donde sube: 0 planeado toma el más usado")
    func targetFromUsedWeight() {
        let done = [SetPerformance(weight: 12.5, reps: 8), SetPerformance(weight: 0, reps: 10), SetPerformance(weight: 12.5, reps: 10)]
        #expect(TrainingHistory.target(planned: 0, done: done) == 12.5)
        #expect(TrainingHistory.target(planned: 20, done: done) == 20)
        #expect(TrainingHistory.target(planned: 0, done: [SetPerformance(weight: 0, reps: 10)]) == 0)
        #expect(TrainingHistory.target(planned: 0, done: [SetPerformance(weight: 10, reps: 10), SetPerformance(weight: 15, reps: 8)]) == 15)
    }

    @Test("El peso corporal y las series por tiempo no piden peso")
    func bodyweightAndTimedDoNotAsk() throws {
        let (context, routine) = try freshStarter()
        let model = SessionModel(routine: routine, context: context, clock: TestClock(canvasToday))
        let plank = try #require(model.session.exercises.first { $0.exerciseID == "plank" })
        model.start(from: plank.id)
        model.setWeight(47)
        let preview = try #require(NextSet.live(model))
        #expect(preview.seconds == 47)
        #expect(preview.reps == nil)
        #expect(preview.weight != 47)
        #expect(!model.needsWeight)
    }
}

/// Marca series (saltando descansos) hasta la primera de trabajo, que pregunta el esfuerzo.
@MainActor
private func logUntilEffortPrompt(_ model: SessionModel) {
    for _ in 0..<10 where model.effortPrompt == nil {
        if model.isResting { model.endRest(ready: false) }
        model.primaryAction()
    }
}

@MainActor
@Suite("El descanso se ve")
struct RestVisibilityTests {
    @Test func doubleTapAndCorrectionKeepTheSameRestAndSet() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let model = SessionModel(routine: try pushRoutine(context), context: context, clock: clock)
        logUntilEffortPrompt(model)
        let prompt = try #require(model.effortPrompt)
        let start = try #require(model.rest?.startedAt)
        let count = model.session.logs.count
        let next = model.current
        for answer in [EffortLevel.good, .good, .hard] {
            model.setEffort(answer, for: prompt)
            clock.advance(0.1)
            model.tick()
            #expect(model.session.logs.count == count)
            #expect(model.session.logs.last?.rpe == answer.rpe)
            #expect(model.rest?.startedAt == start)
            #expect(model.current == next)
        }
        clock.advance(2)
        model.tick()
        #expect(model.effortPrompt == nil)
        let performance = try #require(model.session.log(prompt)?.performance)
        model.editDoneSet(prompt, weight: performance.weight, reps: performance.reps, effort: .easy)
        #expect(model.session.log(prompt)?.rpe == EffortLevel.easy.rpe)
        #expect(model.session.logs.count == count)
        #expect(model.rest?.startedAt == start)
        #expect(model.current == next)
    }

    @Test("Contestar el esfuerzo deja ver la cuenta del descanso")
    func answeringEffortYieldsToRest() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let model = SessionModel(routine: try pushRoutine(context), context: context, clock: clock)
        logUntilEffortPrompt(model)
        let prompt = try #require(model.effortPrompt)
        #expect(model.isResting)
        model.setEffort(.good, for: prompt)
        // Se queda un momento para ver lo elegido y después cede su lugar.
        clock.advance(0.5); model.tick()
        #expect(model.effortPrompt != nil)
        clock.advance(1); model.tick()
        #expect(model.effortPrompt == nil)
        #expect(model.isResting)
    }

    @Test("Ignorada, la pregunta se va sola y queda el descanso")
    func ignoredEffortExpires() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let model = SessionModel(routine: try pushRoutine(context), context: context, clock: clock)
        logUntilEffortPrompt(model)
        #expect(model.effortPrompt != nil)
        clock.advance(5); model.tick()
        #expect(model.effortPrompt != nil)
        clock.advance(8); model.tick()
        #expect(model.effortPrompt == nil)
        #expect(model.isResting)
    }

    @Test("Mientras se pregunta el esfuerzo, la línea de abajo dice cuánto falta")
    func restLeftText() {
        let rest = RestRun(plan: .timer(seconds: 120, category: .work), startedAt: canvasToday,
                           after: SetRef(slot: "a", index: 0),
                           then: .set(SetRef(slot: "a", index: 1), number: 2, count: 3, kind: .normal))
        let status = RestClock.status(rest.plan, elapsed: 12)
        #expect(SessionText.restLeft(rest, status: status, elapsed: 12) == String(localized: "Quedan \("1:48") · \(String(localized: "luego la serie \(2)"))"))
    }

    @Test("Sin pulso en vivo, el descanso por pulso arranca por tiempo")
    func noPulseUsesTime() throws {
        let context = try makeContext()
        let prefs = Preferences.current(in: context)
        prefs.restSetting = .defaultRecovery
        let clock = TestClock(canvasToday)
        let model = SessionModel(routine: try pushRoutine(context), context: context, clock: clock, livePulse: false)
        #expect(!model.session.restPreferences.always.usesHeartRate)
        #expect(!model.currentRestSetting.usesHeartRate)
        // Lo guardado en Ajustes no cambia.
        #expect(Preferences.current(in: context).restSetting == .defaultRecovery)
        let withPulse = SessionModel(routine: try pushRoutine(context), context: context, clock: clock, livePulse: true)
        #expect(withPulse.session.restPreferences.always == .defaultRecovery)
    }
}

extension SessionWeightTests {
    @Test("La columna pendiente distingue un peso por elegir, cero, peso corporal y tiempo")
    func pendingDotWeight() {
        let spec = SetSpec.work(0, reps: 10)
        #expect(SessionText.compact(spec, bodyweight: false, pendingWeight: true).hasPrefix("–"))
        #expect(SessionText.compact(spec, bodyweight: false).hasPrefix("0"))
        #expect(SessionText.compact(spec, performance: spec.performance, bodyweight: false, pendingWeight: true).hasPrefix("0"))
        #expect(SessionText.compact(spec, bodyweight: true, pendingWeight: true) == SessionText.compact(spec, bodyweight: true))
        let timed = SetSpec.timed(seconds: 30)
        #expect(SessionText.compact(timed, bodyweight: false, pendingWeight: true) == SessionText.seconds(30))
    }

    @Test("Deshacer restaura tanto la carga vacía como un cero explícito")
    func undoPreservesWeightChoice() throws {
        let (context, routine) = try freshStarter()
        let model = SessionModel(routine: routine, context: context, clock: TestClock(canvasToday))
        type("0", in: model)
        #expect(model.editStart?.missing == true)
        model.cancelEdit()
        #expect(model.needsWeight)
        type("0", in: model)
        model.toggle(.keypad)
        model.openKeypad()
        #expect(model.editStart?.missing == false)
        type("5", in: model)
        model.cancelEdit()
        #expect(!model.needsWeight)
        #expect(model.draftWeight == 0)
        model.primaryAction()
        model.endRest(ready: false)
        let ref = try #require(model.current)
        #expect(model.loggedZero(in: ref.slot))
        #expect(!model.needsWeight)
    }

    @Test("Siri respeta cero explícito y no toma una omisión o una carga inválida por cero")
    func spokenZeroIsAnExplicitChoice() throws {
        let (context, routine) = try freshStarter()
        let model = SessionModel(routine: routine, context: context, clock: TestClock(canvasToday))
        model.completeFromIntent(kilograms: nil, reps: 8)
        #expect(model.session.logs.isEmpty)
        #expect(model.weightMissing)
        for invalid in [-1.0, 0.001, Double.nan, Double.infinity] {
            model.completeFromIntent(kilograms: invalid, reps: 8)
            #expect(model.session.logs.isEmpty)
            #expect(model.weightMissing)
        }
        model.completeFromIntent(kilograms: 0, reps: 8)
        #expect(model.session.logs.count == 1)
        let done = try #require(model.session.logs.first)
        #expect(done.performance.weight == 0)
        #expect(done.performance.reps == 8)
        model.endRest(ready: false)
        #expect(!model.weightMissing)
    }

    /// En el descanso se leía «Sigue: 3 series · 0 kg · 8 reps» de un ejercicio al que aún no le ponías peso.
    @Test("Lo que sigue sin peso anotado pide elegirlo: nunca dice «0 kg»")
    func upcomingNeverSaysZero() throws {
        try WeightDisplay.$scope.withValue(WeightDisplay.Box(.kilograms)) {
            let (context, routine) = try freshStarter()
            let clock = TestClock(canvasToday)
            let model = SessionModel(routine: routine, context: context, clock: clock)
            model.isVoiceOverRunning = { false }
            let slots = model.session.exercises.map(\.id)
            #expect(slots.contains { model.pendingSummary($0).hasSuffix(SessionText.chooseWeight) })
            @MainActor func check(_ moment: String) throws {
                for slot in slots {
                    let ex = try #require(model.session.exercise(slot))
                    // También con historial: la fila deja de decir «Primera vez».
                    var info = model.info(for: ex)
                    info?.lastTime = SetPerformance(weight: 10, reps: 8)
                    let lines = [model.pendingSummary(slot),
                                 String(SessionText.foldedSubtitle(exercise: ex, info: info, done: false, skipped: false, record: false).characters)]
                    for line in lines { #expect(line.firstMatch(of: /(^|[^0-9.,])0\s?kg/) == nil, "\(moment): \(line)") }
                }
            }
            try check("Al empezar")
            var rests = 0
            for _ in 0..<40 {
                guard model.current != nil, model.summary == nil, rests < 12 else { break }
                if model.weightMissing { type("10", in: model) }
                model.complete()
                guard model.isResting else { continue }
                rests += 1
                try check("Descanso \(rests)")
                if model.isBetweenExercises, model.weightMissing, let next = model.current {
                    #expect(model.pendingSummary(next.slot).hasSuffix(SessionText.chooseWeight))
                }
                model.endRest(ready: false)
                clock.advance(30)
            }
            #expect(rests == 12)
        }
        // Con tu peso no hay nada que elegir.
        let own = SessionText.upcomingLoad(weight: 0, reps: 8, pair: false, bodyweight: true, missing: false)
        #expect(own == SessionText.load(weight: 0, reps: 8, pair: false, bodyweight: true) && !own.contains(SessionText.chooseWeight))
    }

    @Test("Omitir el peso por voz conserva la carga escrita")
    func spokenRepsKeepDraftWeight() throws {
        let (context, routine) = try freshStarter()
        let model = SessionModel(routine: routine, context: context, clock: TestClock(canvasToday))
        type("12.5", in: model)
        let draft = model.draftWeight
        model.completeFromIntent(kilograms: nil, reps: 6)
        let done = try #require(model.session.logs.first)
        #expect(done.performance.weight == draft)
        #expect(done.performance.reps == 6)
    }
}

/// Una sola vista, una sesión en memoria y un reloj controlado durante todos los cambios de tamaño.
@MainActor
@Suite("Sesión · continuidad de la placa", .serialized)
struct SessionWidthTests {
    @Test func decimalAndRestSurviveLayoutChanges() async throws {
        let (context, routine) = try freshStarter()
        let clock = TestClock(canvasToday)
        let model = SessionModel(routine: routine, context: context, clock: clock)
        let app = AppModel(clock: clock)
        let first = try #require(model.current)
        let screen = SessionView(model: model, onMinimize: {}, onClose: {})
            .environment(app).modelContainer(context.container)
        let host = UIHostingController(rootView: screen)
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        defer { window.isHidden = true }
        host.traitOverrides.userInterfaceStyle = .dark
        window.rootViewController = host
        window.isHidden = false

        func layout(_ width: CGFloat, _ height: CGFloat, _ label: String) async throws {
            let size = CGSize(width: width, height: height)
            window.frame = CGRect(origin: .zero, size: size)
            host.view.frame = window.bounds
            host.traitOverrides.horizontalSizeClass = width > 600 ? .regular : .compact
            host.view.layoutIfNeeded()
            try await Task.sleep(for: .seconds(1))
            #expect(host.view.bounds.size == size)
            if let dir = ProcessInfo.processInfo.environment["CENIT_CAPTURE_DIR"] {
                let format = UIGraphicsImageRendererFormat()
                format.scale = 2
                let image = UIGraphicsImageRenderer(size: size, format: format).image { _ in
                    host.view.drawHierarchy(in: host.view.bounds, afterScreenUpdates: true)
                }
                try image.pngData()?.write(to: URL(fileURLWithPath: dir).appending(path: "sesion-\(label).png"))
            }
        }

        try await layout(402, 678, "inicio")
        model.primaryAction()
        type("12.", in: model)
        try await layout(402, 678, "decimal")
        try await layout(820, 1080, "vertical")
        #expect(model.editor == .keypad && model.keypadText == "12.")
        model.key(.digit(5), decimalSeparator: ".")
        try await layout(1080, 820, "horizontal")
        #expect(model.editor == .keypad && model.keypadText == "12.5")
        #expect(model.current == first && model.draftWeight == 12.5)
        #expect(model.session.logs.isEmpty)
        model.primaryAction()
        let start = try #require(model.rest?.startedAt)
        let next = SetRef(slot: first.slot, index: 1)
        #expect(model.current == next)
        try await layout(1080, 820, "descanso")
        clock.advance(7)
        model.tick()
        try await layout(402, 874, "pulso-iphone")
        try await layout(402, 678, "regreso")
        #expect(model.rest?.startedAt == start)
        #expect(model.restElapsed == 7)
        #expect(model.current == next && model.session.logs.count == 1)
        #expect(model.session.log(first)?.performance.weight == 12.5)
        #expect(model.showsPulseCurve)
        host.traitOverrides.userInterfaceStyle = .light
        try await layout(402, 678, "pulso-claro")
        host.traitOverrides.userInterfaceStyle = .dark
        try await layout(820, 1080, "reposo-vertical")
        try await layout(1080, 820, "reposo-horizontal")
        #expect(model.rest?.startedAt == start && model.restElapsed == 7)
        #expect(model.session.logs.count == 1)
        clock.advance(78)
        model.tick()
        try await layout(402, 678, "pulso-avanzado")
        #expect(model.rest?.startedAt == start && model.showsPulseCurve)
        model.skipRest()
        try await layout(402, 678, "segunda")
        try await layout(402, 874, "serie-iphone")
        try await layout(820, 1080, "serie-vertical")
        try await layout(1080, 820, "serie-horizontal")
        #expect(model.current == next && model.session.logs.count == 1)
        #expect(model.rest == nil && model.draftWeight == 12.5)
    }

    private struct InterruptedPulse: HeartRateSource {
        var hadSignal: Bool
        func peak(restStartedAt: Date?) -> Double? { hadSignal ? 160 : nil }
        func heartRate(at date: Date, restStartedAt: Date?) -> Double? {
            guard hadSignal, let start = restStartedAt, date.timeIntervalSince(start) <= 5 else { return nil }
            return 155
        }
    }

    @Test(arguments: [true, false])
    func interruptedSignalKeepsRestPresentation(hadSignal: Bool) throws {
        let (context, routine) = try freshStarter()
        let clock = TestClock(canvasToday)
        let model = SessionModel(routine: routine, context: context, clock: clock,
                                 heartRate: InterruptedPulse(hadSignal: hadSignal), livePulse: true)
        model.primaryAction()
        type("12.5", in: model)
        model.primaryAction()
        clock.advance(12)
        model.tick()
        #expect(model.showsPulseCurve == hadSignal)
        model.endRest(ready: true)
        #expect(model.showsPulseCurve == hadSignal)
        model.settleReadyRest()
        #expect(!model.showsPulseCurve)
    }

    @Test func instructionFollowsRingGrowth() {
        for tenth in 0..<200 {
            let moment = Double(tenth) / 10
            let grows = RestBreath.breath(at: moment + 0.05) > RestBreath.breath(at: moment)
            #expect(RestBreath.isInhaling(at: moment) == grows)
        }
    }

    @Test func restClockAtLargeSizes() async throws {
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        defer { window.isHidden = true }
        for (label, size) in [("normal", DynamicTypeSize.large), ("xl", .xxxLarge), ("ax", .accessibility5)] {
            let dial = RestBreath(value: "10:00", caption: "sin pulso · por tiempo",
                                  remaining: 0.65, done: false, color: .purple)
                .environment(\.dynamicTypeSize, size)
                .environment(\.horizontalSizeClass, .compact)
                .environment(\.colorScheme, .dark)
                .frame(width: 306)
            let host = UIHostingController(rootView: dial)
            host.traitOverrides.userInterfaceStyle = .dark
            window.rootViewController = host
            window.isHidden = false
            let bounds = CGSize(width: 330, height: 500)
            window.frame = CGRect(origin: .zero, size: bounds)
            host.view.frame = window.bounds
            host.view.layoutIfNeeded()
            try await Task.sleep(for: .milliseconds(400))
            let ideal = host.sizeThatFits(in: bounds)
            #expect(ideal.width <= bounds.width && ideal.height <= bounds.height)
            if let dir = ProcessInfo.processInfo.environment["CENIT_CAPTURE_DIR"] {
                let image = UIGraphicsImageRenderer(size: bounds).image { _ in
                    host.view.drawHierarchy(in: host.view.bounds, afterScreenUpdates: true)
                }
                try image.pngData()?.write(to: URL(fileURLWithPath: dir).appending(path: "reloj-\(label).png"))
            }
        }
    }
}
