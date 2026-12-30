import XCTest

/// El Inicio en pantalla: sale sin argumentos, la ficha de Series cabe, abre su hoja y regresa a donde estaba. Sirve en
/// cualquier postura del Duo (se pone antes, con `duopose`). Con `CENIT_CAPTURE_DIR` guarda una captura por paso.
final class InicioNuevoUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    @MainActor
    private func launch(_ extra: [String] = [], language: String = "es", screen: String = "hoy", extended: Bool = true) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-cenitScreen", screen, "-cenitToday", "2026-10-22", "-cenitMostrarInicioReloj", "YES",
                               "-AppleLanguages", "(\(language))", "-AppleLocale", language == "es" ? "es_MX" : "en_US",
                               "-cenit.inicio.extendido", extended ? "YES" : "NO", "-cenit.inicio.extendido.corta", extended ? "YES" : "NO"] + extra
        app.launch()
        XCTAssertTrue(app.buttons.firstMatch.waitForExistence(timeout: 20))
        return app
    }

    @MainActor
    private func save(_ name: String) {
        let env = ProcessInfo.processInfo.environment
        guard let dir = env["CENIT_CAPTURE_DIR"] else { return }
        Thread.sleep(forTimeInterval: 1.5)
        let file = URL(fileURLWithPath: dir).appendingPathComponent((env["CENIT_CAPTURE_PREFIX"] ?? "") + name + ".png")
        // Con el Duo abierto, lo que la prueba puede fotografiar es la pantalla de afuera, negra: la foto la toma quien corre la
        // prueba (`simctl io screenshot --display=primary-1`) al ver este pedido, y lo borra al terminar.
        if env["CENIT_CAPTURE_ASK"] != nil {
            let ask = file.appendingPathExtension("pide")
            try? Data().write(to: ask)
            for _ in 0..<40 where FileManager.default.fileExists(atPath: ask.path) { Thread.sleep(forTimeInterval: 0.25) }
            return
        }
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: file)
    }

    @MainActor
    private func button(_ start: String, in app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ OR identifier == %@", start, start)).firstMatch
    }

    /// Baja hasta que se vea completa, o hasta que la página ya no se mueva. Arrastra sin soltarla en el aire: un deslizón la pasaba de
    /// largo y la ficha quedaba detrás del encabezado. Se arrastra sobre la ventana: con el Duo abierto, sobre la app no se mueve.
    @MainActor
    private func reach(_ element: XCUIElement, in app: XCUIApplication) {
        let window = app.windows.firstMatch, top: CGFloat = 70, bottom = window.frame.maxY - 90
        func drag(_ from: CGFloat, _ to: CGFloat) {
            window.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: from))
                .press(forDuration: 0.02, thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: to)), withVelocity: .default, thenHoldForDuration: 0.1)
        }
        var last: CGRect?
        for _ in 0..<45 {
            let place = element.exists ? element.frame : nil
            if let place {
                if place.minY >= top, place.maxY < bottom || place.height > bottom - top, element.isHittable { return }
                if place == last { break }
                last = place
            }
            if let place, place.minY < top { drag(0.4, 0.55) } else { drag(0.75, 0.4) }
        }
        XCTAssertTrue(element.exists && element.isHittable, "No se llega a \(element)")
    }

    private static let large = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXXXL"]
    private static let accessibility = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"]

    @MainActor
    func testRetomarDesdeAmbosHistoriales() {
        for viaTitle in [false, true] {
            let app = launch(screen: "hoy-entrenando")
            if viaTitle {
                let history = button("inicio.zona.history", in: app)
                reach(history, in: app)
                history.tap()
                XCTAssertTrue(app.buttons["Buscar"].firstMatch.waitForExistence(timeout: 5))
            }
            let source = viaTitle ? "NOT (identifier BEGINSWITH 'inicio.zona.')" : "identifier BEGINSWITH 'inicio.zona.'"
            let today = app.buttons.matching(NSPredicate(format: "label CONTAINS 'a medias' AND " + source)).firstMatch
            reach(today, in: app)
            today.tap()
            let deck = app.otherElements["Tus entrenamientos"].firstMatch
            let active = deck.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Vas en'")).firstMatch
            XCTAssertTrue(active.wait(for: \.isHittable, toEqual: true, timeout: 6))
            XCTAssertFalse(app.staticTexts["Aún no entrenas hoy"].exists)
            active.tap()
            XCTAssertTrue(app.buttons["Pausar o terminar"].waitForExistence(timeout: 6))
            app.terminate()
        }
    }

    /// La lupa de la hoja «Historial» es el camino a la lista completa: se toca bien (44 pt), se llama «Buscar», y la lista filtra.
    /// En claro, oscuro y con las dos letras grandes.
    @MainActor
    func testHistorySheetSearchOpensTheWholeList() {
        defer { XCUIDevice.shared.appearance = .light }
        for (name, look, size) in [("claro", XCUIDevice.Appearance.light, [String]()), ("oscuro", .dark, []),
                                   ("grande", .light, Self.large), ("accesible", .dark, Self.accessibility)] {
            XCUIDevice.shared.appearance = look
            let app = launch(size, extended: false)
            // Contraído, la ficha de la semana abre el Historial.
            let tile = app.buttons["inicio.zona.week"].firstMatch
            reach(tile, in: app)
            tile.tap()
            let search = app.buttons["Buscar"].firstMatch
            XCTAssertTrue(search.waitForExistence(timeout: 5), "\(name): la hoja no tiene la lupa")
            Thread.sleep(forTimeInterval: 1)
            save("historial-\(name)")
            XCTAssertTrue(search.isHittable, "\(name): la lupa no se puede tocar")
            XCTAssertGreaterThanOrEqual(search.frame.width.rounded(), 44, "\(name): la lupa es angosta")
            XCTAssertGreaterThanOrEqual(search.frame.height.rounded(), 44, "\(name): la lupa es baja")
            search.tap()

            let sessions = app.buttons.matching(NSPredicate(format: "label CONTAINS ' min'"))
            XCTAssertTrue(sessions.firstMatch.waitForExistence(timeout: 5), "\(name): la lista completa no abrió")
            save("historial-lista-\(name)")
            var field = app.searchFields.firstMatch
            if !field.waitForExistence(timeout: 2) {
                app.buttons.matching(NSPredicate(format: "label == 'Buscar' OR label == 'Search'")).firstMatch.tap()
                field = app.searchFields.firstMatch
            }
            XCTAssertTrue(field.waitForExistence(timeout: 5), "\(name): la lista no tiene buscador")
            field.tap()
            field.typeText("zzzz")
            XCTAssertTrue(app.staticTexts["Nada con ese nombre"].waitForExistence(timeout: 5), "\(name): buscar no filtra")
            field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 4))
            field.typeText("press")
            XCTAssertTrue(sessions.firstMatch.waitForExistence(timeout: 5), "\(name): buscar no encuentra lo que sí hay")
            save("historial-busca-\(name)")
            app.terminate()
        }
    }

    @MainActor
    func testIsTheOnlyHome() {
        let app = launch()
        XCTAssertTrue(app.buttons["Empezar sin rutina"].firstMatch.waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["hoy.crear"].exists)
        save("inicio")
        reach(button("inicio.zona.series", in: app), in: app)
        save("como-vas")
        app.windows.firstMatch.swipeUp()
        save("rutinas")
    }

    @MainActor
    func testSeriesTileFitsOpensAndReturns() {
        let app = launch()
        let tile = button("inicio.zona.series", in: app)
        reach(tile, in: app)
        let before = tile.frame.minY
        tile.tap()
        let sheet = app.descendants(matching: .any)["inicio.hoja"].firstMatch
        XCTAssertTrue(sheet.waitForExistence(timeout: 6), "Tocar Series no abre su hoja")
        save("series")
        // Las hojas de Inicio se cierran jalando, como la de Cambiar.
        let top = sheet.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: sheet.frame.width / 2, dy: 36))
        top.press(forDuration: 0.05, thenDragTo: top.withOffset(CGVector(dx: 0, dy: 400)))
        XCTAssertTrue(sheet.waitForNonExistence(timeout: 6))
        Thread.sleep(forTimeInterval: 1)
        XCTAssertEqual(tile.frame.minY, before, accuracy: 2, "Inicio no quedó donde estaba")
    }

    @MainActor
    func testLargeText() {
        for (name, size) in [("grande", Self.large), ("accesible", Self.accessibility)] {
            let app = launch(size)
            save(name + "-inicio")
            let tile = button("inicio.zona.series", in: app)
            reach(tile, in: app)
            let window = app.windows.firstMatch.frame
            XCTAssertGreaterThanOrEqual(tile.frame.minX, window.minX)
            XCTAssertLessThanOrEqual(tile.frame.maxX, window.maxX)
            save(name + "-series")
            app.windows.firstMatch.swipeUp()
            save(name + "-fuerza")
        }
    }

    @MainActor
    func testStrengthLightsALift() throws {
        // Acostado, la herramienta de Apple cree que la pantalla mide 669 × 951 y toca en otro lugar.
        try XCTSkipIf(ProcessInfo.processInfo.environment["CENIT_CAPTURE_PREFIX"] == "acostado-", "Toca en otro lugar con el Duo acostado")
        let app = launch()
        // Desde el pie de la hoja de Tus marcas.
        let tile = button("inicio.zona.marks", in: app)
        reach(tile, in: app)
        tile.tap()
        let sheet = app.descendants(matching: .any)["inicio.hoja"].firstMatch, foot = sheet.buttons["Tu fuerza"].firstMatch
        XCTAssertTrue(sheet.waitForExistence(timeout: 6))
        for _ in 0..<6 where !foot.isHittable { sheet.swipeUp(velocity: .slow) }
        foot.tap()
        let bench = button("Press banca", in: app)
        let opened = bench.waitForExistence(timeout: 6)
        if !opened { save("fuerza-no-abre"); print("FUERZA \(tile.frame) ventana \(app.windows.firstMatch.frame)") }
        XCTAssertTrue(opened, "Tocar Tu fuerza no abre su hoja")
        save("fuerza")
        bench.tap()
        XCTAssertTrue(bench.isSelected)
        save("fuerza-banca")
    }

    @MainActor
    func testChangePicksARoutine() {
        let app = launch()
        app.buttons["Cambiar"].firstMatch.tap()
        let other = button("Pierna", in: app)
        XCTAssertTrue(other.waitForExistence(timeout: 6))
        save("cambiar")
        other.tap()
        // «Pierna» sigue abajo, en Tus rutinas: lo que se va es la hoja, y la tarjeta pasa a decir la escogida.
        XCTAssertTrue(app.staticTexts["Hoy mejor hago"].firstMatch.waitForNonExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts["Pierna"].firstMatch.waitForExistence(timeout: 4))
        // Por su lugar: las palabras de la tarjeta dejan pasar el toque a la foto y nunca son «tocables».
        let deck = app.otherElements["Tus entrenamientos"].firstMatch, place = deck.frame
        let old = deck.staticTexts.matching(NSPredicate(format: "label == 'Empuje B'")).allElementsBoundByIndex.filter { $0.frame.minX >= place.minX + 10 && $0.frame.minX <= place.minX + 90 }
        XCTAssertTrue(old.isEmpty, "La tarjeta se quedó con la de antes")
        save("cambiada")
    }

    @MainActor
    func testEnglish() {
        let app = launch(language: "en")
        save("en-inicio")
        app.buttons["Change"].firstMatch.tap()
        save("en-cambiar")
        app.terminate()
        let again = launch(language: "en")
        let tile = button("inicio.zona.series", in: again)
        reach(tile, in: again)
        save("en-como-vas")
        tile.tap()
        save("en-series")
    }

    @MainActor
    func testFirstDayStartsWithoutRoutine() {
        let app = launch(screen: "primer-hoy")
        XCTAssertTrue(app.buttons["hoy.primeraRutina"].firstMatch.waitForExistence(timeout: 10))
        save("primer-dia")
        app.buttons["Empezar sin rutina"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Agregar ejercicio"].firstMatch.waitForExistence(timeout: 10))
    }

    @MainActor
    func testPesoNuncaSeQuedaVacio() {
        for extended in [false, true] {
            // La primera vez y cuando Salud ya había dado tu peso; Salud no contesta en toda la prueba.
            for known in ["()", "(HKQuantityTypeIdentifierBodyMass)"] {
                let app = launch(["-cenitSinPeso", "YES", "-cenitSaludTarda", "120", "-cenit.cuerpo.medidas", known], extended: extended)
                reach(button("inicio.zona.weight", in: app), in: app)
                save("peso-tarda-\(extended ? "extendido" : "contraido")-\(known.count > 2 ? "conocido" : "nuevo")")
                XCTAssertTrue(hasWords(under: button("inicio.zona.weight", in: app), in: app, within: 5), "Tu peso se quedó vacío (extendido: \(extended), conocido: \(known))")
                app.terminate()
            }
            // Con tu peso anotado aquí, sale ese aunque Salud no conteste.
            let app = launch(["-cenitSinPeso", "YES", "-cenitPesoAnotado", "78.6", "-cenitSaludTarda", "120"], extended: extended)
            XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS '78.6'")).firstMatch.waitForExistence(timeout: 5), "No sale el peso anotado")
            app.terminate()
        }
    }

    /// Si debajo del título de la ficha hay letras dibujadas. Se mira la pantalla: VoiceOver lee «anótalo o conecta Salud» aunque
    /// la ficha se vea vacía.
    @MainActor
    private func hasWords(under tile: XCUIElement, in app: XCUIApplication, within seconds: TimeInterval) -> Bool {
        let place = tile.frame, end = Date().addingTimeInterval(seconds)
        repeat {
            let image = XCUIScreen.main.screenshot().image, scale = CGFloat(image.cgImage?.width ?? 0) / image.size.width
            let box = CGRect(x: (place.minX + 10) * scale, y: (place.minY + 42) * scale, width: (place.width - 20) * scale, height: 44 * scale)
            if let crop = image.cgImage?.cropping(to: box) {
                var gray = [UInt8](repeating: 0, count: crop.width * crop.height)
                CGContext(data: &gray, width: crop.width, height: crop.height, bitsPerComponent: 8, bytesPerRow: crop.width, space: CGColorSpaceCreateDeviceGray(),
                          bitmapInfo: CGImageAlphaInfo.none.rawValue)?.draw(crop, in: CGRect(x: 0, y: 0, width: crop.width, height: crop.height))
                let base = Int(gray.sorted()[gray.count / 2]), ink = Double(gray.count { abs(Int($0) - base) > 60 }) / Double(max(1, gray.count))
                print("LETRAS \(ink)")
                if ink > 0.01 { return true }
            }
        } while Date() < end
        return false
    }

    @MainActor
    func testSinDatos() {
        for (name, extra) in [("nada", [String]()), ("uno", ["-cenitEscenario", "una-sesion"])] {
            let bare = extra + ["-cenitSinPeso", "YES"]
            for extended in [false, true] {
                let app = launch(bare, screen: "primer-hoy", extended: extended)
                reach(button("inicio.zona.weight", in: app), in: app)
                noZeros(app, "\(name), \(extended ? "extendido" : "contraído")")
                save("vacio-\(name)-\(extended ? "extendido" : "contraido")")
                if extended {
                    reach(button("inicio.zona.history", in: app), in: app)
                    noZeros(app, "\(name), abajo")
                    save("vacio-\(name)-abajo")
                }
                app.terminate()
            }
            for sheet in ["marcas", "semana", "series", "historial"] {
                let app = launch(["-cenitAbre", sheet] + bare, screen: "primer-hoy")
                XCTAssertTrue(app.buttons["inicio.hoja.cerrar"].firstMatch.waitForExistence(timeout: 12), "\(sheet) no abre")
                Thread.sleep(forTimeInterval: 1)
                noZeros(app, "\(name), \(sheet)")
                if name == "nada" {
                    let notes = ["marcas": "Cada ejercicio con peso que anotes aparece aquí, con su línea y sus récords.", "historial": "Cada día que entrenes aparece aquí"]
                    XCTAssertTrue(app.staticTexts[notes[sheet] ?? "Lo que entrenes esta semana aparece aquí."].firstMatch.exists, "\(sheet) no dice qué va a aparecer")
                }
                save("vacio-\(name)-\(sheet)")
                app.terminate()
            }
            // Sin peso, su ficha abre Tu cuerpo.
            let app = launch(bare, screen: "primer-hoy")
            reach(button("inicio.zona.weight", in: app), in: app)
            button("inicio.zona.weight", in: app).tap()
            Thread.sleep(forTimeInterval: 2)
            save("vacio-\(name)-peso")
            app.terminate()
        }
    }

    /// Nada en la pantalla empieza con un cero suelto: «0 entrenamientos», «0 de 3».
    @MainActor
    private func noZeros(_ app: XCUIApplication, _ place: String) {
        let zeros = app.descendants(matching: .any).matching(NSPredicate(format: "label MATCHES %@", "(^|.*[^0-9.,:])0([^0-9.,:].*|$)")).allElementsBoundByIndex.map(\.label)
        XCTAssertEqual(zeros, [], "Un cero en \(place)")
    }
}
