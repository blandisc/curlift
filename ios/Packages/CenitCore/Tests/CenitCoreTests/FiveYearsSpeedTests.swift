import Foundation
import Testing
@testable import CenitCore

/// Las cuentas de Cómo vas con cinco años de historial (unas 1 200 sesiones y 24 000 series). La lectura de los datos y el
/// dibujo se miden en la app (`RendimientoTests`); aquí, que las cuentas quepan y crezcan parejo con el historial.
@Suite("Cinco años de historial: las cuentas de Entrenar", .serialized)
struct FiveYearsSpeedTests {
    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        calendar.timeZone = TimeZone(identifier: "America/Mexico_City")!
        return calendar
    }()
    private static let today = calendar.date(from: DateComponents(year: 2026, month: 10, day: 22, hour: 19))!
    private static let lifts = ["bench", "squat", "deadlift", "press"]

    /// Cuatro sesiones por semana de cinco ejercicios, con pesos que suben y bajan un poco.
    private static func history(years: Int) -> [LoggedWorkout<Int, String>] {
        let count = years * 240
        return (0..<count).map { index in
            let sets = (0..<5).flatMap { slot -> [LoggedSet] in
                let id = slot == 0 ? lifts[index % lifts.count] : "accessory-\((index % 4) * 4 + slot)"
                let weight = 40 + Double(index) * 0.03 + Double(index % 7)
                return (0..<4).map { LoggedSet(exerciseID: id, kind: .normal, performance: SetPerformance(weight: weight, reps: 6 + ($0 + index) % 5), rpe: 8) }
            }
            return LoggedWorkout(id: index, startedAt: today.addingTimeInterval(Double(index - count) * 1.52 * 86_400), duration: 3_300,
                                 kind: "empuje", sets: sets)
        }
    }

    /// Tiempo de procesador de este hilo: una Mac ocupada no lo alarga como al reloj de pared.
    private static func cpu(_ body: () -> Void) -> Double {
        let start = clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)
        body()
        return Double(clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID) - start) / 1e6
    }

    /// Lo que Cómo vas pide al núcleo en el periodo más largo, «Todo».
    private static func open(_ workouts: [LoggedWorkout<Int, String>]) -> [(name: String, ms: Double)] {
        let start = ProgressPeriod.all.start(endingAt: today, firstDate: workouts.first?.startedAt, calendar: calendar)
        let step = ProgressPeriod.all.sampleStep
        return [
            ("récords", cpu { _ = RecordTimeline(workouts: workouts).recent(since: start, limit: 3) }),
            ("fuerza", cpu { _ = StrengthTrend(workouts: workouts, lifts: lifts, start: start, end: today, step: step, calendar: calendar) }),
            ("cada básico", cpu {
                for lift in lifts { _ = StrengthTrend(workouts: workouts, lifts: [lift], start: start, end: today, step: step, calendar: calendar) }
            }),
            ("cambios", cpu { _ = StrengthTrend.liftChanges(workouts: workouts, lifts: lifts, start: start, end: today) }),
            ("series por semana", cpu {
                for weeks in [12, 24] { _ = WeeklySetTotals(workouts: workouts, weeks: weeks, today: today, calendar: calendar) }
            }),
        ]
    }

    @Test("Con cinco años, todas las cuentas juntas caben en el tope de abrir Entrenar")
    func fitsTheBudget() {
        let rows = Self.open(Self.history(years: 5))
        let total = rows.reduce(0) { $0 + $1.ms }
        let detail = rows.map { "\($0.name) \(Int($0.ms)) ms" }.joined(separator: ", ")
        print("NUCLEO · 5 años · \(Int(total)) ms · \(detail)")
        #expect(total < 1_500, "\(detail)")
    }

    @Test("Con el doble de historial tarda más o menos el doble, no cuatro veces")
    func growsEvenly() {
        let half = Self.history(years: 5), full = Self.history(years: 10)
        _ = Self.open(half)
        func best(_ workouts: [LoggedWorkout<Int, String>]) -> Double {
            (0..<3).map { _ in Self.open(workouts).reduce(0) { $0 + $1.ms } }.min() ?? 0
        }
        let ratio = best(full) / best(half)
        print("NUCLEO · al doble de historial: \(ratio) veces")
        #expect(ratio < 2.5, "\(ratio) veces")
    }

    @Test("Guardar solo las series que nadie supera da los mismos récords que revisar toda la historia")
    func sameRecordsAsTheLongWay() {
        var book = RecordBook(), history: [SetPerformance] = [], seed: UInt64 = 24
        func next(_ limit: UInt64) -> Int {
            seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Int((seed >> 33) % limit)
        }
        for _ in 0..<2_000 {
            let set = SetPerformance(weight: Double(next(60)) * 2.5 - 20, reps: next(15) + 1)
            let long = RecordBook.holder(.mostRepsAtWeight, in: history, for: set).flatMap { $0.reps < set.reps ? $0 : nil }
            let short = book.register(set, exerciseID: "bench").first { $0.kind == .mostRepsAtWeight }?.previous
            #expect(short == long, "\(set)")
            history.append(set)
        }
        #expect(RecordBook(history: ["bench": history]).records(for: SetPerformance(weight: 40, reps: 30), exerciseID: "bench")
            == book.records(for: SetPerformance(weight: 40, reps: 30), exerciseID: "bench"))
    }
}
