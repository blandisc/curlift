import XCTest

/// Ajustes: cada parte abre su control, cada cambio se ve en la serie y todo se puede interrumpir.
/// Con `TEST_RUNNER_CENIT_CAPTURE_DIR` guarda capturas y `marcas.txt` (a qué hora empezó cada gesto, para medir el video).
/// Con `TEST_RUNNER_CENIT_VENTANA=951x669` cada prueba falla de entrada si la ventana no mide eso: así una corrida con el
/// Duo cerrado no pasa por una con el Duo abierto (cerrado 466x678, abierto 951x669, iPhone 17 Pro 402x874).
final class AjustesUITests: XCTestCase {
    private var app: XCUIApplication!

    @MainActor
    private func launch(_ extra: String..., screen: String = "ajustes") {
        continueAfterFailure = true
        app = XCUIApplication()
        app.launchArguments = ["-cenitScreen", screen, "-cenitToday", "2026-10-22", "-AppleLanguages", "(es)", "-AppleLocale", "es_MX"] + extra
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

    @MainActor private func part(_ name: String) -> XCUIElement {
        let controls = ["screen", "warmup"].contains(name) ? app.switches : app.buttons
        return controls["ajustes.parte.\(name)"].firstMatch
    }

    /// Una manera de descansar: en un renglón dice «Auto» y en lista, «Automático».
    @MainActor private func option(_ name: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ AND NOT identifier BEGINSWITH 'ajustes.parte'", name)).firstMatch
    }

    @MainActor private func value(_ name: String) -> String { part(name).value as? String ?? "" }

    /// Con la Mac ocupada, el valor llega un instante después del toque.
    @MainActor private func waitFor(_ timeout: TimeInterval = 4, _ done: () -> Bool) {
        let limit = Date().addingTimeInterval(timeout)
        while !done(), Date() < limit { RunLoop.current.run(until: Date().addingTimeInterval(0.1)) }
    }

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
    private var sheetLeft: CGFloat { app.buttons["ajustes.perfil"].firstMatch.frame.minX - 16 }

    /// En una pantalla corta (Duo cerrado) no caben a la vez la serie y su control: se desliza hasta verlo, como con el dedo.
    @MainActor
    private func bringIntoView(_ element: XCUIElement) {
        let height = app.windows.firstMatch.frame.height, margin: CGFloat = 40
        for _ in 0..<16 {
            let frame = element.frame
            let top = app.buttons["ajustes.cerrar"].firstMatch.frame.maxY
            let distance = frame.minY < top ? top - frame.minY : min(height - margin - frame.maxY, 0)
            guard distance != 0 else { return }
            // Menos de unos 10 puntos, iOS no lo cuenta como deslizar sino como tocar lo que haya debajo.
            let shortest: CGFloat = 60
            // Desde la orilla izquierda de las tarjetas, y con pausa al final para que no siga corriendo.
            let start = app.windows.firstMatch.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: sheetLeft + 22, dy: height / 2))
            let move = distance > 0 ? min(max(distance, shortest), height * 0.35) : max(min(distance, -shortest), -height * 0.35)
            start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: move)), withVelocity: .default, thenHoldForDuration: 0.2)
        }
    }

    @MainActor
    func testOpcionesVisiblesYPares() {
        launch("-cenitUnits", "kg")
        let gym = option("Gimnasios y discos")
        bringIntoView(gym)
        gym.tap()
        let options = app.buttons["gym.options"].firstMatch
        let pairs = app.buttons["gym.pairs"].firstMatch
        for control in [options, pairs] {
            XCTAssertTrue(control.waitForExistence(timeout: 5))
            // El sistema devuelve 43.999… por redondeo.
            XCTAssertGreaterThanOrEqual(control.frame.height.rounded(), 44)
            XCTAssertGreaterThanOrEqual(control.frame.width.rounded(), 44)
        }
        options.tap()
        XCTAssertTrue(app.buttons["Borrar gimnasio"].waitForExistence(timeout: 3))
        app.buttons["Cambiar nombre"].tap()
        app.alerts.buttons["Ahora no"].tap()
        for _ in 0..<4 where !pairs.isHittable { app.swipeUp() }
        pairs.tap()
        option("25 kg").tap()
        app.buttons["2 pares"].tap()
        pairs.tap()
        XCTAssertTrue(option("25 kg · 2 pares").waitForExistence(timeout: 3))
    }

    @MainActor
    func testCambioDeUnidadConEquipoPersonalizado() {
        launch("-cenitUnits", "kg")
        let gym = option("Gimnasios y discos")
        bringIntoView(gym)
        gym.tap()
        let units = option("Discos en")
        XCTAssertTrue(units.waitForExistence(timeout: 5))
        for _ in 0..<6 where !units.isHittable { app.swipeUp() }
        units.tap()
        let alert = app.alerts["¿Cambiar de unidad?"]
        app.buttons["Libras"].tap()
        XCTAssertTrue(alert.waitForExistence(timeout: 3))
        XCTAssertTrue(alert.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "Barras")).firstMatch.exists)
        alert.buttons["Ahora no"].tap()
        XCTAssertTrue(app.buttons["Kilos"].isSelected)
        app.buttons["Libras"].tap()
        alert.buttons["Cambiar"].tap()
        XCTAssertTrue(app.buttons["Libras"].isSelected)
        app.buttons["Kilos"].tap()
        XCTAssertFalse(alert.waitForExistence(timeout: 1))
        XCTAssertTrue(app.buttons["Kilos"].isSelected)
    }

    @MainActor
    func testCorreoNoDisponible() {
        launch("-cenitSinCorreo", "YES")
        let help = option("Ayuda y comentarios")
        bringIntoView(help)
        let alert = app.alerts["No se pudo abrir el correo"]
        help.tap()
        XCTAssertTrue(alert.staticTexts["support@example.com"].waitForExistence(timeout: 3))
        alert.buttons["Copiar"].tap()
        XCTAssertTrue(alert.waitForNonExistence(timeout: 3))
        help.tap()
        alert.buttons["Abrir la guía"].tap()
        XCTAssertTrue(app.buttons["guia.buscar"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testFichasDesplegables() {
        launch("-cenitAvisosEstado", "permitido")
        for (name, control) in [("rest", option("Auto")),
                                ("alert", app.buttons["ajustes.alert.probar"].firstMatch),
                                ("reminder", app.switches["ajustes.reminder.enabled"].firstMatch)] {
            let header = part(name)
            bringIntoView(header)
            header.tap()
            guard control.waitForExistence(timeout: 5) else {
                return XCTFail("No apareció el control de \(name)")
            }
            bringIntoView(control)
            XCTAssertTrue(control.isHittable, "Control de \(name) fuera de alcance")
            if name == "rest" { XCTAssertFalse(app.staticTexts["Tu próxima serie"].exists) }
            bringIntoView(header)
            // En su primer renglón: abierta, el centro de la ficha ya son sus controles.
            header.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 60, dy: 20)).tap()
            XCTAssertTrue(control.waitForNonExistence(timeout: 5), "No se cerró \(name)")
            Thread.sleep(forTimeInterval: 1)
            XCTAssertGreaterThanOrEqual(header.frame.minY, app.buttons["ajustes.cerrar"].firstMatch.frame.maxY - 8, "Al cerrar, \(name) quedó detrás del título")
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
        part("rest").tap()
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
        launch("-cenitAvisosEstado", "permitido")
        touch(part("alert"), "abrir-avisos")
        let sample = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'así llega con el iPhone bloqueado'")).firstMatch
        for round in 1...2 {
            XCTAssertFalse(sample.exists, "el aviso de ejemplo está antes de probar")
            touch(app.buttons["ajustes.alert.probar"].firstMatch, "probar-\(round)")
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
        part("rest").tap()
        for name in ["Fijo", "Auto", "Manual", "Por pulso", "Auto", "Fijo", "Por pulso", "Manual"] {
            touch(option(name), "encima-\(name)")
        }
        sleep(6)
        XCTAssertTrue(value("rest").hasPrefix("Manual"), "quedó en \(value("rest"))")
        XCTAssertTrue(app.staticTexts["Sin sonido, sin vibración y sin aviso"].exists)
        for name in ["screen", "weight.lb", "alert", "rest", "warmup"] { touch(part(name), "encima-\(name)") }
        sleep(2)
        XCTAssertFalse(value("warmup").isEmpty)
        save("interrumpido")
    }

    @MainActor
    func testCambiosDirectos() {
        launch("-cenitAvisosEstado", "permitido")
        let kg = part("weight.kg"), lb = part("weight.lb")
        bringIntoView(kg)
        XCTAssertEqual(kg.frame.midY, lb.frame.midY, accuracy: 1)
        XCTAssertLessThan(kg.frame.maxX, lb.frame.minX)
        for button in [kg, lb] {
            XCTAssertGreaterThanOrEqual(button.frame.width, 44)
            XCTAssertGreaterThanOrEqual(button.frame.height, 44)
        }
        let initial = kg.isSelected ? kg : lb
        let other = kg.isSelected ? lb : kg
        for button in [other, other, initial] {
            touch(button, "unidad")
            XCTAssertTrue(button.isSelected)
            XCTAssertNotEqual(kg.isSelected, lb.isSelected)
        }
        for (name, label) in [("screen", "Pantalla encendida"), ("warmup", "Calentamiento")] {
            let toggle = part(name)
            bringIntoView(toggle)
            XCTAssertEqual(toggle.label, label)
            let before = value(name)
            XCTAssertFalse(before.isEmpty)
            toggle.tap()
            waitFor { self.value(name) != before }
            XCTAssertNotEqual(value(name), before)
            // Sobre el dibujo, a la izquierda del interruptor.
            toggle.coordinate(withNormalizedOffset: CGVector(dx: -0.6, dy: 0.5)).tap()
            waitFor { self.value(name) == before }
            XCTAssertEqual(value(name), before)
        }
        let alert = part("alert")
        bringIntoView(alert)
        let before = value("alert")
        alert.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.8)).tap()
        let sound = app.switches["Sonido"].firstMatch
        let vibration = app.switches["Vibración"].firstMatch
        XCTAssertTrue(sound.waitForExistence(timeout: 5))
        XCTAssertEqual(value("alert"), before)
        for (control, expected) in [(sound, "Vibra"), (vibration, ""), (sound, "Suena"), (vibration, before)] {
            bringIntoView(control)
            control.tap()
            if expected.isEmpty {
                XCTAssertTrue(["No te avisa", "Avisa bloqueado"].contains(value("alert")))
            } else { XCTAssertEqual(value("alert"), expected) }
        }
    }

    /// Sin permiso de avisos lo dice donde toca, con su arreglo.
    @MainActor
    func testSinPermisoDeAvisos() {
        launch("-cenitAvisosEstado", "negado")
        touch(part("alert"), "abrir-avisos")
        XCTAssertTrue(app.staticTexts["Tu iPhone no deja que Curlift te avise."].waitForExistence(timeout: 5))
        bringIntoView(app.buttons["Permitir"].firstMatch)
        XCTAssertTrue(app.buttons["Permitir"].firstMatch.isHittable)
        save("sin-permiso")
    }

    @MainActor
    func testCierreFijoYArrastre() {
        launch()
        let close = app.buttons["ajustes.cerrar"].firstMatch
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        let frame = close.frame
        XCTAssertEqual(frame.width, 44, accuracy: 1)
        XCTAssertEqual(frame.height, 44, accuracy: 1)
        XCTAssertEqual(frame.midY, app.staticTexts["Ajustes"].firstMatch.frame.midY, accuracy: 2)
        let erase = option("Borrar todos mis datos")
        bringIntoView(erase)
        XCTAssertTrue(erase.isHittable)
        XCTAssertEqual(close.frame, frame)
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "label == 'Cerrar'")).count, 1)
        close.tap()
        XCTAssertTrue(close.waitForNonExistence(timeout: 5))
        let avatar = option("Tú,")
        XCTAssertTrue(avatar.waitForExistence(timeout: 5))
        for id in ["ajustes.perfil", "ajustes.parte.rest"] {
            avatar.tap()
            let origin = app.buttons[id].firstMatch
            XCTAssertTrue(origin.waitForExistence(timeout: 5))
            let start = origin.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95))
            start.press(forDuration: 0.08, thenDragTo: end, withVelocity: .fast, thenHoldForDuration: 0)
            XCTAssertTrue(close.waitForNonExistence(timeout: 5))
        }
    }

    @MainActor
    func testCierrePerfilYEquipo() {
        launch()
        let close = app.buttons["ajustes.hoja.cerrar"].firstMatch
        func closeSheet(_ origin: XCUIElement) {
            guard origin.waitForExistence(timeout: 5) else { return XCTFail("Falta el acceso") }
            for _ in 0..<6 where !origin.isHittable { app.swipeUp() }
            origin.tap()
            guard close.waitForExistence(timeout: 5) else { return XCTFail("Falta el cierre") }
            XCTAssertGreaterThanOrEqual(close.frame.width, 44)
            XCTAssertGreaterThanOrEqual(close.frame.height, 44)
            close.tap()
            XCTAssertTrue(close.waitForNonExistence(timeout: 5))
            XCTAssertTrue(origin.isHittable)
        }
        closeSheet(app.buttons["ajustes.perfil"].firstMatch)
        let gym = option("Gimnasios y discos")
        bringIntoView(gym)
        gym.tap()
        for title in ["Mancuernas", "Barras", "Máquinas", "Peso corporal", "Discos en"] {
            closeSheet(option(title))
        }
    }

    @MainActor
    func testCerrarCadaHojaRegresaAAjustes() {
        launch("-cenitClaude", "renglon", screen: "claude-ajustes")
        let close = app.buttons["ajustes.hoja.cerrar"].firstMatch
        let settings = app.buttons["ajustes.cerrar"].firstMatch
        for title in ["Apple Watch", "Apple Salud", "Claude y ChatGPT", "Respaldo", "Copias de rutinas", "Exportar",
                      "Objetivo", "Días por semana", "Salud y privacidad"] {
            let row = option(title)
            guard row.waitForExistence(timeout: 5) else { return XCTFail("Falta la entrada de \(title)") }
            bringIntoView(row)
            row.tap()
            guard close.waitForExistence(timeout: 5) else { return XCTFail("Falta el cierre en \(title)") }
            XCTAssertTrue(app.staticTexts[title].firstMatch.exists, title)
            XCTAssertEqual(close.label, "Cerrar", title)
            XCTAssertGreaterThanOrEqual(close.frame.width, 44, title)
            XCTAssertGreaterThanOrEqual(close.frame.height, 44, title)
            if title == "Apple Salud" {
                let y = close.frame.midY
                app.swipeUp()
                XCTAssertEqual(close.frame.midY, y, accuracy: 1)
                XCTAssertTrue(app.staticTexts[title].firstMatch.isHittable)
            }
            XCTAssertTrue(close.isHittable, title)
            close.tap()
            guard close.waitForNonExistence(timeout: 5) else { return XCTFail("Sigue abierta \(title)") }
            XCTAssertTrue(settings.waitForExistence(timeout: 5) && settings.isHittable, title)
            XCTAssertTrue(row.isHittable, "Se perdió el lugar en Ajustes al cerrar \(title)")
        }
    }

    /// Una hoja de Ajustes que sube y baja dos veces.
    @MainActor
    func testHojaSubeYBaja() {
        launch()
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

}
