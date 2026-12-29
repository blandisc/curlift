#if os(macOS)
import SwiftUI
import Testing
@testable import CenitDesign

/// El récord siempre se ve al terminar: con un nombre largo la línea entera desaparecía sin aviso.
@MainActor
struct WatchFinishRecordTests {
    nonisolated static let names = ["Fondos", "Press con mancuernas", "Press inclinado con mancuernas",
                                    "Elevaciones laterales con mancuernas", "Dumbbell bench press", "Single-arm dumbbell overhead triceps extension"]

    @Test(arguments: names)
    func elRecordSeVeAunqueElNombreSeaLargo(_ name: String) throws {
        for (language, more) in [("es", false), ("es", true), ("en", false), ("en", true)] {
            try WatchText.$language.withValue(WatchText.catalog(language)) {
                var content = WatchSamples.finish
                content.records = [(name, WatchText.times("22.5 kg", 10))] + (more ? [("Fondos", WatchText.times("+10 kg", 8))] : [])
                for size in WatchRailTests.sizes {
                    let log = WatchTruncationLog()
                    let view = AnyView(WatchFinishScreen(content, crown: .constant(2)).trainingType(.empuje))
                    let bitmap = try #require(WatchRailTests.render(view, size: size, dynamicType: .large, decor: false, log: log))
                    #expect(Self.gold(in: bitmap, below: 42) > 150,
                            "No se ve el récord de «\(name)» (\(Int(size.width))×\(Int(size.height)) · \(language) · \(more ? "dos" : "uno"))")
                    #expect(log.cut.isEmpty, "Se corta \(log.cut) (\(Int(size.width))×\(Int(size.height)) · \(language))")
                }
            }
        }
    }

    /// Los puntos dorados debajo del título (el riel y el brillo, que también son oro, no se dibujan con `decor: false`).
    private static func gold(in bitmap: WatchRailTests.Bitmap, below y: CGFloat) -> Int {
        // `WatchMetrics.record`, con lugar para la orilla suave de la letra.
        func near(_ a: UInt8, _ b: Int) -> Bool { abs(Int(a) - b) < 30 }
        var count = 0
        for row in Int(y * WatchRailTests.scale)..<bitmap.height {
            for x in 0..<bitmap.width {
                let i = (row * bitmap.width + x) * 4
                if near(bitmap.pixels[i], 0xF2), near(bitmap.pixels[i + 1], 0xC6), near(bitmap.pixels[i + 2], 0x6D) { count += 1 }
            }
        }
        return count
    }
}
#endif
