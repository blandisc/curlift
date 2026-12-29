import Foundation
import Testing
@testable import CenitCore

private func close(_ a: Double, _ b: Double, _ tolerance: Double = 0.05) -> Bool { abs(a - b) <= tolerance }

@Suite("e1RM")
struct OneRepMaxTests {
    @Test("Compatibilidad: estimatedOneRepMax sigue siendo Epley")
    func compat() {
        #expect(estimatedOneRepMax(weight: 100, reps: 6) == 120)
        #expect(estimatedOneRepMax(weight: 140, reps: 1) == 140)
        #expect(estimatedOneRepMax(weight: 100, reps: 0) == 0)
        #expect(estimatedOneRepMax(weight: -5, reps: 5) == 0)
    }

    @Test("Las siete fórmulas a 100 × 5")
    func formulas() {
        #expect(close(OneRepMax.value(.epley, weight: 100, reps: 5), 116.67))
        #expect(close(OneRepMax.value(.brzycki, weight: 100, reps: 5), 112.5))
        #expect(close(OneRepMax.value(.lombardi, weight: 100, reps: 5), 117.46))
        #expect(close(OneRepMax.value(.mayhew, weight: 100, reps: 5), 119.0, 0.1))
        #expect(close(OneRepMax.value(.oConner, weight: 100, reps: 5), 112.5))
        #expect(close(OneRepMax.value(.wathen, weight: 100, reps: 5), 116.6, 0.1))
        #expect(close(OneRepMax.value(.rts, weight: 100, reps: 5, rpe: 10), 115.87))
        #expect(OneRepMax.value(.brzycki, weight: 100, reps: 40) == 0)
        for formula in OneRepMaxFormula.allCases where formula != .rts {
            #expect(OneRepMax.value(formula, weight: 140, reps: 1) == 140)
        }
    }

    @Test("Tabla RTS: reps en reserva y medios puntos")
    func rtsTable() {
        #expect(OneRepMax.rtsPercentage(reps: 1, rpe: 10) == 100)
        #expect(OneRepMax.rtsPercentage(reps: 5, rpe: 10) == 86.3)
        #expect(OneRepMax.rtsPercentage(reps: 3, rpe: 8) == 86.3)
        #expect(close(OneRepMax.rtsPercentage(reps: 1, rpe: 9.5), 97.75, 0.001))
        #expect(OneRepMax.rtsPercentage(reps: 12, rpe: 4) == OneRepMax.rtsPercentage(reps: 12, rpe: 6))
    }

    @Test("Banda con mínimo, central y máximo; Training Max al 90 %")
    func band() throws {
        let band = try #require(OneRepMax.estimate(weight: 100, reps: 5))
        #expect(band.low <= band.central && band.central <= band.high)
        #expect(band.low <= 112.5 && band.high >= 117.46)
        #expect(close(band.trainingMax, band.central * 0.9, 1e-9))
        let single = try #require(OneRepMax.estimate(weight: 140, reps: 1))
        #expect(single.central == 140)
        #expect(OneRepMax.estimate(weight: 0, reps: 5) == nil)
        #expect(OneRepMax.estimate(weight: 100, reps: 5, method: .single(.epley))?.central == OneRepMax.value(.epley, weight: 100, reps: 5))
    }

    @Test("La banda es más estrecha con pocas reps a RPE alto que con muchas reps")
    func bandWidth() throws {
        let heavy = try #require(OneRepMax.estimate(weight: 140, reps: 3, rpe: 9))
        let light = try #require(OneRepMax.estimate(weight: 80, reps: 12))
        #expect(heavy.width / heavy.central < light.width / light.central)
    }

    @Test("Brzycki pierde peso a partir de 8 reps")
    func brzyckiFades() throws {
        let band = try #require(OneRepMax.estimate(weight: 60, reps: 12))
        let expected = (OneRepMax.value(.epley, weight: 60, reps: 12) + OneRepMax.value(.lombardi, weight: 60, reps: 12)) / 2
        #expect(close(band.central, expected, 1e-9))
    }

    @Test("Peso de una serie al combinar: completo hasta 8 reps, luego baja")
    func confidence() {
        #expect(OneRepMax.confidence(reps: 8) == 1)
        #expect(close(OneRepMax.confidence(reps: 10), 0.8, 1e-9))
        #expect(OneRepMax.confidence(reps: 30) == 0.2)
    }

    @Test("Una serie ligera con reserva no baja el e1RM de la sesión")
    func sessionEstimate() throws {
        let top = try #require(OneRepMax.estimate(weight: 100, reps: 5))
        let combined = try #require(OneRepMax.estimate(sets: [EffortSet(weight: 100, reps: 5), EffortSet(weight: 60, reps: 5)]))
        #expect(close(combined.central, top.central, 1e-9))
        #expect(OneRepMax.estimate(sets: []) == nil)
    }
}

@Suite("Récords")
struct RecordTests {
    let book = RecordBook(history: ["bench": [SetPerformance(weight: 97.5, reps: 6), SetPerformance(weight: 97.5, reps: 5)]])

    @Test("Más peso: rompe peso, e1RM y volumen, y guarda el antes 97.5 × 6")
    func heavier() {
        let breaks = book.records(for: SetPerformance(weight: 100, reps: 6), exerciseID: "bench")
        #expect(breaks.map(\.kind) == [.heaviestWeight, .bestOneRepMax, .bestSetVolume])
        #expect(breaks.first?.previous == SetPerformance(weight: 97.5, reps: 6))
        #expect(breaks.first?.previousValue == 97.5)
    }

    @Test("Más reps al mismo peso")
    func moreReps() {
        let breaks = book.records(for: SetPerformance(weight: 97.5, reps: 7), exerciseID: "bench")
        #expect(breaks.map(\.kind) == [.bestOneRepMax, .mostRepsAtWeight, .bestSetVolume])
        #expect(breaks.first { $0.kind == .mostRepsAtWeight }?.previous == SetPerformance(weight: 97.5, reps: 6))
    }

    @Test("Un empate no es récord")
    func tie() {
        #expect(book.records(for: SetPerformance(weight: 97.5, reps: 6), exerciseID: "bench").isEmpty)
    }

    @Test("Sin historial no hay nada que superar")
    func noHistory() {
        #expect(book.records(for: SetPerformance(weight: 200, reps: 1), exerciseID: "squat").isEmpty)
    }

    @Test("Con ayuda, menos ayuda es récord de peso; con tu peso cuentan las reps; sin peso no hay 1RM ni volumen")
    func signedWeight() {
        let assisted = RecordBook(history: ["assisted-dip": [SetPerformance(weight: -25, reps: 8)]])
        let less = assisted.records(for: SetPerformance(weight: -15, reps: 8), exerciseID: "assisted-dip").map(\.kind)
        #expect(less.contains(.heaviestWeight))
        #expect(!less.contains(.bestOneRepMax) && !less.contains(.bestSetVolume))
        #expect(assisted.records(for: SetPerformance(weight: -35, reps: 8), exerciseID: "assisted-dip").isEmpty)
        let own = assisted.records(for: SetPerformance(weight: 0, reps: 8), exerciseID: "assisted-dip").map(\.kind)
        #expect(own.contains(.heaviestWeight))
        let pullUps = RecordBook(history: ["pull-up": [SetPerformance(weight: 0, reps: 10)]])
        #expect(pullUps.records(for: SetPerformance(weight: 0, reps: 12), exerciseID: "pull-up").map(\.kind) == [.mostRepsAtWeight])
        #expect(pullUps.records(for: SetPerformance(weight: 0, reps: 10), exerciseID: "pull-up").isEmpty)
    }

    @Test("En vivo: la segunda serie igual de hoy ya no es récord")
    func live() {
        var live = book
        let first = live.register(SetPerformance(weight: 100, reps: 6), exerciseID: "bench")
        let second = live.register(SetPerformance(weight: 100, reps: 6), exerciseID: "bench")
        #expect(!first.isEmpty)
        #expect(second.isEmpty)
        #expect(live.best(.heaviestWeight, exerciseID: "bench")?.performance == SetPerformance(weight: 100, reps: 6))
    }

    @Test("Récords en la sesión: banca e inclinado, una sola vez cada uno, nunca en calentamiento")
    func inSession() {
        var session = Fixture.session()
        Fixture.complete(&session, count: 9)
        let records = session.records
        #expect(Set(records.map(\.ref)) == [SetRef(slot: "bench", index: 2), SetRef(slot: "incline-db", index: 0)])
        let outcome = session.logCurrent(.target(.work(12, reps: 15)), at: Fixture.at(30))
        #expect(outcome?.records.isEmpty == true)
    }

    @Test("Corregir una serie recalcula los récords")
    func editRecomputes() {
        var session = Fixture.session()
        Fixture.complete(&session, count: 3)
        #expect(session.records.count == 3)
        session.editLog(SetRef(slot: "bench", index: 2), performance: SetPerformance(weight: 97.5, reps: 6))
        #expect(session.records.isEmpty)
    }
}
