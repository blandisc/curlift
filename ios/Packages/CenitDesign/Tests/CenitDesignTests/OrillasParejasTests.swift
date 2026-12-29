import CoreGraphics
import Foundation
import Testing
@testable import CenitDesign

/// Regla: con el Duo abierto, toda pantalla queda centrada aunque la cámara quite espacio de un solo lado. La raíz y la
/// sesión llevan `cenitBalancedEdges`.
@Suite struct OrillasParejasTests {
    @Test func laOrillaCortaTomaLaMedidaDeLaLarga() {
        let extra = BalancedEdgesMath.extra(leading: 0, trailing: 120)
        #expect(extra.leading == 120 && extra.trailing == 0)
        let even = BalancedEdgesMath.extra(leading: 20, trailing: 20)
        #expect(even.leading == 0 && even.trailing == 0)
    }

    @Test func laRaizYLaSesionEmparejanSusOrillas() throws {
        var url = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 { url.deleteLastPathComponent() }
        for file in ["Cenit/App/CenitApp.swift", "Cenit/Features/Sesion/SessionView.swift"] {
            let text = try String(contentsOf: url.appending(path: file), encoding: .utf8)
            #expect(text.contains(".cenitBalancedEdges()"), "\(file) debe llevar cenitBalancedEdges()")
        }
    }

    /// La barra de pestañas de iOS borra el emparejado de la raíz: toda pantalla con su propio fondo se empareja antes de
    /// ponerlo. Las recetas ya lo traen.
    @Test func todaPantallaSeEmpareja() throws {
        var url = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 { url.deleteLastPathComponent() }
        let files = try #require(FileManager.default.enumerator(at: url.appending(path: "Cenit/Features"), includingPropertiesForKeys: nil))
        let pages = [".cenitPushedPage()", ".cenitStagePage()", ".cenitSessionBackground(", ".cenitScreenBackground(ground: true)"]
        var checked = 0
        for case let file as URL in files where file.pathExtension == "swift" {
            let text = try String(contentsOf: file, encoding: .utf8)
            guard pages.contains(where: text.contains), !text.contains("CenitDetailScreen(") else { continue }
            checked += 1
            #expect(text.contains(".cenitBalancedEdges()"), "\(file.lastPathComponent) debe llevar cenitBalancedEdges()")
        }
        #expect(checked > 8)
    }
}
