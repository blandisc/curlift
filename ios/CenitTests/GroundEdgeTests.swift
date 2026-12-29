import Testing
import UIKit
import SwiftUI
import CenitDesign
@testable import Cenit

/// Los fondos llegan a las orillas de los lados: en el iPhone Duo abierto la hora y las pestañas viven en una franja a un
/// lado (área segura) y ahí se veía otro negro (Hoy) o un recuadro gris (la barra de Guardar del Fin).
@MainActor
@Suite("Fondo hasta las orillas")
struct GroundEdgeTests {
    @Test func pageBackgroundReachesTheSideSafeAreaEvenWithNarrowContent() throws {
        let red = try redAtRightEdge(of: ScrollView {
            Color.clear.frame(width: 200, height: 400)
                .frame(maxWidth: .infinity)
        }
        .cenitBalancedEdges()
        .cenitPushedPage(), y: 200)
        #expect(red < 80, "en la franja de la orilla se ve lo de atrás (rojo \(red)), no el fondo con grano")
    }

    @Test func bottomBarBackgroundReachesTheSideSafeArea() throws {
        let red = try redAtRightEdge(of: VStack {
            Spacer()
            Color.clear.frame(height: 60).cenitBottomBarBackground()
        }, y: 380)
        #expect(red < 80, "la barra fija de abajo no llega a la franja de la orilla (rojo \(red))")
    }

    @Test(arguments: [
        ("Hoy/HoyView.swift", ".cenitStagePage()"),
        ("Entrenar/RoutinesView.swift", ".cenitPushedPage()"),
        ("Entrenar/RoutineDetailView.swift", ".cenitStagePage()")
    ])
    func scrollingPagesUseOnlyThePageBackground(_ path: String, _ page: String) throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        let text = try String(contentsOf: root.appending(path: "Cenit/Features/\(path)"), encoding: .utf8)
        #expect(text.components(separatedBy: page).count == 2)
        #expect(!text.contains("CenitGround("))
    }

    @Test func routineOnlyShadesTheTopWhenTheControlsNeedIt() {
        let landscape = CGSize(width: 900, height: 600)
        let portrait = CGSize(width: 600, height: 900)
        #expect(!RoutineDetailView.showsTopVeil(regular: true, size: landscape, scrolled: true))
        #expect(RoutineDetailView.showsTopVeil(regular: true, size: portrait, scrolled: true))
        #expect(RoutineDetailView.showsTopVeil(regular: false, size: landscape, scrolled: true))
        #expect(!RoutineDetailView.showsTopVeil(regular: true, size: portrait, scrolled: false))
    }

    @Test func sessionHasOneBackgroundAndRetainsItsPulseIndicator() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        let source = try String(contentsOf: root.appending(path: "Cenit/Features/Sesion/SessionView.swift"), encoding: .utf8)
        #expect(source.contains(".cenitSessionBackground()"))
        #expect(!source.contains(".cenitBottomBarBackground("))
        #expect(!source.contains("restShowsPulse"))
        #expect(source.components(separatedBy: "session.stats.pulse").count == 2)
    }

    @Test func miniBarConcealsThePageInBothPresentations() throws {
        for presentation in [MiniBar.Background.system, .glass] {
            let red = try redPixel(of: VStack {
                Spacer()
                MiniBar(exercise: "Press inclinado", setLine: Text("Serie 2 de 3"), progress: 0.5,
                        background: presentation)
                Spacer()
            // Al centro de la ventana, sin el área segura: con la barra de estado, el punto caía fuera de la barra.
            }.ignoresSafeArea(), x: 300, y: 200)
            #expect(red < 100, "el contenido detrás de la barra se ve a través del fondo")
        }
    }

    /// El rojo del píxel a 10 px de la orilla derecha, con 80 pt de área segura a la derecha y rojo detrás.
    private func redAtRightEdge(of view: some View, y: Int) throws -> UInt8 {
        try redPixel(of: view, y: y)
    }

    private func redPixel(of view: some View, x: Int? = nil, y: Int) throws -> UInt8 {
        let host = UIHostingController(rootView: view)
        host.overrideUserInterfaceStyle = .dark
        host.additionalSafeAreaInsets = UIEdgeInsets(top: 0, left: 0, bottom: 0, right: 80)
        host.view.backgroundColor = .red
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 600, height: 400))
        window.rootViewController = host
        window.makeKeyAndVisible()
        host.view.layoutIfNeeded()
        let image = UIGraphicsImageRenderer(bounds: host.view.bounds).image { _ in
            host.view.drawHierarchy(in: host.view.bounds, afterScreenUpdates: true)
        }
        let scale = image.scale
        let sampleX = x.map { Int(CGFloat($0) * scale) } ?? Int(image.size.width * scale) - 10
        let pixel = try #require(image.cgImage?.cropping(to: CGRect(x: sampleX, y: Int(CGFloat(y) * scale) - 10,
                                                                     width: 1, height: 1)))
        var rgba = [UInt8](repeating: 0, count: 4)
        let context = try #require(CGContext(data: &rgba, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                             space: CGColorSpaceCreateDeviceRGB(),
                                             bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(pixel, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return rgba[0]
    }
}
