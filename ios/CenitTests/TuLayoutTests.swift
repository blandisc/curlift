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
        [("ajustes", AnyView(TuView())),
         ("metas", AnyView(NavigationStack { GoalsView(onBack: {}) })),
         ("gimnasio", AnyView(NavigationStack { GymView(onBack: {}) }))]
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

    #if DEBUG
    private final class Measurements {
        var frames: [MosaicFrame] = []
    }

    @Test(arguments: [402, 466, 820, 951])
    func mosaicRows(_ width: Int) throws {
        try ActiveGym.$scope.withValue(ActiveGym.Box()) {
            let context = try makeContext()
            let app = AppModel(clock: FixedClock(now: canvasToday))
            TuDemo.prepare(app: app, context: context, today: canvasToday)
            let measured = Measurements()
            let view = TuView().environment(app).modelContainer(context.container)
                .onPreferenceChange(MosaicFrames.self) { frames in
                    MainActor.assumeIsolated { measured.frames = frames }
                }
            let size = CGSize(width: CGFloat(width), height: width == 402 ? 874 : 678)
            _ = try render(view, name: "mosaico-\(width)", size: size, regular: width > 466)
            func frames(_ kind: MosaicFrame.Kind) -> [CGRect] {
                measured.frames.filter { $0.kind == kind }.map(\.rect)
            }
            let cards = frames(.small)
            #expect(cards.count == 14)
            #expect(frames(.wide).count == 4)
            let wide = frames(.wide)
            let reference = try #require(wide.first)
            for rect in wide {
                #expect(abs(reference.width - rect.width) < 1)
            }
            // Hasta Watch y Salud no se intercalan avisos ni filas condicionales.
            let rows = (wide + cards).sorted { $0.minY < $1.minY }
            var previous = reference
            for rect in rows.prefix(14) where rect.minY > previous.midY {
                #expect(abs(rect.minY - previous.maxY - CenitSpacing.cardGap) < 1)
                previous = rect
            }
            #expect(frames(.wideArt).count == 3)
            for art in frames(.wideArt) {
                let card = try #require(wide.first { $0.contains(CGPoint(x: art.midX, y: art.midY)) })
                let value = try #require(frames(.wideValue).filter { card.contains(CGPoint(x: $0.midX, y: $0.midY)) }.max { $0.maxY < $1.maxY })
                #expect(abs(art.minX - value.minX) < 1)
                #expect(abs(art.minY - value.maxY - MosaicMetrics.wideGap) < 1)
                #expect(abs(card.maxY - art.maxY - MosaicMetrics.inset) < 1)
            }
            #expect(frames(.value).count == cards.count - 1)
            for card in cards {
                let row = cards.filter { abs($0.minY - card.minY) < 1 }
                #expect(row.count == 2)
                for neighbor in row {
                    #expect(abs(card.height - neighbor.height) < 1)
                    #expect(abs(card.width - neighbor.width) < 1)
                }
                func inside(_ kind: MosaicFrame.Kind) -> [CGRect] {
                    frames(kind).filter { card.contains(CGPoint(x: $0.midX, y: $0.midY)) }
                }
                // Unidad solo tiene título. La ficha más alta manda, sin reservar otra línea.
                let heights = try row.map { rect -> CGFloat in
                    let label = try #require(frames(.title).first { rect.contains($0) })
                    let graphic = try #require(frames(.art).first { rect.contains($0) })
                    var heading = label.height
                    if let value = frames(.value).first(where: { rect.contains($0) }) {
                        heading = max(CenitButtonHeight.minTapTarget, value.maxY - label.minY)
                    }
                    return MosaicMetrics.inset * 2 + heading + CenitSpacing.group + graphic.height
                }
                let expected = try #require(heights.max())
                #expect(abs(card.height - expected) < 1)
                let title = try #require(inside(.title).first)
                let art = try #require(inside(.art).first)
                #expect(abs(title.minY - card.minY - MosaicMetrics.inset) < 1)
                #expect(abs(card.maxY - art.maxY - MosaicMetrics.inset) < 1)
                #expect(abs(title.minX - art.minX) < 1)
                if let value = inside(.value).first {
                    #expect(abs(value.minY - title.maxY - CenitSpacing.inline) < 1)
                    #expect(art.minY - value.maxY >= CenitSpacing.group - 1)
                }
            }
        }
    }

    @Test(arguments: [UIContentSizeCategory.extraExtraExtraLarge.rawValue, UIContentSizeCategory.accessibilityExtraLarge.rawValue])
    func oneColumn(_ category: String) throws {
        let context = try makeContext()
        let app = AppModel(clock: FixedClock(now: canvasToday))
        UserProfile.current(in: context).name = String(repeating: "Nombre Apellido ", count: 5)
        let measured = Measurements()
        let view = TuView().environment(app).modelContainer(context.container)
            .environment(\.locale, Locale(identifier: "en_US"))
            .onPreferenceChange(MosaicFrames.self) { frames in
                MainActor.assumeIsolated { measured.frames = frames }
            }
        _ = try render(view, name: category, size: CGSize(width: 402, height: 874),
                       regular: false, typeSize: UIContentSizeCategory(rawValue: category))
        let wide = try #require(measured.frames.first { $0.kind == .wide })
        let small = measured.frames.filter { $0.kind == .small }
        #expect(small.count == 14)
        for card in small { #expect(abs(wide.rect.width - card.rect.width) < 1) }
    }
    #endif
}
