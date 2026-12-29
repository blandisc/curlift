import Foundation
@testable import CenitCore

/// La sesión "Empuje B" del diseño (SesionV10): 21 pasos, 19 series de trabajo, una superserie y un drop al final.
enum Fixture {
    static let start = Date(timeIntervalSince1970: 1_800_000_000)

    static func at(_ minutes: Double) -> Date { start.addingTimeInterval(minutes * 60) }

    static let empujeB: [SessionExercise] = [
        SessionExercise(exerciseID: "bench", name: "Press banca",
                        sets: [.warmup(60, reps: 10), .warmup(80, reps: 5)] + Array(repeating: .work(100, reps: 6), count: 4)),
        SessionExercise(exerciseID: "incline-db", name: "Press inclinado",
                        sets: Array(repeating: .work(34, reps: 10), count: 3)),
        SessionExercise(exerciseID: "lateral", name: "Elevaciones laterales",
                        sets: Array(repeating: .work(12, reps: 15), count: 3), supersetGroup: 1),
        SessionExercise(exerciseID: "face-pull", name: "Face pull",
                        sets: Array(repeating: .work(20, reps: 15), count: 3), supersetGroup: 1),
        SessionExercise(exerciseID: "dips", name: "Fondos",
                        sets: Array(repeating: .work(10, reps: 8), count: 3)),
        SessionExercise(exerciseID: "triceps", name: "Tríceps en polea",
                        sets: [.work(25, reps: 12), .work(25, reps: 12), .drop(25, reps: 12, then: [15])]),
    ]

    static let history = RecordBook(history: [
        "bench": [SetPerformance(weight: 97.5, reps: 6), SetPerformance(weight: 97.5, reps: 5)],
        "incline-db": [SetPerformance(weight: 32, reps: 10)],
    ])

    static func session() -> WorkoutSession {
        WorkoutSession(routineID: "push-b", routineName: "Empuje B", exercises: empujeB, history: history, startedAt: start)
    }

    /// Marca `count` pasos con lo planeado. Los drops se completan con sus tramos.
    static func complete(_ session: inout WorkoutSession, count: Int, from minute: Double = 1) {
        var minute = minute
        for _ in 0..<count {
            guard let ref = session.current, let spec = session.spec(ref) else { return }
            session.logCurrent(.target(spec), at: at(minute))
            for weight in spec.dropWeights {
                session.logCurrent(SetEntry(weight: weight, reps: 8), at: at(minute))
            }
            minute += 2
        }
    }
}
