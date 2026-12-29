import XCTest

/// La entrada del Inicio: el nombre, la fecha con sus círculos y el hilo. Sirve cerrado, abierto y acostado.
final class InicioEntradaUITests: XCTestCase {
    @MainActor private lazy var app = XCUIApplication()

    override func setUp() { continueAfterFailure = false }

    @MainActor
    private func launch() {
        app.launchArguments = ["-cenitScreen", "hoy", "-cenitToday", "2026-10-22", "-cenitMostrarInicioReloj", "YES",
                               "-AppleLanguages", "(es-MX)", "-AppleLocale", "es_MX"]
        app.launch()
        XCTAssertTrue(app.buttons["inicio.fecha"].waitForExistence(timeout: 30))
        Thread.sleep(forTimeInterval: 2)
    }

    /// Los círculos de lo ya hecho: «El lunes: Pierna, hecho».
    @MainActor private var circles: XCUIElementQuery { app.buttons.matching(NSPredicate(format: "label ENDSWITH ', hecho'")) }

    /// El círculo de hoy: «Hoy, Empuje B».
    @MainActor private var back: XCUIElement { app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Hoy, '")).firstMatch }

    @MainActor
    private func scroll(down: Bool) {
        let window = app.windows.firstMatch
        if down { window.swipeUp(velocity: .slow) } else { window.swipeDown(velocity: .fast) }
        Thread.sleep(forTimeInterval: 1.2)
    }

    /// Al bajar la página, la fecha se queda arriba y responde; los círculos se apagan y ya no se tocan. Tocar la fecha sube y
    /// abre la semana.
    @MainActor
    func testAlBajarLaFechaSigueALaMano() {
        launch()
        let date = app.buttons["inicio.fecha"], top = date.frame
        XCTAssertGreaterThan(circles.count, 0, "Con hoy enfrente hay un círculo por día")
        scroll(down: true)
        XCTAssertTrue(date.exists && date.isHittable, "La fecha se fue con la página")
        XCTAssertLessThan(date.frame.minY, top.minY - 30)
        XCTAssertGreaterThan(date.frame.minX, top.minX + 30, "La fecha le deja lugar al nombre chico")
        // Lo que lee VoiceOver lo cuida `InicioVozTests`: XCUITest enseña también lo que está oculto.
        let shown = date.label
        circles.element(boundBy: 0).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        Thread.sleep(forTimeInterval: 1)
        XCTAssertEqual(date.label, shown, "Los círculos apagados no se tocan")
        XCTAssertTrue(date.isHittable && !app.buttons["Ahora no"].exists, "Se abrió algo escondido debajo de la fecha")
        date.tap()
        Thread.sleep(forTimeInterval: 1.5)
        XCTAssertEqual(date.frame.minY, top.minY, accuracy: 2, "Al tocar la fecha la página sube")
    }

    /// Tocar un círculo trae su día; los demás siguen ahí, y el de hoy te regresa.
    @MainActor
    func testUnCirculoTraeSuDiaYElDeHoyRegresa() {
        launch()
        let date = app.buttons["inicio.fecha"], today = date.label
        circles.element(boundBy: 0).tap()
        Thread.sleep(forTimeInterval: 1.2)
        XCTAssertNotEqual(date.label, today, "El círculo no trajo su día")
        XCTAssertTrue(back.isHittable, "Falta el círculo de hoy")
        back.tap()
        Thread.sleep(forTimeInterval: 1.2)
        XCTAssertEqual(date.label, today)
    }

    /// La semana abre con sus siete días completos, del lunes al domingo, alineada con la fecha. También la segunda vez.
    @MainActor
    func testLaSemanaAbreCompleta() {
        launch()
        let date = app.buttons["inicio.fecha"]
        func day(_ name: String) -> XCUIElement { app.buttons.matching(NSPredicate(format: "label BEGINSWITH[c] %@", name)).firstMatch }
        for turn in 1...2 {
            date.tap()
            Thread.sleep(forTimeInterval: 1.4)
            let first = day("Lunes 19").frame, last = day("Domingo 25").frame
            XCTAssertGreaterThanOrEqual(first.minX, date.frame.minX - 1, "El lunes sale cortado, vuelta \(turn)")
            XCTAssertEqual(first.width, last.width, accuracy: 1, "El domingo sale cortado, vuelta \(turn)")
            XCTAssertLessThan(first.minX - date.frame.minX, first.width / 2, "La semana quedó corrida, vuelta \(turn)")
            date.tap()
            Thread.sleep(forTimeInterval: 1.4)
        }
    }

    /// Para grabarlo: abre la app, pasa a la siguiente y regresa, toca un círculo lejano y el de hoy, baja, sube, y abre y cierra la
    /// semana. Dos veces.
    @MainActor
    func testRecorridoParaGrabar() {
        for turn in 1...2 {
            launch()
            let deck = app.otherElements["Tus entrenamientos"].firstMatch, date = app.buttons["inicio.fecha"], today = date.label
            for (start, step) in [(0.8, -0.6), (0.2, 0.6)] {
                let from = deck.coordinate(withNormalizedOffset: CGVector(dx: start, dy: 0.3))
                from.press(forDuration: 0.05, thenDragTo: from.withOffset(CGVector(dx: deck.frame.width * step, dy: 0)),
                           withVelocity: turn == 1 ? .slow : .default, thenHoldForDuration: 0)
                Thread.sleep(forTimeInterval: 1.2)
                // También con Reducir movimiento: la que llega no se agarra desde donde se soltó la otra.
                XCTAssertEqual(date.label == today, step > 0, "Deslizar no cambió de tarjeta: \(date.label)")
            }
            for circle in [circles.element(boundBy: 0), back] {
                circle.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
                Thread.sleep(forTimeInterval: 1.2)
            }
            scroll(down: true)
            scroll(down: false)
            for _ in 1...2 {
                app.buttons["inicio.fecha"].tap()
                Thread.sleep(forTimeInterval: 1.4)
            }
        }
    }
}
