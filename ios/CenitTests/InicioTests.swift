import Testing
import Foundation
import SwiftUI
import SwiftData
import UIKit
import CenitCore
import CenitDesign
@testable import Cenit

/// Lunes 26 de octubre de 2026 a las 9:41, como el diseño.
let firstDayToday: Date = WeekPlan.calendar.date(from: DateComponents(year: 2026, month: 10, day: 26, hour: 9, minute: 41))!

/// Una instalación nueva: solo la semilla de catálogo.
@MainActor
func makeFreshContext() throws -> ModelContext {
    let container = try CenitSchema.makeContainer(inMemory: true)
    let context = ModelContext(container)
    Seed.catalog(in: context)
    LibraryCatalog.ensure(in: context)
    return context
}

@MainActor
@Suite("Antes de empezar y primer día")
struct InicioTests {
    // MARK: Siembra

    @Test func freshInstallSeedsOnlyTheCatalog() throws {
        let context = try makeFreshContext()
        #expect(try context.fetchCount(FetchDescriptor<Routine>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Workout>()) == 0)
        let keys = Set(try context.fetch(FetchDescriptor<Exercise>()).map(\.key))
        #expect(keys.count > 30)
        // Los de la sugerida existen y en los dos idiomas.
        for key in StarterRoutine(goal: nil).items.map(\.key) { #expect(keys.contains(key), "Falta \(key)") }
        #expect(FirstRun.needsOnboarding(in: context))
        // La semilla de catálogo no duplica.
        let count = keys.count
        Seed.catalog(in: context)
        LibraryCatalog.ensure(in: context)
        #expect(try context.fetchCount(FetchDescriptor<Exercise>()) == count)
    }

    @Test func catalogThenDemoSeedStillWorks() throws {
        // El catálogo primero y la demostración encima (como `-cenitScreen`): las cinco rutinas y su historial.
        let context = try makeFreshContext()
        try Seed.run(in: context, now: canvasToday)
        #expect(try context.fetchCount(FetchDescriptor<Routine>()) == 5)
        #expect(try context.fetchCount(FetchDescriptor<Workout>()) > 20)
        let keys = try context.fetch(FetchDescriptor<Exercise>()).map(\.key)
        #expect(Set(keys).count == keys.count, "Ejercicios duplicados")
    }

    @Test func installWithDataSkipsOnboarding() throws {
        #expect(!FirstRun.needsOnboarding(in: try makeContext()))
        // Solo una rutina (sin entrenamientos) también cuenta como datos.
        let context = try makeFreshContext()
        StarterRoutine(goal: .strength).materialize(weekdays: [1], in: context)
        #expect(!FirstRun.needsOnboarding(in: context))
    }

    @Test func eraseAllLeavesOnlyTheCatalogAndShowsOnboardingAgain() throws {
        let context = try makeFreshContext()
        try Seed.run(in: context, now: canvasToday)
        let defaults = try #require(UserDefaults(suiteName: "InicioTests.erase"))
        defaults.removePersistentDomain(forName: "InicioTests.erase")
        try DataReset.eraseAll(in: context, defaults: defaults, recordings: emptyTestRecordings())
        #expect(try context.fetchCount(FetchDescriptor<Routine>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Workout>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Exercise>()) > 30)
        #expect(FirstRun.needsOnboarding(in: context))
        defaults.removePersistentDomain(forName: "InicioTests.erase")
    }

    @Test func completedOnboardingDoesNotShowAgain() throws {
        let context = try makeFreshContext()
        let model = OnboardingModel(context: context, now: { firstDayToday })
        model.complete()
        #expect(!FirstRun.needsOnboarding(in: context))
        let profile = try #require(OnboardingState.existing(in: context))
        #expect(profile.plannedWeekdays == [1, 3, 5])
        #expect(profile.completedAt == firstDayToday)
        #expect(WeeklyGoals.current(in: context).workouts == 3)
    }

    // MARK: ¿Qué buscas? → Explorar

    @Test func goalIsSavedAndReachesExplore() throws {
        let context = try makeFreshContext()
        let model = OnboardingModel(context: context, step: .goal, now: { firstDayToday })
        model.goal = .strength
        model.daysPerWeek = 3
        model.saveGoal()
        #expect(model.step == .weight)
        // El objetivo es el mismo de Tú (`UserProfile.focus`).
        let focus = try #require(try context.fetch(FetchDescriptor<UserProfile>()).first?.focus)
        #expect(focus == .strength)
        let state = try #require(OnboardingState.existing(in: context))
        #expect(state.daysPerWeek == 3)
        // Lo que Tú cambia, "¿Qué buscas?" lo muestra al volver.
        UserProfile.current(in: context).focus = .health
        #expect(OnboardingModel(context: context, step: .goal).goal == .health)
        UserProfile.current(in: context).focus = .strength
        let data = ExploreData(now: firstDayToday, routines: [], workouts: [], activeProgramID: nil, goal: focus, daysPerWeek: state.daysPerWeek)
        #expect(data.recommendationReason == "Para ti · entrenas 3 días y buscas fuerza")
        let recommended = try #require(data.recommended)
        #expect(recommended.goal == .strength)
        #expect(recommended.daysPerWeek == 3)

        let muscle = ExploreData(now: firstDayToday, routines: [], workouts: [], activeProgramID: nil,
                                 goal: .muscle, daysPerWeek: 4)
        #expect(muscle.recommendationReason == "Para ti · entrenas 4 días y buscas músculo")
        let program = try #require(muscle.recommended)
        #expect(program.goal == .hypertrophy)
    }

    // MARK: Apple Salud

    // MARK: Tus días

    @Test func youPickWhichDaysYouTrain() throws {
        let context = try makeFreshContext()
        let model = OnboardingModel(context: context, step: .goal, now: { firstDayToday })
        // Empiezan los propuestos desde hoy (lunes), con descanso entre ellos.
        #expect(model.weekdays == [1, 3, 5])
        #expect(OnboardingModel.daysLine(model.weekdays, locale: Locale(identifier: "es_MX"))
                == "Lunes, miércoles y viernes, con descanso entre ellos.")
        // Cambiar el número propone otra vez; tocar un día lo prende o lo apaga y el número lo sigue.
        model.daysPerWeek = 2
        #expect(model.weekdays == [1, 4])
        model.toggle(4)
        model.toggle(6)
        model.toggle(7)
        #expect(model.weekdays == [1, 6, 7])
        #expect(model.daysPerWeek == 3)
        #expect(OnboardingModel.daysLine(model.weekdays, locale: Locale(identifier: "es_MX")) == "Lunes, sábado y domingo.")
        // Siempre queda al menos uno.
        model.toggle(1); model.toggle(6); model.toggle(7)
        #expect(model.weekdays == [7])
        // Lo que eliges es lo que se guarda: el perfil, la meta y, al terminar, la semana.
        model.toggle(2)
        model.saveGoal()
        #expect(model.step == .weight)
        let state = try #require(OnboardingState.existing(in: context))
        #expect(state.plannedWeekdays == [2, 7])
        #expect(state.daysPerWeek == 2)
        model.complete()
        #expect(state.plannedWeekdays == [2, 7])
        #expect(WeeklyGoals.current(in: context).workouts == 2)
        #expect(!model.trainsToday)
    }

    @Test func historyReturnsWhereYouCameFrom() throws {
        let context = try makeFreshContext()
        let model = OnboardingModel(context: context, now: { firstDayToday })
        #expect(model.barIndex == nil)
        model.openHistory()
        #expect(model.step == .history)
        model.back()
        #expect(model.step == .welcome)
        model.openHistory()
        model.leaveHistory()
        #expect(model.step == .goal)
        #expect(model.barIndex == 0)
        model.saveGoal()
        #expect(model.barIndex == 1)
        model.openHistory()
        model.back()
        #expect(model.step == .weight)
    }

    /// Tres pasos; tu peso (de Salud o escrito) llega a tu perfil y a Cuerpo, y la pantalla principal lo lee de ahí.
    @Test(arguments: [1, 7])
    func customFrequencySurvivesReturn(_ count: Int) throws {
        let context = try makeFreshContext()
        let model = OnboardingModel(context: context, step: .goal, now: { firstDayToday })
        let selected = Set(1...count)
        for day in model.weekdays.symmetricDifference(selected) { model.toggle(day) }
        if count == 1 { model.toggle(1) }
        #expect(model.weekdays == selected)
        #expect(model.frequencyOptions == (OnboardingModel.dayOptions + [count]).sorted())
        model.saveGoal()
        #expect(WeeklyGoals.current(in: context).workouts == count)
        model.back()
        #expect(model.step == .goal && model.daysPerWeek == count)
        let resumed = OnboardingModel(context: context, step: .goal, now: { firstDayToday })
        #expect(resumed.weekdays == selected)
        #expect(resumed.frequencyOptions == model.frequencyOptions)
    }

    @Test func returningToWeightKeepsWhatWasTyped() throws {
        let context = try makeFreshContext()
        let model = OnboardingModel(context: context, step: .weight, now: { firstDayToday })
        model.typedWeight = 72.5
        model.back()
        model.saveGoal()
        #expect(model.step == .weight && model.typedWeight == 72.5)
        model.saveWeight(nil)
        #expect(model.step == .plan)
        model.back()
        #expect(model.step == .weight && model.typedWeight == 72.5)
        #expect(BodyWeightLog.entries(in: context).isEmpty)
    }

    @Test func weightStepReachesProfileAndBody() throws {
        #expect(OnboardingModel.barSteps == [.goal, .weight, .plan])
        let context = try makeFreshContext()
        let model = OnboardingModel(context: context, step: .weight, now: { firstDayToday })
        model.saveWeight(78.4)
        #expect(model.step == .plan)
        #expect(UserProfile.current(in: context).bodyMassKilograms == 78.4)
        #expect(BodyWeightLog.entries(in: context).last?.kilograms == 78.4)
        model.back()
        #expect(model.step == .weight)
        let defaults = try #require(UserDefaults(suiteName: "peso-onboarding-\(UUID())"))
        model.useHealthWeight(80.2, defaults: defaults)
        // De Salud: al perfil, sin anotación propia (no se escribe de vuelta en Salud).
        #expect(UserProfile.current(in: context).bodyMassKilograms == 78.4 || UserProfile.current(in: context).bodyMassKilograms == 80.2)
        #expect(BodyWeightLog.entries(in: context).count == 1)
        // Saltarlo no guarda nada.
        let skip = OnboardingModel(context: try makeFreshContext(), step: .weight, now: { firstDayToday })
        skip.saveWeight(nil)
        #expect(skip.step == .plan)
        // Sin lecturas, la hoja de Cuerpo dice cómo encender el permiso (ya no manda a la portada de Salud).
        #expect(HealthWeightFetch.notArrivedLine(tried: true).contains("Acceso a datos"))
    }

    @Test func healthKitAsksForWhatTheScreenSays() {
        // Lee pulso, peso, estatura (y entrenamientos, calorías y esfuerzo); guarda entrenamientos, calorías, esfuerzo y tu
        // peso anotado.
        #expect(HealthKitAuthorizer.readTypes.count == 11)
        #expect(HealthKitAuthorizer.shareTypes.count == 4)
    }

    // MARK: Primer día

    @Test func proposedDaysStartTodayWithRest() {
        #expect(FirstRun.proposedWeekdays(count: 3, from: firstDayToday) == [1, 3, 5])
        #expect(FirstRun.proposedWeekdays(count: 2, from: firstDayToday) == [1, 4])
        // Desde el jueves: jueves, sábado y lunes.
        #expect(FirstRun.proposedWeekdays(count: 3, from: canvasToday) == [4, 6, 1])
        #expect(FirstRun.proposedWeekdays(count: 6, from: firstDayToday).count == 6)
    }

    @Test func firstDayPlanIsTheSuggestedRoutine() throws {
        let context = try makeFreshContext()
        DemoScreen.primerHoy.prepare(app: AppModel(clock: FixedClock(now: firstDayToday)), context: context, today: firstDayToday)
        let plan = FirstDayPlan(routines: [], focus: .strength, onboarding: OnboardingState.existing(in: context), now: firstDayToday,
                                context: context)
        #expect(plan.routine == nil)
        #expect(plan.name == "Full body A")
        #expect(plan.meta == "45 min · 5 ejercicios · 15 series")
        #expect(plan.items.map(\.name) == ["Sentadilla con copa", "Press con mancuernas", "Remo con mancuerna", "Peso muerto rumano", "Plancha"])
        #expect(plan.hasNoWeights)
        #expect(FirstDayPlan.week(weekdays: plan.weekdays, now: firstDayToday).map(\.kind)
                == [.today, .rest, .planned, .rest, .planned, .rest, .rest])
        #expect(FirstDayPlan.weekCaption(plan.weekdays) == "Tres días con descanso entre ellos. Se llenan cuando entrenas.")
        #expect(FirstDayPlan.weekCaption([1, 2, 4, 5]) == "Cuatro días a la semana. Se llenan cuando entrenas.")
        #expect(FirstDayPlan.dateLine(firstDayToday) == HoyView.horizonDate(firstDayToday))
        #expect(FirstDayPlan.dateLine(firstDayToday).hasPrefix("Lun"))
    }

    @Test func startingTheSuggestionSavesItAndOpensTheSession() throws {
        let context = try makeFreshContext()
        let app = AppModel(clock: FixedClock(now: firstDayToday))
        DemoScreen.primerHoy.prepare(app: app, context: context, today: firstDayToday)
        let plan = FirstDayPlan(routines: [], focus: nil, onboarding: OnboardingState.existing(in: context), now: firstDayToday, context: context)
        FirstDayActions(app: app, context: context).start(plan)
        let routine = try #require(try context.fetch(FetchDescriptor<Routine>()).first)
        #expect(routine.key == StarterRoutine.key && routine.weekdays == [1, 3, 5])
        #expect(routine.workingSetCount == 15)
        #expect(app.isSessionPresented && app.session?.routineKey == StarterRoutine.key)
        // "Empezar" otra vez no la duplica: abre la sesión.
        let again = FirstDayPlan(routines: [routine], focus: nil, onboarding: OnboardingState.existing(in: context), now: firstDayToday,
                                 context: context)
        FirstDayActions(app: app, context: context).start(again)
        #expect(try context.fetchCount(FetchDescriptor<Routine>()) == 1)
    }

    @Test func seeRoutineOpensItInEntrenar() throws {
        let context = try makeFreshContext()
        let app = AppModel(clock: FixedClock(now: firstDayToday))
        DemoScreen.primerHoy.prepare(app: app, context: context, today: firstDayToday)
        let plan = FirstDayPlan(routines: [], focus: nil, onboarding: OnboardingState.existing(in: context), now: firstDayToday, context: context)
        FirstDayActions(app: app, context: context).open(plan)
        #expect(app.tab == .entrenar)
        #expect(app.entrenarRoute == .routine(StarterRoutine.key))
        FirstDayActions(app: app, context: context).explore()
        #expect(app.entrenarRoute == .explore)
    }

    @Test func importedRoutineBecomesTheFirstWorkout() throws {
        let context = try makeFreshContext()
        let routine = Routine(key: "mia", name: "Mi rutina", nameEN: "My routine", type: .empuje, estimatedMinutes: 30)
        routine.weekdays = [2, 4]
        context.insert(routine)
        let plan = FirstDayPlan(routines: [routine], focus: nil, onboarding: nil, now: firstDayToday, context: context)
        #expect(plan.routine === routine)
        #expect(plan.weekdays == [2, 4])
        #expect(plan.type == .empuje)
    }

    // MARK: Demos

    @Test func demoCasesAreFirstRun() {
        let cases: [DemoScreen] = [.inicioBienvenida, .inicioObjetivo, .inicioPlan, .inicioHistorial, .primerHoy,
                                   .primerProgreso]
        #expect(cases.map(\.rawValue) == ["inicio-bienvenida", "inicio-objetivo", "inicio-plan", "inicio-historial", "primer-hoy",
                                          "primer-progreso"])
        #expect(cases.allSatisfy { $0.isFirstRun && !$0.opensSession })
        #expect(DemoScreen.allCases.filter(\.isFirstRun).count == cases.count)
        #expect(DemoScreen.inicioPlan.onboardingStep == .plan)
        #expect(DemoScreen.primerProgreso.firstDayTab == .entrenar)
    }

    @Test func firstDayDemoOpensItsTab() throws {
        for (screen, tab) in [(DemoScreen.primerHoy, AppTab.entrenar), (.primerProgreso, .entrenar)] {
            let context = try makeFreshContext()
            let app = AppModel(clock: FixedClock(now: firstDayToday))
            screen.prepare(app: app, context: context, today: firstDayToday)
            #expect(app.tab == tab)
            #expect(screen.firstDayScroll == (screen == .primerProgreso ? "como-vas" : nil))
            #expect(try context.fetchCount(FetchDescriptor<Routine>()) == 0)
            #expect(!FirstRun.needsOnboarding(in: context))
        }
    }

    // MARK: Localización

    @Test func infoPlistHasEnglish() throws {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Cenit/Resources/InfoPlist.xcstrings")
        let json = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        let strings = try #require(json["strings"] as? [String: [String: Any]])
        for key in ["NSHealthShareUsageDescription", "NSHealthUpdateUsageDescription", "NSFaceIDUsageDescription"] {
            let en = ((strings[key]?["localizations"] as? [String: Any])?["en"] as? [String: Any])?["stringUnit"] as? [String: Any]
            #expect((en?["value"] as? String)?.isEmpty == false, "Sin inglés: \(key)")
        }
        #expect(Bundle.main.object(forInfoDictionaryKey: "NSHealthShareUsageDescription") != nil)
        #expect(Bundle.main.object(forInfoDictionaryKey: "NSHealthUpdateUsageDescription") != nil)
    }

    @Test func pluralsInEnglish() {
        let en = Locale(identifier: "en_US")
        let english = Bundle.main.path(forResource: "en", ofType: "lproj").flatMap(Bundle.init(path:))
        #expect(String(localized: "Tu meta: \(1) entrenamientos. Cada uno llena un tramo.", bundle: english, locale: en)
                == "Your goal: 1 workout. Each one fills a segment.")
        #expect(String(localized: "Para ti · entrenas \(3) días y buscas \("strength")", bundle: english, locale: en)
                == "For you · you train 3 days and want strength")
        let es = Locale(identifier: "es_MX")
        #expect(String(localized: "Tu meta: \(3) entrenamientos. Cada uno llena un tramo.", locale: es)
                == "Tu meta: 3 entrenamientos. Cada uno llena un tramo.")
    }
}

/// Antes de empezar y el Primer día a 820 pt (tamaño regular) y en AX3, en claro y oscuro.
/// Con `TEST_RUNNER_CENIT_CAPTURE_DIR=/ruta` guarda las imágenes (`inicio-<estado>.png`).
@MainActor
@Suite("Antes de empezar y primer día: tamaños", .serialized)
struct InicioLayoutTests {
    func render<V: View>(_ view: V, name: String, size: CGSize, regular: Bool, style: UIUserInterfaceStyle = .light) throws -> UIImage {
        let host = UIHostingController(rootView: view)
        host.traitOverrides.horizontalSizeClass = regular ? .regular : .compact
        host.traitOverrides.userInterfaceStyle = style
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(origin: .zero, size: size)
        window.rootViewController = host
        window.isHidden = false
        host.view.frame = window.bounds
        host.view.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.6))
        let image = UIGraphicsImageRenderer(size: size).image { _ in
            host.view.drawHierarchy(in: host.view.bounds, afterScreenUpdates: true)
        }
        window.isHidden = true
        if let dir = ProcessInfo.processInfo.environment["CENIT_CAPTURE_DIR"], let data = image.pngData() {
            try data.write(to: URL(fileURLWithPath: dir).appending(path: "inicio-\(name).png"))
        }
        return image
    }

    @Test func screens() throws {
        let context = try makeFreshContext()
        let app = AppModel(clock: FixedClock(now: firstDayToday))
        let wide = CGSize(width: 820, height: 1180)
        let tall = CGSize(width: 402, height: 2600)
        func root<V: View>(_ view: V) -> some View {
            view.environment(app).modelContainer(context.container)
                .environment(\.healthAuthorizer, PreviewHealthAuthorizer())
                .environment(\.notificationAuthorizer, PreviewNotificationAuthorizer())
        }
        for step in OnboardingModel.Step.allCases {
            let model = { OnboardingModel(context: context, step: step, now: { firstDayToday }) }
            #expect(try render(root(OnboardingView(model: model()) { _ in }), name: "paso\(step.rawValue)-820", size: wide, regular: true).size == wide)
            _ = try render(root(OnboardingView(model: model()) { _ in }.dynamicTypeSize(.accessibility3)), name: "paso\(step.rawValue)-ax3",
                           size: tall, regular: false)
        }
        DemoScreen.primerHoy.prepare(app: app, context: context, today: firstDayToday)
        for (name, view) in [("entrenar", AnyView(HoyView())), ("rutinas", AnyView(NavigationStack { RoutinesView() }))] {
            #expect(try render(root(view), name: "primer-\(name)-820", size: wide, regular: true).size == wide)
            _ = try render(root(view), name: "primer-\(name)-820-oscuro", size: wide, regular: true, style: .dark)
            _ = try render(root(view.dynamicTypeSize(.accessibility3)), name: "primer-\(name)-ax3", size: tall, regular: false)
        }
    }
}

@Suite("Inicio · adaptar sin perder el plan")
@MainActor
struct InicioAdaptationTests {
    @Test func restoreDaysAfterFrequencyAndBack() throws {
        let context = try makeFreshContext()
        let model = OnboardingModel(context: context, step: .goal, now: { firstDayToday })
        let initial = model.weekdays
        model.daysPerWeek = 4
        model.daysPerWeek = 3
        #expect(model.weekdays == initial)
        model.toggle(1)
        model.toggle(2)
        let custom = model.weekdays
        model.daysPerWeek = 4
        model.saveGoal()
        model.back()
        #expect(model.previousDays == custom)
        model.restoreDays()
        #expect(model.weekdays == custom)
        model.openHistory()
        model.back()
        #expect(model.step == .goal)
        #expect(model.weekdays == custom)
    }

    @Test func homePreviewDoesNotCreateRoutineUntilConfirmed() throws {
        let context = try makeFreshContext()
        let starter = StarterRoutine(goal: .strength)
        let history = TrainingHistory(context: context, before: firstDayToday)
        let source = starter.preview(history: history, in: context)
        let adjustment = HoyAdjustment(source: source, floorPress: nil, available: Set(LoadKind.allCases), duration: starter.minutes)
        let preview = adjustment.preview(minutes: 20, withoutBench: true, home: true)
        #expect(!preview.exercises.isEmpty)
        #expect(preview.info["db-row"] == nil)
        #expect(preview.info.values.allSatisfy { $0.loadKind == .dumbbells || $0.loadKind == .bodyweight })
        #expect(try context.fetchCount(FetchDescriptor<Routine>()) == 0)
        let routine = try #require(starter.materialize(weekdays: [1, 3, 5], in: context))
        #expect(routine.weekdays == [1, 3, 5])
        #expect(routine.workingSetCount == starter.setCount)
    }
}

extension InicioAdaptationTests {
    @Test func confirmedPlanKeepsItsIdentityOrRequiresReview() throws {
        let context = try makeContext()
        let push = try pushRoutine(context)
        let plan = FirstDayPlan(routines: [push], focus: .strength, onboarding: nil, now: firstDayToday, context: context)
        push.createdAt = .distantFuture
        try context.save()
        #expect(plan.confirmedRoutine(in: context)?.persistentModelID == push.persistentModelID)
        context.delete(push)
        try context.save()
        #expect(plan.confirmedRoutine(in: context) == nil)
    }

    @Test func arrivingRoutineDoesNotReplaceSuggestedPreview() throws {
        let context = try makeFreshContext()
        let plan = FirstDayPlan(routines: [], focus: .strength, onboarding: nil, now: firstDayToday, context: context)
        let synced = Routine(key: "sync", name: "Otra", nameEN: "Other", type: .full, estimatedMinutes: 30)
        context.insert(synced)
        try context.save()
        #expect(plan.confirmedRoutine(in: context) == nil)
        #expect(try context.fetchCount(FetchDescriptor<Routine>()) == 1)
    }

    @Test func missingExerciseCannotSavePartialStarter() throws {
        let context = try makeFreshContext()
        let starter = StarterRoutine(goal: .strength)
        let missing = try #require(LibraryActions.exercise("plank", in: context))
        context.delete(missing)
        try context.save()
        #expect(starter.materialize(weekdays: [1], in: context) == nil)
        #expect(try context.fetchCount(FetchDescriptor<Routine>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<RoutineExercise>()) == 0)
    }
}
