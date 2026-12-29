import Testing
import Foundation
import SwiftUI
import UIKit
import CenitDesign
import CenitMotion

/// Cada pieza de la carátula se dibuja en el reloj (letra SF Compact, watchOS de verdad) con cada estado, con la muñeca
/// arriba y abajo, y no sale vacía. Con `CENIT_CARATULA_SALIDA=<carpeta>` deja las imágenes ahí para revisarlas.
@MainActor
@Suite("Reloj: la carátula se dibuja")
struct WatchGlanceRenderTests {
    enum Family: String, CaseIterable { case tarjeta, redonda, esquina, linea }

    static var outFolder: URL? {
        ProcessInfo.processInfo.environment["CENIT_CARATULA_SALIDA"].map { URL(filePath: $0, directoryHint: .isDirectory) }
    }

    @ViewBuilder
    func piece(_ family: Family, _ content: WatchGlanceContent) -> some View {
        switch family {
        case .tarjeta:
            WatchGlanceRectangular(content)
                .padding(WatchMetrics.gapM)
                .frame(width: WatchMetrics.Glance.rectangular.width, height: WatchMetrics.Glance.rectangular.height)
                .background(WatchGlanceBackground(content.trainingType))
        case .redonda:
            WatchGlanceCircular(content)
                .frame(width: WatchMetrics.Glance.circular.width, height: WatchMetrics.Glance.circular.height)
        case .esquina:
            WatchGlanceCorner(content)
                .frame(width: WatchMetrics.Glance.corner.width, height: WatchMetrics.Glance.corner.height)
        case .linea:
            WatchGlanceInline(content)
                .frame(width: WatchMetrics.Glance.inline.width, height: WatchMetrics.Glance.inline.height)
        }
    }

    /// CARATULA-A: la app guarda en el llavero que comparte con la carátula (con sus permisos de verdad) y se lee igual; y las
    /// dos dicen el mismo grupo.
    @Test func seGuardaYSeLee() throws {
        let before = WatchGlanceStore.load()
        defer { if let before { WatchGlanceStore.save(before) } }
        let glance = WatchGlance(updatedAt: Date(timeIntervalSinceReferenceDate: 820_000_000))
        #expect(WatchGlanceStore.save(glance))
        #expect(WatchGlanceStore.load() == glance)
        let plugins = try #require(Bundle.main.builtInPlugInsURL)
        let widget = try #require(Bundle(url: plugins.appending(path: "CenitWatchWidgets.appex")), "La carátula va dentro de la app")
        let key = "CenitGrupoDeCaratula"
        #expect(widget.object(forInfoDictionaryKey: key) as? String == Bundle.main.object(forInfoDictionaryKey: key) as? String)
    }

    @Test(arguments: Family.allCases)
    func dibuja(_ family: Family) throws {
        for reduced in [false, true] {
            for (name, content) in WatchGlanceSamples.all(now: .now) {
                let view = piece(family, content)
                    .environment(\.isLuminanceReduced, reduced)
                    .foregroundStyle(Color(watch: WatchMetrics.label))
                    .background(Color(watch: WatchMetrics.background))
                    .environment(\.colorScheme, .dark)
                let renderer = ImageRenderer(content: view)
                renderer.scale = 2
                let image = try #require(renderer.uiImage, "\(family.rawValue) \(name) no se dibujó")
                #expect(image.size.width > 0 && image.size.height > 0)
                if let folder = Self.outFolder, let png = image.pngData() {
                    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                    try png.write(to: folder.appending(path: "\(family.rawValue)-\(name)\(reduced ? "-munecaAbajo" : "").png"))
                }
            }
        }
    }
}
