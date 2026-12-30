import Testing
import Foundation
import SwiftData
import UIKit
import CenitCore
import CenitDesign
@testable import Cenit

/// Lo que se abre desde Inicio. La regla: todo se abre y se cierra igual; lo mismo, con toques y en
/// pantalla, lo cuida `AperturasUITests`.
@MainActor
@Suite("Lo que se abre desde Inicio")
struct AperturasTests {
    /// Domingo 27 de diciembre de 2026.
    static let sunday = WeekPlan.calendar.date(from: DateComponents(year: 2026, month: 12, day: 27, hour: 9, minute: 41))!

    private func restContext() throws -> ModelContext {
        let context = ModelContext(try CenitSchema.makeContainer(inMemory: true))
        try Seed.run(in: context, now: Self.sunday)
        HoyDemo.restToday(context: context, today: Self.sunday)
        try context.save()
        return context
    }

    private func week(_ context: ModelContext, offset: Int = 0) throws -> HoyData {
        HoyData(now: Self.sunday, routines: try context.fetch(FetchDescriptor<Routine>(sortBy: [SortDescriptor(\.createdAt)])),
                workouts: try context.fetch(FetchDescriptor<Workout>()), weekOffset: offset)
    }

    private func source(_ file: String) throws -> String {
        try String(contentsOf: URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Cenit/Features/Hoy/\(file)"), encoding: .utf8)
    }

    @Test("La semilla `-cenitHoy descansa-hoy`: hoy descanso, semana en cero, cuatro rutinas, seis entrenamientos y 107 series")
    func seed() throws {
        let context = try restContext()
        let data = try week(context)
        #expect(data.days[data.todayIndex].kind == .rest)
        #expect(data.days.filter { $0.kind == .done }.isEmpty)
        #expect(try context.fetchCount(FetchDescriptor<Routine>()) == 4)
        #expect(try context.fetchCount(FetchDescriptor<EnrolledProgram>()) == 0)
        #expect(try context.fetch(FetchDescriptor<Workout>()).filter { $0.endedAt != nil }.count == 6)
        #expect(try context.fetchCount(FetchDescriptor<WorkoutSet>()) == 107)
    }

    @Test("Toda ficha del Inicio crece hasta su hoja con la misma pieza; ninguna trae su propia transición")
    func everyTileOpensTheSameWay() throws {
        for file in ["InicioFila.swift", "InicioZona.swift", "InicioContenido.swift", "HoyTiles.swift"] {
            let text = try source(file)
            #expect(!text.contains("navigationTransition") && !text.contains("matchedTransitionSource") && !text.contains("matchedGeometryEffect"), "\(file)")
        }
        // Lo que se abre pasa por `HoyStage.open`, y todo lo que lleva a otra pantalla baja antes su hoja.
        let sheets = try source("InicioContenido.swift")
        #expect(!sheets.contains("fullScreenCover") && !sheets.contains("NavigationLink"))
        for line in sheets.split(separator: "\n") where line.contains("stage.actions.") { #expect(line.contains("stage.finish"), "\(line)") }
        #expect(BentoSheet(rawValue: "muscles") == nil)
        #expect(sheets.contains("setsDetail(data)") && !sheets.contains("stage.actions.weekly"))
        for sheet in ["strength", "streak", "body"] { #expect(BentoSheet(rawValue: sheet) != nil) }
    }

    /// En qué renglón de la foto, de 0 a 1, empieza lo dibujado.
    private func crest(of name: String) throws -> CGFloat {
        let photo = try #require(UIImage(named: name)?.cgImage)
        let width = 90, height = width * photo.height / photo.width
        var pixels = [UInt8](repeating: 0, count: width * height)
        let context = try #require(CGContext(data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
                                             space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue))
        context.draw(photo, in: CGRect(x: 0, y: 0, width: width, height: height))
        let row = try #require((0..<height).first { row in pixels[(row * width)..<((row + 1) * width)].contains { $0 > 30 } })
        return CGFloat(row) / CGFloat(height)
    }

    @Test("Toda foto que puede salir en una tarjeta tiene medida su loma")
    func everyPhotoIsMeasured() {
        let themes = TrainingType.allCases.map(\.rawValue) + RoutineArt.muscleThemes.map(\.theme)
        let photos = HoyRest.images + themes.flatMap { theme in (1...RoutineArt.variants).map { "hero-\(theme)-\($0)" } }
        #expect(Set(photos) == Set(HoyPhoto.crests.keys))
    }

    @Test("La foto de cualquier tarjeta enseña sus lomas completas, con aire arriba, en cualquier tamaño", arguments: HoyPhoto.crests.keys.sorted())
    func photoIsNotCropped(name: String) throws {
        let photo = try #require(UIImage(named: name)), drawn = try crest(of: name)
        #expect(abs(photo.size.height / photo.size.width - HoyPhoto.proportion) < 0.01)
        #expect(try #require(HoyPhoto.crests[name]) <= drawn, "La loma de \(name) empieza en \(drawn)")
        // Duo cerrado; otro día, más alta; abierto; acostado; letra muy grande.
        for card in [CGSize(width: 274, height: 348), CGSize(width: 330, height: 420), CGSize(width: 600, height: 348),
                     CGSize(width: 430, height: 372), CGSize(width: 330, height: 720)] {
            let height = max(card.height, card.width * HoyPhoto.proportion), lift = HoyPhoto.lift(name, in: card)
            #expect(drawn * height - lift >= min(HoyPhoto.air, drawn * height) - 1, "\(name) en \(card): la loma se corta arriba")
            #expect(height - lift >= card.height, "\(name) en \(card): queda un hueco abajo")
        }
    }

    @Test("Cuerpo lee las cuatro medidas a la vez: enseña el peso en cuanto llega, sin esperar a las otras", .timeLimit(.minutes(1)))
    func bodyReadsTogether() async {
        let before = HoyBodySheet.remembered
        defer { HoyBodySheet.remembered = before }
        let gate = AsyncStream<Void>.makeStream()
        var seen: [Set<BodyMetric>] = []
        let answer = await HoyBodySheet.read(now: canvasToday, authorizer: HealthKitAuthorizer(), source: { metric in
            // La masa magra contesta hasta que ya llegaron las otras tres: leídas una tras otra, esta prueba no terminaría.
            if metric == .leanMass { for await _ in gate.stream { break } }
            return metric == .bmi ? [] : [BodyMassReading(date: canvasToday, kilograms: 70)]
        }) { part in
            seen.append(Set(part.histories.keys))
            #expect(part.isReady == part.histories.keys.contains(.bodyMass) && !part.isComplete)
            if part.histories.count == 3 { gate.continuation.yield() }
        }
        #expect(seen.map(\.count) == [1, 2, 3, 4] && seen[2] == [.bodyMass, .bodyFat, .bmi])
        #expect(answer.isComplete && HoyBodySheet.remembered == [.bodyMass, .bodyFat, .leanMass])
        // Al volver a leer, lo que ya se veía se queda hasta que llega lo nuevo.
        let part = HoyBodySheet.Answer(histories: [.bodyMass: []]).over(answer)
        #expect(part.isComplete && part.histories[.bodyFat]?.count == 1 && part.histories[.bodyMass]?.isEmpty == true)
    }
}
