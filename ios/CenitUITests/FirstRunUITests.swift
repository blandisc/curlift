import XCTest

/// El recorrido inicial de punta a punta, con una instalación nueva (`-cenitFresh YES`). Esquema `CenitUI`. Con
/// `TEST_RUNNER_CENIT_CAPTURE_DIR=/ruta` guarda una captura por paso.
final class FirstRunUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    /// El camino completo: programa, práctica, descanso, subir, récord, primer día y tu primera serie de verdad.
    @MainActor
    func testWholeWalkthroughEndsInARealSession() throws {
        let app = launch()
        app.tapStep("recorrido.empezar")
        app.tapStep("recorrido.puerta.strength")
        XCTAssertTrue(app.buttons["recorrido.practicar"].waitForExistence(timeout: 5))
        capture("ficha")
        app.tapStep("recorrido.practicar")
        app.tapStep("recorrido.reps.mas")
        app.tapStep("recorrido.hecha")
        capture("descanso")
        app.tapStep("recorrido.saltarDescanso")
        XCTAssertTrue(app.buttons["recorrido.sigue"].waitForExistence(timeout: 5))
        capture("sube")
        app.tapStep("recorrido.sigue")
        capture("record")
        app.tapStep("recorrido.sigue")
        XCTAssertTrue(app.buttons["recorrido.ahora"].waitForExistence(timeout: 5))
        capture("dia")
        XCTAssertTrue(app.libraryTab.waitForExistence(timeout: 4), "Tu primer día no trae las pestañas")
        // El aviso médico se lee completo sin deslizar, junto a los botones.
        let notice = app.staticTexts["recorrido.aviso"], start = app.buttons["recorrido.ahora"]
        XCTAssertTrue(notice.exists && app.windows.firstMatch.frame.contains(notice.frame) && notice.frame.maxY <= start.frame.minY
                      && start.frame.minY - notice.frame.maxY < 40, "El aviso médico no está a la vista junto a «Empezar ahora»")
        app.tapStep("recorrido.ahora")
        // Tu primera serie de verdad, en la misma pantalla.
        let more = app.buttons["recorrido.peso.mas"]
        XCTAssertTrue(more.waitForExistence(timeout: 6))
        capture("primera")
        if app.buttons["recorrido.eligePeso"].exists { more.tap() }
        app.tapStep("recorrido.hecha")
        // Sigue la sesión, con su descanso corriendo.
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Saltar descanso'")).firstMatch.waitForExistence(timeout: 8))
        capture("sesion")
    }

    /// «Hoy no, déjalo listo»: el programa queda en Entrenar y no se abre ninguna sesión.
    @MainActor
    func testLaterLeavesTheProgramReady() throws {
        let app = launch(extra: Self.trainingDay)
        app.passIntro()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label == 'Empezar'")).firstMatch.waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["Pausar o terminar"].exists)
        capture("listo")
        // El recorrido ya no está encima: el Inicio se toca completo.
        app.tapStep("inicio.rutinas")
        XCTAssertTrue(app.buttons["inicio.hoja.cerrar"].firstMatch.waitForExistence(timeout: 5), "La fila del programa no abrió su hoja")
    }

    /// Lo mismo en un día sin rutina (martes): llegas a «Descanso», con tu programa puesto.
    @MainActor
    func testLaterOnARestDayLandsOnRest() throws {
        let app = launch(extra: ["-cenitHoyEs", "2026-12-29"])
        app.passIntro()
        XCTAssertTrue(app.buttons["Movilidad 10 min"].firstMatch.waitForExistence(timeout: 8), "No llegó a Descanso")
        app.tapStep("inicio.rutinas")
        XCTAssertTrue(app.buttons["inicio.hoja.cerrar"].firstMatch.waitForExistence(timeout: 5), "La fila del programa no abrió su hoja")
    }

    /// Un martes, recién instalada: es descanso y aun así puedes entrenar. «Entrenar», tu rutina y «Empezar»: tres toques.
    @MainActor
    func testARestDayStillLetsYouTrain() throws {
        let app = launch(extra: ["-cenitHoyEs", "2026-12-29"])
        app.passIntro()
        let deck = app.otherElements["Tus entrenamientos"].firstMatch, train = deck.buttons["Entrenar"].firstMatch
        XCTAssertTrue(train.waitForExistence(timeout: 8), "El descanso no ofrece entrenar")
        capture("descanso-1")
        train.tap()
        XCTAssertTrue(app.staticTexts["Hoy quiero entrenar"].firstMatch.waitForExistence(timeout: 5), "«Entrenar» no abrió tus rutinas")
        let routine = app.buttons.matching(NSPredicate(format: "label MATCHES %@", "(?s).*\\smin\\s·\\s.*")).firstMatch
        XCTAssertTrue(routine.waitForExistence(timeout: 5), "No salen las rutinas del programa")
        sleep(1)
        capture("descanso-2")
        routine.tap()
        let start = deck.buttons["Empezar"].firstMatch
        XCTAssertTrue(start.waitForExistence(timeout: 6), "La tarjeta de hoy no quedó con la rutina")
        sleep(1)
        capture("descanso-3")
        start.tap()
        XCTAssertTrue(app.buttons["Pausar o terminar"].firstMatch.waitForExistence(timeout: 10), "No empezó la sesión")
        capture("descanso-4")
    }

    /// Salir del recorrido no detiene la pantalla (armar el Inicio de golpe la paraba más de un segundo). La app ya está
    /// armada detrás de «Tu primer día» cuando tocas, y del toque a que la tarjeta se mueve pasan menos de 1.2 s. Con la
    /// optimización de la versión final ningún cuadro tarda más de 100 ms; sin ella se tolera más.
    @MainActor
    func testLeavingNeverStopsTheScreen() throws {
        let env = ProcessInfo.processInfo.environment
        let limit = env["CENIT_OPTIMIZADA"] == nil ? 450.0 : 300.0
        let file = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("cuadros-\(UUID().uuidString).txt")
        defer { try? FileManager.default.removeItem(at: file) }
        let app = launch(extra: Self.trainingDay + ["-cenitMide", "salida", "-cenitMideEn", file.path])
        for step in ["empezar", "puerta.start", "saltar"] { app.tapStep("recorrido.\(step)") }
        XCTAssertTrue(app.buttons["recorrido.luego"].waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 2.5)
        app.buttons["recorrido.luego"].tap()
        // Cada consulta detiene la app y parecería un tirón: no se pregunta nada hasta que acaba.
        Thread.sleep(forTimeInterval: 4)
        let lines = try String(contentsOf: file, encoding: .utf8).split(separator: "\n").map { $0.split(separator: "\t").map(String.init) }
        print(lines.map { $0.joined(separator: " ") }.joined(separator: "\n"))
        func mark(_ name: String) -> Double? { lines.first { $0.count == 3 && $0[0] == "marca" && $0[1] == name }.flatMap { Double($0[2]) } }
        XCTAssertNotNil(mark("0 antes"), "La app no se armó detrás de la última pantalla")
        // El primer paso es el armado adelantado, mientras lees; lo que sigue es del toque en adelante.
        let stops = lines.filter { $0[0] == "tarde" && !$0[1].hasSuffix("0 antes") }.compactMap { Double($0[3]) }
        XCTAssertLessThanOrEqual(stops.max() ?? 0, limit, "La pantalla se detuvo al salir")
        XCTAssertLessThan(try XCTUnwrap(mark("4 viaje")), env["CENIT_OPTIMIZADA"] == nil ? 1_800 : 1_700, "La tarjeta tardó en moverse")
    }

    /// La app se arma detrás de «Tu primer día» mientras lees: sus pestañas no se mueven, y «Biblioteca» lleva a la biblioteca.
    @MainActor
    func testTheTabsStayWhileYouRead() throws {
        let app = launch(extra: Self.trainingDay)
        for step in ["empezar", "puerta.start", "saltar"] { app.tapStep("recorrido.\(step)") }
        XCTAssertTrue(app.buttons["recorrido.luego"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.libraryTab.waitForExistence(timeout: 5))
        let before = app.libraryTab.frame
        Thread.sleep(forTimeInterval: 3)
        XCTAssertEqual(app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Biblioteca'")).allElementsBoundByIndex.filter(\.isHittable).count, 1,
                       "Hay dos juegos de pestañas")
        XCTAssertEqual(app.libraryTab.frame.midX, before.midX, accuracy: 1)
        XCTAssertEqual(app.libraryTab.frame.midY, before.midY, accuracy: 1)
        capture("primer-dia-armado")
        app.libraryTab.tap()
        XCTAssertTrue(app.buttons["recorrido.luego"].waitForNonExistence(timeout: 8), "«Biblioteca» no hizo nada")
    }

    /// Un lunes: lo que cada programa entrena primero toca hoy, sea cual sea el día en que se corre la prueba.
    private static let trainingDay = ["-cenitHoyEs", "2026-12-28"]

    /// Escoger, practicar todo y dejarlo listo: la salida más larga al Inicio.
    @MainActor
    func testLaterAfterPracticing() throws {
        let app = launch()
        for step in ["empezar", "puerta.strength", "practicar", "hecha", "saltarDescanso", "sigue", "sigue", "luego"] { app.tapStep("recorrido.\(step)") }
        XCTAssertTrue(app.buttons["recorrido.luego"].waitForNonExistence(timeout: 8))
        // Con el viaje terminado, el Inicio se toca completo.
        app.tapStep("inicio.rutinas")
        XCTAssertTrue(app.buttons["inicio.hoja.cerrar"].firstMatch.waitForExistence(timeout: 5), "La fila del programa no abrió su hoja")
        capture("listo-practicado")
    }

    /// Sin programa, por Biblioteca, y de ahí a Entrenar: el Inicio está completo y se toca.
    @MainActor
    func testLeavingWithoutAProgram() throws {
        let app = launch()
        app.tapStep("recorrido.empezar")
        app.tapStep("recorrido.saltar")
        XCTAssertTrue(app.libraryTab.waitForExistence(timeout: 5))
        app.libraryTab.tap()
        XCTAssertTrue(app.buttons["recorrido.sigue"].waitForNonExistence(timeout: 8), "El recorrido se quedó encima")
        capture("biblioteca")
        let train = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Entrenar'")).firstMatch
        train.tap()
        XCTAssertTrue(app.buttons["inicio.fecha"].firstMatch.waitForExistence(timeout: 5))
        capture("inicio-sin-programa")
    }

    /// Armar tu rutina desde el recorrido: se abre el editor sobre el Inicio.
    @MainActor
    func testLeavingToBuildARoutine() throws {
        let app = launch()
        app.tapStep("recorrido.empezar")
        app.tapStep("recorrido.modo")
        app.tapStep("recorrido.modo.routine")
        app.tapStep("recorrido.sigue")
        XCTAssertTrue(app.buttons["recorrido.sigue"].waitForNonExistence(timeout: 8), "El recorrido se quedó encima")
        capture("arma-rutina")
    }

    /// A tu modo: entreno libre, sin programa.
    @MainActor
    func testFreeWorkout() throws {
        let app = launch()
        app.tapStep("recorrido.empezar")
        app.tapStep("recorrido.modo")
        app.tapStep("recorrido.modo.free")
        capture("libre")
        XCTAssertTrue(app.libraryTab.waitForExistence(timeout: 4))
        app.tapStep("recorrido.sigue")
        XCTAssertTrue(app.buttons["Pausar o terminar"].waitForExistence(timeout: 8))
    }

    /// Saltar todo sin escoger, y arrepentirse.
    @MainActor
    func testSkippingOffersToChoose() throws {
        let app = launch()
        app.tapStep("recorrido.empezar")
        app.tapStep("recorrido.saltar")
        capture("vacio")
        app.tapStep("recorrido.sigue")
        XCTAssertTrue(app.buttons["recorrido.puerta.start"].waitForExistence(timeout: 5))
    }

    /// Tu plan y tu historial abren sus hojas y se pueden cerrar sin perder dónde ibas.
    @MainActor
    func testBringingAPlanOrHistoryCanBeClosed() throws {
        let app = launch()
        app.tapStep("recorrido.empezar")
        app.tapStep("recorrido.modo")
        app.tapStep("recorrido.modo.plan")
        XCTAssertTrue(app.staticTexts["Trae tu plan"].firstMatch.waitForExistence(timeout: 5))
        capture("hoja-plan")
        app.swipeDown(velocity: .fast)
        XCTAssertTrue(app.buttons["recorrido.modo.free"].waitForExistence(timeout: 5))
        app.tapStep("recorrido.atras")
        app.tapStep("recorrido.historial")
        XCTAssertTrue(app.staticTexts["Tu historial viene contigo"].firstMatch.waitForExistence(timeout: 5))
        capture("hoja-historial")
        app.tapStep("inicio.hoja.cerrar")
        XCTAssertTrue(app.buttons["inicio.hoja.cerrar"].firstMatch.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["recorrido.puerta.start"].waitForExistence(timeout: 5))
    }

    /// Se regresa deslizando, y soltar pronto no regresa.
    @MainActor
    func testSwipingGoesBack() throws {
        let app = launch()
        app.tapStep("recorrido.empezar")
        app.tapStep("recorrido.puerta.strength")
        app.tapStep("recorrido.practicar")
        XCTAssertTrue(app.buttons["recorrido.hecha"].waitForExistence(timeout: 5))
        let edge = app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.3))
        edge.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.3)), withVelocity: 120,
                   thenHoldForDuration: 0.3)
        XCTAssertTrue(app.buttons["recorrido.hecha"].waitForExistence(timeout: 3), "Soltar pronto regresó")
        edge.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.3)))
        XCTAssertTrue(app.buttons["recorrido.practicar"].waitForExistence(timeout: 5))
    }

    /// Cerrar la app a la mitad y volver a abrirla retoma donde ibas.
    @MainActor
    func testClosingMidwayResumes() throws {
        let app = launch()
        app.tapStep("recorrido.empezar")
        app.tapStep("recorrido.puerta.strength")
        app.tapStep("recorrido.practicar")
        XCTAssertTrue(app.buttons["recorrido.hecha"].waitForExistence(timeout: 5))
        app.terminate()
        app.launchArguments += ["-cenitRetoma", "YES"]
        app.launch()
        XCTAssertTrue(app.buttons["recorrido.hecha"].waitForExistence(timeout: 10), "No retomó en la serie")
    }

    /// Volver a verlo desde Ajustes: completo, con salida en cada pantalla, y sin tocar el programa que ya tienes.
    @MainActor
    func testWatchingItAgainEndsWhereYouWere() throws {
        let app = launch(extra: Self.trainingDay)
        app.passIntro()
        let today = app.buttons.matching(NSPredicate(format: "label == 'Empezar'")).firstMatch
        let routine = app.staticTexts["Cuerpo completo A"].firstMatch
        XCTAssertTrue(today.waitForExistence(timeout: 8) && routine.exists)

        // El camino completo, con otro programa.
        app.watchAgain()
        capture("otra-portada")
        for step in ["empezar", "puerta.strength", "practicar", "hecha", "saltarDescanso", "sigue", "sigue"] { app.tapStep("recorrido.\(step)") }
        XCTAssertTrue(app.buttons["recorrido.volver"].waitForExistence(timeout: 5))
        capture("otra-dia")
        XCTAssertFalse(app.buttons["recorrido.ahora"].exists || app.buttons["recorrido.luego"].exists)
        app.tapStep("recorrido.volver")
        XCTAssertTrue(app.buttons["recorrido.volver"].waitForNonExistence(timeout: 5))
        app.closeSettings()
        XCTAssertTrue(today.waitForExistence(timeout: 5) && today.isHittable && routine.exists, "Cambió el programa")

        // «Cerrar» en cada pantalla.
        let path = ["empezar", "puerta.strength", "practicar", "hecha", "saltarDescanso", "sigue"]
        for count in 0...path.count {
            app.watchAgain()
            for step in path.prefix(count) { app.tapStep("recorrido.\(step)") }
            if count == 1 { capture("otra-necesitas") }
            app.tapStep("recorrido.cerrar")
            XCTAssertTrue(app.buttons["recorrido.cerrar"].waitForNonExistence(timeout: 5), "No cerró tras \(count) pasos")
            XCTAssertTrue(app.buttons["ajustes.introduccion"].waitForExistence(timeout: 5), "No regresó a Ajustes tras \(count) pasos")
        }

        // A tu modo no ejecuta nada: cada opción enseña su pantalla y de ahí se regresa a la app.
        for way in ["free", "routine", "plan"] {
            app.watchAgain()
            app.tapStep("recorrido.empezar")
            app.tapStep("recorrido.modo")
            app.tapStep("recorrido.modo.\(way)")
            XCTAssertTrue(app.buttons["recorrido.volver"].waitForExistence(timeout: 5))
            XCTAssertFalse(app.buttons["recorrido.sigue"].exists)
            capture("otra-\(way)")
            app.tapStep("recorrido.volver")
            XCTAssertTrue(app.buttons["recorrido.volver"].waitForNonExistence(timeout: 5))
        }
        app.watchAgain()
        app.tapStep("recorrido.empezar")
        app.tapStep("recorrido.historial")
        app.tapStep("recorrido.elegir")
        app.tapStep("recorrido.cerrar")
        app.closeSettings()
        XCTAssertTrue(today.waitForExistence(timeout: 5) && today.isHittable && routine.exists, "Cambió el programa")
        XCTAssertFalse(app.buttons["Pausar o terminar"].exists)
    }

    /// Con un entrenamiento abierto y su descanso corriendo, volver a ver la introducción desde Ajustes no lo mueve: al regresar
    /// siguen la sesión, su serie hecha y el descanso.
    /// Con `TEST_RUNNER_CENIT_DISCO=1`, en una app recién instalada y con su almacén de verdad: además se cierra la app y se abre otra vez.
    @MainActor
    func testWatchingItAgainKeepsTheOpenSession() throws {
        let onDisk = ProcessInfo.processInfo.environment["CENIT_DISCO"] == "1"
        let app = launch(extra: Self.trainingDay, fresh: !onDisk)
        app.passIntro()
        app.buttons.matching(NSPredicate(format: "label == 'Empezar'")).firstMatch.tap()
        let primary = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Hecha' OR label == 'Elige el peso'")).firstMatch
        XCTAssertTrue(primary.waitForExistence(timeout: 8))
        if primary.label == "Elige el peso" {
            primary.tap()
            XCTAssertTrue(app.buttons["1"].firstMatch.waitForExistence(timeout: 3))
            app.buttons["1"].firstMatch.tap()
            app.buttons["0"].firstMatch.tap()
        }
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Hecha'")).firstMatch.tap()
        let skip = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Saltar descanso'")).firstMatch
        XCTAssertTrue(skip.waitForExistence(timeout: 5))
        let clock = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'quedan'")).firstMatch
        XCTAssertTrue(clock.waitForExistence(timeout: 4))
        let before = clock.label
        app.buttons["Bajar la sesión"].firstMatch.tap()
        let resume = app.buttons.matching(NSPredicate(format: "label == 'Seguir entrenando'")).firstMatch
        XCTAssertTrue(resume.waitForExistence(timeout: 5))

        app.watchAgain()
        for step in ["empezar", "puerta.strength", "practicar", "hecha", "saltarDescanso", "cerrar"] { app.tapStep("recorrido.\(step)") }
        XCTAssertTrue(app.buttons["recorrido.cerrar"].waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["ajustes.introduccion"].waitForExistence(timeout: 5), "No regresó a Ajustes")

        if onDisk {
            app.terminate()
            app.launch()
        } else {
            app.closeSettings()
        }
        XCTAssertTrue(resume.waitForExistence(timeout: 15), "La sesión ya no está abierta")
        capture("otra-sesion")
        app.tapResume()
        XCTAssertTrue(skip.waitForExistence(timeout: 5), "El descanso se perdió")
        XCTAssertTrue(clock.waitForExistence(timeout: 4))
        XCTAssertNotEqual(clock.label, before, "El descanso no siguió corriendo")
        capture("otra-sesion-dentro")
        skip.tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Serie 2 de'")).firstMatch.waitForExistence(timeout: 5), "La primera serie se perdió")
        capture("otra-sesion-sigue")
    }

    /// En inglés y con la letra más grande, el camino completo se puede terminar: ningún botón queda fuera de la pantalla.
    @MainActor
    func testWholeWalkthroughInEnglishAtTheLargestType() throws {
        let onDisk = ProcessInfo.processInfo.environment["CENIT_DISCO"] == "1"
        let app = launch(language: "en", region: "en_US",
                         extra: Self.trainingDay + ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"],
                         fresh: !onDisk)
        app.tapStep("recorrido.empezar")
        capture("en-grande-necesitas")
        app.tapStep("recorrido.puerta.strength")
        capture("en-grande-ficha")
        app.tapStep("recorrido.practicar")
        capture("en-grande-serie")
        app.tapStep("recorrido.hecha")
        capture("en-grande-descanso")
        app.tapStep("recorrido.saltarDescanso")
        XCTAssertTrue(app.buttons["recorrido.sigue"].waitForExistence(timeout: 5))
        capture("en-grande-sube")
        app.tapStep("recorrido.sigue")
        capture("en-grande-record")
        app.tapStep("recorrido.sigue")
        XCTAssertTrue(app.buttons["recorrido.luego"].waitForExistence(timeout: 5))
        capture("en-grande-dia")
        app.tapStep("recorrido.luego")
        let row = app.buttons["inicio.rutinas"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        if onDisk {
            app.terminate()
            app.launch()
            XCTAssertTrue(row.waitForExistence(timeout: 15))
        }
        for _ in 0..<6 where !row.isHittable { app.swipeUp() }
        XCTAssertTrue(row.isHittable && row.label.contains("Week 1 of"))
        row.tap()
        let program = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Your program: Strength, 3 days.'")).firstMatch
        XCTAssertTrue(program.waitForExistence(timeout: 5))
    }

    /// Una tira del momento en que las hebras se vuelven la foto. Solo con TEST_RUNNER_CENIT_LENTO.
    @MainActor
    func testFilmsTheWeave() throws {
        try XCTSkipIf(ProcessInfo.processInfo.environment["CENIT_LENTO"] == nil, "Solo para mirar el movimiento")
        let app = launch()
        app.tapStep("recorrido.empezar")
        app.tapStep("recorrido.puerta.strength")
        for index in 0..<44 { capture(String(format: "hebras-%02d", index)) }
        app.tapStep("recorrido.saltar")
        for index in 0..<32 { capture(String(format: "entrada-%02d", index)) }
        app.tapStep("recorrido.luego")
        for index in 0..<24 { capture(String(format: "inicio-%02d", index)) }
    }

    /// Los cambios de la práctica: que ninguna tarjeta quede vacía ni se lean dos textos encimados. Solo con TEST_RUNNER_CENIT_LENTO.
    @MainActor
    func testFilmsThePractice() throws {
        try XCTSkipIf(ProcessInfo.processInfo.environment["CENIT_LENTO"] == nil, "Solo para mirar el movimiento")
        let app = launch()
        app.tapStep("recorrido.empezar")
        app.tapStep("recorrido.puerta.strength")
        for (name, step) in [("serie", "practicar"), ("descanso", "hecha"), ("sube", "saltarDescanso"), ("record", "sigue"), ("dia", "sigue")] {
            app.tapStep("recorrido.\(step)")
            for index in 0..<16 { capture(String(format: "paso-\(name)-%02d", index)) }
        }
    }

    /// Cada programa llega caminando a «Anota la serie» con su movimiento a la vista. Son 24: solo con TEST_RUNNER_CENIT_TODOS.
    @MainActor
    func testEveryProgramReachesItsPractice() throws {
        try XCTSkipIf(ProcessInfo.processInfo.environment["CENIT_TODOS"] == nil, "Tarda varios minutos")
        let app = launch()
        app.tapStep("recorrido.empezar")
        for (door, needs) in [("start", ["cero", "maquinas", "barra", "regreso"]), ("strength", ["fuerza", "musculo", "ambas", "gluteo", "espalda", "pecho", "brazos"]),
                              ("time", ["poco", "veinte", "comida", "mantener"]), ("home", ["casa", "rusa", "ligas", "cuerpo", "viaje"]),
                              ("goal", ["dominada", "lagartija", "correr", "deporte"])] {
            app.tapStep("recorrido.puerta.\(door)")
            for need in needs {
                app.tapStep("recorrido.necesidad.\(need)")
                app.tapStep("recorrido.practicar")
                let start = Date()
                XCTAssertTrue(app.buttons["recorrido.hecha"].waitForExistence(timeout: 5), "\(need) no llega a anotar la serie")
                print("CAMINATA \(need) \(Date().timeIntervalSince(start))")
                capture("anota-\(need)")
                app.tapStep("recorrido.atras")
                XCTAssertTrue(app.buttons["recorrido.practicar"].waitForExistence(timeout: 5))
            }
            app.tapStep("recorrido.atras")
        }
    }

    /// «Empezar» responde desde que empieza a verse, sin esperar a que acabe de llegar. Solo con TEST_RUNNER_CENIT_LENTO.
    @MainActor
    func testStartAnswersAsItAppears() throws {
        try XCTSkipIf(ProcessInfo.processInfo.environment["CENIT_LENTO"] == nil, "Necesita la entrada despacio")
        let app = launch(), start = Date(), next = app.buttons["recorrido.puerta.strength"]
        for index in 0..<40 {
            capture(String(format: "boton-%02d", index))
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.925)).tap()
            print("BOTON \(index) \(Date().timeIntervalSince(start))")
            if next.waitForExistence(timeout: 0.3) { return capture("boton-listo") }
        }
        XCTFail("«Empezar» nunca respondió")
    }

    @MainActor
    private func launch(language: String = "es", region: String = "es_MX", extra: [String] = [], fresh: Bool = true) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = (fresh ? ["-cenitFresh", "YES"] : []) + ["-AppleLanguages", "(\(language))", "-AppleLocale", region] + extra
        // Para grabar el movimiento despacio y sacar una tira: TEST_RUNNER_CENIT_LENTO=6.
        if let measured = ProcessInfo.processInfo.environment["CENIT_MIDE"] { app.launchArguments += ["-cenitMide", measured] }
        if let slow = ProcessInfo.processInfo.environment["CENIT_LENTO"] { app.launchArguments += ["-cenitLento", slow] }
        app.launch()
        // En el Duo, si de verdad corrió cerrado o abierto se lee aquí: el nombre de la prueba no lo dice.
        let window = app.windows.firstMatch.frame.size
        XCTContext.runActivity(named: "Ventana \(Int(window.width)) × \(Int(window.height))") { _ in }
        let size = "\(Int(window.width))x\(Int(window.height))"
        print("VENTANA \(size)")
        // Con `TEST_RUNNER_CENIT_VENTANA=951x669` falla de entrada si el Duo no está en la postura pedida.
        if let expected = ProcessInfo.processInfo.environment["CENIT_VENTANA"], !expected.isEmpty { XCTAssertEqual(size, expected, "El simulador no está en la postura pedida") }
        return app
    }

    @MainActor
    private func capture(_ name: String) {
        let shot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        if let dir = ProcessInfo.processInfo.environment["CENIT_CAPTURE_DIR"] {
            try? shot.pngRepresentation.write(to: URL(fileURLWithPath: dir).appending(path: "recorrido-\(name).png"))
        }
    }
}

extension XCUIApplication {
    /// La otra pestaña: abajo en el iPhone, a un lado en el Duo cerrado (ahí no es una barra de pestañas).
    @MainActor
    var libraryTab: XCUIElement { descendants(matching: .any).matching(NSPredicate(format: "label == 'Biblioteca'")).firstMatch }

    /// Toca un botón del recorrido cuando ya se puede.
    @MainActor
    func tapStep(_ id: String, file: StaticString = #filePath, line: UInt = #line) {
        let button = buttons[id].firstMatch
        // La primera apertura en un simulador recién prendido tarda más de 10 segundos.
        XCTAssertTrue(button.waitForExistence(timeout: 30), "No está \(id)", file: file, line: line)
        button.tap()
    }

    /// En Entrenar, la fila «Rutinas» abre su hoja (ahí viven «Ver todas», Rápido y los programas); toca lo que empieza con `label`.
    @MainActor
    func tapInRoutines(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
        let row = buttons["inicio.rutinas"].firstMatch, sheet = descendants(matching: .any)["inicio.hoja"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10), "No está la fila Rutinas", file: file, line: line)
        for _ in 0..<6 where !row.isHittable { swipeUp() }
        row.tap()
        XCTAssertTrue(sheet.waitForExistence(timeout: 5), "La fila Rutinas no abrió su hoja", file: file, line: line)
        let button = sheet.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", label)).firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 5), "No está \(label) en la hoja", file: file, line: line)
        for _ in 0..<6 where !button.isHittable { sheet.swipeUp() }
        button.tap()
    }

    /// Regresa con la flecha o, si ya no se ve, deslizando desde la orilla, como un dedo. `swipeRight()` empieza a media
    /// pantalla y ahí no regresa nadie.
    @MainActor
    func goBack() {
        let back = buttons.matching(NSPredicate(format: "label IN {'Atrás', 'Volver', 'Volver a Entrenar', 'Back'}")).firstMatch
        if back.exists, back.isHittable { return back.tap() }
        let window = windows.firstMatch, edge = window.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 2, dy: window.frame.height * 0.6))
        edge.press(forDuration: 0.05, thenDragTo: edge.withOffset(CGVector(dx: window.frame.width * 0.8, dy: 0)), withVelocity: .slow, thenHoldForDuration: 0)
        sleep(1)
    }

    /// Por donde entra una persona: tu foto, Ajustes y «Volver a ver la introducción». Si ya estás en Ajustes, solo la toca.
    @MainActor
    func watchAgain() {
        let again = buttons["ajustes.introduccion"].firstMatch
        if !again.exists {
            buttons.matching(NSPredicate(format: "label BEGINSWITH 'Tú,'")).firstMatch.tap()
            XCTAssertTrue(again.waitForExistence(timeout: 6), "No está «Volver a ver la introducción»")
        }
        for _ in 0..<12 where !again.isHittable { swipeUp() }
        again.tap()
        XCTAssertTrue(buttons["recorrido.empezar"].waitForExistence(timeout: 10), "No se abrió otra vez")
    }

    /// El recorrido vuelve al mosaico de Ajustes, incluso con la lista desplazada.
    @MainActor
    func closeSettings() {
        let close = buttons["ajustes.cerrar"].firstMatch
        XCTAssertTrue(close.wait(for: \.isHittable, toEqual: true, timeout: 6))
        close.tap()
        XCTAssertTrue(close.waitForNonExistence(timeout: 5))
    }

    /// «Seguir entrenando» del Inicio. La tarjeta de hoy se llama igual y va primero: se toca el botón, que es el más bajo de alto.
    @MainActor
    func tapResume() {
        let all = buttons.matching(NSPredicate(format: "label == 'Seguir entrenando'"))
        XCTAssertTrue(all.firstMatch.waitForExistence(timeout: 5), "No está «Seguir entrenando»")
        let button = all.allElementsBoundByIndex.min { $0.frame.height < $1.frame.height }
        button?.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
    }

    /// Lo más corto para llegar a Entrenar con el programa de quien empieza de cero.
    @MainActor
    func passIntro() {
        tapStep("recorrido.empezar")
        tapStep("recorrido.puerta.start")
        tapStep("recorrido.saltar")
        // Quien lee la última pantalla antes de tocar: TEST_RUNNER_CENIT_LEE=2.5.
        if let reads = ProcessInfo.processInfo.environment["CENIT_LEE"].flatMap(Double.init) { Thread.sleep(forTimeInterval: reads) }
        tapStep("recorrido.luego")
        // Cada consulta detiene la app y parecería un tirón: mientras se mide, no se pregunta nada.
        if launchArguments.contains("-cenitMide") { Thread.sleep(forTimeInterval: 4) }
        XCTAssertTrue(buttons["recorrido.luego"].waitForNonExistence(timeout: 8))
        // «Listo para cuando quieras» también tiene su «Empezar»: se espera a que el recorrido se haya ido.
        XCTAssertTrue(buttons["recorrido.ahora"].waitForNonExistence(timeout: 8))
    }
}
