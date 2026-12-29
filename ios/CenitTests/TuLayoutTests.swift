import Testing
import Foundation
import SwiftUI
import SwiftData
import UIKit
import CenitDesign
@testable import Cenit

/// Tú, Metas, Gimnasios y discos y Ajustes a 820 pt (tamaño regular, camino a iPhone Duo) y con letra AX3.
/// Con `TEST_RUNNER_CENIT_CAPTURE_DIR` guarda las imágenes.
@MainActor
@Suite("Tú · tamaños", .serialized)
struct TuLayoutTests {
    func render<V: View>(_ view: V, name: String, size: CGSize, regular: Bool,
                         typeSize: UIContentSizeCategory = .large) throws -> UIImage {
        let host = UIHostingController(rootView: view)
        host.traitOverrides.horizontalSizeClass = regular ? .regular : .compact
        host.traitOverrides.userInterfaceStyle = .light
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
            try data.write(to: URL(fileURLWithPath: dir).appending(path: "tu-\(name).png"))
        }
        return image
    }

    private func screens(_ app: AppModel) -> [(String, AnyView)] {
        [("tu", AnyView(TuView())),
         ("metas", AnyView(NavigationStack { GoalsView(onBack: {}) })),
         ("gimnasio", AnyView(NavigationStack { GymView(onBack: {}) })),
         ("ajustes", AnyView(NavigationStack { SettingsView(onBack: {}, onHidden: {}) }))]
    }

    @Test func regular820() throws {
        try ActiveGym.$scope.withValue(ActiveGym.Box()) {
            let context = try makeContext()
            let app = AppModel(clock: FixedClock(now: canvasToday))
            TuDemo.prepare(app: app, context: context, today: canvasToday)
            let size = CGSize(width: 820, height: 1180)
            for (name, view) in screens(app) {
                #expect(try render(view.environment(app).modelContainer(context.container), name: "820-\(name)", size: size,
                                   regular: true).size == size)
            }
        }
    }

    @Test func ax3() throws {
        try ActiveGym.$scope.withValue(ActiveGym.Box()) {
            let context = try makeContext()
            let app = AppModel(clock: FixedClock(now: canvasToday))
            TuDemo.prepare(app: app, context: context, today: canvasToday)
            let size = CGSize(width: 402, height: 2600)
            for (name, view) in screens(app) {
                _ = try render(view.environment(app).modelContainer(context.container), name: "ax3-\(name)", size: size,
                               regular: false, typeSize: .accessibilityExtraLarge)
            }
        }
    }
}
