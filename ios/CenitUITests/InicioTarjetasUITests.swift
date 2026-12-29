import XCTest

/// La parte de arriba del Inicio, con el dedo: deslizar, traer un entrenamiento a hoy y descartar uno abierto.
final class InicioTarjetasUITests: XCTestCase {
    @MainActor private lazy var app = XCUIApplication()

    override func setUp() { continueAfterFailure = false }

    private static let rest = ["-cenitToday", "2026-12-27", "-cenitHoy", "descansa-hoy", "-cenitScreen", "hoy"]
    private static let open = ["-cenitToday", "2026-10-22", "-cenitScreen", "hoy-entrenando", "-cenitSinTerminar", "3"]

    @MainActor
    private func launch(_ arguments: [String]) {
        app.launchArguments = arguments + ["-cenitMostrarInicioReloj", "YES", "-AppleLanguages", "(es-MX)", "-AppleLocale", "es_MX"]
        app.launch()
        XCTAssertTrue(deck.waitForExistence(timeout: 30))
        Thread.sleep(forTimeInterval: 2.5)
    }

    @MainActor private var deck: XCUIElement { app.otherElements["Tus entrenamientos"].firstMatch }

    @MainActor
    private func save(_ name: String) {
        let env = ProcessInfo.processInfo.environment
        guard let folder = env["CENIT_CAPTURE_DIR"] else { return }
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: folder).appendingPathComponent((env["CENIT_CAPTURE_PREFIX"] ?? "") + name + ".png"))
    }

    /// Las palabras de la tarjeta que está enfrente, por su lugar: XCUITest también enseña las que están ocultas para VoiceOver.
    @MainActor
    private var front: String {
        let place = deck.frame, buttons = ["Hacerla hoy", "Empezar", "Movilidad 10 min", "Entrenar"]
        return deck.staticTexts.matching(NSPredicate(format: "label != ''")).allElementsBoundByIndex
            .filter { $0.frame.minX >= place.minX + 10 && $0.frame.minX <= place.minX + 90 && !buttons.contains($0.label) }.map(\.label).joined(separator: " | ")
    }

    /// Un botón de la tarjeta de enfrente, por su lugar: XCUITest cree que las telas de las de junto, ocultas y recortadas, lo tapan.
    @MainActor
    private func button(_ label: String) -> XCUICoordinate? {
        let place = deck.frame
        return deck.buttons.matching(NSPredicate(format: "label == %@", label)).allElementsBoundByIndex
            .first { $0.frame.minX >= place.minX + 10 && $0.frame.maxX <= place.maxX - 10 }?.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
    }

    /// Arrastra desde un punto de las tarjetas, sin inercia si se detiene al final.
    @MainActor
    private func drag(from: CGVector, by: CGVector, hold: TimeInterval = 0.2, velocity: XCUIGestureVelocity = .default) {
        let start = deck.coordinate(withNormalizedOffset: from)
        start.press(forDuration: 0, thenDragTo: start.withOffset(by), withVelocity: velocity, thenHoldForDuration: hold)
    }

    @MainActor
    private func withoutWaiting(_ body: () -> Void) {
        let name = Selector(("waitForQuiescenceIncludingAnimationsIdle:isPreEvent:"))
        guard let type = NSClassFromString("XCUIApplicationProcess"), let method = class_getInstanceMethod(type, name) else {
            return XCTFail("Esta versión de XCTest ya no espera con ese nombre")
        }
        let skip: @convention(block) (AnyObject, Bool, Bool) -> Bool = { _, _, _ in true }
        let original = method_setImplementation(method, imp_implementationWithBlock(skip))
        defer { method_setImplementation(method, original) }
        body()
    }

    @MainActor
    func testDeslizarTraeLaSiguienteYRegresa() {
        launch(Self.rest)
        let first = front
        XCTAssertTrue(first.contains("Descanso"), first)
        // Poquito y despacio: regresa a la misma.
        drag(from: CGVector(dx: 0.6, dy: 0.4), by: CGVector(dx: -60, dy: 0), hold: 0.4)
        Thread.sleep(forTimeInterval: 1)
        XCTAssertEqual(front, first, "Un jalón corto no cambia de tarjeta")
        save("mazo-1")
        drag(from: CGVector(dx: 0.7, dy: 0.4), by: CGVector(dx: -220, dy: 0))
        Thread.sleep(forTimeInterval: 1)
        XCTAssertTrue(front.contains("Mañana"), "Después de hoy sigue mañana: \(front)")
        XCTAssertFalse(front.contains("Descanso"), front)
        save("mazo-2")
        // Un toque rápido, aunque el dedo camine poco.
        drag(from: CGVector(dx: 0.6, dy: 0.4), by: CGVector(dx: -90, dy: 0), hold: 0, velocity: .fast)
        Thread.sleep(forTimeInterval: 1)
        XCTAssertFalse(front.contains("Mañana"), "Un toque rápido pasa a la siguiente: \(front)")
        for _ in 0..<2 {
            drag(from: CGVector(dx: 0.2, dy: 0.4), by: CGVector(dx: 220, dy: 0))
            Thread.sleep(forTimeInterval: 1)
        }
        XCTAssertEqual(front, first, "De regreso a hoy")
        // En la orilla cede y regresa.
        drag(from: CGVector(dx: 0.2, dy: 0.4), by: CGVector(dx: 220, dy: 0))
        Thread.sleep(forTimeInterval: 1)
        XCTAssertEqual(front, first)
    }

    /// Una de las palabras de la tarjeta de enfrente, por su lugar.
    @MainActor
    private func words(_ start: String, at share: CGFloat = 0.5) -> XCUICoordinate? {
        let place = deck.frame
        return deck.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", start)).allElementsBoundByIndex
            .first { $0.frame.minX >= place.minX + 10 && $0.frame.minX <= place.minX + 90 }?.coordinate(withNormalizedOffset: CGVector(dx: share, dy: 0.5))
    }

    /// Con la sesión abierta, tocar sobre «Vas en Sentadilla con copa» no hacía nada y sobre la foto sí.
    @MainActor
    func testTocarLasPalabrasAbreLoMismoQueLaFoto() throws {
        let session = ["-cenitToday", "2026-10-22", "-cenitScreen", "hoy-entrenando"], plain = ["-cenitToday", "2026-10-22", "-cenitScreen", "hoy"]
        for start in ["Descanso", "Empuje B", "Vas en"] {
            launch(session)
            try XCTUnwrap(words(start), "No se ve «\(start)»: \(front)").tap()
            XCTAssertTrue(app.buttons["Pausar o terminar"].waitForExistence(timeout: 6), "Tocar «\(start)» no abrió la sesión")
            app.terminate()
        }
        for start in ["Hoy toca", "Empuje B"] {
            launch(plain)
            try XCTUnwrap(words(start), "No se ve «\(start)»: \(front)").tap()
            XCTAssertTrue(deck.waitForNonExistence(timeout: 6), "Tocar «\(start)» no abrió la rutina")
            app.terminate()
        }
        // «Cambiar» sigue siendo suyo y deslizar empezando en las palabras pasa de tarjeta.
        launch(plain)
        let first = front
        // Desde el final del detalle: el nombre queda pegado a la orilla y el dedo se saldría de la pantalla.
        let start = try XCTUnwrap(words("55 min", at: 0.95))
        start.press(forDuration: 0, thenDragTo: start.withOffset(CGVector(dx: -220, dy: 0)), withVelocity: .default, thenHoldForDuration: 0.2)
        Thread.sleep(forTimeInterval: 1)
        XCTAssertTrue(deck.exists)
        XCTAssertNotEqual(front, first, "Deslizar desde las palabras no pasó de tarjeta")
        app.terminate()
        launch(plain)
        app.buttons["Cambiar"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Hoy mejor hago"].firstMatch.waitForExistence(timeout: 6))
    }

    /// Encargo: «Deslizar tarjetas no pelea con bajar la página».
    @MainActor
    func testDeslizarNoPeleaConBajarLaPagina() {
        // Extendido: contraído, el Inicio cabe casi completo y no hay página que bajar.
        launch(Self.rest + ["-cenit.inicio.extendido", "YES", "-cenit.inicio.extendido.corta", "YES"])
        let first = front, place = deck.frame.minY
        // De lado, aunque el dedo baje un poco: la página no se mueve.
        drag(from: CGVector(dx: 0.7, dy: 0.5), by: CGVector(dx: -deck.frame.width * 0.6, dy: -40))
        Thread.sleep(forTimeInterval: 1)
        XCTAssertNotEqual(front, first)
        XCTAssertEqual(deck.frame.minY, place, accuracy: 1, "Al deslizar de lado la página se movió")
        let second = front
        // Hacia arriba, aunque el dedo se vaya de lado: la página baja y la tarjeta es la misma.
        drag(from: CGVector(dx: 0.5, dy: 0.8), by: CGVector(dx: -40, dy: -200))
        Thread.sleep(forTimeInterval: 1.5)
        XCTAssertLessThan(deck.frame.minY, place - 60, "La página no bajó al jalar desde una tarjeta")
        drag(from: CGVector(dx: 0.5, dy: 0.6), by: CGVector(dx: 0, dy: 400))
        Thread.sleep(forTimeInterval: 1.5)
        XCTAssertEqual(deck.frame.minY, place, accuracy: 1)
        XCTAssertEqual(front, second, "Bajar la página cambió de tarjeta")
    }

    /// Se agarra a medio camino: dos toques rápidos seguidos avanzan dos, y uno al revés regresa. Entre dos gestos de XCUITest
    /// pasan de 0.8 a 0.9 s; tres veces más despacio equivale a unos 280 ms entre dedo y dedo. Medido el 28 dic 2026: abajo de
    /// 250 ms, si el segundo es corto, avanza una.
    @MainActor
    func testSeAgarraAMedioCamino() {
        launch(["-cenitLento", "3"] + Self.rest)
        let first = front
        withoutWaiting {
            drag(from: CGVector(dx: 0.7, dy: 0.4), by: CGVector(dx: -200, dy: 0), hold: 0, velocity: .fast)
            drag(from: CGVector(dx: 0.2, dy: 0.4), by: CGVector(dx: 230, dy: 0), hold: 0, velocity: .fast)
        }
        Thread.sleep(forTimeInterval: 5)
        XCTAssertEqual(front, first, "Agarrada a medio camino no regresó")
        withoutWaiting {
            for _ in 0..<2 { drag(from: CGVector(dx: 0.7, dy: 0.4), by: CGVector(dx: -200, dy: 0), hold: 0, velocity: .fast) }
        }
        Thread.sleep(forTimeInterval: 5)
        XCTAssertNotEqual(front, first)
        XCTAssertFalse(front.contains("Mañana"), "Dos seguidos avanzan dos: \(front)")
    }

    @MainActor
    func testTocarLaQueSeAsomaYSusAros() {
        launch(Self.rest)
        deck.coordinate(withNormalizedOffset: CGVector(dx: 0.96, dy: 0.5)).tap()
        Thread.sleep(forTimeInterval: 1)
        XCTAssertTrue(front.contains("Mañana"), "Tocar la que se asoma la trae: \(front)")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Hoy, '")).firstMatch.tap()
        Thread.sleep(forTimeInterval: 1)
        XCTAssertTrue(front.hasPrefix("Hoy | Descanso"), "Su círculo regresa: \(front)")
    }

    @MainActor
    func testHacerlaHoyYDeshacer() {
        launch(Self.rest)
        let first = front
        drag(from: CGVector(dx: 0.7, dy: 0.4), by: CGVector(dx: -220, dy: 0))
        Thread.sleep(forTimeInterval: 1)
        let tomorrow = front
        // Primero se deshace, que el aviso dura 5 segundos; luego se trae otra vez y se mira con calma.
        button("Hacerla hoy")?.tap()
        app.buttons["Deshacer"].firstMatch.tap()
        Thread.sleep(forTimeInterval: 1.5)
        XCTAssertEqual(front, first, "Deshacer no regresó el descanso")
        drag(from: CGVector(dx: 0.7, dy: 0.4), by: CGVector(dx: -220, dy: 0))
        Thread.sleep(forTimeInterval: 1)
        XCTAssertEqual(front, tomorrow, "Deshacer no la regresó a mañana")
        button("Hacerla hoy")?.tap()
        Thread.sleep(forTimeInterval: 1)
        save("hacerla-hoy")
        XCTAssertTrue(front.contains("Empuje B") && !front.contains("Mañana"), "Queda enfrente la de hoy: \(front)")
        XCTAssertNotNil(button("Empezar"))
        XCTAssertFalse(deck.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Mañana, '")).firstMatch.exists, "Mañana ya no la repite")
        XCTAssertTrue(deck.buttons.matching(NSPredicate(format: "label BEGINSWITH 'El martes, '")).firstMatch.exists, "Las demás siguen a la vista")
    }

    @MainActor
    func testCambiarYMejorDescanso() {
        launch(Self.rest)
        button("Entrenar")?.tap()
        XCTAssertTrue(app.staticTexts["Hoy quiero entrenar"].waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 1)
        save("entrenar-hoja")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Pierna'")).allElementsBoundByIndex.first { $0.isHittable }?.tap()
        Thread.sleep(forTimeInterval: 2)
        XCTAssertTrue(front.contains("Pierna"), front)
        XCTAssertNotNil(button("Empezar"), front)
        save("entrenar-puesta")
        button("Cambiar")?.tap()
        Thread.sleep(forTimeInterval: 1.5)
        save("cambiar-hoja")
        let rest = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Mejor descanso'")).firstMatch
        for _ in 0..<4 where !rest.isHittable { app.windows.firstMatch.swipeUp(velocity: .slow) }
        rest.tap()
        Thread.sleep(forTimeInterval: 2)
        XCTAssertTrue(front.contains("Descanso"), front)
    }

    @MainActor
    func testDescartarDiceCuantoSePierde() {
        launch(Self.open)
        XCTAssertTrue(front.contains("A medias"), front)
        save("a-medias")
        button("Descartar")?.tap()
        let count = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'series que ya hiciste'")).firstMatch
        XCTAssertTrue(count.waitForExistence(timeout: 5), "La hoja no dice cuántas series se borran")
        Thread.sleep(forTimeInterval: 1)
        save("descartar-hoja")
        app.buttons["Conservar el entrenamiento"].firstMatch.tap()
        Thread.sleep(forTimeInterval: 1.5)
        XCTAssertTrue(front.contains("A medias"), "Conservar lo dejó: \(front)")
        button("Terminar")?.tap()
        Thread.sleep(forTimeInterval: 1.5)
        save("terminar-hoja")
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Guardar '")).firstMatch.exists)
        app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3)).tap()
        Thread.sleep(forTimeInterval: 1.5)
        button("Descartar")?.tap()
        Thread.sleep(forTimeInterval: 1)
        app.buttons.matching(NSPredicate(format: "label MATCHES 'Descartar [0-9]+ series?'")).firstMatch.tap()
        Thread.sleep(forTimeInterval: 2)
        XCTAssertFalse(front.contains("A medias"), front)
        XCTAssertNotNil(button("Empezar"), "Al descartar, hoy vuelve a estar pendiente")
        save("descartada")
    }

    private func mark(_ name: String) {
        guard let folder = ProcessInfo.processInfo.environment["CENIT_CAPTURE_DIR"] else { return }
        let file = URL(fileURLWithPath: folder).appendingPathComponent("marcas.txt")
        let old = (try? String(contentsOf: file, encoding: .utf8)) ?? ""
        try? (old + "\(name)\t\(Date.now.timeIntervalSince1970)\n").write(to: file, atomically: true, encoding: .utf8)
    }

    /// Los tres estados con el dedo, para grabarlos y contar cuadros: descanso, entrenar y a medias.
    @MainActor
    func testRecorridoTresEstados() {
        let train = ["-cenitToday", "2026-12-24", "-cenitScreen", "hoy"]
        let next = CGVector(dx: 0.7, dy: 0.35), back = CGVector(dx: 0.25, dy: 0.35)
        launch(Self.rest)
        mark("estado-descanso")
        for _ in 0..<2 {
            drag(from: next, by: CGVector(dx: -220, dy: 0), hold: 0)
            mark("soltar-adelante")
            Thread.sleep(forTimeInterval: 1.6)
        }
        for _ in 0..<2 {
            drag(from: back, by: CGVector(dx: 220, dy: 0), hold: 0)
            mark("soltar-atras")
            Thread.sleep(forTimeInterval: 1.6)
        }
        let peek = deck.coordinate(withNormalizedOffset: CGVector(dx: 0.96, dy: 0.4))
        for _ in 0..<2 {
            mark("tocar-asomada")
            peek.tap()
            Thread.sleep(forTimeInterval: 1.6)
            drag(from: back, by: CGVector(dx: 220, dy: 0), hold: 0)
            Thread.sleep(forTimeInterval: 1.6)
        }
        for state in [("entrenar", train), ("medias", Self.open)] {
            launch(state.1)
            mark("estado-" + state.0)
            Thread.sleep(forTimeInterval: 1)
            drag(from: next, by: CGVector(dx: -220, dy: 0), velocity: .slow)
            Thread.sleep(forTimeInterval: 1.4)
            drag(from: back, by: CGVector(dx: 220, dy: 0), velocity: .slow)
            Thread.sleep(forTimeInterval: 1.4)
            if state.0 == "medias" {
                button("Descartar")?.tap()
                Thread.sleep(forTimeInterval: 2.5)
            }
            mark("fin-" + state.0)
        }
    }
}
