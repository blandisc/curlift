import Testing
import Foundation
import SwiftData
import CenitCore
import HealthKit
@testable import Cenit

/// Tu peso anotado a mano: uno por día, se corrige y se quita, se junta con Apple Salud, viaja en el respaldo y no pide
/// permisos nuevos.
@MainActor
@Suite("Peso anotado a mano (G9)")
struct PesoAnotadoTests {
    @Test("Anotar hoy dos veces corrige la de hoy; mañana es otra; queda como tu peso del perfil")
    func onePerDay() throws {
        let context = try makeContext()
        let first = try #require(BodyWeightLog.record(80.2, now: canvasToday, in: context))
        let again = try #require(BodyWeightLog.record(79.8, now: canvasToday.addingTimeInterval(1_800), in: context))
        #expect(first === again)
        #expect(BodyWeightLog.entries(in: context).map(\.kilograms) == [79.8])
        #expect(UserProfile.current(in: context).bodyMassKilograms == 79.8)
        BodyWeightLog.record(79.5, now: canvasToday.addingTimeInterval(86_400), in: context)
        #expect(BodyWeightLog.entries(in: context).map(\.kilograms) == [79.8, 79.5])
        #expect(BodyWeightLog.record(5, now: canvasToday, in: context) == nil, "Fuera de lo que pesa una persona, nada")
        #expect(BodyWeightLog.entries(in: context).count == 2)
    }

    @Test("Corregir y quitar una anotación")
    func correctAndDelete() throws {
        let context = try makeContext()
        let old = try #require(BodyWeightLog.record(81, now: canvasToday.addingTimeInterval(-86_400 * 3), in: context))
        BodyWeightLog.record(80, now: canvasToday, in: context)
        BodyWeightLog.correct(old, to: 81.4, in: context)
        #expect(BodyWeightLog.entries(in: context).map(\.kilograms) == [81.4, 80])
        #expect(UserProfile.current(in: context).bodyMassKilograms == 80, "Corregir una vieja no cambia tu peso de hoy")
        BodyWeightLog.delete(old, in: context)
        #expect(BodyWeightLog.entries(in: context).map(\.kilograms) == [80])
    }

    @Test("Se junta con Salud en orden de fecha y la ficha Cuerpo lo toma")
    func mergesWithHealth() throws {
        let day: TimeInterval = 86_400
        let health = [BodyMassReading(date: canvasToday.addingTimeInterval(-day * 30), kilograms: 82),
                      BodyMassReading(date: canvasToday.addingTimeInterval(-day * 10), kilograms: 81)]
        let own = [BodyMassReading(date: canvasToday.addingTimeInterval(-day * 20), kilograms: 81.5, isOwn: true),
                   BodyMassReading(date: canvasToday, kilograms: 80.4, isOwn: true)]
        let merged = BodyWeightLog.merged(health, own: own)
        #expect(merged.map(\.kilograms) == [82, 81.5, 81, 80.4])
        // El mismo día que Salud: manda la tuya.
        let sameDay = BodyWeightLog.merged([BodyMassReading(date: canvasToday.addingTimeInterval(-3_600), kilograms: 79)], own: [own[1]])
        #expect(sameDay.map(\.kilograms) == [80.4])
        let summary = BodyWeightSummary.make(health: health, own: own, bodyFat: nil, now: canvasToday)
        #expect(summary.latest == 80.4)
        #expect(abs((summary.change ?? 0) - (80.4 - 82)) < 0.0001)
        #expect(summary.hasOwn)
        #expect(!summary.detail.contains("Apple Salud"))
        // Solo tuyas, sin Salud: también hay ficha.
        let alone = BodyWeightSummary.make(health: [], own: [own[1]], bodyFat: nil, now: canvasToday)
        #expect(alone.latest == 80.4)
        #expect(alone.detail == "Anotado en Curlift")
    }

    @Test("En libras se escribe en libras y se guarda en kilos")
    func pounds() {
        let shown = BodyWeightEditor.shown(80, unit: .pounds)
        #expect(shown == 176.4)
        let kilograms = BodyWeightEditor.kilograms(176.4, unit: .pounds)
        #expect(kilograms != nil)
        #expect(abs((kilograms ?? 0) - 80.01) < 0.01)
        #expect(BodyWeightEditor.kilograms(10, unit: .kilograms) == nil)
        #expect(BodyWeightEditor.shown(78.46, unit: .kilograms) == 78.5)
    }

    @Test("Viaja en el respaldo; uno del formato 1 (sin pesos) se sigue leyendo")
    func backup() throws {
        let context = try makeContext()
        BodyWeightLog.record(79.9, now: canvasToday, in: context)
        let backup = try BackupExport.make(from: context, now: canvasToday)
        #expect(backup.formatVersion == CenitBackup.currentFormatVersion)
        #expect(backup.bodyWeights == [BodyWeightRecord(date: canvasToday, kilograms: 79.9)])
        let target = try makeContext()
        try BackupRestore.apply(try CenitBackup.read(try backup.encoded()), to: target)
        #expect(BodyWeightLog.entries(in: target).map(\.kilograms) == [79.9])

        // Un archivo del formato 1: sin la llave de los pesos.
        var json = try #require(try JSONSerialization.jsonObject(with: try backup.encoded()) as? [String: Any])
        json["formatVersion"] = 1
        json.removeValue(forKey: "bodyWeights")
        let old = try CenitBackup.read(try JSONSerialization.data(withJSONObject: json))
        #expect(old.bodyWeights == nil)
        #expect(old.workouts.count == backup.workouts.count)
        // Y se restaura: llega todo lo demás, sin inventar pesos.
        let restored = try makeContext()
        try BackupRestore.apply(old, to: restored)
        #expect(BodyWeightLog.entries(in: restored).isEmpty)
        #expect(try restored.fetchCount(FetchDescriptor<Exercise>()) == context.fetchCount(FetchDescriptor<Exercise>()))
    }

    @Test("S1: el peso se lee y se guarda (el permiso de guardarlo se pide al anotar, en contexto)")
    func weightIsReadAndSaved() {
        #expect(HealthKitAuthorizer.shareTypes.contains(HKQuantityType(.bodyMass)))
        #expect(HealthKitAuthorizer.weightShareTypes == [HKQuantityType(.bodyMass)])
        #expect(HealthKitAuthorizer.readTypes.contains(HKQuantityType(.bodyMass)))
    }
}

extension PesoAnotadoTests {
    @Test func removingWeightRestoresOnlyTheMatchingProfile() throws {
        let context = try makeContext()
        func profile() -> Double? { UserProfile.current(in: ModelContext(context.container)).bodyMassKilograms }
        let first = try #require(BodyWeightLog.record(80, now: canvasToday.addingTimeInterval(-172800), in: context, health: nil))
        let middle = try #require(BodyWeightLog.record(81, now: canvasToday.addingTimeInterval(-86400), in: context, health: nil))
        let last = try #require(BodyWeightLog.record(180, now: canvasToday, in: context, health: nil))
        #expect(BodyWeightLog.delete(middle, in: context, health: nil))
        #expect(profile() == 180)
        #expect(BodyWeightLog.delete(last, in: context, health: nil))
        #expect(profile() == 80)
        #expect(BodyWeightLog.delete(first, in: context, health: nil))
        #expect(profile() == nil)
        let entry = try #require(BodyWeightLog.record(80, now: canvasToday, in: context, health: nil))
        UserProfile.current(in: context).bodyMassKilograms = 90
        try context.save()
        #expect(BodyWeightLog.delete(entry, in: context, health: nil))
        #expect(profile() == 90)
        #expect(BodyWeightLog.entries(in: ModelContext(context.container)).isEmpty)
    }
}
