import Foundation

/// Qué rutina toca cada día de la semana: sale de los días de cada rutina (`Routine.weekdays`), que se eligen en
/// Editar rutina. Día de la semana desde el lunes (1 = lunes). Cuando exista el Programa, sus días mandan.
enum WeekPlan {
    /// Semanas de historial que se siembran antes de la actual (la actual es la semana 6).
    static let historyWeeks = 5

    /// Calendario gregoriano con la semana desde el lunes, en la zona horaria del teléfono.
    static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        calendar.locale = .autoupdatingCurrent
        return calendar
    }

    static func mondayBasedWeekday(_ date: Date) -> Int {
        let weekday = calendar.component(.weekday, from: date) // 1 = domingo
        return weekday == 1 ? 7 : weekday - 1
    }

    /// La inicial del día (1 = lunes … 7 = domingo): L, M, X, J, V, S, D (en inglés M, T, W, T, F, S, S).
    static func initial(_ weekday: Int, bundle: Bundle = .main) -> String {
        switch weekday {
        case 1: String(localized: "L", bundle: bundle, comment: "Inicial de lunes")
        case 2: String(localized: "M", bundle: bundle, comment: "Inicial de martes")
        case 3: String(localized: "X", bundle: bundle, comment: "Inicial de miércoles")
        case 4: String(localized: "J", bundle: bundle, comment: "Inicial de jueves")
        case 5: String(localized: "V", bundle: bundle, comment: "Inicial de viernes")
        case 6: String(localized: "S", bundle: bundle, comment: "Inicial de sábado")
        default: String(localized: "D", bundle: bundle, comment: "Inicial de domingo")
        }
    }

    /// Las rutinas que tocan un día, en el orden en que se crearon.
    static func routines(on date: Date, from routines: [Routine]) -> [Routine] {
        let weekday = mondayBasedWeekday(date)
        return routines.filter { $0.weekdays.contains(weekday) }.sorted { $0.createdAt < $1.createdAt }
    }

    /// La rutina que toca un día (la primera, si hay varias).
    static func plannedRoutineKey(on date: Date, routines: [Routine]) -> String? {
        self.routines(on: date, from: routines).first?.key
    }

    /// El siguiente día (desde hoy, hasta una semana después) en que toca una rutina. Nil: no tiene días.
    static func nextDate(of routine: Routine, from date: Date) -> Date? {
        let days = routine.weekdays
        guard !days.isEmpty else { return nil }
        let start = calendar.startOfDay(for: date)
        for offset in 0..<7 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: start) else { continue }
            if days.contains(mondayBasedWeekday(day)) { return day }
        }
        return nil
    }

    /// Los siete días (de lunes a domingo) de la semana que contiene `date`.
    static func week(containing date: Date) -> [Date] {
        guard let start = calendar.dateInterval(of: .weekOfYear, for: date)?.start else { return [] }
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }

    /// "Semana 6": semanas desde la del primer entrenamiento guardado, contando la actual.
    static func weekNumber(of date: Date, firstWorkout: Date?) -> Int {
        guard let firstWorkout,
              let a = calendar.dateInterval(of: .weekOfYear, for: firstWorkout)?.start,
              let b = calendar.dateInterval(of: .weekOfYear, for: date)?.start else { return 1 }
        let weeks = calendar.dateComponents([.weekOfYear], from: a, to: b).weekOfYear ?? 0
        return max(1, weeks + 1)
    }
}

/// El reloj que leen Hoy y la sesión. `-cenitToday 2026-10-22` fija "hoy" a las 9:41 para las capturas.
enum DemoClock {
    static func now(_ defaults: UserDefaults = .standard) -> Date {
        guard let raw = LaunchFlags.string("cenitToday", defaults) else { return .now }
        let parts = raw.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return .now }
        let components = DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 9, minute: 41)
        return WeekPlan.calendar.date(from: components) ?? .now
    }

    /// `-cenitHoyEs 2026-12-28`: la app corre como si hoy fuera ese día, con el reloj andando (las pruebas que dependen del día de
    /// la semana). Cuánto hay que moverlo, en segundos.
    static func shift(_ defaults: UserDefaults = .standard) -> TimeInterval? {
        guard let raw = LaunchFlags.string("cenitHoyEs", defaults) else { return nil }
        let parts = raw.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return WeekPlan.calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 9, minute: 41))?.timeIntervalSinceNow
    }

    /// Con `-cenitToday` o `-cenitScreen` el reloj queda quieto, para que las capturas sean iguales cada vez.
    static func isFrozen(_ defaults: UserDefaults = .standard) -> Bool {
        LaunchFlags.string("cenitToday", defaults) != nil && LaunchFlags.string("cenitScreen", defaults) != nil
    }

    /// `-cenitScroll fondo`: Hoy y el Fin abren desplazados al final (capturas de lo que no cabe en la pantalla).
    static var scrollTarget: String? { LaunchFlags.string("cenitScroll") }

    /// `-cenitEmpezar 1`: Entrenar toca Empezar solo y luego cierra la sesión (el video de cómo se abre y regresa).
    static var autoStart: Bool { LaunchFlags.bool("cenitEmpezar") }
}
