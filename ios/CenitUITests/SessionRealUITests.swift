import XCTest

/// Una sesión completa como usuario nuevo, sin datos de demo (`-cenitFresh YES`): Primer día → Cuerpo completo A → todas las
/// series → Fin → la segunda sesión. Revisa que el peso anotado siga en las series que vienen, que el descanso se vea
/// y que la segunda vez proponga lo de la vez pasada. Esquema `CenitUI`. Con `CENIT_CAPTURE_DIR=/ruta` (o
/// `TEST_RUNNER_CENIT_CAPTURE_DIR`) guarda una captura por paso.
final class SessionRealUITests: XCTestCase {
    override func setUp() {
        // `CENIT_SOFT` sigue después de un fallo (para sacar las capturas de "antes").
        continueAfterFailure = ProcessInfo.processInfo.environment["CENIT_SOFT"] != nil
    }

    @MainActor
    func testReviewEarlierExercise() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-cenitScreen", "ses-encurso", "-cenitToday", "2026-10-22", "-AppleLanguages", "(es)", "-AppleLocale", "es_MX"]
        app.launch()
        let prior = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'session.row.'")).firstMatch
        XCTAssertTrue(prior.waitForExistence(timeout: 15))
        if !prior.isHittable { app.scrollViews.firstMatch.swipeDown() }
        prior.tap()
        let done = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] 'toca para editar'")).firstMatch
        XCTAssertTrue(done.waitForExistence(timeout: 8))
        capture("series-anteriores")
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Cambiar por otro'")).firstMatch.exists)
        XCTAssertFalse(app.buttons["Quitar"].exists)
        done.tap()
        XCTAssertTrue(app.buttons["Guardar"].firstMatch.waitForExistence(timeout: 8))
    }

    @MainActor
    func testEditCompletedFromMenu() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-cenitScreen", "ses-menu", "-cenitToday", "2026-10-22", "-AppleLanguages", "(es)", "-AppleLocale", "es_MX"]
        app.launch()
        let done = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] 'toca para editar'")).firstMatch
        XCTAssertTrue(done.waitForExistence(timeout: 15))
        capture("menu-series")
        done.tap()
        let effort = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Duro,'")).firstMatch
        XCTAssertTrue(effort.waitForExistence(timeout: 8))
        // XCTest puede marcar un control como tocable aunque esté detrás del pie fijo.
        let save = app.buttons["Guardar"].firstMatch
        XCTAssertTrue(save.waitForExistence(timeout: 6))
        if !effort.isHittable || effort.frame.maxY >= save.frame.minY {
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.62))
            let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.22))
            start.press(forDuration: 0.1, thenDragTo: end)
        }
        capture("editar-serie")
        XCTAssertLessThan(effort.frame.maxY, save.frame.minY)
        let initial = effort.isSelected
        effort.tap()
        XCTAssertNotEqual(initial, effort.isSelected)
        app.buttons["Guardar"].firstMatch.tap()
        let options = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'Opciones de Press inclinado'")).firstMatch
        XCTAssertTrue(options.waitForExistence(timeout: 8))
        options.tap()
        XCTAssertTrue(done.waitForExistence(timeout: 6))
        done.tap()
        XCTAssertTrue(effort.waitForExistence(timeout: 6))
        XCTAssertNotEqual(initial, effort.isSelected)
    }

    @MainActor
    func testDecimalAndSingleRest() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-cenitFresh", "YES", "-cenitHoyEs", "2026-12-28", "-cenitAvisoDescansoPreguntado", "NO", "-AppleLanguages", "(es)", "-AppleLocale", "es_MX"]
        app.launch()
        onboard(app)
        let primary = primaryButton(in: app)
        XCTAssertTrue(primary.waitForExistence(timeout: 15))
        XCTAssertEqual(primary.label, "Elige el peso")
        primary.tap()
        XCTAssertTrue(app.buttons["Decimal"].waitForExistence(timeout: 8))
        for key in ["1", "2", "Decimal", "5"] {
            let button = app.buttons[key].firstMatch
            XCTAssertTrue(button.isHittable)
            button.tap()
            if key == "Decimal" { capture("separador") }
        }
        capture("decimal")
        let label = primary.label.replacingOccurrences(of: ",", with: ".")
        XCTAssertTrue(label.hasPrefix("Hecha · 12.5 kg ·"), label)
        primary.tap()
        let skip = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Saltar descanso'")).firstMatch
        XCTAssertTrue(skip.waitForExistence(timeout: 8))
        let clock = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'quedan'")).firstMatch
        XCTAssertTrue(clock.waitForExistence(timeout: 8))
        func seconds(_ label: String) throws -> Int {
            let time = try XCTUnwrap(label.split(separator: " ").first)
            let parts = time.split(separator: ":")
            XCTAssertEqual(parts.count, 2, label)
            let minutes = try XCTUnwrap(parts.first)
            let remainder = try XCTUnwrap(parts.last)
            return try XCTUnwrap(Int(minutes)) * 60 + XCTUnwrap(Int(remainder))
        }
        let previous = clock.label
        capture("descanso")
        let ticking = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label != %@", previous), object: clock)
        XCTAssertEqual(XCTWaiter.wait(for: [ticking], timeout: 8), .completed)
        XCTAssertLessThan(try seconds(clock.label), try seconds(previous))
        let exercise = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Cómo se hace Sentadilla con copa'")).firstMatch
        let hard = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Duro,'")).firstMatch
        XCTAssertTrue(hard.isHittable)
        hard.tap()
        // La respuesta dura 1,2 s. La primera consulta de waitForExistence llega pasado un segundo.
        let chosen = app.staticTexts["session.effort.chosen"]
        let deadline = Date().addingTimeInterval(1)
        while !chosen.exists && Date() < deadline { RunLoop.current.run(until: Date().addingTimeInterval(0.05)) }
        XCTAssertEqual(chosen.label, "Duro")
        capture("esfuerzo")
        capture("aviso")
        XCTAssertTrue(chosen.waitForNonExistence(timeout: 6))
        // El reloj circular ocupa el centro. Desplazar la lista para que la figura no quede bajo la barra.
        let list = app.scrollViews.firstMatch
        if !exercise.isHittable || exercise.frame.minY < clock.frame.height / 2 {
            list.swipeDown()
        }
        XCTAssertTrue(exercise.isHittable)
        try XCTUnwrap(exercise.label.range(of: "Sentadilla con copa"))
        capture("descanso-cabecera")
        let beforeDetail = clock.label
        exercise.tap()
        XCTAssertTrue(app.descendants(matching: .any)["ficha.tecnica"].waitForExistence(timeout: 8))
        capture("tecnica")
        app.closeSheet(titled: "Sentadilla con copa")
        XCTAssertTrue(skip.waitForExistence(timeout: 8))
        XCTAssertLessThan(try seconds(clock.label), try seconds(beforeDetail))
        XCTAssertTrue(skip.isHittable)
        skip.tap()
        XCTAssertTrue(skip.waitForNonExistence(timeout: 8))
        XCTAssertTrue(primary.waitForExistence(timeout: 8))
        XCTAssertTrue(primary.label.replacingOccurrences(of: ",", with: ".").hasPrefix("Hecha · 12.5 kg ·"), primary.label)
        let second = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] 'serie 2 de 3'")).firstMatch
        XCTAssertTrue(second.waitForExistence(timeout: 6))
        capture("segunda")
    }

    @MainActor
    func testFullSessionWithoutDemoData() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-cenitFresh", "YES", "-cenitHoyEs", "2026-12-28", "-AppleLanguages", "(es)", "-AppleLocale", "es_MX"]
        app.launch()
        onboard(app)

        // El paso Tu plan materializa la rutina con «Empezar ahora».
        let primary = primaryButton(in: app)
        XCTAssertTrue(primary.waitForExistence(timeout: 10))
        capture("01-inicio")
        XCTAssertEqual(primary.label, "Elige el peso", "La sesión nueva debe pedir la primera carga")
        primary.tap()
        XCTAssertTrue(app.buttons["Decimal"].waitForExistence(timeout: 5))
        for key in ["1", "2", "Decimal", "5"] { app.buttons[key].firstMatch.tap() }
        capture("02-teclado")
        XCTAssertTrue(primary.label.replacingOccurrences(of: ",", with: ".").hasPrefix("Hecha · 12.5 kg ·"), primary.label)
        primary.tap()

        let skip = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Saltar descanso'")).firstMatch
        XCTAssertTrue(skip.waitForExistence(timeout: 5))
        capture("03-descanso-pregunta")
        let effort = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Bien,'")).firstMatch
        if effort.exists { effort.tap() }
        let remaining = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'quedan'")).firstMatch
        XCTAssertTrue(remaining.waitForExistence(timeout: 4), "No se ve cuánto falta del descanso")
        capture("04-descanso-cuenta")
        skip.tap()
        XCTAssertTrue(primary.waitForExistence(timeout: 5))
        capture("05-serie-2")
        XCTAssertTrue(primary.label.replacingOccurrences(of: ",", with: ".").hasPrefix("Hecha · 12.5 kg ·"), "La serie 2 no trae 12.5: \(primary.label)")

        let scroll = app.scrollViews.firstMatch
        if scroll.exists {
            scroll.swipeUp()
            capture("06-desplazada")
            scroll.swipeDown()
        }

        // Cuerpo completo A tiene cinco ejercicios de tres series. Registrar las catorce restantes
        // y comprobar la transición real de cada una antes de volver a pulsar.
        for number in 2...15 {
            XCTAssertTrue(primary.waitForExistence(timeout: 5), "No llegó la serie \(number)")
            if [4, 7, 10].contains(number) {
                XCTAssertEqual(primary.label, "Elige el peso", "La primera serie de cada ejercicio de carga pide su propio peso")
                primary.tap()
                let one = app.buttons["1"].firstMatch
                XCTAssertTrue(one.waitForExistence(timeout: 5))
                one.tap()
                app.buttons["0"].firstMatch.tap()
                // El press y el peso muerto rumano van con dos mancuernas; el remo, con una.
                let prefix = number == 7 ? "Hecha · 10 kg ·" : "Hecha · 2× 10 kg"
                let ten = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", prefix)).firstMatch
                XCTAssertTrue(ten.waitForExistence(timeout: 5), "No quedó 10 kg en la serie \(number)")
            }
            let label = primary.label.replacingOccurrences(of: ",", with: ".")
            switch number {
            case 2...3: XCTAssertTrue(label.hasPrefix("Hecha · 12.5 kg ·"), label)
            case 4...6, 10...12: XCTAssertTrue(label.hasPrefix("Hecha · 2× 10 kg · ") && label.hasSuffix(" reps"), label)
            case 7...9: XCTAssertTrue(label.hasPrefix("Hecha · 10 kg ·"), label)
            case 15: XCTAssertEqual(label, "Hecha y terminar · 30 s")
            default: XCTAssertEqual(label, "Hecha · 30 s")
            }
            primary.tap()
            if number < 15 {
                XCTAssertTrue(skip.waitForExistence(timeout: 5), "Faltó el descanso tras la serie \(number)")
                skip.tap()
            }
        }
        XCTAssertTrue(app.buttons["Guardar"].waitForExistence(timeout: 10))
        capture("07-fin")
        app.swipeUp()
        capture("08-fin-abajo")
        app.buttons["Guardar"].tap()

        // El día terminado ofrece el resumen. Repetir conserva exactamente la carga registrada.
        let summary = app.buttons["Ver resumen"].firstMatch
        XCTAssertTrue(summary.waitForExistence(timeout: 10), "Falta el resumen del entrenamiento de hoy")
        capture("09-tras-guardar")
        summary.tap()
        let again = app.buttons["Repetir esta sesión"].firstMatch
        scrollTo(again, in: app)
        XCTAssertTrue(again.isHittable, "No se puede repetir la sesión guardada")
        again.tap()
        XCTAssertTrue(primary.waitForExistence(timeout: 10))
        capture("10-segunda-sesion")
        XCTAssertTrue(primary.label.replacingOccurrences(of: ",", with: ".").hasPrefix("Hecha · 12.5 kg ·"),
                      "La segunda sesión no conserva la carga de la primera: \(primary.label)")
    }

    /// El recorrido final como usuario real, sin datos de demo: la bienvenida completa (sin "Omitir"), el Primer día con
    /// la rutina sugerida, una sesión completa (el peso de la primera serie, que las siguientes lo propongan, el descanso
    /// con su cuenta tras el esfuerzo), el Fin, "ya entrenaste hoy" con "Ver resumen", los cuadritos, Rutinas y programas,
    /// el Detalle de rutina, empezar un programa, Progreso, Biblioteca, Tú y Ajustes, Rápido y el diálogo al empezar otra
    /// rutina con una sesión abierta. Con `CENIT_CAPTURE_DIR` guarda una captura por paso; `CENIT_THEME` (oscuro o
    /// claro) va en el nombre.
    @MainActor
    func testRealUserJourney() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-cenitFresh", "YES", "-cenitHoyEs", "2026-12-28", "-AppleLanguages", "(es)", "-AppleLocale", "es_MX"]
        app.launch()

        // 1. El recorrido inicial, hasta dejar listo el programa.
        app.passIntro()

        // 2. El Primer día con la rutina sugerida.
        let start = app.buttons.matching(NSPredicate(format: "label == 'Empezar'")).firstMatch
        XCTAssertTrue(start.waitForExistence(timeout: 10))
        journey("05-primer-dia")
        app.swipeUp()
        journey("06-primer-dia-abajo")
        app.swipeDown()

        // 3. Una sesión completa.
        start.tap()
        let primary = primaryButton(in: app)
        XCTAssertTrue(primary.waitForExistence(timeout: 5))
        journey("07-sesion")
        XCTAssertFalse(primary.label.hasPrefix("Hecha · 0 "), "La primera serie propone 0 kg: \(primary.label)")
        app.buttons["Cambiar peso"].firstMatch.tap()
        let keypad = app.buttons["Teclado"]
        if keypad.waitForExistence(timeout: 3) { keypad.tap() }
        // La placa sube al abrir el teclado: se espera a que se asiente antes de teclear.
        sleep(1)
        for key in ["1", "2", "Decimal", "5"] { app.buttons[key].firstMatch.tap() }
        journey("08-peso-serie-1")
        XCTAssertTrue(primary.label.contains("12.5") || primary.label.contains("12,5"), primary.label)
        primary.tap()
        let skip = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Saltar descanso'")).firstMatch
        XCTAssertTrue(skip.waitForExistence(timeout: 5))
        journey("09-descanso-esfuerzo")
        let effort = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Bien,'")).firstMatch
        if effort.exists { effort.tap() }
        let remaining = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'quedan'")).firstMatch
        XCTAssertTrue(remaining.waitForExistence(timeout: 4), "No se ve cuánto falta del descanso")
        journey("10-descanso-cuenta")
        skip.tap()
        XCTAssertTrue(primary.waitForExistence(timeout: 5))
        XCTAssertTrue(primary.label.contains("12.5") || primary.label.contains("12,5"), "La serie 2 no trae 12.5: \(primary.label)")
        journey("11-serie-2-propuesta")
        finishSession(app)

        // 4. El Fin.
        XCTAssertTrue(app.buttons["Guardar"].waitForExistence(timeout: 10))
        journey("12-fin")
        app.swipeUp()
        journey("13-fin-abajo")
        app.buttons["Guardar"].tap()

        // 5. Entrenar: ya entrenaste hoy, la semana y "Ver resumen".
        if !app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Hecho hoy'")).firstMatch.waitForExistence(timeout: 5) {
            goTab("Entrenar", in: app)
        }
        let doneToday = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Hecho hoy'")).firstMatch
        XCTAssertTrue(doneToday.waitForExistence(timeout: 8), "Entrenar no dice que ya entrenaste hoy")
        journey("14-entrenar-hecho-hoy")
        let summary = app.buttons["Ver resumen"]
        XCTAssertTrue(summary.waitForExistence(timeout: 5))
        summary.tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] 'Cuerpo completo'")).firstMatch
            .waitForExistence(timeout: 5), "Ver resumen no abrió la sesión")
        journey("15-ver-resumen")
        goTab("Entrenar", in: app)
        XCTAssertTrue(doneToday.waitForExistence(timeout: 5), "Al volver se perdió el día hecho")
        journey("16-entrenar-de-vuelta")

        // 6. Cómo vas: el Historial (antes Constancia) abre el Historial. Tiene dos puertas: contraído (así abre el Duo
        // cerrado) es la ficha de la semana; extendido, la suya.
        let mode = app.buttons["inicio.modo"].firstMatch
        let sheet = app.descendants(matching: .any)["inicio.hoja"].firstMatch, search = sheet.buttons["Buscar"].firstMatch
        for door in 1...2 {
            for _ in 0..<6 where !mode.isHittable { app.swipeDown() }
            let isExtended = mode.label == "Contraer"
            let tile = app.buttons[isExtended ? "inicio.zona.history" : "inicio.zona.week"].firstMatch
            scrollTo(tile, in: app)
            journey("17-como-vas-\(isExtended ? "extendido" : "contraido")")
            tile.tap()
            XCTAssertTrue(sheet.waitForExistence(timeout: 10), "La ficha del Historial no abrió su hoja (\(isExtended ? "extendido" : "contraído"))")
            // Su hoja crece; el Historial completo, con su buscador, está en el pie.
            for _ in 0..<8 where !search.isHittable { sheet.swipeUp() }
            XCTAssertTrue(search.exists, "La hoja no es la del Historial")
            guard door == 1 else { break }
            app.buttons["inicio.hoja.cerrar"].firstMatch.tap()
            XCTAssertTrue(sheet.waitForNonExistence(timeout: 5), "La hoja del Historial no se cerró")
            for _ in 0..<6 where !mode.isHittable { app.swipeDown() }
            mode.tap()
            let turned = expectation(for: NSPredicate(format: "label == %@", isExtended ? "Extender" : "Contraer"), evaluatedWith: mode)
            wait(for: [turned], timeout: 5)
        }
        search.tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label == 'Historial'")).firstMatch.waitForExistence(timeout: 5),
                      "Historial de Cómo vas no abrió el Historial")
        XCTAssertFalse(app.staticTexts["Lo que hiciste"].exists, "Cayó en la Sesión pasada que quedó abierta")
        journey("18-historial")
        app.goBack()

        // 7. Rutinas y programas, el Detalle de rutina y empezar un programa.
        goTab("Entrenar", in: app)
        app.tapInRoutines("Ver todas")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Rutinas'")).firstMatch.waitForExistence(timeout: 5))
        journey("20-rutinas-y-programas")
        let routine = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Cuerpo completo'")).firstMatch
        XCTAssertTrue(routine.waitForExistence(timeout: 5), "No está la rutina en la lista")
        routine.tap()
        XCTAssertTrue(app.buttons["Editar"].waitForExistence(timeout: 5), "No abrió el Detalle de rutina")
        journey("21-detalle-rutina")
        app.swipeUp()
        journey("22-detalle-rutina-abajo")
        app.goBack()
        XCTAssertTrue(app.buttons["Editar"].waitForNonExistence(timeout: 5), "No se regresó del Detalle de rutina")
        let muscle = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Músculo, 3 días'")).firstMatch
        scrollTo(muscle, in: app)
        muscle.tap()
        journey("23-programa-musculo")
        // Con otro programa ya puesto, el botón dice «Cambiar a este programa».
        let enrolls = NSPredicate(format: "label IN {'Empezar este programa', 'Cambiar a este programa'}")
        let enroll = app.buttons.matching(enrolls).firstMatch
        scrollTo(enroll, in: app)
        XCTAssertTrue(enroll.waitForExistence(timeout: 5), "El programa no tiene cómo empezar")
        enroll.tap()
        // La pregunta repite el botón: el de la pregunta es el que no queda tapado.
        let confirms = app.buttons.matching(enrolls)
        let shown = expectation(for: NSPredicate(format: "count >= 2"), evaluatedWith: confirms)
        if XCTWaiter().wait(for: [shown], timeout: 4) == .completed {
            journey("24-programa-confirmar")
            dump(app, "dialogo-programa")
            // Cuando la hoja ya terminó de subir.
            sleep(1)
            let inDialog = try XCTUnwrap(confirms.allElementsBoundByIndex.first { $0.isHittable })
            inDialog.tap()
            sleep(2)
            journey("24b-programa-tocado")
            dump(app, "tras-programa")
        }
        let gone = expectation(for: NSPredicate(format: "count == 0"), evaluatedWith: confirms)
        XCTAssertEqual(XCTWaiter().wait(for: [gone], timeout: 5), .completed, "El programa no empezó")
        journey("25-programa-empezado")

        // 8. Biblioteca, Tú y Ajustes (Tu progreso vive en Cómo vas desde el 2 nov 2026: paso 6).
        goTab("Entrenar", in: app)
        goTab("Biblioteca", in: app)
        journey("27-biblioteca")
        // Abre en Programas; los ejercicios, a un toque.
        app.buttons["Ejercicios"].firstMatch.tap()
        // Un músculo: la lista con sus filtros (Mancuernas, en plural).
        let chest = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Pecho'")).firstMatch
        if chest.waitForExistence(timeout: 3) {
            chest.tap()
            // Equipo abre su menú, con cada opción por su nombre.
            let equipment = app.buttons.matching(NSPredicate(format: "label == 'Equipo'")).firstMatch
            XCTAssertTrue(equipment.waitForExistence(timeout: 5), "Pecho no trae el filtro de Equipo")
            equipment.tap()
            let chip = app.buttons["Mancuernas"].firstMatch
            XCTAssertTrue(chip.waitForExistence(timeout: 3), "El filtro no dice Mancuernas")
            if chip.exists { chip.tap() }
            journey("28-biblioteca-mancuernas")
            app.goBack()
        }
        // Tú, como hoja (el avatar de arriba).
        goTab("Entrenar", in: app)
        let you = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Tú,'")).firstMatch
        for _ in 0..<6 where !you.isHittable { app.swipeDown() }
        XCTAssertTrue(you.waitForExistence(timeout: 5))
        you.tap()
        let settings = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Ajustes'")).firstMatch
        XCTAssertTrue(settings.waitForExistence(timeout: 5), "Tú no se abrió")
        journey("29-tu-hoja")
        scrollTo(settings, in: app)
        settings.tap()
        journey("30-ajustes")
        app.swipeUp()
        journey("31-ajustes-abajo")
        // Se bajan las hojas, una por una: Ajustes primero regresa hasta arriba (con dos arrastres, en el Duo cerrado se
        // quedaba abierta y el resto del recorrido buscaba en Inicio lo que ella tapaba).
        let grabber = app.buttons["Tirador de la hoja"].firstMatch
        for _ in 0..<6 where grabber.exists {
            let top = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.07))
            top.press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95)))
            sleep(1)
        }
        XCTAssertFalse(grabber.exists, "La hoja de Tú no se cerró")

        // 9. Rápido abre una sesión; con ella abierta, empezar otra rutina pregunta.
        goTab("Entrenar", in: app)
        for _ in 0..<4 where !app.buttons["inicio.rutinas"].firstMatch.exists { app.goBack() }
        app.tapInRoutines("Rápido")
        XCTAssertTrue(primaryButton(in: app).waitForExistence(timeout: 5), "Rápido no abrió la sesión")
        journey("32-rapido")
        // Se sale sin terminar: Pausar y "Salir de la sesión" (queda la mini barra).
        app.buttons["Pausar o terminar"].tap()
        let pause = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Pausar'")).element(boundBy: 1)
        let pauseRow = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Pausar,' OR label == 'Pausar'")).firstMatch
        if pauseRow.waitForExistence(timeout: 3) { pauseRow.tap() } else if pause.exists { pause.tap() }
        let leave = app.buttons["Salir de la sesión"]
        XCTAssertTrue(leave.waitForExistence(timeout: 5), "No se pudo salir de la sesión")
        leave.tap()
        // En el Inicio la sesión abierta es la tarjeta de hoy; en Biblioteca, la mini barra.
        XCTAssertTrue(app.buttons["Seguir entrenando"].firstMatch.waitForExistence(timeout: 5), "La tarjeta de hoy no trae la sesión abierta")
        journey("32a-sesion-en-inicio")
        goTab("Biblioteca", in: app)
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Volver a la sesión'")).firstMatch
            .waitForExistence(timeout: 5), "No quedó la mini barra")
        journey("32b-mini-barra")
        goTab("Entrenar", in: app)
        app.tapInRoutines("Ver todas")
        let other = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Cuerpo completo'")).firstMatch
        XCTAssertTrue(other.waitForExistence(timeout: 5))
        other.tap()
        let startOther = app.buttons.matching(NSPredicate(format: "label == 'Empezar'")).firstMatch
        XCTAssertTrue(startOther.waitForExistence(timeout: 5))
        startOther.tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Tienes Rápido en curso'")).firstMatch
            .waitForExistence(timeout: 5), "No preguntó qué hacer con la sesión abierta")
        journey("33-dialogo-otra-sesion")
    }

    /// Termina la sesión abierta con lo propuesto; la primera vez de cada ejercicio le pone 10.
    @MainActor
    private func finishSession(_ app: XCUIApplication) {
        for _ in 0..<80 {
            if app.buttons["Guardar"].exists { break }
            if app.skipRest.exists { app.skipRest.tap(); continue }
            let button = primaryButton(in: app)
            guard button.waitForExistence(timeout: 3) else { continue }
            if button.label == "Elige el peso" {
                button.tap()
                let one = app.buttons["1"].firstMatch
                guard one.waitForExistence(timeout: 3) else { continue }
                one.tap()
                app.buttons["0"].firstMatch.tap()
            }
            let ready = primaryButton(in: app)
            if ready.waitForExistence(timeout: 3) { ready.tap() }
        }
    }

    /// Desplaza hasta que el elemento se pueda tocar.
    @MainActor
    private func scrollTo(_ element: XCUIElement, in app: XCUIApplication) {
        _ = element.waitForExistence(timeout: 3)
        var tries = 0
        while !(element.exists && element.isHittable), tries < 6 {
            app.swipeUp()
            tries += 1
        }
        if !element.exists { dump(app, "no-encontrado") }
    }

    /// Una pestaña; si la barra se encogió al desplazar, se sube para que vuelva.
    @MainActor
    private func goTab(_ name: String, in app: XCUIApplication) {
        let button = tab(name, in: app)
        var tries = 0
        while !(button.exists && button.isHittable), tries < 4 {
            app.swipeDown()
            tries += 1
        }
        if button.exists { button.tap() } else { dump(app, "sin-pestana-\(name)") }
    }

    @MainActor
    private func journey(_ name: String) {
        let theme = ProcessInfo.processInfo.environment["CENIT_THEME"] ?? "tema"
        capture("\(name)-\(theme)")
    }

    @MainActor
    private func dump(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(string: app.debugDescription)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        if let dir = ProcessInfo.processInfo.environment["CENIT_CAPTURE_DIR"] {
            try? app.debugDescription.write(to: URL(fileURLWithPath: dir).appending(path: "\(name).txt"), atomically: true, encoding: .utf8)
        }
    }

    /// El recorrido por lo más corto y, ya en Entrenar, Empezar.
    @MainActor
    private func onboard(_ app: XCUIApplication) {
        app.passIntro()
        // Justo «Empezar»: el programa se llama «Empezar de cero» y su renglón también empieza así.
        let start = app.buttons.matching(NSPredicate(format: "label == 'Empezar'")).firstMatch
        XCTAssertTrue(start.waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Cuerpo completo A"].firstMatch.waitForExistence(timeout: 5))
        start.tap()
    }

    /// El botón principal de la sesión ("Hecha · …", "Hecho el calentamiento", "Elige el peso"…).
    @MainActor
    private func primaryButton(in app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Hecha' OR label BEGINSWITH 'Hecho' OR label == 'Elige el peso'"
                                         + " OR label == 'Terminar sesión'")).firstMatch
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
        if let dir = ProcessInfo.processInfo.environment["CENIT_CAPTURE_DIR"] {
            try? shot.pngRepresentation.write(to: URL(fileURLWithPath: dir).appending(path: "real-\(name).png"))
        }
    }
}
