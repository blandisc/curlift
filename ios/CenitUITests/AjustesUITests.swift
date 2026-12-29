import XCTest

/// Ajustes: cada parte abre su control, cada cambio se ve en la serie y todo se puede interrumpir.
/// Con `TEST_RUNNER_CENIT_CAPTURE_DIR` guarda capturas y `marcas.txt` (a qué hora empezó cada gesto, para medir el video).
/// Con `TEST_RUNNER_CENIT_VENTANA=951x669` cada prueba falla de entrada si la ventana no mide eso: así una corrida con el
/// Duo cerrado no pasa por una con el Duo abierto (cerrado 466x678, abierto 951x669, iPhone 17 Pro 402x874).
final class AjustesUITests: XCTestCase {
    private var app: XCUIApplication!

    @MainActor
    private func launch(_ extra: String...) {
        continueAfterFailure = true
        app = XCUIApplication()
        app.launchArguments = ["-cenitScreen", "ajustes", "-cenitToday", "2026-10-22", "-AppleLanguages", "(es)", "-AppleLocale", "es_MX"] + extra
        app.launch()
        checkWindow()
        XCTAssertTrue(part("rest").waitForExistence(timeout: 30), "Ajustes no abrió con la próxima serie")
        sleep(1)
    }

    /// La postura del aparato es la que se pidió. En la bitácora queda la medida.
    @MainActor
    private func checkWindow() {
        let size = app.windows.firstMatch.frame.size, measured = "\(Int(size.width))x\(Int(size.height))"
        print("VENTANA · \(measured)")
        guard let expected = ProcessInfo.processInfo.environment["CENIT_VENTANA"], !expected.isEmpty else { return }
        continueAfterFailure = false
        XCTAssertEqual(measured, expected, "el aparato no está en la postura pedida")
        continueAfterFailure = true
    }

    @MainActor private func part(_ name: String) -> XCUIElement { app.buttons["ajustes.parte.\(name)"].firstMatch }

    /// Una manera de descansar: en un renglón dice «Auto» y en lista, «Automático».
    @MainActor private func option(_ name: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ AND NOT identifier BEGINSWITH 'ajustes.parte'", name)).firstMatch
    }

    @MainActor private func value(_ name: String) -> String { part(name).value as? String ?? "" }

    private static let folder = ProcessInfo.processInfo.environment["CENIT_CAPTURE_DIR"].map { URL(fileURLWithPath: $0) }

    @MainActor
    private func save(_ name: String) {
        guard let folder = Self.folder else { return }
        let window = app.windows.firstMatch.frame
        let screen = XCUIScreen.screens.first {
            let size = $0.screenshot().image.size
            return abs(max(size.width, size.height) - max(window.width, window.height)) < 3
        } ?? .main
        try? screen.screenshot().pngRepresentation.write(to: folder.appendingPathComponent("ajustes-\(name).png"))
    }

    private func mark(_ name: String) {
        guard let file = Self.folder?.appendingPathComponent("marcas.txt") else { return }
        let line = Data("\(name)\t\(Date.now.timeIntervalSince1970)\n".utf8)
        if let handle = try? FileHandle(forWritingTo: file) {
            handle.seekToEndOfFile(); handle.write(line); try? handle.close()
        } else { try? line.write(to: file) }
    }

    /// Un toque en el centro sin esperar a que la app se quede quieta: `tap()` esperaría a que acabe el ejemplo.
    @MainActor
    private func touch(_ element: XCUIElement, _ name: String) {
        bringIntoView(element)
        let point = element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        mark(name)
        point.tap()
    }

    /// Dónde empieza la hoja: en el iPhone, en la orilla; en el Duo cerrado, 8 puntos adentro; abierto, va centrada y a los
    /// lados no hay hoja que tocar.
    @MainActor
    private var sheetLeft: CGFloat { part("rest").frame.minX - 28 }

    /// En una pantalla corta (Duo cerrado) no caben a la vez la serie y su control: se desliza hasta verlo, como con el dedo.
    @MainActor
    private func bringIntoView(_ element: XCUIElement) {
        let height = app.windows.firstMatch.frame.height, margin: CGFloat = 40
        for _ in 0..<6 {
            let frame = element.frame
            let distance = frame.minY < 0 ? margin * 2 - frame.minY : min(height - margin - frame.maxY, 0)
            guard distance != 0 else { return }
            // Menos de unos 10 puntos, iOS no lo cuenta como deslizar sino como tocar lo que haya debajo.
            let shortest: CGFloat = 60
            // Desde la orilla izquierda de las tarjetas, y con pausa al final para que no siga corriendo.
            let start = app.windows.firstMatch.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: sheetLeft + 22, dy: height / 2))
            let move = distance > 0 ? min(max(distance, shortest), height * 0.35) : max(min(distance, -shortest), -height * 0.35)
            start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: move)), withVelocity: .default, thenHoldForDuration: 0.2)
        }
    }

    /// Cada parte, dos veces: su control abre completo y queda señalada.
    @MainActor
    func testCadaParteAbreSuControl() {
        launch("-cenitAvisosEstado", "permitido")
        let controls = ["screen": "Pantalla siempre encendida", "alert": "Probar", "warmup": "Calentamiento sugerido", "weight": "Kilos", "rest": "Auto"]
        for round in 1...2 {
            for name in ["screen", "alert", "warmup", "weight", "rest"] {
                touch(part(name), "parte-\(name)-\(round)")
                let control = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@ AND (elementType == 9 OR elementType == 40 OR elementType == 63)", controls[name]!)).firstMatch
                XCTAssertTrue(control.waitForExistence(timeout: 5), "\(name): no abrió su control")
                sleep(1)
                XCTAssertTrue(control.isHittable, "\(name): su control quedó fuera de la vista")
                XCTAssertTrue(part(name).isSelected, "\(name): no quedó señalada")
                if round == 1 { save("parte-\(name)") }
            }
        }
    }

    /// «Volver a ver la introducción», entre tus datos y borrar todo: abre el recorrido completo y, al cerrarlo, Ajustes sigue igual.
    @MainActor
    func testVolverAVerLaIntroduccion() {
        launch()
        let row = app.buttons["ajustes.introduccion"].firstMatch, before = value("rest")
        XCTAssertTrue(row.waitForExistence(timeout: 5), "No está el renglón")
        for _ in 0..<4 where !row.isHittable || row.frame.maxY > app.windows.firstMatch.frame.height - 40 { bringIntoView(row) }
        func edge(_ label: String) -> CGRect { app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", label)).firstMatch.frame }
        XCTAssertLessThan(edge("Ejercicios ocultos").maxY, row.frame.minY, "Va después de tus datos")
        XCTAssertGreaterThan(edge("Borrar todos mis datos").minY, row.frame.maxY, "Va antes de borrar todo")
        save("introduccion")
        // Desde la portada y a medio camino: las dos regresan aquí.
        for steps in [[], ["empezar", "puerta.strength", "practicar"]] {
            row.tap()
            XCTAssertTrue(app.buttons["recorrido.empezar"].waitForExistence(timeout: 10), "No abrió desde la portada")
            for step in steps { app.tapStep("recorrido.\(step)") }
            app.tapStep("recorrido.cerrar")
            XCTAssertTrue(app.buttons["recorrido.cerrar"].waitForNonExistence(timeout: 5), "No cerró")
            XCTAssertTrue(row.waitForExistence(timeout: 5) && row.isHittable, "No regresó a Ajustes")
            XCTAssertEqual(value("rest"), before, "Cambió un ajuste")
        }
    }

    /// Las cuatro maneras de descansar, dos vueltas, y se ve en la serie.
    @MainActor
    func testCadaManeraDeDescansar() {
        launch("-cenitAvisosEstado", "permitido")
        for round in 1...2 {
            for name in ["Auto", "Fijo", "Manual", "Por pulso"] {
                let option = option(name)
                XCTAssertTrue(option.waitForExistence(timeout: 5), "falta \(name)")
                touch(option, "descanso-\(name)-\(round)")
                usleep(1_200_000)
                if round == 1 { save("descanso-\(name)-corriendo") }
                sleep(6)
                if round == 1 { save("descanso-\(name)") }
                XCTAssertTrue(value("rest").hasPrefix(name), "la serie dice \(value("rest"))")
            }
        }
        touch(option("Auto"), "repetir-antes")
        sleep(1)
        let again = app.buttons["Ver el ejemplo acelerado"].firstMatch
        if UIAccessibility.isReduceMotionEnabled {
            XCTAssertFalse(again.exists, "con Reducir movimiento no hay nada que repetir")
        } else {
            for round in 1...2 { touch(again, "repetir-\(round)"); usleep(700_000) }
        }
        sleep(1)
        touch(option("Por pulso"), "repetir-despues")
        sleep(1)
        XCTAssertTrue(value("rest").hasPrefix("Por pulso"), "la serie dice \(value("rest"))")
    }

    /// «Probar», dos veces: el aviso de ejemplo llega, se va solo y, escondido, VoiceOver ya no lo encuentra.
    @MainActor
    func testProbarTraeElAviso() {
        launch("-cenitAvisosEstado", "permitido", "-cenitParte", "aviso")
        let sample = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'así llega con el iPhone bloqueado'")).firstMatch
        for round in 1...2 {
            XCTAssertFalse(sample.exists, "el aviso de ejemplo está antes de probar")
            touch(app.buttons["Probar"].firstMatch, "probar-\(round)")
            XCTAssertTrue(sample.waitForExistence(timeout: 3), "no enseñó cómo llega el aviso")
            if round == 1 { save("probar-listo") }
            XCTAssertTrue(sample.waitForNonExistence(timeout: 6), "el aviso de ejemplo se quedó")
        }
        save("probar-despues")
    }

    /// Toques encima de otros: gana el último y no queda nada corriendo.
    @MainActor
    func testInterrumpir() {
        launch("-cenitAvisosEstado", "permitido")
        for name in ["Fijo", "Auto", "Manual", "Por pulso", "Auto", "Fijo", "Por pulso", "Manual"] {
            touch(option(name), "encima-\(name)")
        }
        sleep(6)
        XCTAssertTrue(value("rest").hasPrefix("Manual"), "quedó en \(value("rest"))")
        XCTAssertTrue(app.staticTexts["Sin sonido, sin vibración y sin aviso"].exists)
        for name in ["screen", "weight", "alert", "rest", "warmup"] { touch(part(name), "encima-\(name)") }
        sleep(2)
        XCTAssertTrue(part("warmup").isSelected)
        XCTAssertTrue(app.switches["Calentamiento sugerido"].firstMatch.exists)
        save("interrumpido")
    }

    /// Lo que se cambia se guarda y se dice arriba.
    @MainActor
    func testLosCambiosSeVenEnLaSerie() {
        launch("-cenitAvisosEstado", "permitido")
        part("weight").tap()
        app.buttons["Libras"].firstMatch.tap()
        sleep(1)
        XCTAssertTrue(value("weight").contains("lb"), "el peso dice \(value("weight"))")
        save("libras")
        app.buttons["Kilos"].firstMatch.tap()
        sleep(1)
        XCTAssertTrue(value("weight").contains("kg"))
        part("screen").tap()
        let screen = app.switches["Pantalla siempre encendida"].firstMatch
        XCTAssertTrue(screen.waitForExistence(timeout: 5))
        screen.tap()
        sleep(1)
        XCTAssertEqual(value("screen"), "Se bloquea")
        screen.tap()
        sleep(1)
        XCTAssertEqual(value("screen"), "Encendida")
        part("warmup").tap()
        let warmup = app.switches["Calentamiento sugerido"].firstMatch
        XCTAssertTrue(warmup.waitForExistence(timeout: 5))
        warmup.tap()
        sleep(1)
        XCTAssertEqual(value("warmup"), "No")
        save("sin-calentamiento")
        warmup.tap()
        part("alert").tap()
        let sound = app.switches["Sonido"].firstMatch
        XCTAssertTrue(sound.waitForExistence(timeout: 5))
        sound.tap()
        sleep(1)
        XCTAssertEqual(value("alert"), "Vibra")
        sound.tap()
        sleep(1)
        XCTAssertEqual(value("alert"), "Suena y vibra")
    }

    /// Sin permiso de avisos lo dice donde toca, con su arreglo.
    @MainActor
    func testSinPermisoDeAvisos() {
        launch("-cenitAvisosEstado", "negado", "-cenitParte", "aviso")
        XCTAssertTrue(app.staticTexts["Tu iPhone no deja que Curlift te avise."].waitForExistence(timeout: 5))
        bringIntoView(app.buttons["Permitir"].firstMatch)
        XCTAssertTrue(app.buttons["Permitir"].firstMatch.isHittable)
        save("sin-permiso")
    }

    /// Entrar desde Tú y regresar, dos veces: con el botón y deslizando desde la orilla, también arrepintiéndose a medio
    /// camino.
    @MainActor
    func testEntrarYRegresar() {
        continueAfterFailure = true
        let row = launchInTu()
        let window = app.windows.firstMatch
        for round in 1...2 {
            touch(row, "entrar-\(round)")
            XCTAssertTrue(part("rest").waitForExistence(timeout: 5), "Ajustes no abrió")
            sleep(1)
            let left = sheetLeft, width = window.frame.width - left * 2
            let edge = window.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: left + 2, dy: window.frame.height * 0.6))
            mark("arrepentirse-\(round)")
            edge.press(forDuration: 0.05, thenDragTo: edge.withOffset(CGVector(dx: 90, dy: 0)), withVelocity: .slow, thenHoldForDuration: 0.3)
            sleep(1)
            XCTAssertTrue(part("rest").isHittable, "soltar a medio camino la sacó de Ajustes")
            if round == 1 {
                touch(app.buttons["Atrás"].firstMatch, "regresar-boton")
            } else {
                mark("regresar-deslizando")
                swipeBack(from: edge, width: width)
            }
            XCTAssertTrue(row.waitForExistence(timeout: 5))
            sleep(1)
            XCTAssertTrue(row.isHittable, "no regresó a Tú")
        }
    }

    /// El dedo recorre 80 % de la hoja, despacio. Al soltar, iOS calcula a dónde llegaría la pantalla con el avance, la
    /// velocidad y el frenado de los últimos toques, y solo regresa si pasa de 0.50 del ancho. Con `.fast` el dedo del
    /// simulador frena de golpe y queda en la raya (0.44 a 1.00): fallaba por suerte, también antes de Ajustes nuevo.
    /// Despacio queda en 0.70 a 0.75 (medido el 28 dic 2026).
    @MainActor
    private func swipeBack(from edge: XCUICoordinate, width: CGFloat) {
        edge.press(forDuration: 0.05, thenDragTo: edge.withOffset(CGVector(dx: width * 0.8, dy: 0)), withVelocity: .slow, thenHoldForDuration: 0)
    }

    /// Regresar deslizando, diez de diez. Con el Duo no regresaba nunca, ni cerrado ni abierto.
    @MainActor
    func testDiezRegresosDeslizando() {
        let row = launchInTu(), window = app.windows.firstMatch
        var results = ""
        for round in 1...10 {
            touch(row, "diez-\(round)")
            XCTAssertTrue(part("rest").waitForExistence(timeout: 5), "Ajustes no abrió")
            sleep(1)
            let left = sheetLeft, width = window.frame.width - left * 2
            let edge = window.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: left + 2, dy: window.frame.height * 0.6))
            swipeBack(from: edge, width: width)
            usleep(1_500_000)
            results += row.isHittable ? "1" : "0"
            if !row.isHittable { app.buttons["Atrás"].firstMatch.tap(); sleep(1) }
        }
        print("REGRESOS · \(results)")
        XCTAssertEqual(results, "1111111111", "regresos que se completaron")
    }

    /// Una hoja de Ajustes que sube y baja dos veces.
    @MainActor
    func testHojaSubeYBaja() {
        touch(launchInTu(), "entrar-3")
        let window = app.windows.firstMatch
        let backup = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Respaldo'")).firstMatch
        XCTAssertTrue(backup.waitForExistence(timeout: 5))
        bringIntoView(backup)
        sleep(1)
        for round in 1...2 {
            touch(backup, "hoja-\(round)")
            let create = app.buttons["Crear respaldo"].firstMatch
            XCTAssertTrue(create.waitForExistence(timeout: 5))
            sleep(1)
            mark("hoja-baja-\(round)")
            let top = window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0)).withOffset(CGVector(dx: 0, dy: create.frame.minY - 60))
            top.press(forDuration: 0.05, thenDragTo: top.withOffset(CGVector(dx: 0, dy: window.frame.height * 0.7)), withVelocity: .fast, thenHoldForDuration: 0)
            XCTAssertTrue(create.waitForNonExistence(timeout: 5), "la hoja no bajó")
            sleep(1)
        }
    }

    /// Abre en Tú y devuelve su botón de Ajustes, ya a la vista.
    @MainActor
    private func launchInTu() -> XCUIElement {
        app = XCUIApplication()
        app.launchArguments = ["-cenitScreen", "tu", "-cenitToday", "2026-10-22", "-AppleLanguages", "(es)", "-AppleLocale", "es_MX"]
        app.launch()
        checkWindow()
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Ajustes'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 30))
        for _ in 0..<4 where !row.isHittable { app.swipeUp() }
        sleep(1)
        return row
    }
}
