import XCTest

/// «Cómo usar Curlift» y Novedades, con toques. Datos de ejemplo, en memoria.
final class GuiaUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    /// - Parameter seen: hasta qué novedades viste. Nil: lo que haya quedado guardado.
    @MainActor
    private func launch(_ screen: String, news: Bool = false, seen: Int? = nil, _ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-cenitScreen", screen, "-cenitToday", "2026-10-22", "-AppleLanguages", "(es)", "-AppleLocale", "es_MX"] + extra
        if news { app.launchArguments += ["-cenitNovedades", "YES"] }
        if let seen { app.launchArguments += ["-novedadesVistas", "\(seen)"] }
        app.launch()
        return app
    }

    @MainActor
    private func tap(_ element: XCUIElement, in app: XCUIApplication, _ what: String) {
        XCTAssertTrue(element.waitForExistence(timeout: 12), what)
        for _ in 0..<10 where !element.isHittable { app.swipeUp() }
        element.tap()
    }

    /// Ajustes › Cómo usar Curlift › un capítulo › un tema › Pruébalo, y de regreso hasta Ajustes.
    @MainActor
    func testFromSettingsToATopicAndBack() {
        let app = launch("ajustes")
        XCTAssertTrue(app.buttons["ajustes.parte.rest"].firstMatch.waitForExistence(timeout: 30))
        tap(app.buttons["ajustes.guia"].firstMatch, in: app, "Cómo usar Curlift en Ajustes")
        XCTAssertTrue(app.buttons["guia.base"].firstMatch.waitForExistence(timeout: 6))
        XCTAssertLessThanOrEqual(app.buttons["guia.base"].firstMatch.frame.width, app.windows.firstMatch.frame.width, "La portada no es más ancha que la pantalla")
        tap(app.buttons["guia.plan"].firstMatch, in: app, "El capítulo «Tu plan»")
        tap(app.buttons["guia.tema.pocotiempo"].firstMatch, in: app, "Tengo poco tiempo")
        XCTAssertTrue(app.buttons["guia.tema.pocotiempo"].firstMatch.isSelected, "El tema se abre")
        tap(app.buttons["guia.pruebalo"].firstMatch, in: app, "Pruébalo")
        let back = app.buttons["Volver a la guía"].firstMatch
        XCTAssertTrue(back.waitForExistence(timeout: 6))
        back.tap()
        XCTAssertTrue(app.buttons["guia.pruebalo"].firstMatch.waitForExistence(timeout: 6))
        app.buttons["Volver"].firstMatch.tap()
        XCTAssertTrue(app.buttons["guia.plan"].firstMatch.waitForExistence(timeout: 6), "Regresa a la portada")
        app.buttons["Volver"].firstMatch.tap()
        XCTAssertTrue(app.buttons["ajustes.guia"].firstMatch.waitForExistence(timeout: 6), "Regresa a Ajustes")
    }

    /// Escribir una pregunta como la dirías abre su tema.
    @MainActor
    func testSearch() {
        let app = launch("guia")
        tap(app.buttons["guia.buscar"].firstMatch, in: app, "Buscar")
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 6))
        field.typeText("maquina ocupada")
        tap(app.buttons["guia.hallado.ocupada"].firstMatch, in: app, "La máquina está ocupada")
        XCTAssertTrue(app.buttons["guia.tema.ocupada"].firstMatch.waitForExistence(timeout: 6))
        XCTAssertTrue(app.buttons["guia.tema.ocupada"].firstMatch.isSelected)
    }

    /// Al actualizar sale una vez. La siguiente vez que abres, ya no.
    @MainActor
    func testNewsOnlyOnce() {
        let first = launch("hoy", news: true, seen: 0)
        XCTAssertTrue(first.buttons["novedades.entrenar"].firstMatch.waitForExistence(timeout: 15), "Sale al actualizar")
        for title in ["Tu Inicio se abre y se cierra", "35 programas para escoger", "Una nota en cada rutina"] {
            XCTAssertTrue(first.buttons[title].firstMatch.waitForExistence(timeout: 3), "La hoja cuenta «\(title)»")
        }
        // Van una tras otra solas: siempre hay una abierta, con su explicación.
        XCTAssertTrue(first.buttons["novedades.tema"].firstMatch.waitForExistence(timeout: 3), "Una viene abierta")
        first.buttons["novedades.entrenar"].firstMatch.tap()
        XCTAssertTrue(first.buttons["novedades.entrenar"].firstMatch.waitForNonExistence(timeout: 6))
        first.terminate()
        let second = launch("hoy", news: true)
        XCTAssertFalse(second.buttons["novedades.entrenar"].firstMatch.waitForExistence(timeout: 6), "No sale dos veces")
    }

    /// Ni con un entrenamiento abierto ni encima de Tú.
    @MainActor
    func testNewsNeverInterrupts() {
        for screen in ["ses-encurso", "ajustes"] {
            let app = launch(screen, news: true, seen: 0)
            XCTAssertFalse(app.buttons["novedades.entrenar"].firstMatch.waitForExistence(timeout: 6), "Estorba en \(screen)")
            app.terminate()
        }
    }

    /// De Novedades a la explicación completa, con un toque.
    @MainActor
    func testNewsOpensItsTopic() {
        let app = launch("hoy", news: true, seen: 0)
        XCTAssertTrue(app.buttons["novedades.entrenar"].firstMatch.waitForExistence(timeout: 15))
        tap(app.buttons["novedades.tema"].firstMatch, in: app, "Ver cómo se usa")
        let topic = app.buttons["guia.tema.inicio"].firstMatch
        XCTAssertTrue(topic.waitForExistence(timeout: 8), "Abre directo en su tema")
        XCTAssertTrue(topic.isSelected)
    }

    // MARK: El pliegue

    private static let hinge = ProcessInfo.processInfo.environment["CENIT_PLIEGA"].map { URL(fileURLWithPath: $0) }

    /// Pide la postura a quien mueve la bisagra y espera a que quede.
    @MainActor
    private func pose(_ pose: String) {
        guard let file = Self.hinge else { return }
        try? pose.write(to: file, atomically: true, encoding: .utf8)
        let end = Date().addingTimeInterval(30)
        while (try? String(contentsOf: file, encoding: .utf8))?.hasPrefix("listo") != true, Date() < end { Thread.sleep(forTimeInterval: 0.1) }
        Thread.sleep(forTimeInterval: 0.8)
    }

    /// Lo que se sale de la pantalla a lo ancho, o mide más que ella.
    @MainActor
    private func outside(_ app: XCUIApplication, _ step: String) -> [String: CGRect] {
        guard let page = try? app.snapshot() else { XCTFail("\(step): no se pudo leer la pantalla"); return [:] }
        let width = app.windows.firstMatch.frame.width, height = app.windows.firstMatch.frame.height
        print("PLIEGUE \(step) \(width) x \(height)")
        // El Duo tiene dos pantallas: la foto es de la que está prendida, que es la que mide lo que la ventana.
        let lit = XCUIScreen.screens.first {
            let size = $0.screenshot().image.size
            return abs(max(size.width, size.height) - max(width, height)) < 3
        }
        let picture = (lit ?? .main).screenshot()
        if let folder = ProcessInfo.processInfo.environment["CENIT_CAPTURE_DIR"] {
            try? picture.pngRepresentation.write(to: URL(fileURLWithPath: folder).appendingPathComponent("\(step).png"))
        }
        var found: [String: CGRect] = [:], left: [XCUIElementSnapshot] = [page]
        while let one = left.popLast() {
            left += one.children
            // La textura del fondo siempre es más grande que la pantalla.
            guard [.button, .staticText, .image].contains(one.elementType), one.frame.width > 0, one.label != "grano", one.identifier != "grano" else { continue }
            if one.frame.minX < -1 || one.frame.maxX > width + 1 { found["\(one.identifier) \(one.label)"] = one.frame }
        }
        return found
    }

    /// Dobla el Duo mientras el tema se mueve solo y cuando ya se quedó quieto; nada se sale que no se saliera antes de doblarlo.
    @MainActor
    private func folds(_ app: XCUIApplication, _ name: String, from first: String, to second: String) {
        let before = Set(outside(app, "\(name)-0").keys)
        for (turn, way) in [second, first, second, first].enumerated() {
            pose(way)
            // En la otra postura una tira que se desliza puede asomar otra cosa: ahí solo cuenta lo que mide más que la pantalla.
            let width = app.windows.firstMatch.frame.width, step = "\(name)-\(turn + 1)"
            for (what, frame) in outside(app, step) where way == first ? !before.contains(what) : frame.width > width + 1 {
                XCTFail("\(step), \(way): «\(what)» mide \(frame) en \(width)")
            }
        }
    }

    /// Las tres novedades, empezando cerrado y empezando abierto. Necesita `CENIT_PLIEGA=<archivo>` y quien mueva la bisagra.
    @MainActor
    func testNovedadesAlDoblar() throws {
        guard Self.hinge != nil else { throw XCTSkip("Pide un iPhone Duo y quien mueva la bisagra") }
        continueAfterFailure = true
        for (first, second) in [("closed:portrait", "open:portrait"), ("open:portrait", "closed:portrait")] {
            for (name, title) in [("programas", "35 programas para escoger"), ("nota", "Una nota en cada rutina"), ("inicio", "Tu Inicio se abre y se cierra")] {
                pose(first)
                let app = launch("hoy", news: true, seen: 0), start = app.buttons["novedades.entrenar"].firstMatch
                XCTAssertTrue(start.waitForExistence(timeout: 15))
                tap(app.buttons[title].firstMatch, in: app, title)
                Thread.sleep(forTimeInterval: 2.6)
                folds(app, "novedad-\(name)-\(first.prefix(4))", from: first, to: second)
                XCTAssertTrue(start.exists, "\(name): Novedades se cerró sola")
                app.terminate()
            }
        }
    }

    /// Los temas de la guía que dibujan una hoja; `CENIT_TEMAS` escoge otros.
    @MainActor
    func testTemasAlDoblar() throws {
        guard Self.hinge != nil else { throw XCTSkip("Pide un iPhone Duo y quien mueva la bisagra") }
        continueAfterFailure = true
        let asked = ProcessInfo.processInfo.environment["CENIT_TEMAS"].flatMap { $0.isEmpty ? nil : $0.split(separator: ",").map(String.init) }
        for topic in asked ?? ["cuanto", "ocupada", "corregir", "tipos", "nota", "pausar", "libre", "cuantodescanso", "sinlimite", "nopuedo", "pocotiempo", "cambiar", "cambiarprog", "dura",
                               "notarutina", "programas", "pausarprog", "corregirpasado", "olvide", "metas", "estancado", "mipeso", "compartir", "borrar"] {
            for (first, second) in [("closed:portrait", "open:portrait"), ("open:portrait", "closed:portrait")] {
                pose(first)
                let app = launch("guia-tema", ["-cenitTema", topic])
                XCTAssertTrue(app.buttons["guia.tema.\(topic)"].firstMatch.waitForExistence(timeout: 15), topic)
                Thread.sleep(forTimeInterval: 2)
                folds(app, "tema-\(topic)-\(first.prefix(4))", from: first, to: second)
                app.terminate()
            }
        }
    }

    /// Las pantallas y hojas que guardan una medida: dobladas y de regreso, cada cosa mide y queda donde estaba. `CENIT_PANTALLAS` escoge.
    @MainActor
    func testPantallasAlDoblar() throws {
        guard Self.hinge != nil else { throw XCTSkip("Pide un iPhone Duo y quien mueva la bisagra") }
        continueAfterFailure = true
        let large = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        let all: [(name: String, screen: String, extra: [String])] = [
            ("sesion", "ses-encurso", []), ("descanso", "ses-descanso-tiempo", []), ("salir", "ses-salir", []), ("menu", "ses-menu", []),
            ("entrenando", "hoy-entrenando", []), ("semana", "hoy", []), ("cuerpo", "hoy", ["-cenitCuerpoHoja", "YES"]),
            ("fuerza", "hoy", ["-cenitCuerpoHoja", "YES", "-cenitCuerpoFuerza", "YES"]), ("biblioteca", "biblioteca", []),
            ("deslizar", "biblioteca-deslizar", []), ("rutina", "rutina", []), ("ficha", "ficha-biblioteca", []), ("editor", "editar-rutina", []),
            ("pasada", "sesion-pasada-menu", []), ("programa", "programa", []), ("portada", "hoy", ["-cenitFresh", "YES"]),
            ("programa-inicio", "hoy", ["-cenitFresh", "YES", "-cenitRecorrido", "program", "-cenitNecesidad", "musculo"]),
            ("practica", "hoy", ["-cenitFresh", "YES", "-cenitRecorrido", "set"]), ("primer-dia", "hoy", ["-cenitFresh", "YES", "-cenitRecorrido", "day", "-cenitNecesidad", "musculo"]),
            ("guia-letra", "guia-tema", ["-cenitTema", "programas"] + large), ("novedades-letra", "novedades", large),
            ("asistentes", "claude-ajustes", []), ("asistente-detalle", "claude-ajustes", ["-cenitClaude", "detalle"]),
            ("asistente-conectar", "claude-ajustes", ["-cenitClaude", "conectar"]), ("asistente-pide", "claude-conectar", []),
        ]
        let asked = ProcessInfo.processInfo.environment["CENIT_PANTALLAS"].flatMap { $0.isEmpty ? nil : $0.split(separator: ",").map(String.init) }
        for (name, screen, extra) in all where asked?.contains(name) ?? true {
            pose("closed:portrait")
            let app = launch(screen, extra)
            Thread.sleep(forTimeInterval: 4)
            if name == "semana" { app.buttons["inicio.fecha"].firstMatch.tap(); Thread.sleep(forTimeInterval: 1.2) }
            var known = ["closed:portrait": places(app, "\(name)-0")]
            XCTAssertGreaterThan(known["closed:portrait"]?.count ?? 0, 1, "\(name) no abrió")
            for (turn, way) in ["open:portrait", "closed:portrait", "open:portrait", "closed:portrait"].enumerated() {
                pose(way)
                let step = "pantalla-\(name)-\(turn + 1)", now = places(app, step), width = app.windows.firstMatch.frame.width
                // Una imagen sin nombre puede ser la sombra de la hoja, que sobresale: esa solo cuenta si cambia al volver a la misma postura.
                for (what, frame) in now where frame.width > width + 1 && what != Self.unnamedImage { XCTFail("\(step), \(way): «\(what)» mide \(frame) en \(width)") }
                guard let before = known[way] else { known[way] = now; continue }
                for (what, frame) in now {
                    if let was = before[what], abs(was.minX - frame.minX) > 1.5 || abs(was.width - frame.width) > 1.5 {
                        XCTFail("\(step): «\(what)» estaba en \(was) y quedó en \(frame)")
                    }
                }
            }
            app.terminate()
        }
    }

    /// Como la nombra `places`: tipo, identificador y etiqueta.
    private static let unnamedImage = "\(XCUIElement.ElementType.image.rawValue)  "

    /// Dónde está cada cosa que solo aparece una vez.
    @MainActor
    private func places(_ app: XCUIApplication, _ step: String) -> [String: CGRect] {
        _ = outside(app, step)
        guard let page = try? app.snapshot() else { return [:] }
        var found: [String: CGRect] = [:], twice: Set<String> = [], left: [XCUIElementSnapshot] = [page]
        while let one = left.popLast() {
            left += one.children
            guard [.button, .staticText, .image].contains(one.elementType), one.frame.width > 0 else { continue }
            let name = "\(one.elementType.rawValue) \(one.identifier) \(one.label)"
            if found.updateValue(one.frame, forKey: name) != nil { twice.insert(name) }
        }
        return found.filter { !twice.contains($0.key) }
    }
}
