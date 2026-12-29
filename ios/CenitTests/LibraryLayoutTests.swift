import Testing
import Foundation
import SwiftUI
import SwiftData
import UIKit
import CenitDesign
import CenitMotion
@testable import Cenit

/// La Biblioteca y la Ficha lado a lado a 820 pt (tamaño regular, camino a iPhone Duo) y la ficha, la biblioteca y
/// Nuevo ejercicio con letra AX3. Con `TEST_RUNNER_CENIT_CAPTURE_DIR` guarda las imágenes.
@MainActor
@Suite("Biblioteca · tamaños", .serialized)
struct LibraryLayoutTests {
    func render<V: View>(_ view: V, name: String, size: CGSize, regular: Bool, style: UIUserInterfaceStyle = .light,
                         typeSize: UIContentSizeCategory = .large) throws -> UIImage {
        // La unidad que la app pone desde su raíz: sin ella, la captura mezcla libras y kilos.
        let host = UIHostingController(rootView: view.environment(\.weightUnit, WeightDisplay.unit.unit))
        host.traitOverrides.horizontalSizeClass = regular ? .regular : .compact
        host.traitOverrides.userInterfaceStyle = style
        host.traitOverrides.preferredContentSizeCategory = typeSize
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(origin: .zero, size: size)
        window.rootViewController = host
        window.isHidden = false
        host.view.frame = window.bounds
        host.view.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.8))
        let image = UIGraphicsImageRenderer(size: size).image { _ in
            host.view.drawHierarchy(in: host.view.bounds, afterScreenUpdates: true)
        }
        window.isHidden = true
        if let dir = ProcessInfo.processInfo.environment["CENIT_CAPTURE_DIR"], let data = image.pngData() {
            try data.write(to: URL(fileURLWithPath: dir).appending(path: "biblio-\(name).png"))
        }
        return image
    }

    private func setup() throws -> (ModelContext, AppModel) {
        let context = try makeContext()
        let app = AppModel(clock: FixedClock(now: canvasToday))
        DemoScreen.biblioteca.prepare(app: app, context: context, today: canvasToday)
        return (context, app)
    }

    @Test func listAndFichaSideBySideAt820() throws {
        let (context, app) = try setup()
        let size = CGSize(width: 820, height: 1180)
        let view = LibraryView(ficha: FichaTarget(key: "incline-db-press", group: .chest))
            .environment(app).modelContainer(context.container)
        #expect(try render(view, name: "820", size: size, regular: true).size == size)
        _ = try render(view, name: "820-oscuro", size: size, regular: true, style: .dark)
    }

    /// Cambia los rasgos y el ancho sin reiniciar la vista ni la biblioteca.
    @Test func readingAcrossWidths() throws {
        let (context, app) = try setup()
        let target = FichaTarget(key: "incline-db-press", group: .chest)
        let view = LibraryView(ficha: target).environment(app).modelContainer(context.container)
        let host = UIHostingController(rootView: view.environment(\.weightUnit, WeightDisplay.unit.unit))
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        defer { window.isHidden = true }
        host.traitOverrides.horizontalSizeClass = .compact
        host.traitOverrides.userInterfaceStyle = .dark
        window.rootViewController = host
        window.isHidden = false

        var progressReference: [UInt8]?
        func show(_ width: CGFloat, _ name: String) throws {
            let size = CGSize(width: width, height: 1080)
            window.frame = CGRect(origin: .zero, size: size)
            host.view.frame = window.bounds
            host.traitOverrides.horizontalSizeClass = width > 600 ? .regular : .compact
            host.view.layoutIfNeeded()
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            // Se mira cuando la pantalla ya no se mueve y enseña lo que toca, no a un tiempo fijo: con la Mac cargada, el regreso de
            // una pantalla tarda más de un segundo. Si en ocho no llega, es un defecto y la prueba falla.
            let deadline = Date().addingTimeInterval(8)
            var last: [UInt8]?
            while true {
                RunLoop.main.run(until: Date().addingTimeInterval(last == nil ? 1.2 : 0.4))
                let image = UIGraphicsImageRenderer(size: size, format: format).image { _ in
                    host.view.drawHierarchy(in: host.view.bounds, afterScreenUpdates: true)
                }
                let (visible, sample) = try look(at: image, width: width)
                let isStill = last.map { Self.differs(sample, $0) < sample.count / 200 } ?? false
                last = sample
                let isRight = try visible > 30 && goesWhereItShould(sample, name)
                if !(isStill && isRight), Date() < deadline { continue }
                #expect(host.view.bounds.width == width)
                #expect(visible > 30, "Detalle sin contenido en \(name)")
                #expect(isRight, "Destino inesperado en \(name)")
                if name == "final" { progressReference = sample }
                if let dir = ProcessInfo.processInfo.environment["CENIT_CAPTURE_DIR"] {
                    try image.pngData()?.write(to: URL(fileURLWithPath: dir).appending(path: "lectura-\(name).png"))
                }
                return
            }
        }
        /// Cuánto se ve en la columna de la ficha, y su parte de abajo para comparar.
        func look(at image: UIImage, width: CGFloat) throws -> (visible: Int, sample: [UInt8]) {
            // Un destino vacío puede conservar la ruta y la flecha superior. Comprueba
            // que hay contenido bajo la cabecera y, en regular, solo en la columna de detalle.
            let detail = CGRect(x: width - 360, y: 112, width: 300, height: 740)
            let crop = try #require(image.cgImage?.cropping(to: detail))
            let gray = try #require(CGContext(data: nil, width: 150, height: 370, bitsPerComponent: 8,
                                              bytesPerRow: 150, space: CGColorSpaceCreateDeviceGray(),
                                              bitmapInfo: CGImageAlphaInfo.none.rawValue))
            gray.draw(crop, in: CGRect(x: 0, y: 0, width: 150, height: 370))
            let bytes = try #require(gray.data).assumingMemoryBound(to: UInt8.self)
            let visible = withExtendedLifetime(gray) {
                UnsafeBufferPointer(start: bytes, count: 150 * 370).filter { $0 > 110 }.count
            }
            // En compacto se comparan los datos de Progreso, sin el video ni su miniatura.
            return (visible, withExtendedLifetime(gray) { Array(UnsafeBufferPointer(start: bytes + 200 * 150, count: 150 * 140)) })
        }
        func goesWhereItShould(_ sample: [UInt8], _ name: String) throws -> Bool {
            guard ["vuelta", "records", "vuelta-records"].contains(name) else { return true }
            let matchesProgress = Self.differs(sample, try #require(progressReference)) < sample.count / 30
            return matchesProgress == (name != "records")
        }

        try show(402, "inicio")
        target.reading.tab = .history
        target.reading.range = .sixMonths
        try show(820, "historial")
        try show(402, "regreso")
        target.reading.tab = .progress
        try show(820, "periodo")
        try show(402, "final")
        #expect(target.reading.range == .sixMonths)
        target.reading.alternative = FichaTarget(key: "bench-press", group: .chest)
        target.reading.alternative?.reading.tab = .technique
        try show(402, "alternativa")
        try show(820, "alternativa-abierta")
        #expect(target.reading.alternative?.key == "bench-press")
        try show(402, "alternativa-cerrada")
        #expect(target.reading.alternative?.reading.tab == .technique)
        target.reading.alternative = nil
        try show(402, "vuelta")
        target.reading.showsRecords = true
        try show(402, "records")
        try show(820, "records-abiertos")
        #expect(target.reading.showsRecords)
        try show(402, "records-cerrados")
        #expect(target.reading.showsRecords)
        target.reading.showsRecords = false
        try show(402, "vuelta-records")
        let reopened = FichaTarget(key: target.key, group: target.group)
        #expect(reopened.reading.tab == nil)
        #expect(reopened.reading.range == .threeMonths)
        #expect(reopened == target)
    }

    private static func differs(_ one: [UInt8], _ other: [UInt8]) -> Int { zip(one, other).filter { abs(Int($0) - Int($1)) > 24 }.count }

    @Test func ax3() throws {
        let (context, app) = try setup()
        let size = CGSize(width: 402, height: 2400)
        let ax3 = UIContentSizeCategory.accessibilityExtraExtraExtraLarge
        _ = try render(LibraryView().environment(app).modelContainer(context.container), name: "ax3-biblioteca", size: size,
                       regular: false, typeSize: ax3)
        _ = try render(NavigationStack { FichaView(key: "incline-db-press", origin: .library(.chest), onClose: {}) }
                        .environment(app).modelContainer(context.container),
                       name: "ax3-ficha", size: CGSize(width: 402, height: 2600), regular: false, typeSize: ax3)
        let reading = FichaReading()
        reading.tab = .technique
        _ = try render(NavigationStack {
            FichaView(key: "incline-db-press", origin: .library(.chest), reading: reading, onClose: {})
        }.environment(app).modelContainer(context.container),
                       name: "ax3-tecnica", size: CGSize(width: 402, height: 2600), regular: false, typeSize: ax3)
        _ = try render(ExerciseFormView(target: .edit("incline-db-press")).environment(app).modelContainer(context.container),
                       name: "ax3-nuevo", size: size, regular: false, typeSize: ax3)
    }

    /// Lo que dice la ficha del reloj. Los que cuenta son los de `RepCountability`, todos y ningún otro.
    @Test func watchCountingFollowsTheWatch() throws {
        let (context, _) = try setup()
        let all = try context.fetch(FetchDescriptor<Exercise>())
        let counted = Set(all.filter { WatchCounting($0) == .counts }.map(\.key))
        #expect(counted == RepCountability.keys.intersection(all.map(\.key)))
        #expect(counted.count == RepCountability.keys.count, "Cada clave del reloj existe en la biblioteca")
        func says(_ key: String) throws -> WatchCounting? { WatchCounting(try #require(all.first { $0.key == key }, "\(key)")) }
        #expect(try says("barbell-row") == .counts)
        #expect(try says("pull-up") == .untested)
        #expect(try says("smith-squat") == .untested)
        #expect(try says("overhead-press") == .untested, "El 44 de 100 se midió en rack, no aquí")
        #expect(try says("band-lat-pulldown") != .untested, "Ese sí se midió")
        for key in ["leg-extension", "leg-curl", "leg-press"] { #expect(try says(key) == .stillWrist, "\(key)") }
        for key in ["db-row", "concentration-curl", "cable-lateral-raise"] { #expect(try says(key) == .otherArm, "\(key)") }
        #expect(try says("plank") == nil, "Por tiempo no hay reps")
        #expect(WatchCounting(key: "tuyo", muscle: .chest, load: .barbell, measure: .weightAndReps, unilateral: false, custom: true) == nil)
    }

    @Test func fichaWatchLine() throws {
        let (context, app) = try setup()
        let ax3 = UIContentSizeCategory.accessibilityExtraExtraExtraLarge
        for (key, group) in [("barbell-row", LibraryGroup.back), ("pull-up", .back), ("leg-extension", .legs), ("concentration-curl", .arms)] {
            let ficha = NavigationStack { FichaView(key: key, origin: .library(group), onClose: {}) }.environment(app).modelContainer(context.container)
            _ = try render(ficha, name: "reloj-\(key)", size: CGSize(width: 402, height: 874), regular: false)
            if key == "leg-extension" {
                _ = try render(ficha, name: "reloj-ax3", size: CGSize(width: 402, height: 1400), regular: false, typeSize: ax3)
            }
        }
    }

    /// La lista de Ajustes: ninguna familia se pierde y cada una cae donde dice su ficha.
    @Test func watchCountingGroups() throws {
        let (context, app) = try setup()
        let groups = WatchCountingGroup.families(of: try context.fetch(FetchDescriptor<Exercise>()))
        #expect(groups.values.reduce(0) { $0 + $1.count } == WatchCountingFamily.all.count)
        for family in WatchCountingFamily.all {
            #expect((groups[.counts] ?? []).contains(family) == RepCountability.counts(family.key), "\(family.key)")
        }
        #expect(groups[.cannot]?.map(\.key) == ["leg-extension", "leg-curl", "leg-press", "db-row"])
        let sheet = WatchCountingSheet().environment(app).modelContainer(context.container)
        let ax3 = UIContentSizeCategory.accessibilityExtraExtraExtraLarge
        _ = try render(sheet, name: "reloj-lista", size: CGSize(width: 402, height: 1300), regular: false)
        _ = try render(sheet, name: "reloj-lista-oscuro", size: CGSize(width: 402, height: 1300), regular: false, style: .dark)
        _ = try render(sheet, name: "reloj-lista-ax3", size: CGSize(width: 402, height: 2600), regular: false, typeSize: ax3)
        _ = try render(sheet, name: "reloj-lista-duo", size: CGSize(width: 820, height: 1000), regular: true)
        _ = try render(WatchSheet().environment(app).modelContainer(context.container), name: "reloj-ajustes",
                       size: CGSize(width: 402, height: 1000), regular: false)
    }
}
