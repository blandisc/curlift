import XCTest

/// Las capas se abren, con el dedo: el recorrido para grabarla y lo que cuesta moverla.
final class InicioCapasUITests: XCTestCase {
    @MainActor private lazy var app = XCUIApplication()

    override func setUp() { continueAfterFailure = false }

    @MainActor private var deck: XCUIElement { app.otherElements["Tus entrenamientos"].firstMatch }

    @MainActor
    private func launch(_ extra: [String] = []) {
        app.launchArguments = ["-cenitToday", "2026-12-24", "-cenitScreen", "hoy", "-cenitMostrarInicioReloj", "YES",
                               "-AppleLanguages", "(es-MX)", "-AppleLocale", "es_MX"] + extra
        app.launch()
        XCTAssertTrue(deck.waitForExistence(timeout: 30))
        Thread.sleep(forTimeInterval: 2)
    }

    @MainActor
    private func drag(_ way: CGFloat, by share: CGFloat = 0.62, velocity: XCUIGestureVelocity = .default, hold: TimeInterval = 0) {
        let start = deck.coordinate(withNormalizedOffset: CGVector(dx: way < 0 ? 0.75 : 0.2, dy: 0.35))
        start.press(forDuration: 0, thenDragTo: start.withOffset(CGVector(dx: way * share * deck.frame.width, dy: 0)), withVelocity: velocity, thenHoldForDuration: hold)
    }

    @MainActor
    private func save(_ name: String) {
        guard let folder = ProcessInfo.processInfo.environment["CENIT_CAPTURE_DIR"] else { return }
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: folder).appendingPathComponent(name + ".png"))
    }

    /// Despacio, detenida a la mitad, de regreso, y a velocidad normal. Se graba desde fuera con `simctl io recordVideo`.
    @MainActor
    func testRecorridoParaGrabar() {
        launch()
        save("asentada-0")
        drag(-1, velocity: 130)
        Thread.sleep(forTimeInterval: 1)
        save("asentada-1")
        drag(-1, by: 0.4, velocity: 130, hold: 1)
        Thread.sleep(forTimeInterval: 1)
        drag(1, by: 0.4, velocity: 130, hold: 1)
        Thread.sleep(forTimeInterval: 1)
        for way in [CGFloat(-1), -1, 1, 1, 1] {
            drag(way, by: 0.5)
            Thread.sleep(forTimeInterval: 1.1)
        }
        save("asentada-final")
    }

    /// Memoria y procesador mientras se pasan las tarjetas de ida y vuelta.
    @MainActor
    func testLoQueCuesta() { sweep([XCTMemoryMetric(application: app), XCTCPUMetric(application: app)]) }

    /// Cuadros que llegan tarde. Aparte: el simulador puede no medirlos, y entonces cuentan los del video (`cuadros.py`).
    @MainActor
    func testCuadrosTarde() { sweep([XCTHitchMetric(application: app)]) }

    @MainActor
    private func sweep(_ metrics: [any XCTMetric]) {
        launch()
        let options = XCTMeasureOptions()
        options.iterationCount = 3
        measure(metrics: metrics, options: options) {
            for way in [CGFloat(-1), -1, 1, 1] { drag(way, by: 0.5) }
            Thread.sleep(forTimeInterval: 0.6)
        }
    }
}
