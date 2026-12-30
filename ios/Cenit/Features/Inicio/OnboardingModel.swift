import Foundation
import SwiftData
import CenitCore

/// El onboarding de cinco pantallas: bienvenida → ¿qué buscas? → hoy entrenas → la primera sesión → su Fin. Este modelo
/// lleva las tres primeras; la sesión y el Fin son los de la app. Sin paso de práctica: la primera serie real enseña cómo
/// funciona, y los permisos se piden donde sirven (los avisos en el primer descanso, Apple Salud en el Fin).
///
/// Tu historial (Strong, Hevy, tu IA o un respaldo) queda a un lado: se abre desde «¿Ya entrenabas?» y desde «Tráela».
@MainActor
@Observable
final class OnboardingModel {
    enum Step: Int, CaseIterable, Hashable {
        case welcome, goal, weight, plan, history
    }

    /// A dónde va al terminar.
    enum Exit: Equatable {
        /// «Hoy no, lo dejo listo» o después de importar: Entrenar con tu primer entrenamiento.
        case firstDay
        /// «Empezar ahora»: la primera sesión, de una vez.
        case start
        /// «Elige un programa»: Entrenar → Explorar programas.
        case explore
    }

    /// Los pasos con barra: ¿qué buscas?, tu peso y hoy entrenas.
    static let barSteps: [Step] = [.goal, .weight, .plan]

    var step: Step
    var typedWeight: Double?
    var goal: TrainingFocus = .strength
    /// Los días que eliges (1 = lunes … 7 = domingo). Empiezan con los propuestos desde hoy, con descanso entre ellos.
    private(set) var weekdays: Set<Int>
    private(set) var editedDays = false
    private(set) var previousDays: Set<Int>?

    /// Desde dónde se abrió tu historial: «Atrás» regresa ahí.
    private var historyReturn: Step = .welcome

    static let dayOptions = Array(2...6)
    var frequencyOptions: [Int] {
        Self.dayOptions.contains(daysPerWeek) ? Self.dayOptions : (Self.dayOptions + [daysPerWeek]).sorted()
    }

    private let context: ModelContext
    private let now: () -> Date

    init(context: ModelContext, step: Step = .welcome, now: @escaping () -> Date = { .now }) {
        self.context = context
        self.step = step
        self.now = now
        weekdays = FirstRun.proposedWeekdays(count: 3, from: now())
        if let focus = try? context.fetch(FetchDescriptor<UserProfile>()).first?.focus { goal = focus }
        if let state = OnboardingState.existing(in: context) {
            if !state.plannedWeekdays.isEmpty {
                weekdays = state.plannedWeekdays
            } else if state.daysPerWeek > 0 {
                weekdays = FirstRun.proposedWeekdays(count: state.daysPerWeek, from: now())
            }
        }
    }

    /// Cuántos días: los que elegiste.
    var daysPerWeek: Int {
        get { weekdays.count }
        set {
            if newValue == weekdays.count { return }
            if editedDays { previousDays = weekdays }
            weekdays = FirstRun.proposedWeekdays(count: newValue, from: now())
            editedDays = false
        }
    }

    /// Prende o apaga un día. Siempre queda al menos uno.
    func toggle(_ weekday: Int) {
        if weekdays.contains(weekday) {
            guard weekdays.count > 1 else { return }
            weekdays.remove(weekday)
        } else {
            weekdays.insert(weekday)
        }
        editedDays = true
        previousDays = nil
    }

    func restoreDays() {
        guard let previousDays else { return }
        weekdays = previousDays
        self.previousDays = nil
        editedDays = true
    }

    var canGoBack: Bool { step != .welcome }

    /// La barra de pasos: en cuál de los dos vas (nil en la bienvenida y en tu historial).
    var barIndex: Int? { Self.barSteps.firstIndex(of: step) }

    func next() {
        switch step {
        case .welcome: step = .goal
        case .goal: step = .weight
        case .weight: step = .plan
        case .plan, .history: break
        }
    }

    func back() {
        switch step {
        case .welcome: break
        case .goal: step = .welcome
        case .weight: step = .goal
        case .plan: step = .weight
        case .history: step = historyReturn
        }
    }

    /// «¿Ya entrenabas?» o «Tráela»: tu historial, y «Atrás» regresa a donde estabas.
    func openHistory() {
        historyReturn = step == .history ? historyReturn : step
        step = .history
    }

    /// «Empezar de cero» en tu historial: de vuelta a donde estabas (desde la bienvenida, a ¿qué buscas?).
    func leaveHistory() {
        step = historyReturn == .welcome ? .goal : historyReturn
    }

    /// «Continuar» de ¿qué buscas?: se guarda ya (Explorar lo usa aunque el onboarding no termine). El objetivo va a
    /// `UserProfile.focus`, el mismo de Tú; los días, al perfil y a la meta de la semana.
    func saveGoal() {
        UserProfile.current(in: context).focus = goal
        let state = OnboardingState.current(in: context)
        state.daysPerWeek = weekdays.count
        state.plannedWeekdays = weekdays
        WeeklyGoals.current(in: context).workouts = weekdays.count
        context.saveOrReport()
        next()
    }

    /// Tu peso: de Apple Salud o escrito por ti. Queda en tu perfil y en Cuerpo, y lo ve la pantalla principal.
    func saveWeight(_ kilograms: Double?) {
        if let kilograms, kilograms > 0 {
            guard BodyWeightLog.record(kilograms, now: now(), in: context) != nil else { return }
        }
        next()
    }

    /// Tu peso traído de Apple Salud: va al perfil (y Salud lo sigue mandando mientras no lo cambies a mano); no se vuelve
    /// a escribir en Salud.
    func useHealthWeight(_ kilograms: Double, defaults: UserDefaults = .standard) {
        HealthProfileSync.apply(BodyMeasurements(bodyMassKilograms: kilograms), to: UserProfile.current(in: context),
                                defaults: defaults)
        context.saveOrReport()
        next()
    }

    /// Hoy es uno de tus días: «Hoy entrenas».
    var trainsToday: Bool { weekdays.contains(WeekPlan.mondayBasedWeekday(now())) }

    /// Termina: guarda el perfil (los días que elegiste o, si no pasó por ¿qué buscas?, los propuestos desde hoy) y la meta.
    func complete() {
        let user = UserProfile.current(in: context)
        if user.focus == nil { user.focus = goal }
        let profile = OnboardingState.current(in: context)
        if profile.daysPerWeek == 0 { profile.daysPerWeek = weekdays.count }
        if profile.plannedWeekdays.isEmpty {
            profile.plannedWeekdays = FirstRun.proposedWeekdays(count: profile.daysPerWeek, from: now())
        }
        profile.completedAt = now()
        WeeklyGoals.current(in: context).workouts = profile.daysPerWeek
        context.saveOrReport()
    }

    /// «Martes, viernes y domingo, con descanso entre ellos.»
    static func daysLine(_ weekdays: Set<Int>, locale: Locale = .autoupdatingCurrent) -> String {
        // En español los días van en minúscula a media frase; en inglés, con mayúscula.
        let english = locale.language.languageCode == .english
        let names = weekdays.sorted().map { day in
            let name = RoutineDays.dayName(day, locale: locale)
            return english ? name : name.inSentence(locale: locale)
        }
        let list = names.formatted(.list(type: .and).locale(locale))
        let spelled = list.prefix(1).uppercased(with: locale) + list.dropFirst()
        let rested = weekdays.count > 1 && weekdays.allSatisfy { !weekdays.contains($0 % 7 + 1) }
        return rested ? String(localized: "\(spelled), con descanso entre ellos.") : String(localized: "\(spelled).")
    }
}
