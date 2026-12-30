import XCTest

final class FrecuenciaUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testRecuperaDiasAlRevertirFrecuencia() {
        // El jueves, volver a calcular tres días daría L, J y S. La demo ya tiene L, X y V.
        let app = XCUIApplication()
        app.launchArguments = ["-cenitScreen", "tu-dias", "-cenitToday", "2026-10-22",
                               "-AppleLanguages", "(es)", "-AppleLocale", "es_MX"]
        app.launch()

        let selector = app.segmentedControls.firstMatch
        let originales = app.staticTexts["3 · lunes, miércoles y viernes"]
        XCTAssertTrue(selector.waitForExistence(timeout: 20))
        XCTAssertTrue(originales.waitForExistence(timeout: 5))
        XCTAssertTrue(selector.buttons["3"].isSelected)

        selector.buttons["4"].tap()
        XCTAssertTrue(app.staticTexts["4 · lunes, jueves, viernes y domingo"].waitForExistence(timeout: 5))
        XCTAssertTrue(selector.buttons["4"].isSelected)

        selector.buttons["3"].tap()
        XCTAssertTrue(originales.waitForExistence(timeout: 5))
        XCTAssertTrue(selector.buttons["3"].isSelected)

        app.buttons["ajustes.hoja.cerrar"].firstMatch.tap()
        let fila = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Días por semana")).firstMatch
        XCTAssertTrue(fila.waitForExistence(timeout: 5))
        for _ in 0..<8 where !fila.isHittable { app.swipeUp() }
        fila.tap()
        XCTAssertTrue(selector.waitForExistence(timeout: 5))
        XCTAssertTrue(selector.buttons["3"].isSelected)
        XCTAssertTrue(originales.waitForExistence(timeout: 5))
    }

    @MainActor
    func testObjetivoConProgramaActivo() {
        let app = XCUIApplication()
        app.launchArguments = ["-cenitScreen", "tu", "-cenitToday", "2026-10-22",
                               "-AppleLanguages", "(es)", "-AppleLocale", "es_MX"]
        app.launch()
        func row(_ name: String) -> XCUIElement {
            app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
        }
        func content(_ element: XCUIElement) -> String {
            element.label + " " + (element.value as? String ?? "")
        }
        let focus = row("Objetivo")
        XCTAssertTrue(focus.waitForExistence(timeout: 25))
        for _ in 0..<8 where !focus.isHittable { app.swipeUp() }
        XCTAssertTrue(content(focus).contains("Fuerza"))
        let program = row("Programa")
        let previous = content(program)
        XCTAssertTrue(previous.localizedCaseInsensitiveContains("Empuje"))
        let days = content(row("Días por semana"))
        focus.tap()
        let health = row("Salud y constancia")
        XCTAssertTrue(health.waitForExistence(timeout: 5))
        health.tap()
        XCTAssertTrue(health.waitForNonExistence(timeout: 5))
        XCTAssertTrue(content(focus).contains("Salud y constancia"))
        XCTAssertEqual(content(program), previous)
        XCTAssertEqual(content(row("Días por semana")), days)
    }
}

/// La vista previa se prepara en memoria con el almacén de demostración.
/// Abrimos Archivos y únicamente tocamos la opción de cancelar del sistema.
final class RespaldoUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testCancelarSelectorDeArchivosConservaResumen() {
        let app = XCUIApplication()
        app.launchArguments = ["-cenitScreen", "ajustes", "-cenitAjustes", "restaurar", "-cenitCopiaAnterior", "YES",
                               "-cenitToday", "2026-10-22", "-AppleLanguages", "(es)", "-AppleLocale", "es_MX"]
        app.launch()

        let choose = app.buttons["Elegir otro archivo"].firstMatch
        XCTAssertTrue(choose.waitForExistence(timeout: 25))
        let current = app.descendants(matching: .any).matching(NSPredicate(
            format: "label CONTAINS 'En este iPhone' AND label CONTAINS 'Sesiones' AND label CONTAINS 'Rutinas'"
        )).firstMatch
        let summary = app.descendants(matching: .any).matching(NSPredicate(
            format: "label CONTAINS 'Archivo elegido' AND label CONTAINS 'Del ' AND label CONTAINS 'Sesiones' AND label CONTAINS 'Rutinas'"
        )).firstMatch
        XCTAssertTrue(summary.exists && current.exists)
        let original = [current.label, summary.label]
        XCTAssertTrue(current.label.contains("214"))
        XCTAssertTrue(summary.label.contains("200"))
        XCTAssertTrue(app.buttons["Guardar una copia antes"].firstMatch.exists)
        XCTAssertFalse(app.buttons["Crear respaldo"].firstMatch.exists)
        for _ in 0..<3 where !choose.isHittable { app.swipeUp() }
        XCTAssertTrue(choose.isHittable)
        capture("respaldo-previo")
        choose.tap()

        let cancel = cancelInFiles(app)
        capture("respaldo-archivos")
        XCTAssertTrue(cancel.isHittable, "Archivos debe mostrar una acción de cancelar reconocible")
        cancel.tap()
        XCTAssertTrue(cancel.waitForNonExistence(timeout: 8))
        XCTAssertTrue(choose.waitForExistence(timeout: 8))
        XCTAssertTrue(choose.isHittable)
        XCTAssertEqual([current.label, summary.label], original)
        XCTAssertTrue(app.buttons["Guardar una copia antes"].firstMatch.exists)
        XCTAssertFalse(app.buttons["Reemplazar mis datos"].exists)
        XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'No se pudo'")).firstMatch.exists)
        capture("respaldo-retorno")
        app.buttons["Restaurar este respaldo"].firstMatch.tap()
        let keep = app.buttons["Conservar mis datos"].firstMatch
        XCTAssertTrue(keep.waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["Reemplazar mis datos"].firstMatch.exists)
        keep.tap()
        XCTAssertTrue(keep.waitForNonExistence(timeout: 6))
        XCTAssertEqual([current.label, summary.label], original)
    }

    @MainActor
    func testAccesoDirectoACopias() {
        let app = XCUIApplication()
        app.launchArguments = ["-cenitScreen", "ajustes", "-cenitToday", "2026-10-22",
                               "-AppleLanguages", "(es)", "-AppleLocale", "es_MX"]
        app.launch()
        let cloud = app.buttons.matching(NSPredicate(format: "label == 'Copias de rutinas'")).firstMatch
        XCTAssertTrue(cloud.waitForExistence(timeout: 30))
        for _ in 0..<10 where !cloud.isHittable { app.swipeUp() }
        capture("respaldo-acceso")
        cloud.tap()
        let folder = app.buttons["Elegir carpeta"].firstMatch
        XCTAssertTrue(folder.waitForExistence(timeout: 12))
        folder.tap()
        let cancel = cancelInFiles(app)
        XCTAssertTrue(cancel.isHittable, "Archivos debe mostrar una acción de cancelar reconocible")
        cancel.tap()
        XCTAssertTrue(cancel.waitForNonExistence(timeout: 8))
        XCTAssertTrue(folder.isHittable)
        XCTAssertFalse(app.buttons["Guardar ahora"].exists)
    }

    @MainActor
    func testRespaldoSinArchivoElegido() {
        let app = XCUIApplication()
        app.launchArguments = ["-cenitScreen", "ajustes", "-cenitAjustes", "respaldo",
                               "-cenitToday", "2026-10-22", "-AppleLanguages", "(es)", "-AppleLocale", "es_MX"]
        app.launch()
        XCTAssertTrue(app.buttons["Crear respaldo"].firstMatch.waitForExistence(timeout: 30))
        capture("respaldo-inicio")
        let restore = app.buttons["Restaurar un respaldo"].firstMatch
        for _ in 0..<3 where !restore.isHittable { app.swipeUp() }
        XCTAssertTrue(restore.isHittable)
        XCTAssertFalse(app.buttons["Restaurar este respaldo"].exists)
        let plans = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Copias de rutinas'")).firstMatch
        for _ in 0..<3 where !plans.isHittable { app.swipeDown() }
        XCTAssertTrue(plans.isHittable)
        plans.tap()
        let folder = app.buttons["Elegir carpeta"].firstMatch
        XCTAssertTrue(folder.waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["Recuperar rutinas"].firstMatch.isHittable)
        XCTAssertFalse(app.buttons["Guardar ahora"].exists)
        capture("respaldo-planes")
    }

    /// El «Cancelar» de Archivos. En el Duo cerrado, iOS a veces lo enseña y enseguida lo guarda dentro de «Más»: se espera
    /// a que la barra se acomode y, si quedó guardado, se abre «Más».
    @MainActor
    private func cancelInFiles(_ app: XCUIApplication) -> XCUIElement {
        let cancel = app.buttons.matching(NSPredicate(format: "label IN {'Cancelar', 'Cancel', 'Cerrar', 'Close'}")).firstMatch
        let more = app.buttons["BottomOverflowBarButtonItem"].firstMatch
        let limit = Date(timeIntervalSinceNow: 35)
        while !cancel.exists, !more.exists, Date() < limit { usleep(200_000) }
        sleep(2)
        if !cancel.exists, more.exists {
            more.tap()
            _ = cancel.waitForExistence(timeout: 5)
        }
        return cancel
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

/// Solo la ruta de demostración tiene un proveedor local sin acceso a red ni al Llavero.
final class PermisosAsistenteUITests: XCTestCase {
    @MainActor
    func testRevocarHistorialYCambiarProveedor() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-cenitScreen", "asistente-conectar", "-cenitToday", "2026-10-22",
                               "-AppleLanguages", "(es)", "-AppleLocale", "es_MX"]
        app.launch()
        let providers = app.segmentedControls.firstMatch
        XCTAssertTrue(providers.waitForExistence(timeout: 30))
        XCTAssertTrue(providers.buttons["DeepSeek"].isSelected)
        let routines = app.switches.matching(NSPredicate(format: "label BEGINSWITH 'Rutinas y planes'")).firstMatch
        let history = app.switches.matching(NSPredicate(format: "label BEGINSWITH 'Tu historial'")).firstMatch
        let health = app.switches.matching(NSPredicate(format: "label BEGINSWITH 'Datos de salud'")).firstMatch
        XCTAssertEqual(routines.value as? String, "1")
        XCTAssertEqual(history.value as? String, "1")
        XCTAssertEqual(health.value as? String, "0")
        app.buttons["Probar"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["No hay conexión con el proveedor."].firstMatch.waitForExistence(timeout: 6))
        history.tap()
        XCTAssertEqual(history.value as? String, "0")
        providers.buttons["OpenAI"].tap()
        XCTAssertTrue(providers.buttons["OpenAI"].isSelected)
        XCTAssertEqual(routines.value as? String, "0")
        XCTAssertEqual(history.value as? String, "0")
        XCTAssertEqual(health.value as? String, "0")
        providers.buttons["DeepSeek"].tap()
        XCTAssertEqual(routines.value as? String, "1")
        XCTAssertEqual(history.value as? String, "0")
        app.buttons["Listo"].firstMatch.tap()
        XCTAssertTrue(providers.waitForNonExistence(timeout: 6))
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Un modelo externo'")).firstMatch.exists)
    }
}
