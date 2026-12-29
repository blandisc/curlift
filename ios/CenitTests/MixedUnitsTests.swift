import Testing
import Foundation
import SwiftData
import CenitCore
import CenitImport
@testable import Cenit

/// La app en una unidad y los discos del gimnasio en otra; y exportar el CSV en la unidad elegida.
@MainActor
@Suite("Unidades mezcladas y exportar")
struct MixedUnitsTests {
    /// La app en `shown` y el gimnasio con lo estándar de `plates`.
    private func with<T>(shown: MassUnit, plates: MassUnit, _ body: () throws -> T) rethrows -> T {
        try WeightDisplay.$scope.withValue(WeightDisplay.Box(shown)) {
            try ActiveGym.$scope.withValue(ActiveGym.Box(.standard(for: plates))) { try body() }
        }
    }

    @Test("Discos de kilos con la app en libras: 60 kg se ve 132.3 lb y se queda en 60 kg")
    func kilogramPlatesInPounds() throws {
        try with(shown: .pounds, plates: .kilograms) {
            #expect(MassText.string(60) == "132.3 lb")
            #expect(MassText.shown(60) == 132.3)
            // Limpiar no mueve el peso fuera de los discos (antes: 132.28 lb = 60.0002 kg).
            #expect(Weight.clean(60.000000001) == 60)
            // En la sesión: la regla y ± caen en los discos de kilos y se ven limpios.
            let context = try makeContext()
            let model = SessionModel(routine: try pushRoutine(context), context: context, clock: TestClock(canvasToday))
            model.setWeight(60)
            model.nudgeWeight(by: LoadKind.barbell.step)
            #expect(model.draftWeight == 62.5)
            #expect(SessionText.mass(model.draftWeight, bodyweight: false) == "137.8 lb")
            for value in model.rulerValues(step: LoadKind.barbell.step) {
                #expect(abs(value / 2.5 - (value / 2.5).rounded()) < 1e-9, "Fuera de los discos: \(value)")
                #expect(MassText.string(value).range(of: #"\.\d{2,}"#, options: .regularExpression) == nil)
            }
            // El campo de Editar rutina: si no se cambia el número que se ve, se queda lo guardado.
            #expect(MassText.edited(132.3, current: 60) == 60)
            #expect(MassText.edited(135, current: 60) == WeightUnit.pounds.kilograms(135))
        }
    }

    @Test("Discos de libras con la app en kilos: 135 lb se ve 61.2 kg")
    func poundPlatesInKilograms() {
        with(shown: .kilograms, plates: .pounds) {
            let kilos = WeightUnit.pounds.kilograms(135)
            #expect(MassText.string(kilos) == "61.2 kg")
            #expect(MassText.shown(kilos) == 61.2)
            #expect(Weight.clean(kilos + 1e-12) == kilos)
        }
    }

    @Test("Exportar en libras con la columna de unidad; Importar lo vuelve a leer igual")
    func exportInPounds() throws {
        let context = try makeContext()
        let workouts = try context.fetch(FetchDescriptor<Workout>()).filter { $0.endedAt != nil }
        let first = try #require(workouts.sorted { $0.startedAt < $1.startedAt }.first?.sortedSets.first)
        first.weight = WeightUnit.pounds.kilograms(135)
        let csv = DataExport.csv(workouts, unit: .pounds)
        #expect(csv.hasPrefix(DataExport.header))
        #expect(DataExport.header.contains("Weight Unit"))
        #expect(csv.contains(",135,lbs,"))
        let plan = try CSVImport.read(csv)
        let sets = plan.history.flatMap { $0.exercises.flatMap(\.sets) }
        #expect(sets.count == workouts.reduce(0) { $0 + ($1.sets?.count ?? 0) })
        #expect(sets.contains { abs(($0.weight ?? 0) - WeightUnit.pounds.kilograms(135)) < 1e-9 })
        // Los pesos vuelven a kilos a centésimas de libra de lo guardado.
        let saved = workouts.flatMap(\.sortedSets).map(\.weight).filter { $0 > 0 }.sorted()
        let read = sets.compactMap(\.weight).sorted()
        for (a, b) in zip(saved, read) { #expect(abs(WeightUnit.pounds.value(a) - WeightUnit.pounds.value(b)) < 0.006) }
    }

    @Test("Exportar en kilos dice kg y se lee igual")
    func exportInKilograms() throws {
        let context = try makeContext()
        let workouts = try context.fetch(FetchDescriptor<Workout>()).filter { $0.endedAt != nil }
        let csv = DataExport.csv(workouts, unit: .kilograms)
        #expect(csv.contains(",kg,"))
        #expect(!csv.contains(",lbs,"))
        let plan = try CSVImport.read(csv, unitIsPounds: true)
        let saved = workouts.flatMap(\.sortedSets).map(\.weight).filter { $0 > 0 }.sorted()
        // La columna manda aunque se diga lo contrario.
        #expect(plan.history.flatMap { $0.exercises.flatMap(\.sets) }.compactMap(\.weight).sorted() == saved)
    }
}
