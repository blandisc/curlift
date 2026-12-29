import Foundation
import Testing
@testable import CenitCore

/// Libras: lo guardado sigue en kilos, el redondeo se hace en libras y nada se desvía en la ida y vuelta.
@Suite("Libras")
struct PoundsTests {
    private let lb = WeightUnit.pounds

    @Test("135 lb → kilos → 135 lb, sin deriva")
    func roundTrip() {
        let stored = lb.kilograms(135)
        #expect(abs(stored - 61.23496995) < 1e-9)
        #expect(abs(lb.value(stored) - 135) < 1e-9)
        // Limpiar en libras no lo mueve; limpiar en kilos (centésimas) sí lo movería a 134.99.
        #expect(lb.clean(stored) == stored)
        #expect(abs(lb.value(WeightUnit.kilograms.clean(stored)) - 135) > 0.005)
        for pounds in stride(from: 2.5, through: 600, by: 2.5) {
            let back = lb.value(lb.clean(lb.kilograms(pounds)))
            #expect(abs(back - pounds) < 1e-9, "\(pounds) lb")
        }
    }

    @Test("En kilos, clean es lo de siempre")
    func kilogramsClean() {
        #expect(WeightUnit.kilograms.clean(34.000000001) == 34)
        #expect(WeightUnit.kilograms.kilograms(97.5) == 97.5)
    }

    @Test("Barra de 45 lb: redondea a discos de libras y regresa kilos exactos")
    func poundBarbell() {
        let bar = LoadEquipment.standardPoundBarbell
        // 61 kg son 134.48 lb: lo más cercano que se arma es 135.
        let rounded = bar.rounded(61)
        #expect(rounded == lb.kilograms(135))
        #expect(abs(lb.value(rounded) - 135) < 1e-9)
        // El paso más chico es un par de 2.5: 5 lb.
        let next = bar.next(above: rounded)
        #expect(next.map { lb.value($0) }.map { abs($0 - 140) < 1e-9 } == true)
        #expect(bar.next(below: 0) == nil)
        #expect(bar.barWeight.map { abs(lb.value($0) - 45) < 1e-9 } == true)
        // Volver a redondear lo ya redondeado no lo cambia.
        #expect(bar.rounded(rounded) == rounded)
        #expect(bar.achievableWeights?.prefix(3).map { (lb.value($0) * 100).rounded() / 100 } == [0, 5, 10])
    }

    @Test("Mancuernas de 5 en 5 lb")
    func poundDumbbells() {
        let db = LoadEquipment.standardPoundDumbbells
        #expect(abs(lb.value(db.rounded(lb.kilograms(52))) - 50) < 1e-9)
        #expect(abs(lb.value(db.rounded(lb.kilograms(52), .up)) - 55) < 1e-9)
        #expect(db.next(above: lb.kilograms(120)) == nil)
    }

    @Test("Discos por lado en libras: 135 es un 45 por lado; 225, dos")
    func plateMath() {
        let plates = [45, 35, 25, 10, 5, 2.5].map { PlateStock(weight: $0) }
        #expect(PlateMath.perSide(total: lb.kilograms(135), bar: 45, plates: plates, unit: lb) == [45])
        #expect(PlateMath.perSide(total: lb.kilograms(225), bar: 45, plates: plates, unit: lb) == [45, 45])
        #expect(PlateMath.perSide(total: lb.kilograms(185), bar: 45, plates: plates, unit: lb) == [45, 25])
        #expect(PlateMath.perSide(total: lb.kilograms(137.5), bar: 45, plates: plates, unit: lb) == nil)
        #expect(PlateMath.perSide(total: lb.kilograms(45), bar: 45, plates: plates, unit: lb) == [])
    }

    @Test("Progresión lineal en libras: sube 5 lb, no 2.5 kg")
    func linear() {
        let start = lb.kilograms(135)
        let outcome = ExerciseOutcome(targetWeight: start, targetReps: 5, plannedSets: 3,
                                      sets: Array(repeating: SetPerformance(weight: start, reps: 5), count: 3))
        // La regla viene en kilos (2.5 kg = 5.5 lb): se redondea a lo que hay en libras.
        let p = Progression.next(rule: .linear(increment: 2.5), history: [outcome], equipment: .standardPoundBarbell)
        #expect(p.change == .increase)
        #expect(abs(lb.value(p.weight) - 140) < 1e-9)
        #expect(abs(lb.value(p.delta) - 5) < 0.01)
    }

    @Test("Calentamiento con barra de 45 lb: nunca menos que la barra y en discos de libras")
    func warmup() {
        let candidate = WarmupPlanner.Candidate(id: "squat", sets: [.work(lb.kilograms(225), reps: 5)],
                                                equipment: .standardPoundBarbell)
        let sets = WarmupPlanner.warmups(for: candidate, isFirstHeavy: true)
        let pounds = sets.map { (lb.value($0.weight) * 100).rounded() / 100 }
        // 225 lb de discos son 270 de total: 108, 162 y 216 menos la barra de 45.
        #expect(pounds == [65, 115, 170])
    }

    @Test("El equipo en libras se guarda y se lee igual (Codable)")
    func codable() throws {
        let data = try JSONEncoder().encode(LoadEquipment.standardPoundBarbell)
        #expect(try JSONDecoder().decode(LoadEquipment.self, from: data) == .standardPoundBarbell)
    }

    @Test("Discos de kilos con la app en libras (y al revés): se muestra limpio en la unidad elegida")
    func mixedUnits() {
        let kg = WeightUnit.kilograms
        // 60 kg redondeados a discos de kilos: 132.3 lb, no 132.27735 lb.
        #expect(lb.displayValue(60, plates: kg) == 132.3)
        #expect(lb.displayValue(62.5, plates: kg) == 137.8)
        // Discos de libras con la app en kilos: 135 lb → 61.2 kg.
        #expect(kg.displayValue(lb.kilograms(135), plates: lb) == 61.2)
        // Misma unidad: centésimas, como siempre.
        #expect(kg.displayValue(61.25, plates: kg) == 61.25)
        #expect(lb.displayValue(lb.kilograms(137.5), plates: lb) == 137.5)
        // Limpiar con la unidad de los discos no mueve el peso fuera de ellos.
        #expect(kg.clean(60.000000001) == 60)
    }
}

