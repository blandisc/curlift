import XCTest

/// La rutina del simulador se abre dos veces en la misma ejecución para no volver a sembrar sus datos.
final class RutinaEdicionUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testDiscardSetWithKeyboard() {
        let app = XCUIApplication()
        app.launchArguments = ["-cenitScreen", "rutina", "-cenitToday", "2026-10-22",
                               "-AppleLanguages", "(es)", "-AppleLocale", "es_MX"]
        app.launch()

        let reps = openBenchPress(app)
        let original = reps.value as? String
        XCTAssertEqual(original, "10")
        reps.tap()
        for title in ["Continue", "Continuar"] {
            let tip = app.buttons[title].firstMatch
            if tip.exists && tip.isHittable { tip.tap() }
        }
        // El editor selecciona todo el valor al enfocar. No cerrar el teclado antes de cancelar.
        reps.typeText("13")
        XCTAssertEqual(reps.value as? String, "13")
        let cancel = app.buttons["Cancelar"].firstMatch
        XCTAssertTrue(cancel.isHittable)
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 4))
        XCTAssertGreaterThanOrEqual(cancel.frame.height, 43)
        capture("serie-editada")
        cancel.tap()

        let discard = app.buttons["Descartar"].firstMatch
        XCTAssertTrue(discard.waitForExistence(timeout: 6))
        XCTAssertTrue(app.buttons["Seguir editando"].firstMatch.exists)
        capture("serie-confirmar")
        discard.tap()
        XCTAssertTrue(discard.waitForNonExistence(timeout: 6))
        XCTAssertTrue(cancel.waitForNonExistence(timeout: 6))

        let restored = openBenchPress(app)
        XCTAssertEqual(restored.value as? String, original)
        capture("serie-restaurada")
    }

    @MainActor
    private func openBenchPress(_ app: XCUIApplication) -> XCUIElement {
        let edit = app.buttons["Editar"].firstMatch
        XCTAssertTrue(edit.waitForExistence(timeout: 20))
        edit.tap()
        XCTAssertTrue(app.buttons["Guardar"].firstMatch.waitForExistence(timeout: 6))
        let bench = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'Press banca'")).firstMatch
        XCTAssertTrue(bench.waitForExistence(timeout: 6))
        bench.tap()
        let reps = app.textFields["Reps"].firstMatch
        XCTAssertTrue(reps.waitForExistence(timeout: 6))
        return reps
    }

    @MainActor
    private func capture(_ name: String) {
        let shot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        if let dir = ProcessInfo.processInfo.environment["CENIT_CAPTURE_DIR"] {
            try? shot.pngRepresentation.write(to: URL(fileURLWithPath: dir).appendingPathComponent(name + ".png"))
        }
    }
}

/// Las pantallas de demostración usan el almacén en memoria y Salud simulada.
final class HistorialEdicionUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    private func abrir(_ pantalla: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-cenitScreen", pantalla, "-cenitToday", "2026-10-22",
                               "-AppleLanguages", "(es)", "-AppleLocale", "es_MX"]
        app.launch()
        return app
    }

    @MainActor
    private func boton(_ inicio: String, en app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", inicio)).firstMatch
    }

    @MainActor
    func testCerrarRegistroProtegeLaRevision() {
        let app = abrir("historial-registrar")
        let revisar = app.buttons["Revisar sesión"].firstMatch
        XCTAssertTrue(revisar.waitForExistence(timeout: 20))
        revisar.tap()
        let registrar = app.buttons["Registrar"].firstMatch
        XCTAssertTrue(registrar.waitForExistence(timeout: 5))
        app.staticTexts["Registrar una sesión"].firstMatch.swipeDown(velocity: .fast)
        XCTAssertTrue(registrar.isHittable)
        let cerrar = app.buttons["Cerrar"].firstMatch
        cerrar.tap()
        let seguir = app.buttons["Seguir editando"].firstMatch
        XCTAssertTrue(seguir.waitForExistence(timeout: 5))
        seguir.tap()
        XCTAssertTrue(registrar.wait(for: \.isHittable, toEqual: true, timeout: 5))
        cerrar.tap()
        app.buttons["Descartar"].firstMatch.tap()
        XCTAssertTrue(registrar.waitForNonExistence(timeout: 5))
    }

    @MainActor
    func testConservarSesionTrasIntentarBorrarla() {
        let app = abrir("sesion-pasada-menu")
        let borrar = boton("Borrar la sesión", en: app)
        XCTAssertTrue(borrar.waitForExistence(timeout: 20))
        borrar.tap()
        let conservar = app.buttons["Conservar la sesión"].firstMatch
        XCTAssertTrue(conservar.waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["¿Borrar esta sesión?"].firstMatch.exists)
        XCTAssertTrue(app.staticTexts["Se quita de tu historial y tus récords. No se puede deshacer."].firstMatch.exists)
        XCTAssertFalse(app.buttons["Borrar de los dos"].firstMatch.exists)
        conservar.tap()
        XCTAssertTrue(conservar.waitForNonExistence(timeout: 6))

        // La misma sesión sigue disponible con sus series después de cancelar.
        let opciones = app.buttons["Opciones de la sesión"].firstMatch
        XCTAssertTrue(opciones.waitForExistence(timeout: 6))
        opciones.tap()
        let editar = boton("Editar", en: app)
        XCTAssertTrue(editar.waitForExistence(timeout: 6))
        editar.tap()
        XCTAssertTrue(boton("Serie ", en: app).waitForExistence(timeout: 8))
    }

    @MainActor
    func testCorregirSerieInformaAlcanceDeSalud() {
        let app = abrir("sesion-pasada-editar")
        let serie = boton("Serie ", en: app)
        let aviso = app.staticTexts["Serie actualizada en Curlift. Los pesos y las repeticiones no se envían a Salud."].firstMatch
        XCTAssertTrue(serie.waitForExistence(timeout: 20))
        XCTAssertFalse(aviso.exists)
        serie.tap()
        let esfuerzo = boton("Duro, esfuerzo", en: app)
        XCTAssertTrue(esfuerzo.waitForExistence(timeout: 6))
        if !esfuerzo.isHittable { app.swipeUp() }
        let inicial = esfuerzo.isSelected
        esfuerzo.tap()
        XCTAssertNotEqual(esfuerzo.isSelected, inicial)
        app.buttons["Guardar"].firstMatch.tap()
        XCTAssertTrue(aviso.waitForExistence(timeout: 6))
        XCTAssertTrue(serie.waitForExistence(timeout: 6))
        serie.tap()
        XCTAssertTrue(esfuerzo.waitForExistence(timeout: 6))
        XCTAssertNotEqual(esfuerzo.isSelected, inicial)
    }
}
