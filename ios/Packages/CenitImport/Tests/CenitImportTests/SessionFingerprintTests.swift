import Testing
import Foundation
@testable import CenitImport

@Suite("Huella de una sesión importada")
struct SessionFingerprintTests {
    private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)

    private func workout(_ offset: TimeInterval = 0, reps: [Int] = [5, 5, 5], weight: Double = 100) -> ImportedWorkout {
        ImportedWorkout(name: "Pierna", startedAt: start.addingTimeInterval(offset),
                        exercises: [.init(name: "Squat (Barbell)", sets: reps.map { ImportedSet(reps: $0, weight: weight) })])
    }

    @Test("La misma sesión con segundos de diferencia y otros nombres es la misma")
    func sameSessionToleratesSeconds() {
        var renamed = workout(42)
        renamed.exercises[0].name = "Sentadilla"
        renamed.exercises[0].sets.reverse()
        #expect(SessionFingerprint(workout()).matches(SessionFingerprint(renamed)))
        // De libras a kilos y de vuelta: 225 lb = 102.0582 kg contra 102.06.
        #expect(SessionFingerprint(workout(weight: 102.0582)).matches(SessionFingerprint(workout(weight: 102.06))))
    }

    @Test("Otra hora, otras reps u otro peso no es la misma")
    func differentSessionsDoNotMatch() {
        let base = SessionFingerprint(workout())
        #expect(!base.matches(SessionFingerprint(workout(60))))
        #expect(!base.matches(SessionFingerprint(workout(reps: [5, 5, 4]))))
        #expect(!base.matches(SessionFingerprint(workout(reps: [5, 5]))))
        #expect(!base.matches(SessionFingerprint(workout(weight: 102.5))))
    }

    @Test("El índice busca en el minuto de al lado y separa nuevas de repetidas")
    func indexSplitsNewAndExisting() {
        // 30 s antes del cambio de minuto contra 20 s después: minutos distintos, la misma sesión.
        let edge = start.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 60)
        let first = workout(-edge + 30)
        let second = workout(-edge + 80)
        let index = SessionFingerprintIndex([SessionFingerprint(first)])
        #expect(index.contains(SessionFingerprint(second)))
        let split = index.split([second, workout(3600), workout(7200)])
        #expect(split.new == 2)
        #expect(split.existing == 1)
    }
}
