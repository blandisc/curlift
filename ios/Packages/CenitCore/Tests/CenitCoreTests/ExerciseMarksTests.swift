import Foundation
import Testing
@testable import CenitCore

/// Las sesiones del press inclinado como las siembra la app: cinco jueves más ligeros y hoy 34 × 10, 10.
private func incline() -> [ExerciseSessionLog] {
    let day: TimeInterval = 86_400
    let today = Date(timeIntervalSince1970: 1_792_670_460)
    func session(_ weeksAgo: Int, _ weight: Double, _ reps: [Int], pending: Int = 0) -> ExerciseSessionLog {
        ExerciseSessionLog(date: today.addingTimeInterval(-Double(weeksAgo) * 7 * day),
                           sets: reps.map { EffortSet(weight: weight, reps: $0) }, pending: pending)
    }
    return [session(5, 28, [10, 10, 10]), session(4, 28, [10, 10, 10]), session(3, 30, [10, 10, 10]),
            session(2, 30, [10, 10, 10]), session(1, 32, [10, 10, 10]), session(0, 34, [10, 10], pending: 1)]
}

@Suite("Tus marcas")
struct ExerciseMarksTests {
    @Test("El máximo estimado nunca queda debajo de lo que acabas de levantar")
    func oneRepMaxIsAtLeastWhatYouLifted() throws {
        let day = Date(timeIntervalSince1970: 1_790_000_000)
        // Dominadas con lastre: de +1 a +5 kg el promedio daba 4 kg.
        let sessions = [(1.0, 0.0), (1.0, 7.0), (5.0, 14.0)].map { weight, days in
            ExerciseSessionLog(date: day.addingTimeInterval(days * 86_400), sets: [EffortSet(weight: weight, reps: 6)])
        }
        let band = try #require(ExerciseProgress.marks(sessions).oneRepMax)
        #expect(band.central >= 5)
        #expect(band.low >= 5 && band.low <= band.central && band.central <= band.high)
    }

    @Test("El e1RM se suaviza entre sesiones: 42 kg con hoy 34 × 10")
    func smoothedOneRepMax() throws {
        let marks = ExerciseProgress.marks(incline())
        let band = try #require(marks.oneRepMax)
        #expect(band.central.rounded() == 42)
        #expect(band.low <= band.central && band.central <= band.high)
        // Sin suavizar, la sesión de hoy sola daría más: una sesión muy buena no lo dispara.
        let today = try #require(incline().last?.oneRepMax())
        #expect(today.central > band.central)
    }

    @Test("Peso máximo de hoy, más repeticiones y mejor volumen")
    func records() throws {
        var sessions = incline()
        sessions[1].sets = [EffortSet(weight: 28, reps: 14), EffortSet(weight: 28, reps: 12)]
        let marks = ExerciseProgress.marks(sessions)
        #expect(marks.heaviest?.value == SetPerformance(weight: 34, reps: 10))
        #expect(marks.heaviest?.date == sessions.last?.date)
        #expect(marks.heaviestIsLatest)
        #expect(marks.lastSessionSetRecord)
        #expect(marks.heaviestBeforeLast == SetPerformance(weight: 32, reps: 10))
        // Una sola sesión no es récord: no había nada que superar.
        #expect(!ExerciseProgress.marks([sessions[0]]).lastSessionSetRecord)
        #expect(marks.mostReps?.value == SetPerformance(weight: 28, reps: 14))
        #expect(marks.mostReps?.date == sessions[1].date)
        // 32 × 30 = 960 gana a 34 × 20 = 680 (hoy va a medias).
        #expect(marks.bestVolume?.value == 960)
        #expect(marks.bestVolume?.date == sessions[4].date)
        #expect(marks.sessions == 6)
    }

    @Test("El récord es de antes si hoy no se superó")
    func olderRecord() {
        var sessions = incline()
        sessions[5].sets = [EffortSet(weight: 30, reps: 10)]
        let marks = ExerciseProgress.marks(sessions)
        #expect(marks.heaviest?.value == SetPerformance(weight: 32, reps: 10))
        #expect(!marks.heaviestIsLatest)
        #expect(!marks.lastSessionSetRecord)
    }

    @Test("Sin historial no hay marcas")
    func empty() {
        let marks = ExerciseProgress.marks([])
        #expect(marks.isEmpty)
        #expect(marks.oneRepMax == nil)
        #expect(marks.heaviest == nil)
        // Una plancha (sin reps) no cuenta.
        let plank = ExerciseProgress.marks([ExerciseSessionLog(date: .now, sets: [EffortSet(weight: 0, reps: 0)])])
        #expect(plank.oneRepMax == nil)
        #expect(plank.heaviest == nil)
    }

    @Test("Evolución: la mejor serie de cada sesión y cuánto subió")
    func evolution() throws {
        let sessions = incline()
        let all = ExerciseProgress.evolution(sessions, since: nil)
        #expect(all.points.map(\.value) == [28, 28, 30, 30, 32, 34])
        #expect(all.change == 6)
        let range = try #require(all.oneRepMaxRange)
        #expect(abs(range.lowerBound - 36.5) < 0.2 && range.upperBound.rounded() == 44)
        let recent = ExerciseProgress.evolution(sessions, since: sessions[3].date)
        #expect(recent.points.map(\.value) == [30, 32, 34])
        #expect(recent.change == 4)
        #expect(ExerciseProgress.evolution(sessions, since: nil, limit: 2).points.count == 2)
    }

    @Test("La ayuda de la máquina no resta kilos y lo ya contado manda")
    func volumenSinNegativos() {
        let sets = [EffortSet(weight: -20, reps: 8, rpe: nil), EffortSet(weight: 10, reps: 5, rpe: nil)]
        #expect(ExerciseSessionLog(date: .distantPast, sets: sets).volume == 50)
        #expect(ExerciseSessionLog(date: .distantPast, sets: sets, loaded: 80).volume == 80)
        let done = SetPerformance(weight: 20, reps: 10)
        #expect(SetLog.volume(done, drops: [], kind: .unilateral, side: .left, exerciseID: "x") == 100)
        #expect(SetLog.volume(done, drops: [SetPerformance(weight: 10, reps: 5)], kind: .drop, side: .both, exerciseID: "x") == 250)
    }
}
