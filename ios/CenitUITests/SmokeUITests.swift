import XCTest

/// El recorrido de humo antes de entregar, con los datos del diseño: empezar la rutina de hoy, marcar una serie, cambiar el
/// tipo de otra, el descanso, terminar, escribir la nota, guardar, verla en el Historial, editar esa sesión agregándole una
/// serie y, en Ajustes → Respaldo, crear el respaldo (hasta donde deja el simulador: se abre el selector de archivos y se
/// cancela). Esquema `CenitUI`. Con `CENIT_CAPTURE_DIR=/ruta` guarda una captura por paso.
final class SmokeUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testHistorialEnComoVas() {
        let app = XCUIApplication()
        app.launchArguments = ["-cenitScreen", "entrenar", "-cenitToday", "2026-10-22", "-AppleLanguages", "(es)", "-AppleLocale", "es_MX",
                               "-cenit.inicio.extendido", "YES", "-cenit.inicio.extendido.corta", "YES"]
        app.launch()

        let history = app.buttons["inicio.zona.history"].firstMatch
        scrollTo(history, in: app)
        XCTAssertTrue(history.isHittable)
        capture("historial-como-vas")
        history.tap()
        XCTAssertTrue(app.descendants(matching: .any)["inicio.hoja"].firstMatch.waitForExistence(timeout: 5))
    }

    @MainActor
    func testSmokeJourney() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-cenitScreen", "hoy", "-cenitToday", "2026-10-22", "-AppleLanguages", "(es)", "-AppleLocale", "es_MX"]
        app.launch()

        // 1. La rutina de hoy.
        let start = app.buttons.matching(NSPredicate(format: "label == 'Empezar'")).firstMatch
        XCTAssertTrue(start.waitForExistence(timeout: 10), "Entrenar no ofrece empezar la rutina de hoy")
        start.tap()
        let primary = primaryButton(in: app)
        XCTAssertTrue(primary.waitForExistence(timeout: 5), "No abrió la sesión")
        capture("01-sesion")

        // 2. Marcar una serie (si es la primera vez del ejercicio, pide el peso: 10).
        if primary.label == "Elige el peso" {
            primary.tap()
            XCTAssertTrue(app.buttons["1"].firstMatch.waitForExistence(timeout: 3))
            app.buttons["1"].firstMatch.tap()
            app.buttons["0"].firstMatch.tap()
        }
        primaryButton(in: app).tap()

        // 3. El descanso, y mientras tanto otra serie cambia de tipo: Al fallo, solo hoy.
        let skipRest = app.skipRest
        XCTAssertTrue(skipRest.waitForExistence(timeout: 5), "No empezó el descanso")
        let effort = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Bien,'")).firstMatch
        if effort.exists { effort.tap() }
        capture("02-descanso")
        // Los puntos de las series viven en «Más opciones» del ejercicio.
        let options = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Opciones de '")).firstMatch
        XCTAssertTrue(options.waitForExistence(timeout: 5), "La tarjeta no ofrece las opciones del ejercicio")
        options.tap()
        let pending = app.descendants(matching: .any).matching(NSPredicate(format: "label ENDSWITH ', pendiente'")).firstMatch
        XCTAssertTrue(pending.waitForExistence(timeout: 5), "No hay una serie pendiente a la vista")
        pending.tap()
        let failure = app.buttons["Al fallo"].firstMatch
        XCTAssertTrue(failure.waitForExistence(timeout: 3), "El menú de la serie no ofrece el tipo")
        capture("03-tipo-de-serie")
        failure.tap()
        // Elegir el tipo cierra la hoja y regresa a la sesión.
        XCTAssertTrue(failure.waitForNonExistence(timeout: 5), "La hoja del tipo de serie no se cerró")
        if skipRest.waitForExistence(timeout: 2) { skipRest.tap() }

        // 4. Revisar y terminar con una nota.
        let exit = app.buttons["Pausar o terminar"]
        XCTAssertTrue(exit.waitForExistence(timeout: 5))
        exit.tap()
        let finish = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Revisar y terminar'")).firstMatch
        XCTAssertTrue(finish.waitForExistence(timeout: 5))
        finish.tap()
        let save = app.buttons["Guardar"]
        if !save.waitForExistence(timeout: 5) {
            // Terminar antes de tiempo pregunta una vez.
            let confirm = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Terminar'")).firstMatch
            if confirm.exists { confirm.tap() }
        }
        XCTAssertTrue(save.waitForExistence(timeout: 5), "No llegó al Fin")
        // La nota es un campo de varios renglones al fondo del Fin (el único donde se escribe).
        let fields = app.descendants(matching: .any).matching(NSPredicate(format: "elementType == %d OR elementType == %d",
                                                                            XCUIElement.ElementType.textView.rawValue,
                                                                            XCUIElement.ElementType.textField.rawValue))
        let note = fields.firstMatch
        for _ in 0..<6 where !(note.exists && note.isHittable) { app.swipeUp() }
        XCTAssertTrue(note.exists, "El Fin no tiene la nota")
        note.tap()
        note.typeText("Prueba de humo")
        capture("04-fin-nota")
        let done = app.buttons.matching(NSPredicate(format: "label == 'Listo' OR label == 'OK'")).firstMatch
        if done.exists { done.tap() }
        scrollTo(save, in: app)
        save.tap()

        // 5. El Historial la tiene.
        let history = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Historial'")).firstMatch
        if !history.waitForExistence(timeout: 5) { goTab("Entrenar", in: app) }
        scrollTo(history, in: app)
        XCTAssertTrue(history.exists, "No está la entrada al Historial")
        history.tap()
        // El Inicio abre el historial por meses; la lista completa, con su buscador, se abre con la lupa de esa hoja.
        let search = app.buttons["Buscar"].firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5), "La hoja del Historial no tiene la lupa")
        search.tap()
        let session = app.buttons.matching(NSPredicate(format: "label CONTAINS ' min · '")).firstMatch
        XCTAssertTrue(session.waitForExistence(timeout: 5), "El Historial está vacío")
        capture("05-historial")
        session.tap()
        // La nota se edita ahí mismo: está en el valor de su campo, más abajo.
        let savedNote = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS 'Prueba de humo' OR value CONTAINS 'Prueba de humo'")).firstMatch
        for _ in 0..<5 where !savedNote.exists { app.swipeUp() }
        XCTAssertTrue(savedNote.exists, "La sesión guardada no trae su nota")
        for _ in 0..<5 { app.swipeDown() }
        capture("06-sesion-pasada")

        // 6. Editar la sesión pasada: una serie más.
        // Editar vive en la hoja ··· de la sesión pasada.
        let sessionOptions = app.buttons["Opciones de la sesión"].firstMatch
        XCTAssertTrue(sessionOptions.waitForExistence(timeout: 5), "La sesión pasada no tiene sus opciones")
        sessionOptions.tap()
        let edit = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Editar'")).firstMatch
        XCTAssertTrue(edit.waitForExistence(timeout: 5), "Las opciones no tienen Editar")
        edit.tap()
        let addSet = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Agregar serie a'")).firstMatch
        XCTAssertTrue(addSet.waitForExistence(timeout: 5), "Editar no ofrece agregar una serie")
        sleep(1) // la hoja todavía sube y el botón se mueve con ella
        addSet.tap()
        let saveSet = app.buttons["Guardar"]
        XCTAssertTrue(saveSet.waitForExistence(timeout: 5), "La serie nueva no abrió su edición")
        capture("07-serie-nueva")
        saveSet.tap()
        // Guardada, vuelve a la lista de Editar o a la sesión pasada.
        let back = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Agregar serie a' OR label == 'Opciones de la sesión'")).firstMatch
        XCTAssertTrue(back.waitForExistence(timeout: 5), "Guardar la serie nueva no volvió a la sesión")
        XCTAssertFalse(saveSet.exists && app.staticTexts.matching(NSPredicate(format: "label ENDSWITH '· nueva'")).firstMatch.exists,
                       "La serie nueva no se guardó")
        capture("08-editada")
        closeSheets(app)

        // 7. Ajustes → Respaldo → Crear respaldo (el selector de archivos del sistema; se cancela).
        goTab("Entrenar", in: app)
        let you = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Tú,'")).firstMatch
        for _ in 0..<3 where !you.exists { app.goBack() }
        XCTAssertTrue(you.waitForExistence(timeout: 5))
        you.tap()
        let settings = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Ajustes'")).firstMatch
        scrollTo(settings, in: app)
        settings.tap()
        let backup = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Respaldo'")).firstMatch
        scrollTo(backup, in: app)
        XCTAssertTrue(backup.exists, "Ajustes no tiene Respaldo")
        backup.tap()
        let create = app.buttons["Crear respaldo"]
        XCTAssertTrue(create.waitForExistence(timeout: 5))
        capture("09-respaldo")
        create.tap()
        // Hasta aquí deja el simulador: el selector de archivos es una vista remota del sistema que la prueba no alcanza a
        // leer. Se revisa que el respaldo se haya armado (sin el aviso de que falló) y, si se ve "Cancelar", se cierra.
        sleep(3)
        XCTAssertFalse(app.staticTexts["No se pudo crear el respaldo. Inténtalo otra vez."].exists, "No se pudo crear el respaldo")
        capture("10-guardar-respaldo")
        let cancel = app.buttons.matching(NSPredicate(format: "label == 'Cancelar' OR label == 'Cancel'")).firstMatch
        if cancel.exists { cancel.tap() }
    }

    // MARK: - Ayudas

    /// El botón principal de la sesión ("Hecha · …", "Hecho el calentamiento", "Elige el peso"…).
    @MainActor
    private func primaryButton(in app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Hecha' OR label BEGINSWITH 'Hecho' OR label == 'Elige el peso'")).firstMatch
    }

    @MainActor
    private func scrollTo(_ element: XCUIElement, in app: XCUIApplication) {
        _ = element.waitForExistence(timeout: 3)
        var tries = 0
        while !(element.exists && element.isHittable), tries < 6 {
            app.swipeUp()
            tries += 1
        }
    }

    /// Cierra las hojas abiertas arrastrándolas desde la manija.
    @MainActor
    private func closeSheets(_ app: XCUIApplication) {
        for _ in 0..<3 where !tab("Entrenar", in: app).isHittable {
            let top = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.07))
            top.press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95)))
            sleep(1)
        }
    }

    @MainActor
    private func tab(_ name: String, in app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label ENDSWITH %@", name)).firstMatch
    }

    @MainActor
    private func goTab(_ name: String, in app: XCUIApplication) {
        let button = tab(name, in: app)
        var tries = 0
        while !(button.exists && button.isHittable), tries < 4 {
            app.swipeDown()
            tries += 1
        }
        if button.exists { button.tap() }
    }

    @MainActor
    private func capture(_ name: String) {
        let shot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        if let dir = ProcessInfo.processInfo.environment["CENIT_CAPTURE_DIR"] ?? ProcessInfo.processInfo.environment["TEST_RUNNER_CENIT_CAPTURE_DIR"] {
            try? shot.pngRepresentation.write(to: URL(fileURLWithPath: dir).appending(path: "humo-\(name).png"))
        }
    }

    /// Cómo vas, de arriba abajo, con los datos de ejemplo: los cuadros mientras aparece y lo que se lee, para comparar dos
    /// versiones. Sin `CENIT_CAPTURE_DIR` solo comprueba que aparece y que no se mueve lo de arriba al llenarse.
    @MainActor
    func testHowYouAreDoingAppearsInPlace() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-cenitScreen", "hoy", "-cenitToday", "2026-10-22", "-AppleLanguages", "(es)", "-AppleLocale", "es_MX"]
        app.launch()
        let dir = ProcessInfo.processInfo.environment["CENIT_CAPTURE_DIR"]
        func save(_ name: String) {
            guard let dir else { return }
            try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: dir).appendingPathComponent("comovas-\(name).png"))
        }
        let start = app.buttons["Empezar"].firstMatch
        XCTAssertTrue(start.waitForExistence(timeout: 15))
        let before = start.frame
        for n in 0..<12 { save(String(format: "llega-%02d", n)) }
        sleep(5)
        XCTAssertEqual(start.frame, before, "la tarjeta de hoy se movió al aparecer Cómo vas")
        for page in 0..<6 {
            save("pagina-\(page)")
            let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8))
            from.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2)),
                       withVelocity: .slow, thenHoldForDuration: 0.6)
            sleep(1)
        }
        XCTAssertTrue(app.buttons["inicio.zona.week"].exists, "Cómo vas no apareció")
        if let dir {
            let texts = app.descendants(matching: .any).allElementsBoundByIndex.map(\.label).filter { !$0.isEmpty }
            try texts.joined(separator: "\n").write(toFile: dir + "/comovas-textos.txt", atomically: true, encoding: .utf8)
        }
    }
}
