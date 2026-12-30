import Testing
import Foundation
import SwiftUI
import SwiftData
import CenitCore
@testable import Cenit

/// Lo que dice la ficha Series de Inicio.
@MainActor
@Suite("Inicio: series por músculo")
struct InicioSeriesTests {
    private func muscle(_ region: MuscleRegion, done: Double = 0, ahead: Double = 0, rests: Bool = false) -> HoySeries.Row {
        var row = HoySeries.Row(region: region, rests: rests)
        if done > 0 { row.sources.append(.init(id: "h", name: "", day: canvasToday, sets: done, isDone: true)) }
        if ahead > 0 { row.sources.append(.init(id: "p", name: "", day: canvasToday, sets: ahead, isDone: false)) }
        return row
    }

    /// Los seis músculos: los que se piden y los demás con diez hechas.
    private func week(_ rows: [HoySeries.Row], rest: Double = 10) -> HoySeries {
        let all = rows + MuscleRegion.allCases.filter { region in !rows.contains { $0.region == region } }.map { muscle($0, done: rest) }
        return HoySeries(goal: 10, rows: all, done: Int(all.reduce(0) { $0 + $1.done }), ahead: Int(all.reduce(0) { $0 + $1.ahead }))
    }

    private func count(_ row: HoySeries.Row, _ place: HoySeries.Row.Place) -> Int { row.places(10).count { $0 == place } }

    @Test("Nueve y media dice 9 y no se cierra")
    func halfDoesNotClose() {
        let row = muscle(.back, done: 9.5)
        #expect(row.whole == 9 && !row.isClosed(10))
        #expect(count(row, .done) == 9 && count(row, .missing) == 1)
    }

    @Test("Se cierra con diez hechas, no con las que faltan por hacer")
    func onlyDoneCloses() {
        #expect(muscle(.back, done: 10).isClosed(10))
        let planned = muscle(.back, done: 3, ahead: 7)
        #expect(!planned.isClosed(10) && !week([planned]).isShort(planned))
        #expect(count(planned, .done) == 3 && count(planned, .ahead) == 7)
    }

    @Test("Sin hechas y con 8½ en el plan: ocho contornos, dos puntos y sale corto")
    func plannedOnly() {
        let chest = muscle(.chest, ahead: 8.5)
        #expect(count(chest, .ahead) == 8 && count(chest, .missing) == 2)
        #expect(week([chest]).isShort(chest))
    }

    @Test("El número de un músculo es lo hecho; lo que suma tu plan se dice aparte, al abrirlo")
    func oneNumberPerMuscle() {
        let row = muscle(.back, done: 6.5, ahead: 4)
        #expect(row.count == "6" && week([row]).summary(row).contains(HoySeries.exact(row.total)))
    }

    @Test("Con 32 hechas siguen siendo diez lugares y el número dice 32")
    func overTheGoal() {
        let legs = muscle(.legs, done: 32)
        #expect(legs.places(10).count == 10 && legs.whole == 32)
    }

    @Test("Una serie de press banca: 1 al pecho, ½ al que ayuda y ningún grupo dos veces")
    func benchShares() throws {
        let context = try makeContext()
        let bench = try #require(try context.fetch(FetchDescriptor<Exercise>()).first { $0.key == "bench-press" })
        bench.secondaryMuscles = [.shoulders, .triceps]
        let workout = Workout(startedAt: canvasToday.addingTimeInterval(-3_600), routineName: "Prueba", routineKey: "prueba", type: .empuje)
        workout.endedAt = canvasToday.addingTimeInterval(-60)
        context.insert(workout)
        let log = SetLog(ref: SetRef(slot: "bench-press", index: 0), exerciseID: "bench-press", kind: .normal, side: .both,
                         performance: SetPerformance(weight: 80, reps: 6), completedAt: canvasToday)
        let set = WorkoutSet(order: 0, exercise: bench, log: log, target: nil)
        context.insert(set)
        set.workout = workout
        try context.save()
        let series = TrainingWeekData(now: canvasToday, routines: [], workouts: [workout], goals: .init()).series(light: [])
        let helpers = Set(bench.secondaryMuscles.compactMap(\.region)).subtracting([.chest])
        #expect(!helpers.isEmpty && series.done == 1)
        for row in series.rows {
            #expect(row.done == (row.region == .chest ? 1 : helpers.contains(row.region) ? 0.5 : 0))
        }
    }

    @Test("El músculo en semana ligera no sale corto ni cuenta en el titular")
    func lightWeek() {
        let light = muscle(.legs, done: 6, rests: true)
        let series = week([light])
        #expect(!series.isShort(light) && series.isLight)
        #expect(series.headline == inRunLanguage("56 series", en: "56 sets"))
        #expect(series.spoken.hasPrefix(inRunLanguage("Series, semana ligera. ", en: "Sets, light week. ")))
    }

    @Test("El titular es el dato, hechas contra tu plan, y nunca juzga cómo vas")
    func headlines() {
        #expect(week([]).headline == inRunLanguage("60 series", en: "60 sets"))
        #expect(week([muscle(.core, done: 3, ahead: 7)]).headline == inRunLanguage("53 de 60 series", en: "53 of 60 sets"))
        #expect(week([muscle(.core, done: 3)]).headline == inRunLanguage("53 series", en: "53 sets"))
        #expect(week([muscle(.core, done: 1)], rest: 0).headline == inRunLanguage("1 serie", en: "1 set"))
        #expect(week([muscle(.core, ahead: 8)], rest: 0).headline == inRunLanguage("0 de 8 series", en: "0 of 8 sets"))
    }

    @Test("La voz dice el titular y las hechas de cada músculo; sin nada, qué va a aparecer")
    func spoken() {
        let voice = week([muscle(.core, done: 3), muscle(.chest, ahead: 8.5)]).spoken
        #expect(voice.hasPrefix(inRunLanguage("Series esta semana. 43 de 51 series. Core 3, Pecho 0, ",
                                              en: "Sets this week. 43 of 51 sets. Core 3, Chest 0, ")))
        #expect(week([], rest: 0).spoken.contains(inRunLanguage("Lo que entrenes esta semana aparece aquí.",
                                                                 en: "What you train this week shows up here.")))
    }

    @Test("Por dentro: la escala llega al más alto y el resumen dice lo hecho, el plan y lo que falta")
    func summary() {
        #expect(week([muscle(.legs, done: 32)]).reach == 32 && week([]).reach == 20)
        let chest = muscle(.chest, ahead: 8.5), core = muscle(.core, done: 9.5), legs = muscle(.legs, done: 6, rests: true)
        let series = week([chest, core, legs])
        #expect(series.summary(chest) == inRunLanguage("Llevas 0. Con tu plan, 8½. Faltan 1½.", en: "0 so far. With your plan, 8½. 1½ to go."))
        #expect(series.summary(core) == inRunLanguage("Llevas 9½. Falta ½.", en: "9½ so far. ½ to go."))
        #expect(series.summary(legs) == inRunLanguage("Llevas 6. Está en semana ligera: hacer menos es el plan.",
                                                      en: "6 so far. It’s a light week: doing less is the plan."))
        #expect(series.summary(muscle(.arms, done: 10)) == inRunLanguage("Llevas 10. Ya pasaste el mínimo.", en: "10 so far. You’re past the minimum."))
        #expect(series.summary(muscle(.arms)) == inRunLanguage("Nada esta semana. Faltan 10.", en: "Nothing this week. 10 to go."))
    }

    @Test("Antes de la entrada nada miente: lo hecho espera en contorno y lo que falta sigue en punto")
    func waitingNeverSaysMissing() {
        #expect(HoySeries.waiting(.done, filled: false) == .ahead && HoySeries.waiting(.done, filled: true) == .done)
        #expect(HoySeries.waiting(.ahead, filled: false) == .ahead && HoySeries.waiting(.missing, filled: false) == .missing)
    }

    /// Récord decía «+0 kg» a medio asomarse. Un número solo se va a cero en el momento de contar.
    @Test("Lo que cuenta desde cero espera con su cifra de verdad")
    func countUpWaitsWithTheTruth() throws {
        let file = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Packages/CenitDesign/Sources/CenitDesign/Components/Momentos.swift")
        let code = try String(contentsOf: file, encoding: .utf8)
        let start = try #require(code.range(of: "struct CenitDailyCountUp")), end = try #require(code.range(of: "struct CenitCurveEnd"))
        let body = code[start.lowerBound..<end.lowerBound]
        #expect(body.contains("var progress: Double = 1") && !body.contains(".onAppear"))
        let zero = try #require(body.range(of: "progress = 0")), seen = try #require(body.range(of: "onScrollVisibilityChange"))
        #expect(seen.lowerBound < zero.lowerBound)
    }

    @Test("La entrada se repite solo si cambia un número o la semana")
    func signature() {
        let before = week([muscle(.core, done: 3)])
        #expect(before.signature(week: "1") == week([muscle(.core, done: 3)]).signature(week: "1"))
        #expect(before.signature(week: "1") != before.signature(week: "2"))
        #expect(before.signature(week: "1") != week([muscle(.core, done: 4)]).signature(week: "1"))
    }
}

/// Los kilos detrás de cada básico de Tu fuerza.
@MainActor
@Suite("Inicio: los kilos de Tu fuerza")
struct InicioFuerzaTests {
    private func strand(_ lift: String, _ from: (Double, Int), _ to: (Double, Int), change: Double = 0.1) -> StrengthStrand {
        StrengthStrand(lift: lift, points: [], change: change,
                       tops: [from, to].map { SetPerformance(weight: $0.0, reps: $0.1) })
    }

    @Test("Dice los kilos; con los mismos kilos, las repeticiones")
    func kilosOrReps() {
        #expect(HoyStrengthCard.kilos(strand("squat", (97.5, 5), (110, 5)))
                == "\(MassText.number(97.5)) → \(MassText.string(110))")
        #expect(HoyStrengthCard.kilos(strand("squat", (100, 5), (100, 8)))
                == inRunLanguage("\(MassText.string(100)) · 5 → 8 reps", en: "\(MassText.string(100)) · 5 → 8 reps"))
        // Menos kilos y más fuerza: solo se entiende con las dos series.
        #expect(HoyStrengthCard.kilos(strand("squat", (100, 3), (95, 10)))
                == "\(MassText.string(100)) × 3 → \(MassText.string(95)) × 10")
    }

    @Test("Dominadas dice el lastre; sin lastre, las repeticiones")
    func pullUps() {
        #expect(HoyStrengthCard.kilos(strand("pull-up", (0, 8), (0, 11))) == inRunLanguage("8 → 11 reps", en: "8 → 11 reps"))
        let added = HoyStrengthCard.kilos(strand("pull-up", (2.5, 5), (5, 5))) ?? ""
        #expect(added.contains(MassText.number(2.5, sign: true)) && added.hasSuffix(MassText.string(5, sign: true)))
    }

    @Test("El porcentaje de cada básico mide lo mismo: las líneas chicas caen en una columna")
    func percentsShareTheirWidth() {
        let all = [strand("squat", (100, 5), (110, 5), change: 0.13), strand("pull-up", (0, 8), (0, 9), change: 0.03)]
        let widths = all.map { UIHostingController(rootView: HoyLiftPercent(strand: $0, all: all)).sizeThatFits(in: CGSize(width: 300, height: 100)).width }
        #expect(widths[0] > 0 && widths[0] == widths[1])
    }

    @Test("El récord posible no separa el número de su unidad")
    func recordKeepsUnits() {
        #expect(HoyReachableRecord.keepingUnits("Press banca 97.5 kg · 6 reps") == "Press banca 97.5\u{00A0}kg · 6\u{00A0}reps")
        #expect(HoyReachableRecord.withoutReps(HoyReachableRecord.keepingUnits("Press banca 97.5 kg · 6 reps")) == "Press banca 97.5\u{00A0}kg")
        #expect(HoyReachableRecord.withoutReps("Bench press 220 lb · 1 rep") == "Bench press 220 lb")
        #expect(HoyReachableRecord.keepingUnits("Bench press 220 lb · 1 rep") == "Bench press 220\u{00A0}lb · 1\u{00A0}rep")
    }

    @Test("Unidades y separadores en la ficha, el gimnasio y la importación")
    func summaryLines() {
        for unit in ["kg", "lb"] {
            let pair = TrainingSummaryText("3 series · 10 reps · 2× 34 \(unit)")
            #expect(TrainingSummaryText.lines(pair.text, perLine: 2) == "3 series · 10 reps\n2× 34 \(unit)")
            #expect(HoyReachableRecord.keepingUnits("23 \(unit) → 22,5 \(unit).") == "23 \(unit) → 22,5 \(unit).")
        }
        for (source, expected) in [
            ("«Empuje» · 12 semanas · 3 días · 10 ejercicios", "«Empuje»\n12 semanas · 3 días\n10 ejercicios"),
            ("“Push” · 12 weeks · 3 days · 10 exercises", "“Push”\n12 weeks · 3 days\n10 exercises"),
            ("55 min · Jueves", "55 min · Jueves"),
            ("left (RIR)", "left (RIR)")
        ] {
            let text = TrainingSummaryText(source).text
            #expect(TrainingSummaryText.lines(text, perLine: 2) == expected)
            #expect(!TrainingSummaryText.lines(text, perLine: 1).contains("·"))
            #expect(HoyReachableRecord.keepingUnits(text) == text)
        }
    }

    @Test("Las rayas de la gráfica son pocas y dicen porcentajes redondos", arguments: [0.04, 0.13, 0.42, 1.8])
    func lines(high: Double) {
        let lines = HoyStrengthChart.lines(low: 0, high: high)
        #expect(lines.count <= HoyStrengthChart.maxLines + 1 && lines.allSatisfy { $0 > 0 && $0 <= high + 0.0001 })
    }
}

/// Cuándo toca cada rutina en Cambiar.
@MainActor
@Suite("Inicio: Cambiar")
struct InicioCambiarTests {
    @Test("Dice cuándo toca, cuándo la hiciste, si era la de hoy o si no tiene día")
    func moments() throws {
        let context = try makeContext()
        let routines = try context.fetch(FetchDescriptor<Routine>(sortBy: [SortDescriptor(\.createdAt)]))
        let workouts = try context.fetch(FetchDescriptor<Workout>())
        func moment(_ key: String, swaps: [HoyData.Swap] = []) throws -> String? {
            let data = HoyData(now: canvasToday, routines: routines, workouts: workouts, swaps: swaps)
            return data.moment(of: try #require(routines.first { $0.key == key }), changing: data.days[data.todayIndex])
        }
        let week = WeekPlan.week(containing: canvasToday)
        func name(_ index: Int) -> String { week[index].formatted(.dateTime.weekday(.wide)) }
        #expect(try moment(Seed.pullKey) == inRunLanguage("Toca el \(name(5))", en: "On \(name(5))"))
        #expect(try moment(Seed.legsKey) == inRunLanguage("La hiciste el \(name(0))", en: "Done on \(name(0))"))
        #expect(try moment(Seed.quickKey) == inRunLanguage("Cuando quieras", en: "Anytime"))
        // Hoy tocaba empuje y la cambiaste por pierna.
        let swap = HoyData.Swap(weekStart: week[0], from: 4, to: 4, routineKey: Seed.legsKey)
        #expect(try moment(Seed.pushKey, swaps: [swap]) == inRunLanguage("Era la de hoy", en: "Was today’s"))
    }
}
