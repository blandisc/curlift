import XCTest

/// Recorre lo que sale del Inicio y guarda una captura por paso en `CENIT_CAPTURE_DIR` (mapa de flujos). Si algo no se
/// encuentra, la prueba falla: antes solo lo apuntaba en la bitácora y pasaba en verde.
final class InicioRecorridoUITests: XCTestCase {
    @MainActor private lazy var app = XCUIApplication()

    override func setUp() { continueAfterFailure = true }

    @MainActor
    private func open(_ extra: [String] = [], day: String = "2026-10-22") {
        app.launchArguments = ["-cenitScreen", "hoy", "-cenitToday", day, "-cenitMostrarInicioReloj", "YES",
                               "-AppleLanguages", "(es-MX)", "-AppleLocale", "es_MX",
                               "-cenit.inicio.extendido", "YES", "-cenit.inicio.extendido.corta", "YES"] + extra
        app.launch()
        _ = app.buttons.firstMatch.waitForExistence(timeout: 20)
        Thread.sleep(forTimeInterval: 3)
    }

    @MainActor
    private func save(_ name: String) {
        guard let dir = ProcessInfo.processInfo.environment["CENIT_CAPTURE_DIR"] else { return }
        Thread.sleep(forTimeInterval: 1.5)
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: dir).appendingPathComponent(name + ".png"))
        print("CAPTURA \(name)")
    }

    /// Toca lo primero que diga eso; `scroll` lo busca más abajo. Si no está, falla y sigue con el resto del recorrido.
    @MainActor @discardableResult
    private func tap(_ text: String, exact: Bool = false, scroll: Bool = false) -> Bool {
        let format = exact ? "label == %@ OR identifier == %@" : "label BEGINSWITH %@ OR identifier == %@"
        let found = app.descendants(matching: .any).matching(NSPredicate(format: format, text, text))
        for _ in 0..<(scroll ? 9 : 4) {
            // El lugar va antes que `isHittable`, que truena con lo que está fuera de la pantalla (una rutina del final del carrusel).
            let screen = app.windows.firstMatch.frame
            let near = found.allElementsBoundByIndex.filter { $0.exists && screen.contains(CGPoint(x: $0.frame.midX, y: $0.frame.midY)) }
            let hit = near.first { $0.elementType != .staticText && $0.isHittable } ?? near.first { $0.isHittable }
            if let hit { hit.tap(); return true }
            // En la tarjeta de un día hecho el sistema dice que no se puede tocar, aunque sí responde: se toca en su lugar y
            // quien llama comprueba a dónde llegó.
            if !scroll, let button = near.first(where: { $0.elementType == .button && screen.contains($0.frame) }) {
                button.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
                return true
            }
            // Sin bajar, espera: recién abierta, la pantalla aún puede no recibir el toque.
            if scroll { app.swipeUp(velocity: .slow) } else { Thread.sleep(forTimeInterval: 1) }
        }
        XCTFail("FALTA \(text)")
        return false
    }

    /// Las cosas que se tocan y se ven, con su lugar.
    @MainActor
    private func listTouchables(_ name: String) {
        let screen = app.windows.firstMatch.frame
        for button in app.buttons.allElementsBoundByIndex where button.exists && screen.intersects(button.frame) && button.isHittable {
            print("TOCABLE \(name) | \(button.label.prefix(60)) | \(button.frame)")
        }
        for text in app.staticTexts.allElementsBoundByIndex where screen.intersects(text.frame) {
            print("TEXTO \(name) | \(text.label.prefix(80)) | \(text.frame)")
        }
    }

    @MainActor
    func testMedida() {
        let cases: [(String, [String], String)] = [("rutina", [], "2026-10-22"), ("consejo", ["-cenitConsejo", "ligera"], "2026-10-22"),
                                   ("descanso", [], "2026-10-23"), ("hecho", ["-cenitHoy", "hecho"], "2026-10-22")]
        for (name, extra, day) in cases {
            open(extra, day: day)
            save("medida-\(name)")
            listTouchables(name)
        }
    }

    @MainActor
    func testSemana() {
        open()
        save("inicio")
        let line = app.buttons.matching(NSPredicate(format: "label CONTAINS 'octubre'")).firstMatch
        if line.waitForExistence(timeout: 5) { line.tap() } else { XCTFail("FALTA la fecha que abre la semana") }
        save("semana")
        if tap("Martes") { save("semana-hecho") }
        if tap("Viernes") { save("semana-descanso") }
        if tap("Sábado") { save("semana-planeado") }
    }

    @MainActor
    func testTarjeta() {
        open()
        if tap("Cambiar", exact: true) { save("cambiar") }
        if tap("Pasarla a otro día") { save("cambiar-otro-dia") }
        open()
        if tap("Cambiar", exact: true), tap("Con menos tiempo o equipo") { save("cambiar-adaptar") }
        open()
        if tap("Abrir Empuje B") { save("portada-rutina") }
        open()
        if tap("Empezar", exact: true) { save("empezar") }
        if tap("Bajar la sesión") { save("sesion-abajo"); listTouchables("sesion") }
        if tap("Descartar", exact: true) { save("descartar") }
        open()
        if tap("Cambiar", exact: true), tap("Solo en el iPhone", scroll: true) { save("empezar-solo") }
    }

    @MainActor
    func testCabecera() {
        open()
        if tap("Tú, reloj y ajustes") { save("perfil") }
    }

    @MainActor
    func testInicios() {
        // Los atajos salen en un día de descanso. Cada uno tiene que abrir su sesión, no solo dejarse tocar.
        for (text, name) in [("Rápido", "rapido"), ("Full body", "fullbody"), ("Libre", "libre")] {
            open(day: "2026-10-23")
            guard tap(text, scroll: true) else { continue }
            XCTAssertTrue(app.buttons["Bajar la sesión"].firstMatch.waitForExistence(timeout: 8), "\(text) no abrió su sesión")
            save(name)
        }
    }

    @MainActor
    func testAvisos() {
        open(["-cenitConsejo", "ligera"])
        save("aviso-consejo")
        if tap("inicio.aviso") { save("aviso-consejo-hoja") }
        open(day: "2026-10-23")
        save("aviso-retomar")
        if tap("inicio.aviso") { save("aviso-retomar-toque") }
        open(day: "2026-10-23")
        if tap("Entrenar", exact: true) { save("descanso-entrenar") }
        open(day: "2026-10-23")
        if tap("Movilidad 10 min") { save("descanso-movilidad") }
    }

    @MainActor
    func testComoVas() {
        let tiles: [(String, String, String)] = [
            ("inicio.zona.marks", "marcas", "como-vas"), ("inicio.zona.week", "semana", "como-vas"), ("inicio.zona.weight", "peso", "como-vas"),
            ("inicio.zona.series", "series", "como-vas"), ("inicio.zona.history", "historial", "como-vas"), ("inicio.rutinas", "rutinas", ""),
        ]
        for (text, name, place) in tiles {
            // Rutinas está arriba: se abre sin bajar.
            open(place.isEmpty ? [] : ["-cenitScroll", place])
            if tap(text, scroll: true) { save("vas-\(name)") }
        }
    }

    @MainActor
    func testHecho() {
        open(["-cenitHoy", "hecho"])
        save("hecho")
        if tap("Ver resumen") {
            XCTAssertTrue(app.staticTexts["Lo que hiciste"].firstMatch.waitForExistence(timeout: 6), "«Ver resumen» no abrió la sesión")
            save("hecho-resumen")
        }
    }
}
