import XCTest

/// Los controles que se ven de menos de 44 se tocan en 44 × 44. Cada prueba toca **fuera del dibujo** del control y dentro
/// de sus 44: si el toque no llega, el control no reacciona y la prueba falla.
final class TouchTargetUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private func launch(_ screen: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-cenitScreen", screen, "-cenitToday", "2026-10-22", "-AppleLanguages", "(es)",
                               "-AppleLocale", "es_MX"]
        app.launch()
        return app
    }

    /// Toca a `dx`, `dy` puntos del centro de un elemento.
    @MainActor
    private func tap(_ element: XCUIElement, dx: CGFloat = 0, dy: CGFloat = 0) {
        element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).withOffset(CGVector(dx: dx, dy: dy)).tap()
    }

    /// El botón redondo de 40 ("Pausar o terminar", arriba de la sesión): un toque 21 pt abajo de su centro (fuera del
    /// círculo de 40, dentro de los 44) abre sus opciones.
    @MainActor
    func testRoundButtonAnswersOutsideItsCircle() throws {
        let app = launch("ses-encurso")
        let exit = app.buttons["Pausar o terminar"]
        XCTAssertTrue(exit.waitForExistence(timeout: 10))
        // El marco de accesibilidad es el área de toque (44), no el círculo dibujado (40).
        XCTAssertEqual(exit.frame.height, 44, accuracy: 1, "el botón no se toca en 44")
        tap(exit, dy: 21)
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Revisar y terminar'")).firstMatch.waitForExistence(timeout: 5), "el toque a 21 pt no llegó")
    }

    /// El selector es el de iOS: se toca cerca de la orilla de su dibujo.
    @MainActor
    func testSegmentAnswersNearItsEdge() throws {
        let app = launch("tu-dias")
        let five = app.buttons["5"]
        XCTAssertTrue(five.waitForExistence(timeout: 10))
        if five.isSelected { tap(app.buttons["4"]) }
        XCTAssertFalse(five.isSelected)
        tap(five, dx: five.frame.width / 2 - 6, dy: -(five.frame.height / 2 - 6))
        let chosen = expectation(for: NSPredicate(format: "isSelected == true"), evaluatedWith: five)
        wait(for: [chosen], timeout: 4)
    }

    // Todos los selectores comparten pieza (`SegmentedCapsule`): una prueba por pantalla, para repetir solo la que falle.
    @MainActor func testSelectorDias() throws { try checkSelectors("tu-dias") }
    @MainActor func testSelectorAjustes() throws { try checkSelectors("ajustes") }
    @MainActor func testSelectorProgramas() throws { try checkSelectors("biblioteca") }
    @MainActor func testSelectorGimnasio() throws { try checkSelectors("gimnasio") }
    @MainActor func testSelectorLado() throws { try checkSelectors("ses-lado") }
    @MainActor func testSelectorDescanso() throws { try checkSelectors("ses-hoja-descanso") }
    @MainActor func testSelectorImportar() throws { try checkSelectors("importar-archivo") }
    @MainActor func testSelectorRecords() throws { try checkSelectors("records") }
    @MainActor func testSelectorCuerpo() throws { try checkSelectors("hoy", "-cenitCuerpoHoja", "YES") }
    // Con la letra más grande sin ser de accesibilidad (con esas, varias pantallas cambian el selector por una lista).
    @MainActor func testSelectorDiasLetraGrande() throws { try checkSelectors("tu-dias", size: Self.large) }
    @MainActor func testSelectorLadoLetraGrande() throws { try checkSelectors("ses-lado", size: Self.large) }
    @MainActor func testSelectorDescansoLetraGrande() throws { try checkSelectors("ses-hoja-descanso", size: Self.large) }
    @MainActor func testSelectorCuerpoLetraGrande() throws { try checkSelectors("hoy", "-cenitCuerpoHoja", "YES", size: Self.large) }

    private static let large = "UICTContentSizeCategoryXXXL"

    /// Un toque a 21 pt del centro, arriba y abajo, elige la opción; y esos 44 no tapan ningún botón vecino.
    @MainActor
    private func checkSelectors(_ screen: String..., size: String? = nil) throws {
        continueAfterFailure = true
        let app = XCUIApplication()
        app.launchArguments = ["-cenitScreen"] + screen + ["-cenitToday", "2026-10-22", "-AppleLanguages", "(es)", "-AppleLocale", "es_MX"]
            + (size.map { ["-UIPreferredContentSizeCategoryName", $0] } ?? [])
        app.launch()
        if screen.first == "ajustes" { app.buttons["ajustes.parte.rest"].firstMatch.tap() }
        let name = screen.joined(separator: " ")
        let controls = app.segmentedControls
        _ = controls.firstMatch.waitForExistence(timeout: 10)
        sleep(1)
        for _ in 0..<5 where !controls.allElementsBoundByIndex.contains(where: \.isHittable) { app.swipeUp(); sleep(1) }
        // Por sus opciones y no por su lugar: al elegir, otro selector puede aparecer o irse.
        let groups = controls.allElementsBoundByIndex.map { $0.buttons.allElementsBoundByIndex.map(\.label) }
        XCTAssertFalse(groups.isEmpty, "\(name): no está el selector")
        var measured = 0
        for titles in groups {
            guard let first = titles.first else { continue }
            let control = controls.containing(.button, identifier: first).firstMatch
            guard control.exists else { continue }
            // Un botón fijo al pie («Listo») tapa lo que se desliza debajo: se sube antes de medir.
            for _ in 0..<3 where try !covered(control, titles, in: app).isEmpty {
                let start = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: control.frame.midX, dy: control.frame.minY - 24))
                start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -120)))
                sleep(1)
            }
            // Un vecino puede quedar a unos puntos (− y + de la serie): donde se enciman, el toque es del vecino.
            for neighbor in try covered(control, titles, in: app) {
                let button = app.buttons[neighbor].firstMatch, chosen = titles.first { control.buttons[$0].isSelected }
                let above = button.frame.midY < control.frame.midY, edge = above ? button.frame.maxY - 1 : button.frame.minY + 1
                app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: button.frame.midX, dy: edge)).tap()
                sleep(1)
                let kept = control.exists && titles.first { control.buttons[$0].isSelected } == chosen
                print("VECINO · \(name) · «\(neighbor)» \(button.frame) · selector \(control.frame): \(kept ? "conserva su toque" : "NO")")
                XCTAssertTrue(kept, "\(name): el selector le quitó el toque a «\(neighbor)»")
            }
            for side in [CGFloat(-1), 1] {
                guard let target = titles.first(where: { !control.buttons[$0].isSelected }) else { continue }
                // En pantalla, también donde iOS dibuja la hoja al 96 % (iPhone Air): 44 de verdad, sin descontar la escala.
                let button = control.buttons[target].frame, frame = control.frame
                let dy = side * 21.5
                app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: button.midX, dy: frame.midY + dy)).tap()
                let chosen = expectation(for: NSPredicate(format: "isSelected == true"), evaluatedWith: control.buttons[target])
                let answered = XCTWaiter().wait(for: [chosen], timeout: 3) == .completed
                print("SELECTOR · \(name) · \(size ?? "normal") · «\(target)» a \(dy): \(answered ? "responde" : "NO")")
                XCTAssertTrue(answered, "\(name): «\(target)» no responde a \(dy) pt de su centro")
                measured += 1
                sleep(1) // al elegir, la hoja puede cambiar de alto (Descanso): se deja asentar antes del siguiente toque
            }
        }
        XCTAssertGreaterThan(measured, 0, "\(name): no se midió ningún selector")
    }

    /// Al abrir una hoja, sin deslizar, su selector se ve entero: el botón fijo del pie no lo tapa.
    @MainActor
    func testTheFixedButtonNeverHidesASelector() throws {
        for screen in ["ses-hoja-descanso", "tu-dias", "importar-archivo"] {
            let app = XCUIApplication()
            app.launchArguments = ["-cenitScreen", screen, "-cenitToday", "2026-10-22", "-AppleLanguages", "(es)", "-AppleLocale", "es_MX"]
            app.launch()
            XCTAssertTrue(app.segmentedControls.firstMatch.waitForExistence(timeout: 15), screen)
            sleep(2)
            for control in app.segmentedControls.allElementsBoundByIndex {
                let titles = control.buttons.allElementsBoundByIndex.map(\.label)
                let hidden = control.buttons.allElementsBoundByIndex.filter { !$0.isHittable }.map(\.label)
                XCTAssertEqual(try covered(control, titles, in: app) + hidden, [], "\(screen): el selector \(titles) no se ve entero al abrir")
            }
        }
    }

    /// Con el Duo abierto (la postura se pone antes, con `duopose`): cada opción responde y queda elegida. Se toca por su
    /// nombre y no por coordenadas, que con la pantalla abierta caen en otro punto.
    @MainActor
    func testEverySelectorOptionAnswers() throws {
        continueAfterFailure = true
        for screen in ["ses-hoja-descanso", "tu-dias", "importar-archivo", "ses-lado", "records", "gimnasio"] {
            let app = launch(screen)
            let controls = app.segmentedControls
            guard controls.firstMatch.waitForExistence(timeout: 15) else { XCTFail("\(screen): no está el selector"); continue }
            sleep(2)
            let window = app.windows.firstMatch.frame
            let groups = controls.allElementsBoundByIndex.map { $0.buttons.allElementsBoundByIndex.map(\.label) }
            for titles in groups {
                // «+ Nuevo» agrega un gimnasio: es una acción y no se queda elegida.
                for title in titles.reversed() where title != "+ Nuevo" {
                    let option = controls.buttons[title].firstMatch
                    guard option.exists else { continue }
                    if !option.isHittable { app.swipeUp(); sleep(1) }
                    option.tap()
                    let chosen = expectation(for: NSPredicate(format: "isSelected == true"), evaluatedWith: option)
                    let answered = XCTWaiter().wait(for: [chosen], timeout: 3) == .completed
                    print("SELECTOR · \(Int(window.width))×\(Int(window.height)) · \(screen) · «\(title)»: \(answered ? "responde" : "NO")")
                    XCTAssertTrue(answered, "\(screen): «\(title)» no responde")
                    sleep(1)
                }
            }
        }
    }

    /// Los botones a la vista dentro de los 44 que no son del selector (lo de atrás de una hoja no cuenta).
    @MainActor
    private func covered(_ control: XCUIElement, _ titles: [String], in app: XCUIApplication) throws -> [String] {
        let frame = control.frame
        let zone = frame.insetBy(dx: 0, dy: min(0, (frame.height - 44) / 2))
        var found: [String] = []
        func walk(_ node: any XCUIElementSnapshot) {
            let overlap = node.frame.intersection(zone)
            if node.elementType == .button, !titles.contains(node.label), !overlap.isNull, overlap.height > 1, overlap.width > 1,
               !node.frame.contains(frame) {
                found.append(node.label)
            }
            node.children.forEach(walk)
        }
        walk(try app.snapshot())
        return found.filter { app.buttons[$0].firstMatch.isHittable }
    }

    /// Un botón pegado al selector conserva su toque hasta su orilla: la tarjeta «Manual» de Descanso, arriba, y «Hecha»
    /// en la sesión, abajo.
    @MainActor
    func testNeighborsOfASelectorKeepTheirTaps() throws {
        for size in ["UICTContentSizeCategoryL", "UICTContentSizeCategoryXXXL"] {
            var app = XCUIApplication()
            let common = ["-cenitToday", "2026-10-22", "-AppleLanguages", "(es)", "-AppleLocale", "es_MX", "-UIPreferredContentSizeCategoryName", size]
            app.launchArguments = ["-cenitScreen", "ses-hoja-descanso"] + common
            app.launch()
            let card = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Manual'")).firstMatch
            XCTAssertTrue(card.waitForExistence(timeout: 10))
            if !app.segmentedControls.buttons["Fijo"].exists {
                app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Tiempo'")).firstMatch.tap()
            }
            XCTAssertTrue(app.segmentedControls.buttons["Fijo"].waitForExistence(timeout: 5))
            sleep(1)
            print("VECINO · \(size) · Manual \(card.frame) · selector \(app.segmentedControls.firstMatch.frame)")
            tap(card, dy: card.frame.height / 2 - 2)
            XCTAssertTrue(app.segmentedControls.buttons["Fijo"].waitForNonExistence(timeout: 4), "\(size): el selector le quitó el toque a Manual")

            app = XCUIApplication()
            app.launchArguments = ["-cenitScreen", "ses-lado"] + common
            app.launch()
            let done = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Hecha'")).firstMatch
            XCTAssertTrue(done.waitForExistence(timeout: 10))
            sleep(1)
            let label = done.label
            print("VECINO · \(size) · Hecha \(done.frame) · selector \(app.segmentedControls.firstMatch.frame)")
            tap(done, dy: -(done.frame.height / 2 - 2))
            sleep(2)
            XCTAssertFalse(done.exists && done.label == label, "\(size): «Hecha» no respondió en su orilla de arriba")
        }
    }

    /// Hasta dónde responde de verdad el selector: ni menos de 44 ni tanto que estorbe.
    @MainActor
    func testSelectorReach() throws {
        let app = launch("tu-dias")
        let five = app.buttons["5"], four = app.buttons["4"]
        XCTAssertTrue(five.waitForExistence(timeout: 10))
        sleep(1)
        func reach(_ sign: CGFloat) -> CGFloat {
            var last: CGFloat = 0
            for step in stride(from: CGFloat(20), through: 32, by: 2) {
                tap(four)
                tap(five, dy: sign * step)
                usleep(400_000)
                guard five.isSelected else { break }
                last = step
            }
            return last
        }
        let up = reach(-1), down = reach(1)
        print("SELECTOR · alcance \(up) arriba, \(down) abajo")
        XCTAssertGreaterThanOrEqual(min(up, down), 20, "responde en menos de 44")
        XCTAssertLessThanOrEqual(max(up, down), 24, "responde más allá de 44 y puede estorbar")
    }

    /// Deslizar empezando sobre la orilla de un selector mueve la pantalla y no cambia lo elegido.
    @MainActor
    func testDraggingFromASelectorScrolls() throws {
        let app = launch("ajustes")
        app.buttons["ajustes.parte.rest"].firstMatch.tap()
        let control = app.segmentedControls.firstMatch
        XCTAssertTrue(control.waitForExistence(timeout: 10))
        for _ in 0..<5 where !control.isHittable { app.swipeUp() }
        sleep(1)
        let chosen = control.buttons.allElementsBoundByIndex.first(where: \.isSelected)?.label
        let before = control.frame.minY
        let start = control.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).withOffset(CGVector(dx: 0, dy: -20))
        start.press(forDuration: 0.02, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -160)))
        sleep(1)
        XCTAssertGreaterThan(abs(control.frame.minY - before), 40, "la pantalla no se movió al deslizar desde el selector")
        XCTAssertEqual(control.buttons.allElementsBoundByIndex.first(where: \.isSelected)?.label, chosen, "deslizar cambió la opción")
    }

    /// El stepper (− y + de 32 en su cápsula de 36): un toque a la izquierda de la cápsula, dentro de los 44, baja el valor.
    @MainActor
    func testStepperMinusAnswersOutsideTheCapsule() throws {
        let app = launch("metas")
        let stepper = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Entrenamientos'"))
            .allElementsBoundByIndex.first { $0.elementType != .staticText }
        let element = try XCTUnwrap(stepper, "no está el stepper de Entrenamientos")
        // El marco de accesibilidad abarca el área de toque del − y el + (44 de alto), más grande que la cápsula (36).
        XCTAssertEqual(element.frame.height, 44, accuracy: 1, "el stepper no se toca en 44")
        let before = element.value as? String
        // 2 pt adentro del borde del área: la cápsula empieza 4 pt más adentro, así que el toque cae fuera del dibujo.
        element.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0.5)).withOffset(CGVector(dx: 2, dy: 0)).tap()
        let after = element.value as? String
        XCTAssertNotEqual(before, after, "el toque a la izquierda de la cápsula no llegó al −")
    }
}
