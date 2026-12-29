import Testing
import Foundation
@testable import CenitMotion

/// El reloj propone reps solo donde ya acertó, y la persona decide.
struct RepProposalTests {
    private func trust(_ misses: [Bool], key: String = "barbell-curl") -> RepTrust {
        var trust = RepTrust()
        for miss in misses { trust.record(exerciseKey: key, corrected: miss) }
        return trust
    }

    private func make(_ counted: Int?, _ trust: RepTrust, key: String = "barbell-curl") -> RepProposal {
        RepProposal.make(counted: counted, planned: 10, exerciseKey: key, trust: trust)
    }

    @Test func callaHastaAcertarCincoVeces() {
        #expect(make(9, trust([])) == .silent)
        #expect(make(9, trust([false, false, false, false])) == .silent)
        #expect(make(9, trust(Array(repeating: false, count: 5))) == .differs(9))
        #expect(make(10, trust(Array(repeating: false, count: 5))) == .matches)
    }

    @Test func seCallaSiFallaYPuedeVolver() {
        #expect(make(9, trust([false, false, false, true, true])) == .silent)
        #expect(make(9, trust([true, true] + Array(repeating: false, count: 10))) == .differs(9))
    }

    /// Se prende con 5 comparadas y a lo más 1 falla de las últimas 10; se apaga a la cuarta falla de 10.
    @Test func laReglaDeEntradaYSalida() {
        let key = "barbell-curl"
        func on(_ misses: [Bool]) -> Bool {
            let trust = trust(misses)
            // Una sola regla: lo que enseña y el nivel no se contradicen.
            #expect(trust.proposes(for: key) == (misses.count >= 5 && trust.level(for: key) != .off))
            return trust.proposes(for: key)
        }
        let good = Array(repeating: false, count: 5)
        #expect(!on(Array(good.dropLast())))
        #expect(on([true] + good.dropLast()), "Una falla se perdona")
        #expect(!on([true, true] + good.dropLast(2)), "Dos no")
        #expect(!on([true, true] + Array(repeating: false, count: 7)))
        #expect(on([true, true] + Array(repeating: false, count: 9)), "Vuelve cuando en las últimas 10 queda una")
        #expect(on(good + [true, true, true]), "Ya prendido, aguanta tres")
        #expect(!on(good + [true, true, true, true]))
        #expect(on(good + [true, true, true] + Array(repeating: false, count: 7) + [true]), "Las viejas ya no cuentan")
        #expect(!on(good + Array(repeating: true, count: 4) + Array(repeating: false, count: 6)), "Apagado pide lo mismo que al empezar")
        #expect(on(good + Array(repeating: true, count: 4) + Array(repeating: false, count: 9)))
        #expect(!trust(good).proposes(for: "db-curl"), "Cada ejercicio por su lado")
    }

    @Test func siEstaPrendidoSeGuardaYLoDeAntesSeRepasa() throws {
        let key = "barbell-curl", good = Array(repeating: false, count: 5)
        // Prendido con tres fallas recientes: el historial solo no lo diría.
        let trusted = trust(good + [true, true, true])
        let back = try WatchJSON.decoder().decode(RepTrust.self, from: WatchJSON.encoder().encode(trusted))
        #expect(back == trusted && back.proposes(for: key))
        // Lo guardado antes trae lo último primero y no dice si está prendido.
        let old = Data(#"{"history":{"barbell-curl":[true,true,true,false,false,false,false,false],"db-curl":[false,true,false,true,false]}}"#.utf8)
        let read = try WatchJSON.decoder().decode(RepTrust.self, from: old)
        #expect(read.proposes(for: key) && !read.proposes(for: "db-curl"))
        #expect(read.history[key] == [true, true, true, false, false, false, false, false])
    }

    @Test func soloDondeSePuedeContarYConNumerosCreibles() {
        let good = Array(repeating: false, count: 6)
        #expect(make(9, trust(good, key: "leg-press"), key: "leg-press") == .silent)
        #expect(make(nil, trust(good)) == .silent)
        #expect(make(1, trust(good)) == .silent)
        #expect(make(40, trust(good)) == .silent)
    }

    /// Los cinco grupos nuevos empiezan callados, como los de antes, y lo que quedó fuera no propone nunca.
    @Test func losNuevosTambienEmpiezanCallados() {
        let good = Array(repeating: false, count: 5)
        for key in ["squat", "bench-press", "deadlift", "db-shoulder-press", "triceps-pushdown"] {
            #expect(make(9, trust(Array(good.dropLast()), key: key), key: key) == .silent)
            #expect(make(9, trust(good, key: key), key: key) == .differs(9))
        }
        for key in ["smith-squat", "hack-squat", "leg-press", "overhead-press", "smith-bench-press", "machine-chest-press",
                    "machine-shoulder-press", "single-arm-pushdown", "single-arm-db-press", "alternating-db-bench-press",
                    "band-lat-pulldown"] {
            #expect(make(9, trust(good, key: key), key: key) == .silent, "\(key) no se cuenta")
        }
    }

    @Test func laConfianzaEsDeUnSoloContador() throws {
        let suite = "confianza-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let good = trust(Array(repeating: false, count: 6))
        good.store(defaults, counter: 1)
        #expect(RepTrust.load(defaults, counter: 1) == good)
        #expect(RepTrust.load(defaults, counter: 2) == RepTrust(), "Un contador nuevo vuelve a comparar callado")
        #expect(RepTrust.storageKey(counter: 1) == "cenit.reloj.confianza", "Actualizar sin cambiar el contador no borra lo aprendido")
    }

    @Test func unaSerieViejaNoCuenta() {
        let now = Date(timeIntervalSinceReferenceDate: 1_000)
        #expect(RepProposal.isFresh(end: now.addingTimeInterval(-10), now: now))
        #expect(!RepProposal.isFresh(end: now.addingTimeInterval(-60), now: now))
    }

    @Test func unIPhoneDeAntesDejaElConteoEncendido() throws {
        let old = Data(#"{"marksAlone":false,"recordsMotion":true}"#.utf8)
        #expect(try JSONDecoder().decode(WatchOptions.self, from: old).countsReps)
    }

    @Test func losDePiernaYAbdomenNoSeCuentan() {
        for key in ["hip-adduction", "hip-abduction", "tibialis-raise", "sit-up", "dead-bug", "step-up", "nordic-curl"] {
            #expect(WristMobility.guess(exerciseKey: key) == .fixed, "\(key)")
        }
    }
}
