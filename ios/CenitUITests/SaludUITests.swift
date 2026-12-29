import XCTest

/// Apple Salud de verdad en el simulador: la demo con HealthKit (`-cenitSalud real`) y el sembrador de pulso
/// (`-cenitSaludSembrar YES`, solo en Debug), que hace de Apple Watch y escribe una muestra cada 5 s en Salud. Recorre una
/// sesión corta con descanso por pulso, termina, guarda y abre la app Salud. Esquema `CenitUI`.
/// Con `CENIT_CAPTURE_DIR=/ruta` (o `TEST_RUNNER_CENIT_CAPTURE_DIR`) guarda una captura por paso.
final class SaludUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testSessionWithHealthPulse() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-cenitScreen", "hoy", "-cenitSalud", "real", "-cenitSaludSembrar", "YES",
                               "-AppleLanguages", "(es)", "-AppleLocale", "es_MX"]
        app.launch()

        // La hoja de permisos (la primera vez).
        _ = allowHealth(in: app)

        // La sesión se abre sola (Empuje B). Hasta la primera serie de trabajo.
        let primary = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Hecha' OR label BEGINSWITH 'Hecho el calentamiento'")).firstMatch
        XCTAssertTrue(primary.waitForExistence(timeout: 20))
        // El pulso de la cabecera llega de Salud (el sembrador escribe cada 5 s).
        sleep(12)
        capture("1-cabecera-pulso")
        var guardCount = 0
        while app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Hecho el calentamiento'")).firstMatch.exists, guardCount < 6 {
            app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Hecho el calentamiento'")).firstMatch.tap()
            skipRestIfAny(app)
            guardCount += 1
        }
        let work = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Hecha'")).firstMatch
        XCTAssertTrue(work.waitForExistence(timeout: 5))
        work.tap()
        dismissEffortIfAny(app)

        // Descanso por pulso: espera a que baje (meta −30 % desde el pico).
        sleep(30)
        capture("2-descanso-pulso")
        sleep(30)
        capture("2b-descanso-pulso")
        let skip = app.skipRest
        let deadline = Date().addingTimeInterval(200)
        while skip.exists, Date() < deadline { sleep(5) }
        capture("3-descanso-terminado")

        // Una serie más y terminar.
        if work.waitForExistence(timeout: 5) { work.tap() }
        sleep(6)
        app.buttons["Pausar o terminar"].tap()
        let finish = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Revisar y terminar'")).firstMatch
        XCTAssertTrue(finish.waitForExistence(timeout: 5))
        finish.tap()

        // El Fin: las cifras llegan de Salud.
        XCTAssertTrue(app.staticTexts["¿Qué tan dura fue?"].waitForExistence(timeout: 10))
        sleep(3)
        capture("4-fin")
        app.swipeUp()
        capture("5-fin-pulso")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Duro'")).firstMatch.tap()
        let save = app.buttons["Guardar"]
        for _ in 0..<4 where !save.isHittable { app.swipeUp() }
        save.tap()
        sleep(4)

        // La app Salud: el entrenamiento guardado.
        openWorkoutsInHealth()

        // Cuerpo lee el peso que hay en Salud (el sembrador dejó 80 kg).
        app.terminate()
        app.launchArguments = ["-cenitScreen", "hoy", "-cenitSalud", "real", "-cenitCuerpoHoja", "YES",
                               "-AppleLanguages", "(es)", "-AppleLocale", "es_MX"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Últimas lecturas"].waitForExistence(timeout: 20), "Cuerpo no trae las lecturas de Salud")
        capture("6-cuerpo-con-peso")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS '80'")).firstMatch.exists, "Cuerpo no muestra los 80 kg de Salud")
    }

    /// Cuerpo con Apple Salud de verdad: la hoja de Cuerpo pide el permiso (o, si ya se contestó, lleva a Salud) y, con
    /// permiso, muestra el peso que hay en Salud. Necesita Salud en el simulador: el del proyecto está adelgazado (`simslim
    /// on <udid> --except health` lo enciende; sin él, `healthd` no corre y ninguna app puede pedir permiso). La hoja del
    /// sistema sale solo la primera vez.
    @MainActor
    func testBodyConnectsToHealth() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-cenitScreen", "hoy", "-cenitSalud", "real", "-cenitCuerpoHoja", "YES",
                               "-AppleLanguages", "(es)", "-AppleLocale", "es_MX"]
        app.launch()
        // Si Entrenar pidió el permiso al abrir, se acepta aquí; si no, lo pide Cuerpo.
        let askedAtLaunch = allowHealth(in: app)
        let connect = app.buttons["Conectar Apple Salud"]
        if connect.waitForExistence(timeout: 8) {
            capture("cuerpo-1-conectar")
            connect.tap()
            sleep(4)
            capture("cuerpo-1b-tras-tocar")
            // La hoja del sistema sale una sola vez por simulador: se revisa en uno nuevo (`CENIT_SALUD_NUEVO=1`).
            let asked = allowHealth(in: app) || askedAtLaunch
            if !asked, ProcessInfo.processInfo.environment["CENIT_SALUD_NUEVO"] == nil {
                throw XCTSkip("No revisada: el permiso de Salud ya se contestó en este simulador. Corre en uno nuevo.")
            }
            XCTAssertTrue(asked, "Conectar Apple Salud no abrió la hoja del sistema")
        }
        sleep(3)
        capture("cuerpo-2-con-permiso")
        // Con permiso: el peso de Salud o, si Salud no tiene lecturas, volver a traerlo y los pasos para encenderlo.
        let weight = app.staticTexts["Últimas lecturas"]
        let noWeight = app.staticTexts["Tu peso no llegó de Salud"]
        if !weight.waitForExistence(timeout: 10) {
            XCTAssertTrue(noWeight.exists && app.buttons["Traer de Salud"].isEnabled, "Cuerpo no muestra ni el peso ni cómo traerlo")
        }
    }

    /// Abre la app Salud y llega a Entrenamientos (pasando la bienvenida de Salud si aparece).
    @MainActor
    func openWorkoutsInHealth() {
        let health = XCUIApplication(bundleIdentifier: "com.apple.Health")
        health.terminate()
        health.activate()
        sleep(3)
        let skip = ["Continue", "Continuar", "Siguiente", "Next", "Omitir", "Skip", "Ahora no", "Not Now", "Listo", "Done",
                    "Configurar más tarde", "Set Up Later", "OK", "Aceptar"]
        for _ in 0..<12 {
            guard let name = skip.first(where: { health.buttons[$0].exists && health.buttons[$0].isHittable }) else { break }
            health.buttons[name].tap()
            sleep(1)
        }
        capture("6-salud")
        for name in ["Explorar", "Browse"] {
            let tab = health.buttons.matching(NSPredicate(format: "label == %@", name)).firstMatch
            if tab.exists { tab.tap(); sleep(1); tab.tap(); break }
        }
        sleep(2)
        // Explorar → Actividad → Entrenamientos (la búsqueda de Salud no sirve en el simulador adelgazado).
        let activity = health.descendants(matching: .any).matching(NSPredicate(format: "label == 'Actividad' OR label == 'Activity'")).firstMatch
        if activity.waitForExistence(timeout: 5) { activity.tap() }
        sleep(2)
        capture("7-salud-actividad")
        let workouts = health.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS[c] 'ntrenamiento' OR label CONTAINS[c] 'orkout'")).firstMatch
        if workouts.exists { workouts.tap() }
        sleep(2)
        capture("8-salud-entrenamientos")
        for name in ["Mostrar todos los datos", "Show All Data"] {
            let cell = health.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
            for _ in 0..<4 where !cell.exists { health.swipeUp() }
            if cell.exists { cell.tap(); sleep(2); capture("9-salud-todos"); break }
        }
        let row = health.cells.matching(NSPredicate(format: "label CONTAINS[c] 'fuerza' OR label CONTAINS[c] 'strength' OR label CONTAINS[c] 'Curlift'")).firstMatch
        if row.exists { row.tap(); sleep(2); capture("10-salud-entrenamiento") }
    }

    /// Solo la app Salud (después de `testSessionWithHealthPulse`).
    @MainActor
    func testHealthAppShowsWorkouts() {
        openWorkoutsInHealth()
    }

    @MainActor
    private func skipRestIfAny(_ app: XCUIApplication) {
        let skip = app.skipRest
        if skip.waitForExistence(timeout: 2) { skip.tap() }
    }

    @MainActor
    private func dismissEffortIfAny(_ app: XCUIApplication) {
        let good = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Bien'")).firstMatch
        if good.waitForExistence(timeout: 2), good.isHittable { good.tap() }
    }

    /// Acepta la hoja de Apple Salud (como `FirstRunUITests`).
    @MainActor
    private func allowHealth(in app: XCUIApplication) -> Bool {
        let selectAll = NSPredicate(format: "label BEGINSWITH[c] 'Select All' OR label BEGINSWITH[c] 'Seleccionar'"
                                    + " OR label BEGINSWITH[c] 'Turn On All' OR label BEGINSWITH[c] 'Activar'")
        let all = app.descendants(matching: .any).matching(selectAll).firstMatch
        guard all.waitForExistence(timeout: 10) else { return false }
        all.tap()
        let allow = app.buttons.matching(NSPredicate(format: "label IN {'Continue', 'Continuar', 'Allow', 'Permitir'}")).firstMatch
        for _ in 0..<6 {
            if allow.exists && allow.isHittable {
                // Con la lista todavía en movimiento, el toque solo la frena: se deja asentar y se confirma que avanzó.
                sleep(1)
                let title = allow.label
                allow.tap()
                sleep(2)
                if !(allow.exists && allow.isHittable && allow.label == title) { break }
            } else {
                app.swipeUp()
            }
        }
        let range = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH[c] 'Past 30' OR label BEGINSWITH[c] 'Últimos 30'")).firstMatch
        if range.waitForExistence(timeout: 5) { range.tap() }
        let finalAllow = app.buttons.matching(NSPredicate(format: "label IN {'Allow', 'Permitir'}")).firstMatch
        if finalAllow.waitForExistence(timeout: 5) { finalAllow.tap() }
        return true
    }

    @MainActor
    private func capture(_ name: String) {
        let shot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        if let dir = ProcessInfo.processInfo.environment["CENIT_CAPTURE_DIR"] {
            try? shot.pngRepresentation.write(to: URL(fileURLWithPath: dir).appending(path: "salud-\(name).png"))
        }
    }
}
