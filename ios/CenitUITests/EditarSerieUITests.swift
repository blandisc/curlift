import XCTest

/// «Editar serie» se maneja igual que la serie de ahora: − y + a la vista, la regla al tocar un número, teclado y «Deshacer»,
/// con «Guardar» y «Borrar esta serie» siempre a la mano. También sirve en el Duo, en la postura en que esté.
final class EditarSerieUITests: XCTestCase {
    override func setUpWithError() throws { continueAfterFailure = false }

    @MainActor
    private func launch(_ screen: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-cenitToday", "2026-10-22", "-AppleLanguages", "(es)", "-AppleLocale", "es_MX", "-cenitScreen", screen]
        app.launch()
        return app
    }

    @MainActor
    private func record(_ name: String) throws {
        let env = ProcessInfo.processInfo.environment
        if let capture = env["CENIT_CAPTURE_DIR"] ?? env["TEST_RUNNER_CENIT_CAPTURE_DIR"] {
            try XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: capture).appendingPathComponent(name + ".png"))
        }
    }

    @MainActor
    func testSameControlsAsTheActiveSet() throws {
        // Los mismos botones en las dos pantallas.
        let names = ["Menos peso", "Más peso", "Menos reps", "Más reps", "Cambiar peso", "Cambiar repeticiones"]
        var app = launch("ses-encurso")
        XCTAssertTrue(app.buttons["Más peso"].firstMatch.waitForExistence(timeout: 25))
        for name in names { XCTAssertTrue(app.buttons[name].firstMatch.exists, "La serie de ahora no trae «\(name)»") }
        try record("igual-activa")
        app.terminate()

        app = launch("ses-editarhecha")
        let save = app.buttons["Guardar"].firstMatch, delete = app.buttons["Borrar esta serie"].firstMatch
        XCTAssertTrue(save.waitForExistence(timeout: 25))
        for name in names { XCTAssertNotNil(front(name, in: app), "Editar serie no trae «\(name)»") }
        try record("igual-editar")

        tap("Cambiar peso", in: app)
        try open("Teclado", save, delete, in: app, photo: "editar-regla")
        tap("Teclado", in: app)
        try open("Regla", save, delete, in: app, photo: "editar-teclado")
        tap("Cambiar repeticiones", in: app)
        try open("Teclado", save, delete, in: app, photo: "editar-reps")
        tap("Deshacer", in: app)
        XCTAssertNotNil(front("Más reps", in: app))
        XCTAssertNil(front("Deshacer", in: app, timeout: 1))
        tap("Más reps", in: app)
        tap("Más peso", in: app)
        try record("editar-sumado")
        save.tap()
        XCTAssertTrue(save.waitForNonExistence(timeout: 5))
        try record("editar-guardado")
    }

    /// Una serie que contó el reloj: «Guardar» es la única confirmación.
    @MainActor
    func testWatchReviewLeavesWhenYouCorrect() throws {
        let app = launch("agregado-origen-hoja")
        let alternative = app.buttons["Eran 10"].firstMatch
        XCTAssertTrue(alternative.waitForExistence(timeout: 25))
        XCTAssertFalse(app.buttons["Está bien"].exists)
        XCTAssertTrue(app.buttons["Guardar"].firstMatch.isHittable)
        try record("reloj-antes")
        // El + no se mueve de debajo del dedo: dos toques en el mismo punto suben dos reps.
        let more = try XCTUnwrap(front("Más reps", in: app)), before = more.frame
        // Sobre el botón y no en un punto de la pantalla: con el Duo girado, las coordenadas de la app no son las de la pantalla.
        let point = more.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        point.tap()
        XCTAssertTrue(alternative.waitForNonExistence(timeout: 5))
        let after = try XCTUnwrap(front("Más reps", in: app)).frame
        XCTAssertEqual(after.midY, before.midY, accuracy: 1)
        XCTAssertEqual(after.midX, before.midX, accuracy: 1)
        point.tap()
        XCTAssertTrue(app.buttons["Guardar"].firstMatch.isHittable)
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'por 11 repeticiones' OR label == '11' OR value == '11'")).firstMatch.waitForExistence(timeout: 5))
        try record("reloj-corregida")
        let back = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Regresar a '")).firstMatch
        XCTAssertTrue(back.isHittable)
        back.tap()
        XCTAssertTrue(alternative.waitForExistence(timeout: 5))
        alternative.tap()
        XCTAssertTrue(back.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Guardar"].firstMatch.isHittable)
    }

    /// El botón que se puede tocar: detrás de la hoja, la serie de ahora tiene los mismos.
    @MainActor
    private func front(_ name: String, in app: XCUIApplication, timeout: TimeInterval = 8) -> XCUIElement? {
        let end = Date.now.addingTimeInterval(timeout)
        repeat {
            if let found = app.buttons.matching(identifier: name).allElementsBoundByIndex.first(where: \.isHittable) { return found }
        } while Date.now < end
        return nil
    }

    @MainActor
    private func tap(_ name: String, in app: XCUIApplication, line: UInt = #line) {
        guard let button = front(name, in: app) else { XCTFail("No se puede tocar «\(name)»", line: line); return }
        button.tap()
    }

    /// Con la regla, las reps o el teclado abiertos, «Guardar» y «Borrar esta serie» siguen a la mano.
    @MainActor
    private func open(_ name: String, _ save: XCUIElement, _ delete: XCUIElement, in app: XCUIApplication, photo: String, line: UInt = #line) throws {
        XCTAssertNotNil(front(name, in: app), "No sale «\(name)»", line: line)
        XCTAssertTrue(save.isHittable && delete.isHittable, "Se tapa el pie", line: line)
        try record(photo)
    }
}
