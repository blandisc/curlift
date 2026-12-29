import XCTest

/// La ficha de un programa y las notas de una rutina, con toques. Datos de ejemplo, en memoria.
final class ProgramFichaUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    @MainActor
    private func launch(_ screen: String, _ extra: String...) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-cenitScreen", screen, "-cenitToday", "2026-10-22", "-AppleLanguages", "(es)", "-AppleLocale", "es_MX"] + extra
        app.launch()
        return app
    }

    @MainActor
    private func tap(_ element: XCUIElement, in app: XCUIApplication, _ what: String) {
        XCTAssertTrue(element.waitForExistence(timeout: 12), what)
        for _ in 0..<8 where !element.isHittable { app.swipeUp() }
        element.tap()
    }

    @MainActor
    private func capture(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// Biblioteca abre en Programas; de ahí, la ficha, sus semanas y de regreso. Al empezarlo se pregunta antes y quedas en «Tu
    /// programa», que lleva a la misma ficha.
    @MainActor
    func testFromLibraryToYourProgram() {
        let app = launch("biblioteca")
        let row = app.buttons["biblioteca.programa.fuerza-3"].firstMatch
        XCTAssertTrue(app.buttons["Programas"].firstMatch.waitForExistence(timeout: 12))
        XCTAssertTrue(app.buttons["Programas"].firstMatch.isSelected, "Biblioteca abre en Programas")
        for _ in 0..<8 where !row.exists { app.swipeUp() }
        tap(row, in: app, "Fuerza, 3 días en la lista")
        let back = app.buttons["recorrido.cerrarFicha"].firstMatch
        XCTAssertTrue(back.waitForExistence(timeout: 6), "La ficha")
        capture("ficha")
        tap(app.buttons["programa.semanas"].firstMatch, in: app, "Semanas y pesos")
        // El catálogo ya no promete cuánto vas a subir: sus semanas no traen «Cómo se estima» (`ProgramasTests`).
        XCTAssertTrue(app.staticTexts["Cada semana"].firstMatch.waitForExistence(timeout: 8), "Sus semanas")
        app.buttons["Atrás"].firstMatch.tap()
        // Deslizar desde la orilla regresa, como en toda pantalla que entra de lado.
        XCTAssertTrue(back.waitForExistence(timeout: 6))
        let edge = app.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0.5))
        edge.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)))
        XCTAssertTrue(row.waitForExistence(timeout: 6), "Deslizar regresa a la lista")
        tap(row, in: app, "Otra vez la ficha")
        tap(app.buttons["recorrido.practicar"].firstMatch, in: app, "Empezar este programa")
        let notice = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'embarazo y posparto'"))
        let asks = expectation(for: NSPredicate(format: "count >= 2"), evaluatedWith: notice)
        wait(for: [asks], timeout: 6)
        capture("pregunta")
        let confirm = app.buttons.matching(NSPredicate(format: "label == 'Empezar este programa'"))
        // La de la pregunta: la de la ficha queda tapada. En el Duo cerrado la de atrás está más abajo, y buscar la más baja tocaba «Ahora no».
        confirm.allElementsBoundByIndex.first { $0.isHittable }?.tap()
        tap(app.buttons["programa.ciencia"].firstMatch, in: app, "Tu programa lleva a sus estudios")
        XCTAssertTrue(app.buttons["Ver tu programa"].firstMatch.waitForExistence(timeout: 6))
        let science = app.staticTexts["Por qué funciona"].firstMatch
        let settled = expectation(for: NSPredicate { _, _ in science.frame.minY < app.frame.height * 0.35 && science.frame.minY > back.frame.maxY }, evaluatedWith: science)
        wait(for: [settled], timeout: 5)
        capture("ficha-tuyo")
        app.buttons["Ver tu programa"].firstMatch.tap()
        XCTAssertTrue(app.buttons["programa.ciencia"].firstMatch.waitForExistence(timeout: 6))
    }

    /// Las dos pantallas con su botón pegado abajo esconden la barra de pestañas: nada lo tapa y tocarlo en su centro hace
    /// lo suyo (la barra tapaba «Empezar este programa» y el toque regresaba a la lista).
    @MainActor
    func testTheTabBarNeverCoversTheMainButton() {
        let app = launch("biblioteca")
        let row = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'biblioteca.programa.'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 12))
        for _ in 0..<8 where !row.isHittable { app.swipeUp() }
        row.tap()
        let start = app.buttons["recorrido.practicar"].firstMatch
        XCTAssertTrue(start.waitForExistence(timeout: 6), "La ficha no trae su botón")
        uncovered(start, in: app, "programa")
        touchCenter(start, in: app)
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH '¿Empezar' OR label BEGINSWITH '¿Cambiar de programa'")).firstMatch
            .waitForExistence(timeout: 6), "El botón de la ficha no preguntó: algo lo tapa")
        app.buttons.matching(NSPredicate(format: "label IN {'Empezar este programa', 'Cambiar a este programa'}"))
            .allElementsBoundByIndex.first { $0.isHittable }?.tap()

        // La del que ya sigues: desde «Tu programa» y desde Biblioteca.
        let science = app.buttons["programa.ciencia"].firstMatch
        XCTAssertTrue(science.waitForExistence(timeout: 8), "Tu programa")
        sleep(1)
        for _ in 0..<8 where !science.isHittable { app.swipeUp() }
        science.tap()
        let yours = app.buttons["Ver tu programa"].firstMatch
        XCTAssertTrue(yours.waitForExistence(timeout: 6), "La ficha del que sigues")
        uncovered(yours, in: app, "tuyo")
        touchCenter(yours, in: app)
        XCTAssertTrue(yours.waitForNonExistence(timeout: 6), "«Ver tu programa» no regresó: algo lo tapa")
        app.buttons.matching(NSPredicate(format: "label == 'Biblioteca'")).allElementsBoundByIndex.first { $0.isHittable }?.tap()
        XCTAssertTrue(row.waitForExistence(timeout: 6), "La barra de pestañas no regresó")
        sleep(1)
        for _ in 0..<8 where !row.isHittable { app.swipeUp() }
        row.tap()
        XCTAssertTrue(yours.waitForExistence(timeout: 6), "La ficha del que sigues, desde Biblioteca")
        uncovered(yours, in: app, "tuyo-biblioteca")
        touchCenter(yours, in: app)
        XCTAssertTrue(science.waitForExistence(timeout: 6), "«Ver tu programa» no llevó a tu programa: algo lo tapa")
        app.terminate()

        let again = launch("rutina")
        let go = again.buttons.matching(NSPredicate(format: "label == 'Empezar' OR label == 'Hacerla hoy' OR label == 'Hacer hoy'")).firstMatch
        XCTAssertTrue(go.waitForExistence(timeout: 12), "El detalle no trae su botón")
        uncovered(go, in: again, "rutina")
        touchCenter(go, in: again)
        XCTAssertTrue(again.buttons["Pausar o terminar"].firstMatch.waitForExistence(timeout: 10), "El botón de la rutina no empezó: algo lo tapa")
    }

    /// Con la pantalla ya quieta, la barra de pestañas está escondida y ninguna cae sobre el botón.
    @MainActor
    private func uncovered(_ button: XCUIElement, in app: XCUIApplication, _ what: String) {
        sleep(1)
        let window = app.windows.firstMatch.frame
        print("VENTANA \(Int(window.width))x\(Int(window.height)) \(what) botón \(button.frame)")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "boton-" + what
        shot.lifetime = .keepAlways
        add(shot)
        let tabs = app.descendants(matching: .any).matching(NSPredicate(format: "label IN {'Biblioteca', 'Entrenar'}")).allElementsBoundByIndex
        for tab in tabs where tab.exists && tab.isHittable {
            XCTFail("\(what): la barra de pestañas sigue a la vista, «\(tab.label)» \(tab.frame); el botón está en \(button.frame)")
        }
    }

    /// Un toque en ese punto de la pantalla, sea de quien sea: `tap()` busca por dónde sí se puede.
    @MainActor
    private func touchCenter(_ button: XCUIElement, in app: XCUIApplication) {
        app.windows.firstMatch.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: button.frame.midX, dy: button.frame.midY)).tap()
    }

    /// Desde «Cambiar», las tarjetas: se deslizan y abren la ficha.
    @MainActor
    func testChangeOpensTheDeck() {
        let app = launch("hoy", "-cenitHoja", "cambiar")
        tap(app.buttons["cambiar.programa"].firstMatch, in: app, "La fila de programas en «Cambiar»")
        let first = app.staticTexts["1 de 35"].firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 8), "Las tarjetas")
        capture("tarjetas")
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.35))
        start.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.35)))
        XCTAssertTrue(app.staticTexts["2 de 35"].firstMatch.waitForExistence(timeout: 5), "Deslizar pasa a la siguiente")
        capture("tarjetas-2")
        app.buttons.matching(NSPredicate(format: "label == 'Ver el programa'")).allElementsBoundByIndex.first { $0.isHittable }?.tap()
        XCTAssertTrue(app.buttons["recorrido.cerrarFicha"].firstMatch.waitForExistence(timeout: 6), "La ficha")
    }

    /// La nota se escribe, se queda, se cambia y se quita; la de Curlift abre aparte.
    @MainActor
    func testRoutineNotes() {
        let app = launch("rutina", "-cenitNota", "cerrada")
        let why = app.buttons["rutina.porque"].firstMatch
        XCTAssertTrue(why.waitForExistence(timeout: 12), "Por qué está hecha así")
        XCTAssertTrue(why.label.contains("Curlift"))
        why.tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Ningún profesional la ha revisado'")).firstMatch.waitForExistence(timeout: 5))
        why.tap()
        let note = app.buttons["rutina.nota"].firstMatch
        tap(note, in: app, "Agregar una nota tuya")
        let field = app.descendants(matching: .any).matching(NSPredicate(format: "elementType IN {49, 52}")).firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 6))
        let save = app.buttons["rutina.nota.guardar"].firstMatch
        XCTAssertFalse(save.isEnabled, "Sin texto no hay qué guardar")
        field.tap()
        field.typeText("El asiento en el 4")
        XCTAssertTrue(save.isEnabled)
        save.tap()
        let shown = expectation(for: NSPredicate(format: "label CONTAINS 'El asiento en el 4'"), evaluatedWith: note)
        wait(for: [shown], timeout: 6)
        capture("nota-guardada")
        // Borrar lo escrito y guardar la quita.
        note.tap()
        XCTAssertTrue(field.waitForExistence(timeout: 6))
        field.tap()
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 24))
        XCTAssertTrue(save.isEnabled, "Vaciar una nota que ya estaba se puede guardar")
        save.tap()
        let gone = expectation(for: NSPredicate(format: "label CONTAINS 'Agregar una nota tuya'"), evaluatedWith: note)
        wait(for: [gone], timeout: 6)
    }
}
