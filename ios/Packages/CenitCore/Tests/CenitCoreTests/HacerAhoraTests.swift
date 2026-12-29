import Foundation
import Testing
@testable import CenitCore

/// Empezar otro ejercicio sin acabar el de ahora; lo que falta vuelve después.
@Suite struct HacerAhoraTests {
    @Test func jumpThenComeBack() {
        var s = Fixture.session()
        Fixture.complete(&s, count: 3) // dos calentamientos y una serie de banca
        let bench = s.exercises[0].id, dips = s.exercises[4].id
        #expect(s.current?.slot == bench)
        s.jump(to: dips)
        #expect(s.current == SetRef(slot: dips, index: 0))
        Fixture.complete(&s, count: 3, from: 10)
        // Al acabar fondos, sigue lo que va después en la rutina y la banca a medias vuelve al final.
        #expect(s.exercises[4].sets.indices.allSatisfy { s.status(of: SetRef(slot: dips, index: $0)) == .done })
        var seen: Set<String> = []
        while let ref = s.current { seen.insert(ref.slot); Fixture.complete(&s, count: 1, from: 30) }
        #expect(seen.contains(bench))
    }

    /// Acabas A, B está ocupado, haces C; al acabar C la app te regresa a B antes que a lo demás.
    @Test func finishACaughtBThenCReturnsToB() {
        var s = Fixture.session()
        let a = s.exercises[0].id, b = s.exercises[1].id, c = s.exercises[4].id
        Fixture.complete(&s, count: 6) // toda la banca (A)
        #expect(s.current?.slot == b)
        s.jump(to: c)
        #expect(s.waiting == [b])
        #expect(s.current == SetRef(slot: c, index: 0))
        Fixture.complete(&s, count: 2, from: 20)
        // En la última de C, «lo que sigue» ya dice B (no el siguiente de la rutina).
        if case .rest(_, let then) = s.nextStep, case .exercise(let ref, _, _) = then { #expect(ref.slot == b) } else { Issue.record("sin descanso a B") }
        Fixture.complete(&s, count: 1, from: 30) // C completo
        #expect(s.current == SetRef(slot: b, index: 0))
        Fixture.complete(&s, count: 3, from: 40)
        #expect(s.waiting.isEmpty)
        #expect(s.current?.slot == s.exercises[2].id) // luego sigue la rutina en su orden
        _ = a
    }

    /// «Hacer otro ahora» a mitad de un ejercicio: las series hechas se guardan y lo que falta queda esperando.
    @Test func midExerciseKeepsDoneAndWaits() {
        var s = Fixture.session()
        let a = s.exercises[0].id, c = s.exercises[4].id
        Fixture.complete(&s, count: 3)
        s.jump(to: c)
        #expect(s.logs.count == 3)
        #expect(s.waiting == [a])
        Fixture.complete(&s, count: 3, from: 20)
        #expect(s.current?.slot == a)
    }

    @Test func jumpToFinishedDoesNothing() {
        var s = Fixture.session()
        let before = s.current
        s.jump(to: "no-existe")
        #expect(s.current == before)
    }

    /// Una superserie adelantada se hace completa antes de volver a lo de antes, se toque A o se toque B.
    @Test(arguments: ["a", "b"]) func laSuperserieAdelantadaSeAcaba(_ tapped: String) {
        func exercise(_ id: String, _ group: Int?) -> SessionExercise {
            SessionExercise(id: id, exerciseID: id, name: id, sets: Array(repeating: SetSpec(kind: .normal, weight: 10, reps: 5), count: 3),
                            supersetGroup: group)
        }
        var s = WorkoutSession(routineID: nil, routineName: "", exercises: [exercise("x", nil), exercise("a", 1), exercise("b", 1), exercise("z", nil)],
                               startedAt: .now)
        s.jump(to: tapped)
        var seen: [String] = []
        for _ in 0..<6 {
            seen.append(s.current?.slot ?? "nada")
            _ = s.logCurrent(SetEntry(weight: 10, reps: 5), at: .now)
        }
        #expect(seen.filter { $0 == "a" }.count == 3)
        #expect(seen.filter { $0 == "b" }.count == 3)
        #expect(s.current?.slot == "x")
    }
}
