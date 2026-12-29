import Foundation
import SwiftData
import CenitCore
import CenitDesign

/// Primer día v1: lo que ven Hoy, Entrenar y Progreso sin datos. Cada pantalla decide por lo guardado, no por una bandera
/// - Hoy y Progreso: sin entrenamientos terminados.
/// - Entrenar: sin rutinas y sin entrenamientos.
///
/// "Tu primer entrenamiento" es la primera rutina guardada (importada o hecha a mano) o, si no hay, la sugerida
/// (`StarterRoutine`, Full body A), con los días que se propusieron al terminar "Antes de empezar".
@MainActor
struct FirstDayPlan {
    /// Un ejercicio del primer entrenamiento.
    struct Item: Identifiable, Equatable {
        var id: Int
        var name: String
        var sets: Int
    }

    let routine: Routine?
    private let routineID: PersistentIdentifier?
    private let exerciseKeys: [String?]
    private let specifications: [[SetSpec]]
    let starter: StarterRoutine
    let name: String
    let type: TrainingType
    let minutes: Int
    let items: [Item]
    /// Los días en que toca (1 = lunes … 7 = domingo).
    let weekdays: Set<Int>
    /// Sin pesos todavía: la sugerida, o una rutina cuyas series no tienen peso.
    let hasNoWeights: Bool

    /// - Parameters:
    ///   - focus: el objetivo (`UserProfile.focus`): las reps de la sugerida.
    ///   - onboarding: los días que se propusieron en "Antes de empezar".
    init(routines: [Routine], focus: TrainingFocus?, onboarding: OnboardingState?, now: Date, context: ModelContext) {
        let starter = StarterRoutine(goal: focus)
        self.starter = starter
        let days = onboarding.map(\.daysPerWeek).flatMap { $0 > 0 ? $0 : nil } ?? 3
        let planned = onboarding.map(\.plannedWeekdays).flatMap { $0.isEmpty ? nil : $0 }
            ?? FirstRun.proposedWeekdays(count: days, from: now)
        routineID = routines.first?.persistentModelID
        exerciseKeys = routines.first?.sortedItems.map { $0.exercise?.key } ?? []
        specifications = routines.first?.sortedItems.map(\.specs) ?? []
        if let routine = routines.first {
            self.routine = routine
            name = routine.localizedName
            type = routine.trainingType
            minutes = routine.estimatedMinutes
            items = routine.sortedItems.enumerated().map { index, item in
                Item(id: index, name: item.exercise?.localizedName ?? "", sets: item.workingSetCount)
            }
            weekdays = routine.weekdays.isEmpty ? planned : routine.weekdays
            hasNoWeights = routine.sortedItems.allSatisfy { item in
                (item.sets ?? []).allSatisfy { $0.weight == 0 }
            }
        } else {
            routine = nil
            name = starter.name
            type = starter.type
            minutes = starter.minutes
            items = zip(starter.exerciseNames(in: context), starter.items).enumerated().map { index, pair in
                Item(id: index, name: pair.0, sets: pair.1.sets.count)
            }
            weekdays = planned
            hasNoWeights = true
        }
    }

    var setCount: Int { items.reduce(0) { $0 + $1.sets } }

    /// "45 min · 5 ejercicios · 15 series".
    var meta: String {
        String(localized: "\(minutes) min · \(items.count) ejercicios · \(setCount) series")
    }

    /// La rutina que se empieza o se abre: la guardada o la sugerida, que se guarda ahora con sus días.
    func routineToOpen(context: ModelContext) -> Routine? {
        routine ?? starter.materialize(weekdays: weekdays, in: context)
    }

    /// Confirma la identidad y el contenido que se revisó, aunque iCloud haya reordenado las rutinas.
    func confirmedRoutine(in context: ModelContext) -> Routine? {
        do {
            let stored = try context.fetch(FetchDescriptor<Routine>())
            if let routineID {
                guard let found = stored.first(where: { $0.persistentModelID == routineID }),
                      !found.isDeleted, found.workingSetCount > 0, found.localizedName == name,
                      found.sortedItems.map({ $0.exercise?.key }) == exerciseKeys,
                      found.sortedItems.map(\.specs) == specifications else { return nil }
                return found
            }
            guard stored.isEmpty else { return nil }
            return starter.materialize(weekdays: weekdays, in: context)
        } catch {
            SaveProblems.current.report(error, target: nil, origin: #function)
            return nil
        }
    }

    // MARK: La semana

    /// Un día de la tira: hoy, lo que toca (aro) o descanso.
    struct Day: Identifiable, Hashable {
        enum Kind: Hashable { case today, todayRest, planned, rest }
        var id: Date { date }
        var date: Date
        var kind: Kind
    }

    /// - Parameter since: cuándo terminó "Antes de empezar" (nil: hoy). Lo de antes de empezar no sale como pendiente: es
    ///   descanso, igual que en la semana de Entrenar después del primer entrenamiento.
    static func week(weekdays: Set<Int>, now: Date, since: Date? = nil) -> [Day] {
        let calendar = WeekPlan.calendar
        let start = calendar.startOfDay(for: min(since ?? now, now))
        return WeekPlan.week(containing: now).map { date in
            let planned = weekdays.contains(WeekPlan.mondayBasedWeekday(date))
            if calendar.isDate(date, inSameDayAs: now) { return Day(date: date, kind: planned ? .today : .todayRest) }
            return Day(date: date, kind: planned && date >= start ? .planned : .rest)
        }
    }

    /// "Tres días con descanso entre ellos. Se llenan cuando entrenas."
    static func weekCaption(_ weekdays: Set<Int>) -> String {
        let count = weekdays.count
        guard count > 0 else { return String(localized: "Elige tus días. Se llenan cuando entrenas.") }
        if count == 1 { return String(localized: "Un día a la semana. Se llena cuando entrenas.") }
        let spelled = spelledOut(count)
        // Con descanso entre ellos: ningún día pegado a otro (el domingo toca al lunes).
        let rested = weekdays.allSatisfy { !weekdays.contains($0 % 7 + 1) }
        return rested ? String(localized: "\(spelled) días con descanso entre ellos. Se llenan cuando entrenas.")
            : String(localized: "\(spelled) días a la semana. Se llenan cuando entrenas.")
    }

    /// "Tres", "Four": con mayúscula al principio.
    static func spelledOut(_ number: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .spellOut
        formatter.locale = AppLanguage.isEnglish ? Locale(identifier: "en") : Locale(identifier: "es")
        let words = formatter.string(from: NSNumber(value: number)) ?? number.formatted()
        return words.prefix(1).uppercased(with: .autoupdatingCurrent) + words.dropFirst()
    }

    /// "Lun 26 de oct": la misma fecha que Entrenar bajo el logo (un solo formato en toda la app).
    static func dateLine(_ date: Date) -> String { HoyView.horizonDate(date) }
}
