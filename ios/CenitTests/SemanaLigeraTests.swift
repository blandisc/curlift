import Testing
import Foundation
import SwiftData
import CenitCore
import CenitDesign
@testable import Cenit

/// SL y RS.
@MainActor
@Suite("Semana ligera y tu semana")
struct SemanaLigeraTests {
    private func suite() throws -> UserDefaults { try #require(UserDefaults(suiteName: "ligera-\(UUID().uuidString)")) }

    @Test("Baja el peso y una serie, y al acabar regresa a lo de antes")
    func bajaYRegresa() throws {
        let context = try makeContext(), defaults = try suite()
        let routine = try pushRoutine(context), key = "bench-press"
        LightWeek.begin(key, now: canvasToday, defaults: defaults)
        var history = TrainingHistory(context: context, before: canvasToday)
        history.lightWeeks = []
        let normal = try #require(Planner.plan(for: routine, history: history, now: canvasToday).exercises.first { $0.exerciseID == key })
        history.lightWeeks = LightWeek.stored(defaults)
        let light = Planner.plan(for: routine, history: history, now: canvasToday)
        let sets = try #require(light.exercises.first { $0.exerciseID == key }).sets.filter(\.kind.isWorking)
        let last = try #require(history.outcomes(of: key).last)
        #expect(sets.count == normal.sets.filter(\.kind.isWorking).count - 1)
        #expect(sets.allSatisfy { $0.weight < last.targetWeight && $0.weight >= last.targetWeight * 0.85 })
        #expect(light.info[key]?.proposal?.reason.trigger == .lightWeek)
        // Una semana después, igual que si nada hubiera pasado.
        let after = canvasToday.addingTimeInterval(8 * 86_400)
        let back = try #require(Planner.plan(for: routine, history: history, now: after).exercises.first { $0.exerciseID == key })
        #expect(back.sets.map(\.weight) == normal.sets.map(\.weight))
    }

    @Test("Lo hecho en la semana ligera no cuenta para subir, pero sí es «la vez pasada»")
    func noCuentaParaSubir() throws {
        let context = try makeContext()
        var history = TrainingHistory(context: context, before: canvasToday)
        history.lightWeeks = []
        let key = "bench-press", all = history.outcomes(of: key)
        let lastDate = try #require(all.last?.date)
        history.lightWeeks = [LightWeek(exerciseKey: key, start: lastDate.addingTimeInterval(-60), end: lastDate.addingTimeInterval(60))]
        #expect(history.outcomes(of: key).count == all.count - 1)
        #expect(history.lastTop(of: key) != nil)
        #expect(history.outcomes(of: key, includingLight: true).count == all.count)
    }

    @Test("Quitarla sin entrenar la borra; después de entrenar, termina hoy")
    func quitarla() throws {
        let defaults = try suite()
        LightWeek.begin("a", now: canvasToday, defaults: defaults)
        LightWeek.begin("a", now: canvasToday, defaults: defaults)
        #expect(LightWeek.stored(defaults).count == 1)
        LightWeek.cancel("a", now: canvasToday, trained: false, defaults: defaults)
        #expect(LightWeek.stored(defaults).isEmpty)
        LightWeek.begin("a", now: canvasToday, defaults: defaults)
        LightWeek.cancel("a", now: canvasToday, trained: true, defaults: defaults)
        #expect(LightWeek.active("a", now: canvasToday, defaults: defaults) == nil)
        #expect(LightWeek.stored(defaults).count == 1)
    }

    @Test("Tu semana sale lunes, nunca entre semana, y se descarta")
    func tuSemana() throws {
        let context = try makeContext()
        let routines = try context.fetch(FetchDescriptor<Routine>()), workouts = try context.fetch(FetchDescriptor<Workout>())
        func nudge(_ now: Date, _ dismissed: Set<String> = []) -> HoyNudge? {
            HoyNudge.current(now: now, routines: routines, workouts: workouts, goals: .init(), hasProgram: true, dismissed: dismissed, lightWeeks: [])
        }
        let monday = canvasToday.addingTimeInterval(4 * 86_400)
        guard case .week(let review)? = nudge(monday) else { Issue.record("sin tarjeta el lunes"); return }
        #expect(review.workouts > 0 && review.days.count == 7)
        #expect(nudge(monday, [review.id]) == nil)
        #expect(nudge(canvasToday) == nil)
    }

    @Test("El aviso «Tu semana» y la ficha Series dicen el mismo número del mismo músculo: 1 al principal, ½ al que ayuda")
    func mismaCuenta() throws {
        let context = try makeContext()
        try leaveHalfSeries(context)
        let routines = try context.fetch(FetchDescriptor<Routine>()), workouts = try context.fetch(FetchDescriptor<Workout>())
        let sunday = try #require(WeekPlan.week(containing: canvasToday).last).addingTimeInterval(20 * 3600)
        var goals = TrainingWeekData.GoalValues()
        // Cada meta deja corto a otro músculo; en todas dicen lo mismo.
        var halves = 0
        for goal in [4, 10, 20, 30, 40, 60] {
            goals.setsPerMuscle = goal
            let review = try #require(HoyWeekReview(now: sunday, routines: routines, finished: workouts.filter { $0.endedAt != nil }, goals: goals, light: nil))
            guard let short = review.short else { continue }
            let row = try #require(TrainingWeekData(now: sunday, routines: routines, workouts: workouts, goals: goals).series(light: []).rows
                .first { $0.region == short.region })
            #expect(HoySeries.exact(short.done) == HoySeries.exact(row.done) && short.goal == goal)
            if short.done > Double(Int(short.done)) { halves += 1 }
        }
        #expect(halves > 0, "Ninguno trae media serie: la muestra ya no prueba la cuenta")
    }

    @Test("El consejo cuenta sesiones hasta doce; después dice desde qué mes, y enseña a dónde bajas y que regresas")
    func consejoClaro() {
        func suggestion(_ sessions: Int, to: Double) -> LightSuggestion {
            LightSuggestion(key: "x", name: "X", sessions: sessions, lastImprovement: canvasToday.addingTimeInterval(-400 * 86_400),
                            from: 80, to: to, sets: 3, isPair: false, isBodyweight: false)
        }
        #expect(suggestion(4, to: 72.5).since(now: canvasToday).contains("4"))
        #expect(!suggestion(79, to: 72.5).since(now: canvasToday).contains("79"))
        let weights = suggestion(4, to: 72.5).steps
        #expect(weights.count == 3 && weights[0].value == weights[2].value && weights[1].value.contains("72.5"))
        // Con tu peso no hay kilos que bajar: se enseñan las series.
        #expect(suggestion(4, to: 80).steps.map(\.value) == [String(localized: "\(3) series"), String(localized: "\(2) series"), String(localized: "\(3) series")])
    }

    @Test("Entrenar no se vuelve a calcular porque cambie el minuto, y sí al cambiar el día")
    func entrenarNoSeRecalculaPorMinuto() {
        func key(_ now: Date) -> HoyKey {
            HoyKey(now: now, weekOffset: 0, routines: 1, workouts: 1, swaps: [], program: nil, startedAt: nil, goals: .init())
        }
        let morning = WeekPlan.calendar.startOfDay(for: canvasToday).addingTimeInterval(9 * 3600)
        #expect(key(morning) == key(morning.addingTimeInterval(60)))
        #expect(key(morning) != key(morning.addingTimeInterval(86_400)))
    }
}
