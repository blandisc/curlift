import Testing
import Foundation
import SwiftUI
import SwiftData
import UIKit
import CenitDesign
@testable import Cenit

/// Camino a iPhone Duo: la sesión, Hoy y el Fin a 820 pt de ancho con `horizontalSizeClass = .regular`.
/// Si existe `CENIT_CAPTURE_DIR` (pásala como `TEST_RUNNER_CENIT_CAPTURE_DIR`), guarda las imágenes ahí.
@MainActor
@Suite("Tamaño regular", .serialized)
struct RegularWidthTests {
    static let size = CGSize(width: 820, height: 1180)

    func render<V: View>(_ view: V, name: String, style: UIUserInterfaceStyle = .light, size: CGSize = Self.size,
                         regular: Bool = true) throws -> UIImage {
        let host = UIHostingController(rootView: view)
        host.traitOverrides.horizontalSizeClass = regular ? .regular : .compact
        host.traitOverrides.userInterfaceStyle = style
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(origin: .zero, size: size)
        window.rootViewController = host
        window.isHidden = false
        host.view.frame = window.bounds
        host.view.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.6))
        let image = UIGraphicsImageRenderer(size: size).image { _ in
            host.view.drawHierarchy(in: host.view.bounds, afterScreenUpdates: true)
        }
        window.isHidden = true
        if let dir = ProcessInfo.processInfo.environment["CENIT_CAPTURE_DIR"], let data = image.pngData() {
            try data.write(to: URL(fileURLWithPath: dir).appending(path: "regular-\(name).png"))
        }
        return image
    }

    @Test func sessionUsesTwoColumns() throws {
        let context = try makeContext()
        let app = AppModel(clock: FixedClock(now: canvasToday))
        DemoScreen.sesEnCurso.prepare(app: app, context: context, today: canvasToday)
        let model = try #require(app.session)
        let image = try render(SessionView(model: model, onMinimize: {}, onClose: {}).trainingType(.empuje), name: "sesion")
        #expect(image.size == Self.size)
        let dark = try render(SessionView(model: model, onMinimize: {}, onClose: {}).trainingType(.empuje), name: "sesion-oscuro", style: .dark)
        #expect(dark.size == Self.size)
    }

    @Test func hoyAndFinCenterTheirContent() throws {
        let context = try makeContext()
        let app = AppModel(clock: FixedClock(now: canvasToday))
        _ = try render(RootView().environment(app).modelContainer(context.container), name: "hoy")
        DemoScreen.fin.prepare(app: app, context: context, today: canvasToday)
        let model = try #require(app.session)
        let summary = try #require(model.summary)
        _ = try render(FinView(summary: summary, effort: model.effort, trace: model.healthReport?.trace ?? [],
                               zones: model.healthReport?.zones, onEffort: { _ in }, onSave: {})
                        .trainingType(.empuje), name: "fin")
    }

    /// Cada hoja de la sesión a 820 de ancho (se centra con ancho de lectura) y en AX3 a 402 de ancho.
    @Test(arguments: [DemoScreen.sesHojaDescanso, .sesHojaNota, .sesMenu, .sesReemplazar, .sesSalir, .sesPlan, .sesAgregar,
                      .sesEditarHecha])
    func sheetsAtRegularWidthAndAX3(_ demo: DemoScreen) throws {
        let context = try makeContext()
        let app = AppModel(clock: FixedClock(now: canvasToday))
        demo.prepare(app: app, context: context, today: canvasToday)
        let model = try #require(app.session)
        let destination = try #require(model.destination)
        let sheet = SessionDestinationView(destination: destination, model: model, onFinish: {}, onDiscard: {})
            .background(CenitColor.background)
        let wide = try render(sheet, name: demo.rawValue)
        #expect(wide.size == Self.size)
        let ax3 = try render(sheet.dynamicTypeSize(.accessibility3), name: "\(demo.rawValue)-ax3", style: .dark,
                             size: CGSize(width: 402, height: 1400), regular: false)
        #expect(ax3.size.width == 402)
    }

    /// Entrenar, Rutinas y programas, el detalle y el editor a 820 de ancho (contenido centrado) y en AX3.
    @Test func entrenarAtRegularWidthAndAX3() throws {
        let context = try makeContext()
        let app = AppModel(clock: FixedClock(now: canvasToday))
        app.tab = .entrenar
        let root = RootView().environment(app).modelContainer(context.container)
        #expect(try render(root, name: "entrenar").size == Self.size)
        _ = try render(root, name: "entrenar-oscuro", style: .dark)
        let detail = NavigationStack { RoutineDetailView(routineKey: Seed.pushKey) }.environment(app).modelContainer(context.container)
        _ = try render(detail, name: "rutina")
        let editor = RoutineEditorView(target: .edit(Seed.pushKey)).environment(app).modelContainer(context.container)
        _ = try render(editor, name: "editar-rutina")
        let tall = CGSize(width: 402, height: 2600)
        for (name, view) in [("entrenar", AnyView(HoyView())), ("rutinas", AnyView(NavigationStack { RoutinesView() })), ("rutina", AnyView(NavigationStack { RoutineDetailView(routineKey: Seed.pushKey) })),
                             ("editar-rutina", AnyView(RoutineEditorView(target: .edit(Seed.pushKey))))] {
            let image = try render(view.dynamicTypeSize(.accessibility3).environment(app).modelContainer(context.container),
                                   name: "\(name)-ax3", size: tall, regular: false)
            #expect(image.size.width == 402)
        }
    }

    /// La hoja "Días de Empuje B" con el lunes tomado de Pierna, a 820 de ancho y en AX3.
    @Test func routineDaysSheetAtRegularWidthAndAX3() throws {
        let context = try makeContext()
        let days = RoutineDays(routineKey: Seed.pushKey, selected: [1, 4], context: context)
        let sheet = RoutineDaysSheet(routineName: "Empuje B", days: days) { _ in }
            .trainingType(.empuje)
            .background(CenitColor.sheet)
        #expect(try render(sheet, name: "dias-rutina-cambio").size == Self.size)
        _ = try render(sheet, name: "dias-rutina-cambio-oscuro", style: .dark)
        let ax3 = try render(sheet.dynamicTypeSize(.accessibility3), name: "dias-rutina-cambio-ax3",
                             size: CGSize(width: 402, height: 2200), regular: false)
        #expect(ax3.size.width == 402)
    }
}
