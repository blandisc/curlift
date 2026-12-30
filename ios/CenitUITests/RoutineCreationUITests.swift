import XCTest

/// Crear una rutina de punta a punta, como lo haría una persona: Rutinas y programas → Crear rutina → nombre, tipo y días →
/// agregar ejercicios → abrir uno (series, cómo sube, descanso) → Listo → el detalle de la rutina nueva.
/// Esquema `CenitUI`. Con `TEST_RUNNER_CENIT_CAPTURE_DIR=/ruta` guarda una captura por paso.
final class RoutineCreationUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// Las semanas de un programa se abren y no prometen cuánto vas a subir: el catálogo ya no trae proyección (`ProgramasTests`).
    @MainActor
    func testProgramWeeksPromiseNothing() {
        let app = XCUIApplication()
        app.launchArguments = ["-cenitScreen", "explorar", "-cenitToday", "2026-10-22", "-AppleLanguages", "(es)", "-AppleLocale", "es_MX"]
        app.launch()
        let program = app.buttons["Ver el programa"].firstMatch
        XCTAssertTrue(program.waitForExistence(timeout: 20))
        program.tap()
        let weeks = app.buttons["programa.semanas"].firstMatch
        XCTAssertTrue(weeks.waitForExistence(timeout: 8))
        for _ in 0..<6 where !weeks.isHittable { app.swipeUp() }
        weeks.tap()
        XCTAssertTrue(app.staticTexts["Cada semana"].firstMatch.waitForExistence(timeout: 8), "Se abren sus semanas")
        capture("semanas")
        let promise = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Cómo se estima'")).firstMatch
        XCTAssertFalse(promise.exists, "Un programa promete cuánto vas a subir")
    }

    @MainActor
    func testImportWithPickedFileAndHistoryOnly() {
        let app = XCUIApplication()
        let options = ["-AppleLanguages", "(es)", "-AppleLocale", "es_MX", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXXXL"]
        app.launchArguments = ["-cenitScreen", "importar-archivo-elegido"] + options
        app.launch()
        let review = app.buttons["Revisar"].firstMatch
        XCTAssertTrue(review.wait(for: \.isHittable, toEqual: true, timeout: 20))
        XCTAssertTrue(app.frame.contains(review.frame))
        app.terminate()
        app.launchArguments = ["-cenitScreen", "importar-repetidas"] + options
        app.launch()
        XCTAssertTrue(app.staticTexts["Revisa tu historial"].waitForExistence(timeout: 20))
        let count = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH '64' AND label CONTAINS '150'")).firstMatch
        let save = app.buttons["Guardar 64 sesiones"].firstMatch
        XCTAssertTrue(save.wait(for: \.isHittable, toEqual: true, timeout: 10))
        XCTAssertEqual(save.frame.minY - count.frame.maxY, 24, accuracy: 1)
    }

    @MainActor
    func testReviewPickedFileInBothLanguages() {
        for (language, action, title) in [("es", "Revisar", "Revisa tu plan"), ("en", "Review", "Review your plan")] {
            let app = XCUIApplication()
            app.launchArguments = ["-cenitScreen", "importar-archivo-elegido", "-AppleLanguages", "(\(language))",
                                   "-AppleLocale", language == "es" ? "es_MX" : "en_US"]
            app.launch()
            let review = app.buttons[action].firstMatch
            XCTAssertTrue(review.waitForExistence(timeout: 20))
            for _ in 0..<5 where !review.isHittable { app.swipeUp() }
            XCTAssertTrue(review.isEnabled && review.isHittable && app.frame.contains(review.frame))
            review.tap()
            XCTAssertTrue(app.staticTexts[title].firstMatch.waitForExistence(timeout: 8))
            app.terminate()
        }
    }

    @MainActor
    func testClosingAfterCreatingWithDetailsOffersTheNewExercise() {
        let app = XCUIApplication()
        app.launchArguments = ["-cenitScreen", "importar-revision", "-AppleLanguages", "(es)", "-AppleLocale", "es_MX"]
        app.launch()
        func tap(_ id: String) {
            let button = app.buttons[id].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 20))
            for _ in 0..<8 where !button.isHittable { app.swipeUp() }
            button.tap()
        }
        tap("Sí, es ese")
        XCTAssertTrue(app.buttons["Crear"].firstMatch.waitForExistence(timeout: 5))
        tap("Es otro")
        tap("Crear con músculos, equipo y foto")
        tap("ejercicio.guardar")
        XCTAssertTrue(app.buttons["ejercicio.guardar"].firstMatch.waitForNonExistence(timeout: 5))
        tap("Cerrar")
        XCTAssertTrue(app.buttons["Sí, es ese"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Crear"].firstMatch.exists)
        tap("Sí, es ese")
        XCTAssertTrue(app.staticTexts["Falta 1 respuesta"].firstMatch.waitForNonExistence(timeout: 5), "La última respuesta no se guardó")
        XCTAssertFalse(app.buttons["Es otro"].firstMatch.exists)
    }

    @MainActor
    func testCancelImportExerciseKeepsTheQuestionOpen() {
        let app = XCUIApplication()
        app.launchArguments = ["-cenitScreen", "importar-revision", "-AppleLanguages", "(es)", "-AppleLocale", "es_MX"]
        app.launch()
        let other = app.buttons["Es otro"].firstMatch
        XCTAssertTrue(other.waitForExistence(timeout: 20))
        for _ in 0..<4 where !other.isHittable { app.swipeUp() }
        other.tap()
        let suggested = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Sugerido'")).firstMatch
        XCTAssertTrue(suggested.waitForExistence(timeout: 6))
        for _ in 0..<4 where !suggested.isHittable { app.swipeUp() }
        XCTAssertFalse(suggested.isSelected)
        suggested.tap()
        XCTAssertTrue(suggested.wait(for: \.isSelected, toEqual: true, timeout: 5))
        let close = app.buttons.matching(identifier: "Cerrar").allElementsBoundByIndex.filter(\.isHittable)
        XCTAssertEqual(close.count, 1)
        close.first?.tap()
        XCTAssertTrue(suggested.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Faltan 2 respuestas"].firstMatch.exists)
        XCTAssertTrue(app.buttons["Sí, es ese"].firstMatch.isHittable)
        other.tap()
        XCTAssertTrue(suggested.waitForExistence(timeout: 5))
        XCTAssertFalse(suggested.isSelected)
    }

    @MainActor
    func testFirstProgressOpensAtTheCards() {
        for language in ["es", "en"] {
            let app = XCUIApplication()
            app.launchArguments = ["-cenitScreen", "primer-progreso", "-cenitToday", "2026-10-22",
                                   "-AppleLanguages", "(\(language))", "-AppleLocale", language == "es" ? "es_MX" : "en_US"]
            app.launch()
            let marks = app.buttons["inicio.zona.marks"].firstMatch
            XCTAssertTrue(marks.wait(for: \.isHittable, toEqual: true, timeout: 20))
            XCTAssertFalse(app.buttons["hoy.primeraRutina"].firstMatch.isHittable)
            // El título queda bajo el encabezado: se toca la tarjeta vacía, que también abre.
            app.buttons.matching(identifier: "inicio.zona.marks").element(boundBy: 1).tap()
            XCTAssertTrue(app.buttons["inicio.hoja.cerrar"].firstMatch.waitForExistence(timeout: 6))
            app.terminate()
        }
    }

    @MainActor
    func testFirstDayWithoutRoutine() {
        let app = XCUIApplication()
        app.launchArguments = ["-cenitScreen", "primer-hoy", "-cenitToday", "2026-10-22", "-AppleLanguages", "(es)", "-AppleLocale", "es_MX"]
        app.launch()
        XCTAssertTrue(app.buttons["hoy.primeraRutina"].firstMatch.waitForExistence(timeout: 20))
        XCTAssertTrue(app.buttons["inicio.zona.marks"].firstMatch.exists)
        let free = app.buttons["Empezar sin rutina"].firstMatch
        XCTAssertTrue(free.waitForExistence(timeout: 6))
        free.tap()
        let add = app.buttons["Agregar ejercicio"].firstMatch
        XCTAssertTrue(add.waitForExistence(timeout: 10))
        XCTAssertTrue(add.isHittable)
        capture("libre")
        add.tap()
        XCTAssertTrue(app.textFields["Buscar"].firstMatch.waitForExistence(timeout: 6))
    }

    @MainActor
    func testDiscardDayTransfer() {
        let app = XCUIApplication()
        app.launchArguments = ["-cenitScreen", "dias-rutina", "-cenitToday", "2026-10-22", "-AppleLanguages", "(es)", "-AppleLocale", "es_MX"]
        app.launch()
        let monday = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Lunes'")).firstMatch
        XCTAssertTrue(monday.waitForExistence(timeout: 20))
        let old = monday.label
        monday.tap()
        XCTAssertEqual(monday.value as? String, "elegido")
        capture("dias-ocupados")
        app.closeSheet(titled: "Días de")
        XCTAssertTrue(app.routineDayExplanation.waitForNonExistence(timeout: 5))
        let days = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Días'")).firstMatch
        XCTAssertTrue(days.waitForExistence(timeout: 5))
        days.tap()
        XCTAssertTrue(monday.waitForExistence(timeout: 5))
        XCTAssertEqual(monday.label, old)
        XCTAssertEqual(monday.value as? String, "no elegido")
        capture("dias-restaurados")
    }

    @MainActor
    func testCreateRoutine() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-cenitScreen", "rutinas", "-cenitToday", "2026-10-22", "-AppleLanguages", "(es)", "-AppleLocale", "es_MX"]
        app.launch()

        // 1. Rutinas y programas.
        let create = app.buttons["Crear rutina"]
        XCTAssertTrue(create.waitForExistence(timeout: 15))
        capture("1-rutinas")
        create.tap()

        // 2. El editor vacío.
        let name = app.textFields["Nombre de la rutina"].firstMatch
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        capture("2-editor-vacio")

        // 3. Nombre y tipo.
        name.tap()
        dismissKeyboardTip(app)
        name.typeText("Espalda y bíceps")
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'Tirón'")).firstMatch.tap()
        capture("3-nombre-y-tipo")

        // 4. Días: martes y viernes.
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Días'")).firstMatch.tap()
        XCTAssertTrue(app.routineDayExplanation.waitForExistence(timeout: 5))
        let notice = app.staticTexts["Guarda la rutina para aplicar los cambios"]
        XCTAssertTrue(notice.isHittable)
        XCTAssertEqual(app.buttons["Listo"].firstMatch.frame.minY - notice.frame.maxY, 8, accuracy: 1)
        capture("4-dias")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Martes'")).firstMatch.tap()
        sleep(1)
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Viernes'")).firstMatch.tap()
        sleep(1)
        capture("4b-dias-elegidos")
        app.buttons["Listo"].firstMatch.tap()

        // 5. Agregar ejercicios.
        let add = app.buttons["Agregar ejercicio"].firstMatch
        XCTAssertTrue(add.waitForExistence(timeout: 5))
        capture("5-con-dias")
        add.tap()
        XCTAssertTrue(app.staticTexts["El primero de la rutina"].waitForExistence(timeout: 5))
        capture("6-agregar")
        let search = app.textFields["Buscar"].firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        do {
            search.tap()
            search.typeText("remo")
            capture("6b-buscar")
        }
        let first = app.buttons["Agregar Remo con barra"]
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        first.tap()
        sleep(1)
        capture("6c-agregado")
        XCTAssertTrue(search.exists)
        do {
            search.tap()
            search.clearAndType("curl")
            let second = app.buttons["Agregar Curl con barra"]
            XCTAssertTrue(second.waitForExistence(timeout: 5))
            second.tap()
            capture("6d-segundo")
        }
        let back = app.buttons["Volver a la rutina"].firstMatch
        XCTAssertTrue(back.waitForExistence(timeout: 5))
        back.tap()
        XCTAssertTrue(back.waitForNonExistence(timeout: 6))

        // 7. El editor con sus ejercicios.
        XCTAssertTrue(add.waitForExistence(timeout: 5))
        capture("7-editor-con-ejercicios")

        // 8. Abrir el primer ejercicio: series, cómo sube, descanso y nota.
        let exercise = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'remo'")).firstMatch
        XCTAssertTrue(exercise.waitForExistence(timeout: 5))
        if exercise.exists {
            exercise.tap()
            capture("8-ejercicio-abierto")
            let progression = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Cómo sube'")).firstMatch
            XCTAssertTrue(progression.waitForExistence(timeout: 5))
            if progression.exists {
                progression.tap()
                sleep(1)
                capture("9-como-sube")
                app.buttons["Elegir regla"].tap()
            }
        }

        // 10. Guardar.
        app.buttons["Guardar"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Guardar"].waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] 'Espalda y bíceps'"))
            .firstMatch.waitForExistence(timeout: 5))
        capture("10-guardada")

        // Comprobar el modelo guardado desde un editor nuevo, no desde el borrador.
        let saved = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Espalda y bíceps'")).firstMatch
        XCTAssertTrue(saved.waitForExistence(timeout: 6))
        saved.tap()
        let edit = app.buttons["Editar"].firstMatch
        XCTAssertTrue(edit.waitForExistence(timeout: 8))
        edit.tap()
        let days = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Días'")).firstMatch
        XCTAssertTrue(days.waitForExistence(timeout: 6))
        days.tap()
        let tuesday = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Martes'")).firstMatch
        let friday = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Viernes'")).firstMatch
        let monday = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Lunes'")).firstMatch
        XCTAssertTrue(tuesday.waitForExistence(timeout: 6))
        XCTAssertEqual(tuesday.value as? String, "elegido")
        XCTAssertEqual(friday.value as? String, "elegido")
        XCTAssertEqual(monday.value as? String, "no elegido")
        XCTAssertTrue(monday.label.contains("Pierna"))
        capture("11-reabierta")
        monday.tap()
        XCTAssertTrue(monday.label.contains("De Pierna a Espalda y bíceps al guardar"))
        capture("12-traslado")
        app.closeSheet(titled: "Días de")
        XCTAssertTrue(app.routineDayExplanation.waitForNonExistence(timeout: 6))
        days.tap()
        XCTAssertTrue(monday.waitForExistence(timeout: 6))
        XCTAssertEqual(monday.value as? String, "no elegido")
        XCTAssertTrue(monday.label.contains("Pierna"))
        XCTAssertEqual(tuesday.value as? String, "elegido")
        XCTAssertEqual(friday.value as? String, "elegido")
        capture("13-descartada")
    }

    /// El aviso del sistema sobre deslizar para escribir (aparece la primera vez que se usa el teclado).
    @MainActor
    private func dismissKeyboardTip(_ app: XCUIApplication) {
        let tip = app.buttons["Continue"]
        if tip.waitForExistence(timeout: 2) { tip.tap() }
        let tipEs = app.buttons["Continuar"]
        if tipEs.exists, tipEs.isHittable { tipEs.tap() }
    }

    @MainActor
    private func capture(_ name: String) {
        let shot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        if let dir = ProcessInfo.processInfo.environment["CENIT_CAPTURE_DIR"] {
            try? shot.pngRepresentation.write(to: URL(fileURLWithPath: dir).appending(path: "\(name).png"))
        }
    }
}

private extension XCUIElement {
    /// Borra lo escrito y escribe otra cosa.
    func clearAndType(_ text: String) {
        guard let current = value as? String, !current.isEmpty else { typeText(text); return }
        typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count) + text)
    }
}

extension XCUIApplication {
    /// El botón del descanso dice también qué serie sigue: «Saltar descanso · serie 3».
    @MainActor
    var skipRest: XCUIElement { buttons.matching(NSPredicate(format: "label BEGINSWITH 'Saltar descanso'")).firstMatch }

    @MainActor
    var routineDayExplanation: XCUIElement {
        staticTexts["Cada día lleva una rutina"]
    }

    /// Prueba el cierre por gesto desde la manija, justo arriba del título.
    @MainActor
    func closeSheet(titled title: String) {
        let header = staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", title)).allElementsBoundByIndex.last { $0.isHittable }
        guard let header else { return XCTFail("No está la hoja «\(title)»") }
        let top = header.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0)).withOffset(CGVector(dx: 0, dy: -12))
        top.press(forDuration: 0.05, thenDragTo: coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.98)))
    }
}
