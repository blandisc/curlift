import XCTest

/// El entrenamiento completo en el reloj, con toques y sin iPhone: elegir rutina, series, descanso, corregir las reps con la
/// corona, pausar, saltar y deshacer, terminar y guardar. Usa las rutinas de ejemplo con la hora corriendo (`-cenitRelojViva`) y no
/// pide el permiso de Salud: eso y el sensor solo se comprueban en un reloj de verdad.
@MainActor
final class RecorridoSinIphoneUITests: XCTestCase {
    private let app = XCUIApplication()

    func testElegirRutinaEntrenarYGuardar() throws {
        continueAfterFailure = false
        app.launchArguments = ["-cenitRelojDemo", "inicio", "-cenitRelojViva", "-AppleLanguages", "(es-MX)", "-AppleLocale", "es_MX"]
        app.launch()
        let plan = "Prensa", rest = "Terminar el descanso y ver la serie"
        tap("Otra rutina", until: button("Pierna A", prefix: true))
        tap("Pierna A", prefix: true, until: button("Empezar"))
        tap("Empezar", until: button("Hecha"))
        XCTAssertTrue(button(plan, prefix: true).waitForExistence(timeout: 10), "Empieza con \(plan)")

        // Serie 1: «Hecha» y las reps se quedan solas (`WorkoutManager.manualConfirm`), sin tocar «Listo».
        tap("Hecha", until: button("Listo"))

        // El descanso: «+30», «−30» y «Seguir» (con lo que dice VoiceOver).
        see(button(rest))
        foto("descanso")
        let clock = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Quedan ' AND label ENDSWITH %@", "de 3:30")).firstMatch
        tap("Agregar 30", prefix: true, until: clock)
        tap("Quitar 30", prefix: true, untilGone: clock)
        tap(rest, until: button("Hecha"))

        // Serie 2: «Hecha» y «Listo» sin mover nada.
        tap("Hecha", until: button("Listo"))
        tap("Listo", until: button(rest))
        tap(rest, until: button("Hecha"))

        // Corregir las reps con la corona, guardarlas y ver que se quedaron.
        let reps = button("Reps", prefix: true)
        openControls()
        tap("Corregir serie", until: reps)
        let before = reps.label
        wait("la corona en las reps", line: #line) {
            if reps.label != before { return true }
            XCUIDevice.shared.rotateDigitalCrown(delta: -0.2)
            return false
        }
        let corrected = reps.label
        foto("corregir")
        tap("Guardar", untilGone: button("Guardar"))
        openControls()
        tap("Corregir serie", until: reps)
        XCTAssertEqual(reps.label, corrected, "Las reps corregidas se quedan")
        tap("Guardar", untilGone: button("Guardar"))

        // Pausar y seguir, en Controles.
        openControls()
        let pause = app.buttons["controles-pausa"].firstMatch
        tap(pause, until: { pause.label == "Seguir" })
        foto("pausa")
        tap(pause, until: { pause.label == "Pausar" })

        // Saltar el ejercicio y deshacerlo.
        let exercise = app.buttons["watch.exercise"].firstMatch
        tap("Saltar ejercicio", until: button("Hecha"))
        XCTAssertFalse(exercise.label.contains(plan), "Saltó: \(exercise.label)")
        foto("saltado")
        openControls()
        tap("Deshacer", until: button("Hecha"))
        // Si el pulso se perdió, VoiceOver lee antes lo que va junto a la hora («3 de 3, Sin pulso»).
        XCTAssertTrue(exercise.label.contains(plan), "Regresó: \(exercise.label)")
        foto("deshecho")

        // Terminar y guardar.
        openControls()
        tap(app.buttons["controles-terminar"].firstMatch, until: { self.button("Seguir entrenando").exists })
        foto("terminar")
        let effort = app.staticTexts["Elige tu esfuerzo"].firstMatch
        tap(app.buttons.matching(NSPredicate(format: "label == 'Terminar' AND identifier != 'controles-terminar'")).firstMatch,
            until: { effort.exists })
        foto("final")
        tap("Listo", untilGone: effort)
        see(button("Listo"))
        foto("guardado")
        tap("Listo", until: button("Otra rutina"))
        foto("inicio")
    }

    // MARK: Toques

    private func button(_ label: String, prefix: Bool = false) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: prefix ? "label BEGINSWITH %@" : "label == %@", label)).firstMatch
    }

    private func see(_ element: XCUIElement, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: limit), "No aparece \(element)\n\(app.debugDescription)", line: line)
    }

    private func openControls(line: UInt = #line) {
        let end = app.buttons["controles-terminar"].firstMatch
        wait("los controles", line: line) {
            if end.exists, end.isHittable { return true }
            self.app.swipeRight()
            return false
        }
    }

    private func tap(_ label: String, prefix: Bool = false, until next: XCUIElement, line: UInt = #line) {
        tap(button(label, prefix: prefix), until: { next.exists }, line: line)
    }

    private func tap(_ label: String, prefix: Bool = false, untilGone old: XCUIElement, line: UInt = #line) {
        tap(button(label, prefix: prefix), until: { !old.exists }, line: line)
    }

    /// Toca hasta que se vea el efecto. El botón principal nuevo ignora los toques un momento: por eso se insiste, en vez de
    /// esperar un tiempo fijo. Antes de insistir se vuelve a mirar, para no tocar dos veces lo que ya respondió.
    private func tap(_ target: XCUIElement, until done: @escaping () -> Bool, line: UInt = #line) {
        see(target, line: line)
        wait("el efecto de \(target)", line: line) {
            if done() { return true }
            if target.exists, target.isHittable { target.tap() }
            let seen = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in done() }, object: nil)
            return XCTWaiter.wait(for: [seen], timeout: 3) == .completed
        }
    }

    /// Lo más que se espera algo, por si la Mac está ocupada; nunca se espera de más.
    private let limit: TimeInterval = 40

    private func wait(_ what: String, line: UInt, _ step: () -> Bool) {
        let end = Date.now.addingTimeInterval(limit)
        while Date.now < end { if step() { return } }
        XCTFail("No llegó \(what)\n\(app.debugDescription)", line: line)
    }

    private func foto(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
