import Foundation
import SwiftData
import CenitCore

/// Los cambios de una semana, **solo esa semana**: mover un día (mantener presionado un día planeado y tocar otro
/// intercambia sus rutinas) o asignarle una rutina a un descanso (tocar el descanso y elegirla en el menú). Cada cambio se
/// guarda aparte y Entrenar y Progreso los aplican en orden (`WeekSwap.apply`). Una asignación lleva `routineKey` y
/// `fromWeekday` en 0. «Hacerla hoy» con una rutina de la semana que viene guarda dos: la asignación de hoy y, con la misma
/// hora, lo que queda en su día (`fromWeekday` es el día de hoy en negativo; `HoyData.Swap.holds`). Listo para CloudKit: todo con valor por omisión, sin relaciones ni atributos únicos.
@Model
final class DaySwap {
    /// El lunes (inicio del día) de la semana del intercambio.
    var weekStart: Date = Date.distantPast
    /// Los dos días (1 = lunes … 7 = domingo).
    var fromWeekday: Int = 0
    var toWeekday: Int = 0
    var createdAt: Date = Date.now
    /// Asignación: la rutina que se le dio a `toWeekday` esa semana. Vacío: es un intercambio.
    var routineKey: String = ""

    init(weekStart: Date, from: Int, to: Int, routineKey: String = "", createdAt: Date = .now) {
        self.weekStart = weekStart
        self.fromWeekday = from
        self.toWeekday = to
        self.routineKey = routineKey
        self.createdAt = createdAt
    }

    /// Si es una asignación (y no un intercambio).
    var isAssignment: Bool { !routineKey.isEmpty }

    /// El cambio como valor (sin SwiftData), para calcular la semana.
    var value: HoyData.Swap {
        HoyData.Swap(weekStart: weekStart, from: fromWeekday, to: toWeekday, createdAt: createdAt,
                     routineKey: routineKey.isEmpty ? nil : routineKey)
    }

    /// Guarda un intercambio de la semana que empieza en `weekStart`.
    @MainActor @discardableResult
    static func record(weekStart: Date, from: Int, to: Int, in context: ModelContext) -> DaySwap {
        // La hora real (no la de la demo): el orden de los intercambios importa.
        let swap = DaySwap(weekStart: WeekPlan.calendar.startOfDay(for: weekStart), from: from, to: to, createdAt: .now)
        context.insert(swap)
        context.saveOrReport()
        return swap
    }

    /// Le asigna `routineKey` al día `weekday` de la semana que empieza en `weekStart`, solo esa semana.
    @MainActor @discardableResult
    static func assign(weekStart: Date, weekday: Int, routineKey: String, in context: ModelContext) -> DaySwap {
        let swap = DaySwap(weekStart: WeekPlan.calendar.startOfDay(for: weekStart), from: 0, to: weekday,
                           routineKey: routineKey, createdAt: .now)
        context.insert(swap)
        context.saveOrReport()
        return swap
    }

    /// Quita estos cambios: todo regresa a su día.
    @MainActor
    static func undo(_ swaps: [DaySwap], in context: ModelContext) {
        for swap in swaps where !swap.isDeleted && swap.modelContext != nil { context.delete(swap) }
        context.saveOrReport()
    }

    /// Lo que hizo «Hacerla hoy»: los cambios guardados y, si hoy ya tenía rutina, cuál es y a qué día pasó.
    struct Today {
        var swaps: [DaySwap]
        var moved: (routine: Routine, to: Date)?
    }

    /// «Hacerla hoy»: la rutina de `date` pasa a hoy y deja su día; la que hoy tenía se va a ese día. Lee la semana en el
    /// momento, por si algo cambió desde que se dibujó la tarjeta. Nil: ya no se puede (hoy ya entrenaste o ese día cambió).
    @MainActor
    static func bringToToday(_ key: String, from date: Date, now: Date, in context: ModelContext) -> Today? {
        let calendar = WeekPlan.calendar
        let this = HoyData.load(in: context, now: now, countsRecords: false)
        let today = this.days[this.todayIndex]
        guard [.today, .rest].contains(today.kind), today.routineKey != key, this.routine(key) != nil else { return nil }
        let moved = this.routine(today.routineKey).map { (routine: $0, to: date) }
        let weekday = WeekPlan.mondayBasedWeekday(today.date), other = WeekPlan.mondayBasedWeekday(date)
        func holds(_ data: HoyData) -> Bool {
            data.days.contains { calendar.isDate($0.date, inSameDayAs: date) && $0.kind == .planned && $0.routineKey == key }
        }
        if holds(this) { return Today(swaps: [record(weekStart: this.weekStart, from: weekday, to: other, in: context)], moved: moved) }
        let next = HoyData.load(in: context, now: now, weekOffset: 1, countsRecords: false)
        guard holds(next) else { return nil }
        let stamp = Date.now
        let swaps = [DaySwap(weekStart: this.weekStart, from: 0, to: weekday, routineKey: key, createdAt: stamp),
                     DaySwap(weekStart: next.weekStart, from: -weekday, to: other, routineKey: today.routineKey ?? "", createdAt: stamp)]
        swaps.forEach(context.insert)
        context.saveOrReport()
        return Today(swaps: swaps, moved: moved)
    }

    /// «Mejor descanso»: hoy era descanso y le pusiste rutina. Lo que trajiste regresa a su día.
    @MainActor
    static func restToday(now: Date, in context: ModelContext) {
        let weekday = WeekPlan.mondayBasedWeekday(now)
        let all = (try? context.fetch(FetchDescriptor<DaySwap>())) ?? []
        guard let monday = WeekPlan.week(containing: now).first else { return }
        let mine = all.filter { HoyData.Swap.isSameWeek($0.weekStart, monday) && $0.fromWeekday >= 0 && [$0.fromWeekday, $0.toWeekday].contains(weekday) }
        let stamps = Set(mine.map(\.createdAt))
        undo(mine + all.filter { $0.fromWeekday == -weekday && stamps.contains($0.createdAt) }, in: context)
    }
}

enum DaySwapSchema {
    static let models: [any PersistentModel.Type] = [DaySwap.self]
}
