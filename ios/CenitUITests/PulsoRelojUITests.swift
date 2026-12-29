import XCTest

/// El reloj se lee en el pulso. Recorre los estados desde Empezar y guarda capturas si hay `CENIT_CAPTURE_DIR`.
final class PulsoRelojUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    @MainActor
    private func open(_ state: String, extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-cenitScreen", "rutina", "-cenitMostrarInicioReloj", "YES", "-cenitRelojSesion", state]
            + (extra.contains("-AppleLanguages") ? [] : ["-AppleLanguages", "(es-MX)", "-AppleLocale", "es_MX"]) + extra
        app.launch()
        XCTAssertTrue(start(app).waitForExistence(timeout: 20))
        return app
    }

    @MainActor
    private func start(_ app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label IN {'Empezar', 'Start'}")).firstMatch
    }

    @MainActor
    private func save(_ name: String) throws {
        guard let dir = ProcessInfo.processInfo.environment["CENIT_CAPTURE_DIR"] else { return }
        Thread.sleep(forTimeInterval: 1.5)
        try XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: dir).appending(path: name + ".png"))
    }

    @MainActor
    private func check(_ state: String, word: String, extra: [String] = [], tag: String = "") throws {
        let app = open(state, extra: extra)
        start(app).tap()
        let box = app.descendants(matching: .any)["session.stats.pulse"].firstMatch
        XCTAssertTrue(box.waitForExistence(timeout: 12))
        XCTAssertTrue(box.label.contains(word), box.label)
        Thread.sleep(forTimeInterval: 1.5)
        try save("\(state)\(tag)-cajitas")
        if state == "stopped" {
            box.tap()
            XCTAssertTrue(app.buttons["Volver a medir"].firstMatch.waitForExistence(timeout: 5))
            try save("\(state)\(tag)-hoja")
            app.buttons["Ahora no"].firstMatch.tap()
        }
        if state == "unanswered" {
            XCTAssertTrue(box.isHittable)
            box.tap()
            XCTAssertTrue(app.buttons["Reintentar"].firstMatch.waitForExistence(timeout: 5))
            try save("\(state)\(tag)-hoja")
            app.buttons["Ahora no"].firstMatch.tap()
        }
        app.swipeUp()
        let bar = app.descendants(matching: .any)["session.header.pulse"].firstMatch
        XCTAssertTrue(bar.waitForExistence(timeout: 5))
        XCTAssertEqual(bar.label, box.exists ? box.label : bar.label)
        XCTAssertTrue(bar.label.contains(word), bar.label)
        try save("\(state)\(tag)-barra")
    }

    @MainActor func testNoContesta() throws { try check("unanswered", word: "no contesta") }
    @MainActor func testLlamando() throws { try check("calling", word: "Llamando") }
    @MainActor func testSigueSolo() throws { try check("alone", word: "sigue solo") }
    @MainActor func testDejoDeMedir() throws { try check("stopped", word: "dejó de medir") }
    @MainActor func testIngles() throws {
        try check("alone", word: "alone", extra: ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"], tag: "-en")
    }
    @MainActor func testLetraGrande() throws {
        try check("unanswered", word: "no contesta", extra: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXXXL"], tag: "-xxxl")
    }

    @MainActor
    func testInicio() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-cenitScreen", "entrenar", "-cenitToday", "2026-10-22", "-cenitMostrarInicioReloj", "YES",
                               "-AppleLanguages", "(es-MX)", "-AppleLocale", "es_MX"]
        app.launch()
        XCTAssertTrue(app.buttons["Cambiar"].firstMatch.waitForExistence(timeout: 20))
        XCTAssertFalse(app.staticTexts["Con tu Apple Watch"].exists)
        try save("inicio")
        app.buttons["Cambiar"].firstMatch.tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Solo en el iPhone'")).firstMatch.waitForExistence(timeout: 5))
        try save("inicio-cambiar")
    }
}
