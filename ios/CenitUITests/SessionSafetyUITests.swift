import XCTest

/// Los casos de borde de la sesión en el simulador (esquema `CenitUI`): empezar otra rutina con una sesión abierta, la
/// sesión que cruza la medianoche y los entrenamientos vacíos. Con `CENIT_CAPTURE_DIR=/ruta` (o
/// `TEST_RUNNER_CENIT_CAPTURE_DIR`) guarda una captura por paso.
final class SessionSafetyUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    private func launch(_ screen: String, scenario: String? = nil) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-cenitScreen", screen, "-cenitToday", "2026-10-22", "-AppleLanguages", "(es)", "-AppleLocale", "es_MX"]
        if let scenario { app.launchArguments += ["-cenitEscenario", scenario] }
        app.launch()
        return app
    }

    /// Entrenar → «Rutinas» → "Ver todas" → la rutina → su Detalle → "Empezar". Una rutina que no asoma no existe para la
    /// prueba, así que se entra por la lista completa.
    @MainActor
    private func startRoutine(_ name: String, in app: XCUIApplication) {
        tab("Entrenar", in: app).tap()
        app.tapInRoutines("Ver todas")
        let card = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", name)).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 5), "No está la rutina \(name)")
        for _ in 0..<4 where !card.isHittable { app.swipeUp() }
        card.tap()
        let start = app.buttons.matching(NSPredicate(format: "label == 'Empezar'")).firstMatch
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        start.tap()
    }

    @MainActor
    func testStartingAnotherRoutineAsksAndKeepsTheOpenOne() throws {
        let app = launch("hoy-entrenando")
        startRoutine("Tirón A", in: app)
        XCTAssertTrue(app.staticTexts["Tienes Empuje B en curso"].waitForExistence(timeout: 5))
        capture("1-conflicto")
        app.buttons["Terminar y empezar Tirón A"].tap()
        // Ya está la sesión de Tirón A.
        XCTAssertTrue(app.buttons["Pausar o terminar"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Tirón A"].waitForExistence(timeout: 5))
        capture("2-tiron-abierta")
    }

    @MainActor
    func testSessionAcrossMidnightIsRestored() throws {
        let app = launch("hoy", scenario: "medianoche")
        // Al abrir, la sesión de anoche se retoma: abierta o en la mini barra.
        let bar = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Volver a la sesión'")).firstMatch
        let open = app.buttons["Pausar o terminar"]
        for _ in 0..<20 where !open.exists && !bar.exists { sleep(1) }
        XCTAssertTrue(open.exists || bar.exists, "No se retomó la sesión de anoche")
        capture("3-medianoche-minibarra")
        if !open.exists { bar.tap() }
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Avance: 4 de'")).firstMatch
            .waitForExistence(timeout: 5))
        capture("4-medianoche-sesion")
    }

    @MainActor
    func testEmptyRoutineAndEmptyWorkout() throws {
        let app = launch("hoy", scenario: "vacia")
        startRoutine("Rutina vacía", in: app)
        XCTAssertTrue(app.staticTexts["Esta rutina no tiene series de trabajo"].waitForExistence(timeout: 5))
        capture("5-rutina-vacia")
        app.buttons["Editar rutina"].tap()
        XCTAssertTrue(app.textFields.firstMatch.waitForExistence(timeout: 5) || app.staticTexts["Rutina vacía"].exists)
        capture("6-editor")
        app.terminate()

        // Terminar sin ninguna serie: pregunta si se descarta.
        let fresh = launch("hoy")
        startRoutine("Tirón A", in: fresh)
        let exit = fresh.buttons["Pausar o terminar"]
        XCTAssertTrue(exit.waitForExistence(timeout: 5))
        exit.tap()
        let finish = fresh.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Terminar sesión'")).firstMatch
        XCTAssertTrue(finish.waitForExistence(timeout: 5))
        finish.tap()
        XCTAssertTrue(fresh.staticTexts["No registraste series"].waitForExistence(timeout: 5))
        capture("7-sin-series")
        fresh.buttons.matching(NSPredicate(format: "label == 'Descartar'")).firstMatch.tap()
        // La cubierta se cierra (con su animación) y no queda sesión ni mini barra.
        let gone = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: exit)
        wait(for: [gone], timeout: 8)
        XCTAssertFalse(fresh.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH 'Volver a la sesión'")).firstMatch.exists)
        capture("8-descartado")
    }

    /// Con calentamiento, la tarjeta es más alta y la lista bajaba sola: pulso, tiempo y series se iban antes de verse. El
    /// peso y el botón también se ven.
    @MainActor
    private func checkStatsStayOnStart(language: String, locale: String, done: String, largeText: Bool = false) {
        let app = XCUIApplication()
        app.launchArguments = ["-cenitScreen", "hoy", "-cenitToday", "2026-10-22", "-cenitSesion", "YES",
                               "-AppleLanguages", "(\(language))", "-AppleLocale", locale]
        if largeText { app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXXXL"] }
        app.launch()
        let stats = app.descendants(matching: .any)["session.stats.pulse"].firstMatch
        let primary = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", done)).firstMatch
        XCTAssertTrue(primary.waitForExistence(timeout: 25), "No está el botón del calentamiento")
        // Más de lo que esperaba la lista para bajar sola (0.35 s) y lo que dura el movimiento.
        sleep(2)
        capture("empieza-\(language)\(largeText ? "-grande" : "")")
        // Acostado, la lista sí baja a la tarjeta (`staysOnTop`): con letra grande los cuadritos quedan arriba, a un deslizar.
        if !(largeText && ProcessInfo.processInfo.environment["CENIT_CAPTURE_PREFIX"] == "acostado-") {
            XCTAssertTrue(stats.isHittable, "Pulso, tiempo y series no se ven al empezar")
        }
        XCTAssertTrue(primary.isHittable, "El botón no se ve al empezar")
        XCTAssertGreaterThanOrEqual(app.frame.maxY, primary.frame.maxY)
        // Al deslizar se van al encabezado; al regresar, vuelven.
        app.swipeUp()
        XCTAssertTrue(app.descendants(matching: .any)["session.header.clock"].firstMatch.waitForExistence(timeout: 3))
    }

    @MainActor
    func testStatsAreVisibleWhenAWarmupStarts() {
        checkStatsStayOnStart(language: "es", locale: "es_MX", done: "Hecho el calentamiento")
    }

    @MainActor
    func testStatsAreVisibleWhenAWarmupStartsWithLargeText() {
        checkStatsStayOnStart(language: "es", locale: "es_MX", done: "Hecho el calentamiento", largeText: true)
    }

    @MainActor
    func testStatsAreVisibleWhenAWarmupStartsInEnglish() {
        checkStatsStayOnStart(language: "en", locale: "en_US", done: "Warm-up done")
    }

    /// Una pestaña de la barra flotante (su etiqueta lleva el icono y el nombre). Al quitar un ejercicio, el aviso dice cuál
    /// y va sobre el botón: nunca bajo el nombre del que sigue.
    @MainActor
    private func checkRemovedNotice(language: String, locale: String, says: String, undoes: String, done: String) {
        let app = XCUIApplication()
        app.launchArguments = ["-cenitScreen", "ses-quitado", "-cenitToday", "2026-10-22",
                               "-AppleLanguages", "(\(language))", "-AppleLocale", locale]
        app.launch()
        let message = app.staticTexts["session.undo.message"].firstMatch
        let undo = app.buttons["session.undo"].firstMatch
        let primary = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", done)).firstMatch
        XCTAssertTrue(message.waitForExistence(timeout: 25), "El aviso no dice qué se quitó")
        capture("quitado-\(language)")
        XCTAssertTrue(message.label.hasPrefix(says) && message.label.count > says.count + 1, message.label)
        XCTAssertTrue(undo.exists && undo.label.hasSuffix(undoes), undo.label)
        XCTAssertTrue(primary.exists)
        XCTAssertLessThanOrEqual(message.frame.maxY, primary.frame.minY)
        XCTAssertLessThan(abs(message.frame.midY - undo.frame.midY), 4, "El mensaje y la acción van en el mismo renglón")
        XCTAssertLessThan(primary.frame.minY - undo.frame.maxY, 40, "El aviso va junto al botón, no en la tarjeta")
        undo.tap()
        XCTAssertTrue(message.waitForNonExistence(timeout: 5))
    }

    @MainActor
    func testSupersetPartnerAndFooterAgreeWithDone() {
        let app = launch("ses-superserie")
        let partner = app.buttons["session.superset.partner"].firstMatch
        XCTAssertTrue(partner.waitForExistence(timeout: 20))
        XCTAssertTrue(partner.label.contains("Elevaciones laterales") && partner.label.contains("Hecho"), partner.label)
        let footer = app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] 'pasas a fondos'")).firstMatch
        XCTAssertTrue(footer.exists)
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Hecha'")).firstMatch.tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Saltar descanso'")).firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Fondos"].firstMatch.waitForExistence(timeout: 5))
    }

    @MainActor
    func testSupersetOnlyOneNoRestCue() {
        let app = launch("ses-quitado")
        let partner = app.buttons["session.superset.partner"].firstMatch
        XCTAssertTrue(partner.waitForExistence(timeout: 20))
        XCTAssertTrue(partner.label.localizedCaseInsensitiveContains("Sigue face pull, sin descanso"), partner.label)
        XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH[c] 'Sigue face pull'")).allElementsBoundByIndex.contains {
            !partner.frame.intersects($0.frame)
        })
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Hecha'")).firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Face pull"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Saltar descanso'")).firstMatch.exists)
    }

    @MainActor
    func testRemovedExerciseNoticeSaysWhichOne() {
        checkRemovedNotice(language: "es", locale: "es_MX", says: "Quitaste ", undoes: "Deshacer", done: "Hecha")
    }

    @MainActor
    func testRemovedExerciseNoticeSaysWhichOneInEnglish() {
        checkRemovedNotice(language: "en", locale: "en_US", says: "Removed ", undoes: "Undo", done: "Done")
    }

    @MainActor
    private func tab(_ name: String, in app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label ENDSWITH %@", name)).firstMatch
    }

    @MainActor
    private func capture(_ name: String) {
        let shot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        let env = ProcessInfo.processInfo.environment
        if let dir = env["CENIT_CAPTURE_DIR"] ?? env["TEST_RUNNER_CENIT_CAPTURE_DIR"] {
            try? shot.pngRepresentation.write(to: URL(fileURLWithPath: dir).appending(path: "sesion-\(name).png"))
        }
    }
}
