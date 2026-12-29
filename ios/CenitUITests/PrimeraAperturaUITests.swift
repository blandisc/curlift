import XCTest

/// Cuánto tarda la primera apertura de una instalación limpia: del toque al ícono hasta que «Empezar» se puede tocar.
/// Solo con TEST_RUNNER_CENIT_MIDE=nombre; la app se instala limpia antes de cada corrida, desde afuera.
final class PrimeraAperturaUITests: XCTestCase {
    @MainActor
    func testFirstOpen() throws {
        guard let name = ProcessInfo.processInfo.environment["CENIT_MIDE"] else { throw XCTSkip("Solo para medir") }
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard"), app = XCUIApplication()
        XCUIDevice.shared.press(.home)
        // La app se abre desde su ícono, con el idioma del aparato.
        let icon = springboard.icons["Curlift"].firstMatch
        XCTAssertTrue(icon.waitForExistence(timeout: 10))
        for _ in 0..<4 where !icon.isHittable { springboard.swipeLeft() }
        let place = icon.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4)),
            button = app.buttons.matching(NSPredicate(format: "label IN {'Empezar', 'Start'}")).firstMatch
        let start = Date()
        place.tap()
        let tapped = Date()
        while !(button.exists && button.isHittable) {
            if Date().timeIntervalSince(start) > 60 { return XCTFail("«Empezar» no apareció en un minuto") }
        }
        let ready = Date()
        let line = String(format: "%@ toque %.3f listo %.3f desde el toque %.3f", name, start.timeIntervalSince1970,
                          ready.timeIntervalSince(start), ready.timeIntervalSince(tapped))
        print("MIDE \(line)")
        if let dir = ProcessInfo.processInfo.environment["CENIT_CAPTURE_DIR"] {
            try line.write(toFile: "\(dir)/\(name).txt", atomically: true, encoding: .utf8)
        }
    }
}
