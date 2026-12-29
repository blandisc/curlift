import XCTest

/// La ficha con tres datos bajo el nombre y pestañas Técnica · Progreso · Historial. Se toca de verdad: la pestaña de
/// entrada según de dónde se abre, el paso a Historial y el cambio a Técnica desde el selector.
final class FichaTabsUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    private func launch(_ extra: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-cenitToday", "2026-10-22", "-AppleLanguages", "(es)", "-AppleLocale", "es_MX"] + extra
        app.launch()
        return app
    }

    @MainActor
    private func scrollTo(_ element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<6 where !(element.exists && element.isHittable) { app.swipeUp() }
    }

    @MainActor
    private func record(_ name: String) throws {
        let env = ProcessInfo.processInfo.environment
        if let capture = env["CENIT_CAPTURE_DIR"] ?? env["TEST_RUNNER_CENIT_CAPTURE_DIR"] {
            let file = URL(fileURLWithPath: capture).appendingPathComponent(name + ".png")
            try XCUIScreen.main.screenshot().pngRepresentation.write(to: file)
        }
    }

    /// El Inicio ya no lleva «+»: registrar vive en Historial y crear, en Tus rutinas.
    @MainActor
    func testLogFromHistory() {
        let app = launch(["-cenitScreen", "hoy", "-cenitRuta", "historial"])
        let log = app.buttons["Registrar una sesión"].firstMatch
        XCTAssertTrue(log.waitForExistence(timeout: 15))
        log.tap()
        XCTAssertTrue(app.buttons["Revisar sesión"].firstMatch.waitForExistence(timeout: 8))
    }

    @MainActor
    func testFirstDayRoutine() throws {
        let app = launch(["-cenitScreen", "primer-hoy"])
        let start = app.buttons["hoy.primeraRutina"].firstMatch
        XCTAssertTrue(start.waitForExistence(timeout: 20))
        XCTAssertTrue(start.isHittable)
        try record("primer-dia")
        start.tap()
        XCTAssertTrue(app.buttons["Guardar"].firstMatch.waitForExistence(timeout: 10))
    }

    @MainActor
    func testCreateExerciseCancelTarget() {
        let app = launch(["-cenitScreen", "nuevo-ejercicio"])
        let cancel = app.buttons["ejercicio.cancelar"].firstMatch
        let save = app.buttons["ejercicio.guardar"].firstMatch
        XCTAssertTrue(cancel.waitForExistence(timeout: 15))
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        for button in [cancel, save] {
            XCTAssertGreaterThanOrEqual(button.frame.height, 44)
            XCTAssertTrue(button.isHittable)
        }
        XCTAssertGreaterThanOrEqual(min(cancel.frame.minY, save.frame.minY), 24)
        XCTAssertFalse(cancel.frame.intersects(save.frame))
        cancel.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2)).tap()
        let keep = app.buttons["Seguir editando"].firstMatch
        XCTAssertTrue(keep.waitForExistence(timeout: 5))
        keep.tap()
        XCTAssertTrue(keep.waitForNonExistence(timeout: 5))
        XCTAssertTrue(cancel.isHittable)
        XCTAssertTrue(save.isEnabled)
        save.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2)).tap()
        XCTAssertTrue(save.waitForNonExistence(timeout: 8))
    }

    @MainActor
    func testLibraryFilterSpacing() {
        let app = launch(["-cenitScreen", "biblioteca"])
        XCTAssertTrue(app.buttons["Ejercicios"].firstMatch.waitForExistence(timeout: 12))
        app.buttons["Ejercicios"].firstMatch.tap()
        let mine = app.buttons["Tuyos"].firstMatch
        XCTAssertTrue(mine.waitForExistence(timeout: 12))
        func checkHeading(_ label: String) {
            let heading = app.staticTexts[label].firstMatch
            XCTAssertTrue(heading.waitForExistence(timeout: 5))
            let gap = heading.frame.minY - mine.frame.maxY
            XCTAssertGreaterThanOrEqual(gap, 0)
            XCTAssertLessThan(gap, mine.frame.height, label)
        }
        checkHeading("Los que más haces")
        mine.tap()
        checkHeading("Solo los que ya hiciste o creaste")
        mine.tap()
        checkHeading("Los que más haces")
    }

    @MainActor
    func testFromLibraryOpensProgressAndSwitchesToHistory() {
        let app = launch(["-cenitScreen", "ficha-biblioteca"])
        let progress = app.descendants(matching: .any)["ficha.progreso"]
        XCTAssertTrue(progress.waitForExistence(timeout: 10), "Desde la Biblioteca abre en Progreso")
        let history = app.buttons["Historial"].firstMatch
        XCTAssertTrue(history.waitForExistence(timeout: 5))
        scrollTo(history, in: app)
        history.tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] '15 oct'"))
            .firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(progress.exists)
        let technique = app.buttons["Técnica"].firstMatch
        scrollTo(technique, in: app)
        technique.tap()
        XCTAssertTrue(app.descendants(matching: .any)["ficha.tecnica"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testBackFromAlternativeKeepsTechnique() throws {
        let app = launch(["-cenitScreen", "ficha-biblioteca"])
        let parent = app.buttons["ficha.atras.incline-db-press"].firstMatch
        XCTAssertTrue(parent.waitForExistence(timeout: 25))
        let technique = app.buttons["Técnica"].firstMatch
        scrollTo(technique, in: app)
        technique.tap()
        let alternative = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'ficha.alternativa.'")).firstMatch
        scrollTo(alternative, in: app)
        XCTAssertTrue(alternative.isHittable)
        let key = String(alternative.identifier.dropFirst("ficha.alternativa.".count))
        try record("alternativas")
        alternative.tap()
        let back = app.buttons["ficha.atras." + key].firstMatch
        XCTAssertTrue(back.waitForExistence(timeout: 10))
        XCTAssertTrue(back.isHittable)
        try record("alternativa")
        back.tap()
        XCTAssertTrue(back.waitForNonExistence(timeout: 8))
        XCTAssertTrue(app.descendants(matching: .any)["ficha.tecnica"].waitForExistence(timeout: 8))
        let original = app.buttons["ficha.alternativa." + key].firstMatch
        XCTAssertTrue(original.waitForExistence(timeout: 8))
        XCTAssertTrue(original.isHittable)
        try record("regreso")

        // El gesto del sistema también debe permitir volver a abrir la misma alternativa.
        original.tap()
        XCTAssertTrue(back.waitForExistence(timeout: 8))
        let edge = app.coordinate(withNormalizedOffset: CGVector(dx: 0.005, dy: 0.55))
        edge.press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.86, dy: 0.55)))
        XCTAssertTrue(back.waitForNonExistence(timeout: 8))
        XCTAssertTrue(original.waitForExistence(timeout: 8))
        original.tap()
        XCTAssertTrue(back.waitForExistence(timeout: 8))
        back.tap()
        XCTAssertTrue(original.waitForExistence(timeout: 8))
    }

    /// Regresar de una pantalla que se abrió encima de otra quita solo esa: con la flecha, tocándola dos veces seguidas y deslizando
    /// desde la orilla. Con `CENIT_PLIEGA=<archivo>`, además abre y cierra el Duo estando adentro: escribe ahí «pliega» y quien
    /// corre la prueba mueve la bisagra y escribe «listo».
    @MainActor
    func testReturningOnlyLeavesTheTopPage() throws {
        func starts(_ prefix: String, _ app: XCUIApplication) -> XCUIElement {
            app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ OR identifier BEGINSWITH %@", prefix, prefix)).firstMatch
        }
        struct Place { let name: String, arguments: [String], tab: String?, opens: String, ready: String }
        let places = [
            Place(name: "alternativa", arguments: ["-cenitScreen", "ficha-biblioteca"], tab: "Técnica", opens: "ficha.alternativa.", ready: "ficha.atras.incline-db-press"),
            Place(name: "récords", arguments: ["-cenitScreen", "ficha-biblioteca"], tab: "Progreso", opens: "Récord", ready: "ficha.atras.incline-db-press"),
            Place(name: "historial", arguments: ["-cenitScreen", "hoy", "-cenitRuta", "historial"], tab: nil, opens: "historial.sesion", ready: "Registrar una sesión"),
        ]
        let hinge = ProcessInfo.processInfo.environment["CENIT_PLIEGA"].map { URL(fileURLWithPath: $0) }
        for place in places {
            let app = launch(place.arguments)
            XCTAssertTrue(starts(place.ready, app).waitForExistence(timeout: 25), place.name)
            if let tab = place.tab {
                scrollTo(app.buttons[tab].firstMatch, in: app)
                app.buttons[tab].firstMatch.tap()
            }
            // El renglón que abre es la señal de la pantalla de abajo: el encabezado de la ficha se va al bajar. Se busca por su
            // texto exacto, porque la alternativa abierta también lista alternativas.
            let first = starts(place.opens, app)
            scrollTo(first, in: app)
            XCTAssertTrue(first.isHittable, "\(place.name): no hay qué abrir")
            let row = app.buttons.matching(NSPredicate(format: "identifier == %@ AND label == %@", first.identifier, first.label)).firstMatch
            for lap in 1...3 {
                for way in ["flecha", "dos toques", "orilla"] + (hinge == nil ? [] : ["bisagra"]) {
                    let step = "\(place.name), \(way), vuelta \(lap)"
                    scrollTo(row, in: app)
                    XCTAssertTrue(row.isHittable, "\(step): no hay qué abrir")
                    row.tap()
                    XCTAssertTrue(row.waitForNonExistence(timeout: 8), "\(step): no abrió")
                    Thread.sleep(forTimeInterval: 0.6)
                    if way == "bisagra", let hinge {
                        try "pliega".write(to: hinge, atomically: true, encoding: .utf8)
                        let end = Date().addingTimeInterval(60)
                        while (try? String(contentsOf: hinge, encoding: .utf8))?.hasPrefix("listo") != true, Date() < end { Thread.sleep(forTimeInterval: 0.3) }
                        Thread.sleep(forTimeInterval: 1)
                    }
                    let back = app.buttons.matching(NSPredicate(format: "label == 'Atrás' OR identifier BEGINSWITH 'ficha.atras.'")).firstMatch
                    XCTAssertTrue(back.waitForExistence(timeout: 5), "\(step): no hay flecha")
                    switch way {
                    case "orilla":
                        app.coordinate(withNormalizedOffset: CGVector(dx: 0.005, dy: 0.55))
                            .press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.86, dy: 0.55)))
                    case "dos toques": back.doubleTap()
                    default: back.tap()
                    }
                    XCTAssertTrue(row.waitForExistence(timeout: 8), "\(step): no regresó, o regresó de más")
                    Thread.sleep(forTimeInterval: 1)
                    XCTAssertTrue(row.isHittable, "\(step): regresó dos pantallas")
                }
            }
            app.terminate()
        }
    }

    @MainActor
    func testDoubleTapDuringRest() throws {
        let app = launch(["-cenitScreen", "ses-rir"])
        let good = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Bien,'")).firstMatch
        XCTAssertTrue(good.waitForExistence(timeout: 25))
        good.doubleTap()
        let chosen = app.staticTexts["session.effort.chosen"].firstMatch
        XCTAssertTrue(chosen.waitForExistence(timeout: 4))
        XCTAssertEqual(chosen.label, "Bien")
        let skip = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Saltar descanso'")).firstMatch
        XCTAssertTrue(skip.isHittable)
        try record("doble-esfuerzo")
        skip.tap()
        XCTAssertTrue(skip.waitForNonExistence(timeout: 5))
    }

    @MainActor
    func testCompletedWithoutTemplate() throws {
        let app = launch(["-cenitScreen", "hoy", "-cenitHoy", "hecho-sin-rutina"])
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Hecho hoy'")).firstMatch.waitForExistence(timeout: 25))
        XCTAssertTrue(app.staticTexts["Empuje B"].firstMatch.exists)
        let summary = app.buttons["Ver resumen"].firstMatch
        XCTAssertTrue(summary.isHittable)
        try record("hecho-sin-plantilla")
        summary.tap()
        let again = app.buttons["Repetir esta sesión"].firstMatch
        scrollTo(again, in: app)
        XCTAssertTrue(again.isHittable)
    }

    @MainActor
    func testLateProgram() throws {
        let app = launch(["-cenitScreen", "programa", "-cenitProgramaAtrasado"])
        let start = app.buttons["Empezar Pierna"].firstMatch
        XCTAssertTrue(start.waitForExistence(timeout: 20))
        XCTAssertTrue(start.isHittable)
        try record("programa-atrasado")
        start.tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] 'Sentadilla'")).firstMatch.waitForExistence(timeout: 8))
    }

    @MainActor
    func testLargeSharePreview() throws {
        let app = launch(["-cenitScreen", "compartir", "-AppleInterfaceStyle", "Light",
                          "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        let card = app.descendants(matching: .any)["compartir.tarjeta"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 30))
        let text = app.buttons["Texto"].firstMatch
        let image = app.buttons["Imagen"].firstMatch
        let share = app.buttons["Compartir imagen"].firstMatch
        XCTAssertTrue(share.isHittable && text.isHittable && image.isHittable)
        XCTAssertGreaterThanOrEqual(text.frame.height, 43)
        XCTAssertLessThanOrEqual(text.frame.maxY, card.frame.minY)
        XCTAssertTrue(image.isSelected)
        XCTAssertFalse(text.isSelected)
        try record("clara-imagen")
        if card.frame.maxY > share.frame.minY {
            app.swipeUp()
            XCTAssertLessThanOrEqual(card.frame.maxY, share.frame.minY)
            XCTAssertTrue(share.isHittable)
            if !text.isHittable { app.swipeDown() }
        }
        text.tap()
        let message = app.descendants(matching: .any)["compartir.mensaje"].firstMatch
        XCTAssertTrue(message.waitForExistence(timeout: 6))
        let send = app.buttons["Compartir texto"].firstMatch
        XCTAssertTrue(send.isHittable)
        XCTAssertTrue(text.isSelected)
        XCTAssertFalse(image.isSelected)
        XCTAssertTrue(message.label.contains("Hecho con Curlift"))
        try record("clara-texto")
        if message.frame.maxY > send.frame.minY {
            for _ in 0..<4 where message.frame.maxY > send.frame.minY {
                app.swipeUp()
            }
            XCTAssertLessThanOrEqual(message.frame.maxY, send.frame.minY)
            XCTAssertTrue(send.isHittable)
            try record("clara-pie")
            app.swipeDown()
        }
        for _ in 0..<3 where !image.isHittable { app.swipeDown() }
        image.tap()
        XCTAssertTrue(card.waitForExistence(timeout: 6))
        app.closeSheet(titled: "Compartir")
        XCTAssertTrue(card.waitForNonExistence(timeout: 6))
    }

    @MainActor
    func testPrivateSharePreview() throws {
        let app = launch(["-cenitScreen", "fin"])
        let share = app.buttons["Compartir"].firstMatch
        XCTAssertTrue(share.waitForExistence(timeout: 20))
        share.tap()
        let image = app.buttons["Compartir imagen"].firstMatch
        let text = app.buttons["Compartir texto"].firstMatch
        let card = app.descendants(matching: .any)["compartir.tarjeta"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        XCTAssertTrue(image.waitForExistence(timeout: 10))
        XCTAssertTrue(image.wait(for: \.isEnabled, toEqual: true, timeout: 8))
        XCTAssertTrue(image.isHittable)
        XCTAssertGreaterThanOrEqual(card.frame.minY, app.buttons["Texto"].firstMatch.frame.maxY)
        XCTAssertFalse(text.exists)
        try record("compartir")
        app.buttons["Texto"].firstMatch.tap()
        let message = app.descendants(matching: .any)["compartir.mensaje"].firstMatch
        XCTAssertTrue(message.waitForExistence(timeout: 6))
        XCTAssertTrue(message.label.contains("Empuje B") && message.label.contains("Press banca"))
        XCTAssertFalse(message.label.contains("lpm"))
        XCTAssertEqual(message.label.components(separatedBy: "Press banca").count, 2)
        XCTAssertTrue(message.label.hasSuffix("Hecho con Curlift"))
        XCTAssertTrue(message.label.contains("más que la vez pasada"))
        XCTAssertTrue(text.isHittable && text.isEnabled)
        XCTAssertFalse(image.exists)
        try record("compartir-texto")
        let gap = text.frame.minY - message.frame.maxY
        app.buttons["Imagen"].firstMatch.tap()
        XCTAssertTrue(card.waitForExistence(timeout: 6))
        XCTAssertTrue(image.isHittable && image.isEnabled)
        app.buttons["Texto"].firstMatch.tap()
        XCTAssertTrue(message.waitForExistence(timeout: 6))
        XCTAssertEqual(text.frame.minY - message.frame.maxY, gap, accuracy: 3)
        app.buttons["Imagen"].firstMatch.tap()
        XCTAssertTrue(card.waitForExistence(timeout: 6))
        app.closeSheet(titled: "Compartir")
        XCTAssertTrue(card.waitForNonExistence(timeout: 6))
    }

    /// La primera vez se acepta ahí mismo; luego el reproductor mide 200 × 200 o más y nada lo tapa, también con letra grande.
    @MainActor
    func testYouTubeAsksOnceAndThePlayerIsUncovered() throws {
        for (name, extra) in [("normal", [String]()), ("grande", ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"])] {
            let start = ["-cenitScreen", "ficha-sesion"] + extra
            let app = launch(start + ["-videos.youtube.aceptado", "<false/>"])
            let accept = app.buttons["ficha.aceptarVideos"].firstMatch
            XCTAssertTrue(accept.waitForExistence(timeout: 20))
            XCTAssertTrue(accept.isHittable, "Se ve y se toca sin desplazar el recuadro: " + name)
            XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Reproducir video de técnica'")).firstMatch.exists)
            try record("video-aceptar-" + name)
            app.terminate()
            let after = launch(start + ["-videos.youtube.aceptado", "<true/>"])
            let play = after.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Reproducir video de técnica'")).firstMatch
            XCTAssertTrue(play.waitForExistence(timeout: 20))
            XCTAssertFalse(after.buttons["ficha.aceptarVideos"].exists)
            play.tap()
            let player = after.webViews.firstMatch
            XCTAssertTrue(player.waitForExistence(timeout: 20))
            XCTAssertGreaterThanOrEqual(player.frame.width, 200)
            XCTAssertGreaterThanOrEqual(player.frame.height, 199.5)
            let notice = after.descendants(matching: .any)["ficha.avisoYouTube"].firstMatch
            XCTAssertTrue(notice.exists)
            XCTAssertFalse(player.frame.intersects(notice.frame), "El aviso va debajo, no encima")
            sleep(8) // que cargue, para la foto
            try record("video-reproductor-" + name)
            after.terminate()
        }
    }

    @MainActor
    func testVideoRetryAfterFailure() throws {
        let app = launch(["-cenitScreen", "ficha-sesion", "-cenitVideoError", "-videos.youtube.aceptado", "<true/>"])
        let play = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Reproducir video de técnica'")).firstMatch
        XCTAssertTrue(play.waitForExistence(timeout: 20))
        play.tap()
        let retry = app.buttons["Reintentar"].firstMatch
        XCTAssertTrue(retry.waitForExistence(timeout: 20))
        XCTAssertTrue(app.buttons["Abrir en YouTube"].firstMatch.isHittable)
        try record("video-error")
        retry.tap()
        XCTAssertTrue(retry.waitForNonExistence(timeout: 3))
        XCTAssertTrue(retry.waitForExistence(timeout: 20))
        XCTAssertTrue(app.descendants(matching: .any)["ficha.tecnica"].exists)
    }

    @MainActor
    func testFromSessionOpensTechnique() {
        let app = launch(["-cenitScreen", "ficha-sesion"])
        XCTAssertTrue(app.descendants(matching: .any)["ficha.tecnica"].waitForExistence(timeout: 10), "Desde la sesión abre en Técnica")
    }

    @MainActor
    func testNeverDoneShowsOneLine() {
        let app = launch(["-cenitScreen", "ficha-biblioteca", "-cenitFichaKey", "decline-press"])
        XCTAssertTrue(app.staticTexts["ficha.sinDatos"].waitForExistence(timeout: 10), "Sin sesiones: una línea, no tres datos vacíos")
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Récord'")).firstMatch.exists)
    }

    /// El centro del buscador debe recibir el toque aunque la barra de pestañas esté visible.
    /// El Duo cerrado puede presentar primero una lupa en la columna lateral.
    @MainActor
    private func search(_ screen: String, query: String, shelf: String? = nil) {
        let app = launch(["-cenitScreen", screen])
        if let shelf {
            XCTAssertTrue(app.buttons[shelf].firstMatch.waitForExistence(timeout: 8), shelf)
            app.buttons[shelf].firstMatch.tap()
        }
        let field = app.searchFields.firstMatch
        if !field.waitForExistence(timeout: 8) || !field.isHittable {
            let icon = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Buscar'")).firstMatch
            XCTAssertTrue(icon.waitForExistence(timeout: 3), screen)
            icon.tap()
        }
        XCTAssertTrue(field.waitForExistence(timeout: 5), screen)
        for tab in app.tabBars.buttons.allElementsBoundByIndex where tab.isHittable {
            XCTAssertFalse(tab.frame.intersects(field.frame), "La pestaña \(tab.label) tapa la búsqueda en \(screen)")
        }
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        field.typeText(query)
        // La instantánea de accesibilidad puede reflejar todavía un prefijo al volver typeText.
        let complete = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", query), object: field)
        XCTAssertEqual(XCTWaiter.wait(for: [complete], timeout: 5), .completed, screen)
        XCTAssertEqual(field.value as? String, query, screen)
    }

    @MainActor
    func testSearchLibrary() { search("biblioteca", query: "press", shelf: "Ejercicios") }

    @MainActor
    func testSearchHistory() { search("historial", query: "empuje") }

    @MainActor
    func testSearchPrograms() { search("biblioteca", query: "fuerza") }

    /// Que VoiceOver reciba la etiqueta entera no demuestra que se vea. Comprobar también
    /// el recorte visual en los dos grupos y que cada botón cambia la elección.
    @MainActor
    func testExerciseOptionsAreReadableAndSelectable() throws {
        let app = launch(["-cenitScreen", "nuevo-ejercicio"])
        XCTAssertTrue(app.buttons["Mancuernas"].firstMatch.waitForExistence(timeout: 10))
        for group in [["Barra", "Mancuernas", "Máquina", "Con tu peso", "Otro"],
                      ["Peso y reps", "Solo reps", "Tiempo", "Peso y tiempo"]] {
            for name in group {
                let option = app.buttons[name].firstMatch
                let neededScroll = !option.exists || !option.isHittable
                scrollTo(option, in: app)
                XCTAssertTrue(option.isHittable, name)
                if neededScroll || name == group.first {
                    try app.performAccessibilityAudit(for: .textClipped)
                }
                option.tap()
                XCTAssertTrue(option.isSelected, name)
            }
        }
        let hint = app.staticTexts["Para paseo del granjero, trineo o plancha con peso: cada serie guarda peso y segundos."]
        scrollTo(hint, in: app)
        XCTAssertTrue(hint.waitForExistence(timeout: 3))
    }

    @MainActor
    func testStrengthOpensAndChangesPeriodFromTraining() throws {
        let app = launch(["-cenitScreen", "entrenar", "-cenitScroll", "como-vas", "-cenitFicha", "strength"])
        let picker = app.segmentedControls.firstMatch
        XCTAssertTrue(picker.waitForExistence(timeout: 8))
        let month = picker.buttons["1M"]
        let year = picker.buttons["1A"]
        XCTAssertTrue(month.exists && year.exists)
        month.tap()
        XCTAssertTrue(month.isSelected)
        year.tap()
        XCTAssertTrue(year.isSelected)
        try record("tu-fuerza-un-ano")
    }

    @MainActor
    func testStartUsesTheWatchAndPhoneOnlyIsTheAlternative() throws {
        let args = ["-cenitScreen", "rutina", "-cenitMostrarInicioReloj", "YES"]
        let done = NSPredicate(format: "label BEGINSWITH 'Hecha'")
        for name in ["Solo en el iPhone", "Empezar"] {
            let app = launch(args)
            XCTAssertTrue(app.buttons["Empezar"].firstMatch.waitForExistence(timeout: 12))
            // Dejar el reloj fuera vive en el menú, no junto a Empezar.
            XCTAssertFalse(app.buttons["Solo en el iPhone"].firstMatch.exists)
            if name != "Empezar" { app.buttons["Más opciones de la rutina"].firstMatch.tap() }
            let button = app.buttons[name].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 5))
            if name == "Empezar" { try record("inicio-con-reloj") }
            button.tap()
            XCTAssertTrue(app.buttons.matching(done).firstMatch.waitForExistence(timeout: 12))
            app.terminate()
        }
    }

    @MainActor
    func testSessionHeaderButtonsClearTheTopEdge() {
        let app = launch(["-cenitScreen", "ses-encurso"])
        var previous: CGRect?
        for name in ["Pausar o terminar", "Bajar la sesión", "Plan de la sesión"] {
            let button = app.buttons[name].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 10), name)
            XCTAssertTrue(button.isHittable, name)
            XCTAssertGreaterThan(button.frame.minY, app.frame.minY, name)
            if ProcessInfo.processInfo.environment["CENIT_DUO_HEADER_ORIGINAL"] == "1" {
                XCTAssertLessThan(button.frame.minY - app.frame.minY, 60, name)
            }
            if let previous { XCTAssertFalse(previous.intersects(button.frame), name) }
            previous = button.frame
        }
        app.buttons["Pausar o terminar"].firstMatch.tap()
        let discard = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Descartar la sesión'")).firstMatch
        XCTAssertTrue(discard.waitForExistence(timeout: 8), app.debugDescription)
    }

    @MainActor
    func testRegisterSessionCanChooseEmptyAndReachDuration() throws {
        let app = launch(["-cenitScreen", "historial-registrar"])
        let empty = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Vacía'")).firstMatch
        XCTAssertTrue(empty.waitForExistence(timeout: 15))
        scrollTo(empty, in: app)
        empty.tap()
        XCTAssertTrue(empty.isSelected)
        // SwiftUI expone el valor ajustable como control genérico o deslizador según el sistema.
        let duration = app.descendants(matching: .any).matching(
            NSPredicate(format: "label == %@ AND elementType != %ld", "Duró", XCUIElement.ElementType.staticText.rawValue)
        ).firstMatch
        let submit = app.buttons["Revisar sesión"].firstMatch
        XCTAssertTrue(submit.waitForExistence(timeout: 5))
        for _ in 0..<4 {
            if duration.exists && duration.isHittable && duration.frame.maxY < submit.frame.minY { break }
            app.swipeDown()
        }
        XCTAssertTrue(duration.waitForExistence(timeout: 3))
        XCTAssertTrue(duration.isHittable)
        XCTAssertLessThan(duration.frame.maxY, submit.frame.minY)
        XCTAssertTrue(submit.isHittable)
        XCTAssertTrue(submit.isEnabled)
        submit.tap()
        XCTAssertTrue(app.buttons["Registrar"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Sin series. Agrega los ejercicios después de registrar."].exists)
        app.buttons["Volver a editar"].tap()
        XCTAssertTrue(submit.waitForExistence(timeout: 5))
        scrollTo(empty, in: app)
        XCTAssertTrue(empty.isSelected)
    }

    @MainActor
    func testEditFocusAfterScrolling() throws {
        let app = launch(["-cenitScreen", "ses-teclado"])
        let weight = app.buttons["Cambiar peso"].firstMatch
        let reps = app.buttons["Cambiar repeticiones"].firstMatch
        let undo = app.buttons["Deshacer"].firstMatch
        XCTAssertTrue(undo.waitForExistence(timeout: 25))
        let ruler = app.buttons["Regla"].firstMatch
        XCTAssertTrue(ruler.waitForExistence(timeout: 5))
        XCTAssertTrue(weight.isSelected)
        let scroll = app.scrollViews.firstMatch
        let start = scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.12, dy: 0.32))
        let initialY = weight.frame.minY
        // La sesión abre hasta arriba, con los cuadritos a la vista; se desliza hacia arriba.
        start.press(forDuration: 0.1, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -70)), withVelocity: .slow, thenHoldForDuration: 0.2)
        XCTAssertGreaterThan(initialY - weight.frame.minY, 10)
        XCTAssertTrue(weight.isHittable && weight.isSelected)
        XCTAssertFalse(reps.isSelected)
        XCTAssertTrue(ruler.exists && reps.isHittable)
        XCTAssertGreaterThan(initialY - weight.frame.minY, 10)
        try record("foco-peso")
        reps.tap()
        XCTAssertTrue(reps.isHittable && reps.isSelected)
        XCTAssertFalse(weight.isSelected)
        XCTAssertTrue(ruler.waitForNonExistence(timeout: 4))
        XCTAssertTrue(app.buttons["Teclado"].firstMatch.exists)
        try record("foco-reps")
        undo.tap()
        XCTAssertTrue(undo.waitForNonExistence(timeout: 5))
        XCTAssertFalse(weight.isSelected || reps.isSelected)
    }
}
