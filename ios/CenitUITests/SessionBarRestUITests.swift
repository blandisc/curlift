import XCTest

/// Sesión activa: el tiempo en la barra de arriba al desplazar, el esfuerzo elegido en palabras y el anillo
/// del descanso que sigue corriendo después de bajar un poco la tarjeta. Esquema `CenitUI`; con `CENIT_CAPTURE_DIR` guarda
/// capturas. `CENIT_HOLD_SECONDS` deja la app abierta al final (para girar el Duo).
final class SessionBarRestUITests: XCTestCase {
    @MainActor
    func testBarClockEffortAndRestRing() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-cenitFresh", "YES", "-cenitHoyEs", "2026-12-28", "-AppleLanguages", "(es)", "-AppleLocale", "es_MX"]
        app.launch()
        onboard(app)

        let start = app.buttons.matching(NSPredicate(format: "label == 'Empezar' OR label == 'Empezar ahora'")).firstMatch
        XCTAssertTrue(start.waitForExistence(timeout: 10))
        start.tap()
        let primary = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Hecha' OR label == 'Elige el peso'")).firstMatch
        XCTAssertTrue(primary.waitForExistence(timeout: 5))
        if primary.label == "Elige el peso" {
            primary.tap()
            XCTAssertTrue(app.buttons["1"].firstMatch.waitForExistence(timeout: 3))
            app.buttons["1"].firstMatch.tap()
            app.buttons["0"].firstMatch.tap()
        }
        let done = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Hecha'")).firstMatch
        XCTAssertTrue(done.waitForExistence(timeout: 3))
        done.tap()

        // Al elegir, lo elegido se lee en palabras.
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Saltar descanso'")).firstMatch.waitForExistence(timeout: 5))
        let hard = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Duro,'")).firstMatch
        if hard.waitForExistence(timeout: 3) {
            hard.tap()
            XCTAssertTrue(app.staticTexts["session.effort.chosen"].waitForExistence(timeout: 3), "No se ve lo elegido")
        }
        capture("01-descanso-esfuerzo")

        // La cuenta sigue después de bajar un poco la tarjeta.
        let clock = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'quedan'")).firstMatch
        XCTAssertTrue(clock.waitForExistence(timeout: 4))
        let scroll = app.scrollViews.firstMatch
        let from = scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4))
        from.press(forDuration: 0.1, thenDragTo: from.withOffset(CGVector(dx: 0, dy: 60)))
        capture("02-desplazada-a")
        let before = clock.label
        sleep(4)
        capture("02-desplazada-b")
        // Ahora hacia arriba, para que la fila de datos se vaya y la barra muestre el tiempo.
        scroll.swipeUp(velocity: .slow)
        XCTAssertNotEqual(clock.label, before, "El descanso se quedó quieto al desplazar")

        // Con la fila de datos fuera, la barra dice el tiempo.
        XCTAssertTrue(app.staticTexts["session.header.clock"].waitForExistence(timeout: 3), "La barra no dice el tiempo")
        if let hold = ProcessInfo.processInfo.environment["CENIT_HOLD_SECONDS"].flatMap(UInt32.init) { sleep(hold) }
    }

    /// Bajar la sesión y regresar, tres veces desde el botón del Inicio y tres desde la barra de abajo: siempre se abre.
    @MainActor
    func testComesBackToTheSessionEveryTime() {
        let app = XCUIApplication()
        app.launchArguments = ["-cenitFresh", "YES", "-cenitHoyEs", "2026-12-28", "-AppleLanguages", "(es)", "-AppleLocale", "es_MX"]
        app.launch()
        onboard(app)
        app.buttons.matching(NSPredicate(format: "label == 'Empezar'")).firstMatch.tap()
        let down = app.buttons["Bajar la sesión"].firstMatch
        XCTAssertTrue(down.waitForExistence(timeout: 8))
        for round in 1...3 {
            down.tap()
            app.tapResume()
            XCTAssertTrue(down.waitForExistence(timeout: 5), "El botón no la abrió, vuelta \(round)")
        }
        down.tap()
        XCTAssertTrue(app.buttons["Biblioteca"].firstMatch.waitForExistence(timeout: 5))
        app.buttons["Biblioteca"].firstMatch.tap()
        let bar = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Volver a la sesión' OR label BEGINSWITH 'Serie 1 de'")).firstMatch
        for round in 1...3 {
            XCTAssertTrue(bar.waitForExistence(timeout: 5), "No está la barra, vuelta \(round)")
            bar.tap()
            XCTAssertTrue(down.waitForExistence(timeout: 5), "La barra no la abrió, vuelta \(round)")
            down.tap()
        }
    }

    @MainActor
    private func onboard(_ app: XCUIApplication) { app.passIntro() }

    @MainActor
    private func capture(_ name: String) {
        let shot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        if let dir = ProcessInfo.processInfo.environment["CENIT_CAPTURE_DIR"] {
            try? shot.pngRepresentation.write(to: URL(fileURLWithPath: dir).appending(path: "barra-\(name).png"))
        }
    }
}
