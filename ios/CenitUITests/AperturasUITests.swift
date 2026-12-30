import Vision
import XCTest

/// Lo que se abre desde Inicio, con hoy en descanso y la semana en cero (`-cenitHoy descansa-hoy`). `testRecorrido…` toca
/// cada cosa y apunta cuándo la tocó en `CENIT_CAPTURE_DIR/marcas.txt`, para medir el video cuadro por cuadro.
final class AperturasUITests: XCTestCase {
    @MainActor private lazy var app = XCUIApplication()

    override func setUp() { continueAfterFailure = false }

    static let state = ["-cenitScreen", "hoy", "-cenitHoy", "descansa-hoy", "-cenitMostrarInicioReloj", "YES",
                        "-AppleLanguages", "(es-MX)", "-AppleLocale", "es_MX"]
    /// Extendido en cualquier pantalla: ahí están todas las fichas.
    private static func mode(_ extended: Bool, closed: Bool) -> [String] {
        ["-cenit.inicio.extendido", extended ? "YES" : "NO", "-cenit.inicio.extendido.corta", closed ? "YES" : "NO"]
    }

    /// Solo para ver fallar una prueba: el defecto que se pone de vuelta.
    private static let defect = ProcessInfo.processInfo.environment["CENIT_DEFECTO"].map { ["-cenitDefecto", $0] } ?? []

    @MainActor
    private func launch(_ extra: [String] = [], today: String = "2026-12-27", extended: Bool = true, closed: Bool? = nil, rich: Bool = false, language: String = "es-MX") {
        let screen = extra.firstIndex(of: "-cenitScreen").map { extra[$0 + 1] } ?? "hoy"
        app.launchArguments = extra + ["-cenitToday", today] + (rich ? Self.state.filter { !["-cenitHoy", "descansa-hoy"].contains($0) } : Self.state).map { $0 == "(es-MX)" ? "(\(language))" : $0 == "hoy" ? screen : $0 } + Self.mode(extended, closed: closed ?? extended) + Self.defect
        app.launch()
        XCTAssertTrue(app.buttons.firstMatch.waitForExistence(timeout: 30))
        Thread.sleep(forTimeInterval: 2.5)
        self.screen = lit()
        // En qué postura corrió de verdad: el simulador del Duo puede quedarse cerrado sin avisar.
        let window = app.windows.firstMatch.frame.size
        print("VENTANA \(Int(window.width)) x \(Int(window.height))")
        if let expected = ProcessInfo.processInfo.environment["CENIT_VENTANA"], !expected.isEmpty { XCTAssertEqual("\(Int(window.width))x\(Int(window.height))", expected, "El simulador no está en la postura pedida") }
    }

    // MARK: Las marcas

    private static let folder = ProcessInfo.processInfo.environment["CENIT_CAPTURE_DIR"].map { URL(fileURLWithPath: $0) }

    /// La pantalla donde está la app. Con el Duo abierto, la principal para la prueba es la de afuera, que está negra.
    @MainActor
    private lazy var screen: XCUIScreen = lit()

    @MainActor
    private func lit() -> XCUIScreen {
        let window = app.windows.firstMatch.frame
        return XCUIScreen.screens.first {
            let size = $0.screenshot().image.size
            return abs(max(size.width, size.height) - max(window.width, window.height)) < 3
        } ?? .main
    }

    /// Lo que se ve, derecho: con el Duo acostado la captura llega de pie, con una nota de cómo girarla.
    @MainActor
    private func upright() throws -> CGImage {
        let image = screen.screenshot().image
        guard image.imageOrientation != .up else { return try XCTUnwrap(image.cgImage) }
        let format = UIGraphicsImageRendererFormat()
        format.scale = image.scale
        return try XCTUnwrap(UIGraphicsImageRenderer(size: image.size, format: format).image { _ in image.draw(at: .zero) }.cgImage)
    }

    @MainActor
    private func save(_ name: String) {
        guard let folder = Self.folder else { return }
        try? screen.screenshot().pngRepresentation.write(to: folder.appendingPathComponent(name + ".png"))
    }

    private func mark(_ name: String) {
        let line = "\(name)\t\(Date.now.timeIntervalSince1970)\n"
        print("MARCA \(line)", terminator: "")
        guard let file = Self.folder?.appendingPathComponent("marcas.txt") else { return }
        if let handle = try? FileHandle(forWritingTo: file) {
            handle.seekToEndOfFile()
            handle.write(Data(line.utf8))
            try? handle.close()
        } else {
            try? Data(line.utf8).write(to: file)
        }
    }

    @MainActor
    private func button(_ start: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "(label BEGINSWITH %@ OR identifier == %@) AND label != ''", start, start)).firstMatch
    }

    @MainActor
    private func reach(_ element: XCUIElement, below bar: CGFloat = 40, finger x: CGFloat = 0.7) {
        let window = app.windows.firstMatch
        // El lugar va antes que `isHittable`, que truena si el centro está fuera. Se arrastra lo justo y se suelta quieto:
        // acostado, un deslizamiento recorre la pantalla completa y pasaba de largo de ida y de vuelta.
        for _ in 0..<14 {
            let area = window.frame, frame = element.exists ? element.frame : .null
            // En un iPhone alto la barra con la hora y la fecha llega más abajo: ahí se ve la barra, no la ficha.
            let top = area.minY + (area.height > 800 ? max(bar, 135) : bar), bottom = area.maxY - 90
            if !frame.isNull, frame.midY >= top, frame.maxY < bottom, element.isHittable { break }
            // Sin lugar todavía: más abajo. Lo que no cabe entero se deja con su centro a la vista.
            let gap = frame.isNull ? area.height * 0.4 : frame.midY - (top + bottom) / 2
            let step = max(-area.height * 0.4, min(area.height * 0.4, gap))
            let start = window.coordinate(withNormalizedOffset: CGVector(dx: x, dy: 0.5 + step / area.height / 2))
            start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -step)), withVelocity: .slow, thenHoldForDuration: 0.2)
        }
        XCTAssertTrue(element.exists && element.isHittable, "No se llega a \(element)")
        Thread.sleep(forTimeInterval: 1)
    }

    private static let pause = 2.5

    /// Toca y espera; el lugar se calcula antes, para que la marca quede pegada al toque.
    @MainActor
    private func tap(_ element: XCUIElement, _ name: String, wait: TimeInterval = pause) {
        let frame = element.frame, window = app.windows.firstMatch
        let point = window.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: frame.midX - window.frame.minX, dy: frame.midY - window.frame.minY))
        mark(name)
        point.tap()
        Thread.sleep(forTimeInterval: wait)
    }

    /// Baja la hoja con el dedo desde su título hasta abajo; la marca es cuando el dedo se levanta. Desde la manija no: en una
    /// hoja que llega arriba, ese arrastre lo toma el sistema y baja el centro de notificaciones.
    @MainActor
    private func dragDown(_ name: String, wait: TimeInterval = pause) {
        let window = app.windows.firstMatch, height = window.frame.height
        // La hoja de encima es la primera de la lista; las demás son de Inicio, que sigue debajo.
        let top = max(app.scrollViews.firstMatch.frame.minY, window.frame.minY)
        let start = window.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: window.frame.width * 0.4, dy: top + 54))
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: height * 0.94 - top - 54)),
                    withVelocity: .fast, thenHoldForDuration: 0)
        mark(name)
        Thread.sleep(forTimeInterval: wait)
    }

    /// La manija de la hoja que está abierta.
    @MainActor
    private var grabber: XCUIElement { app.buttons["Tirador de la hoja"].firstMatch }

    /// Los días de la semana abierta que se alcanzan a ver, aunque sea una orilla: su nombre y dónde quedan.
    @MainActor
    private func visibleDays() -> [String] {
        let days = app.buttons.matching(NSPredicate(format: "label MATCHES %@", "^(Hoy|Lunes|Martes|Miércoles|Jueves|Viernes|Sábado|Domingo)[^:]*: .*"))
        let window = app.windows.firstMatch.frame
        return days.allElementsBoundByIndex.map { ($0.label, $0.frame) }.filter { $0.1.intersects(window) }.map { "\($0.0) \($0.1)" }
    }

    /// Un día de la semana abierta. Los aros junto a la fecha dicen «Hoy, Descanso»; la semana, «Hoy: …».
    @MainActor
    private func weekDay(_ start: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label MATCHES %@", "^\(start)[^:,]*: .*")).firstMatch
    }

    /// Las tarjetas de arriba.
    @MainActor
    private var deck: XCUIElement { app.otherElements["Tus entrenamientos"].firstMatch }

    /// Todo lo que crece desde su lugar en el Inicio: su nombre y cómo empieza su identificador.
    private static let tiles = [("rutinas", "inicio.rutinas"), ("marca", "inicio.zona.mark:"), ("marcas", "inicio.zona.marks"),
                                ("semana", "inicio.zona.week"), ("peso", "inicio.zona.weight"), ("series", "inicio.zona.series"),
                                ("historial", "inicio.zona.history"), ("dia", "inicio.zona.day:")]

    @MainActor
    private func tile(_ start: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", start)).firstMatch
    }

    @MainActor
    private func tile(named name: String) -> XCUIElement { tile(Self.tiles.first { $0.0 == name }?.1 ?? name) }

    /// Una hoja que creció desde su ficha; con dos abiertas, la de encima.
    @MainActor
    private var grown: XCUIElement {
        let open = app.descendants(matching: .any).matching(identifier: "inicio.hoja")
        return open.element(boundBy: max(0, open.count - 1))
    }

    /// La ✕ de la de encima: la de abajo sigue en la lista del simulador aunque esté oculta.
    @MainActor
    private var closeFront: XCUIElement {
        let front = app.alerts.matching(identifier: "inicio.hoja").firstMatch
        return (front.exists ? front : app).buttons["inicio.hoja.cerrar"].firstMatch
    }

    /// La baja con el dedo, desde su encabezado y con la velocidad de una mano. Se levanta a media pantalla: basta para cerrarla.
    @MainActor
    private func pullDown(_ name: String, by share: CGFloat = 0.5, wait: TimeInterval = pause) {
        let window = app.windows.firstMatch, sheet = grown.frame
        let start = window.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: sheet.midX - window.frame.minX, dy: sheet.minY - window.frame.minY + 36))
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: (window.frame.maxY - sheet.minY) * share)), withVelocity: .default, thenHoldForDuration: 0)
        mark(name)
        Thread.sleep(forTimeInterval: wait)
    }

    @MainActor
    private func openTile(_ name: String) {
        let found = tile(named: name)
        reach(found)
        found.tap()
        XCTAssertTrue(grown.waitForExistence(timeout: 5), "\(name) no abrió")
        Thread.sleep(forTimeInterval: 1)
    }

    @MainActor
    private func openFrom(_ name: String, _ foot: String) {
        openTile(name)
        followFoot(foot, from: name)
    }

    @MainActor
    private func followFoot(_ foot: String, from name: String) {
        let button = grown.buttons[foot].firstMatch
        // El dedo toca su lugar: junto a la barra flotante, el sistema dice que el botón está tapado aunque sí responde. Que
        // haya abierto lo revisa quien llama.
        let window = app.windows.firstMatch
        for _ in 0..<5 where !button.exists || button.frame.maxY > window.frame.maxY { grown.swipeUp(velocity: .slow) }
        XCTAssertTrue(button.exists && window.frame.contains(button.frame), "\(name): no se llega a «\(foot)»")
        window.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: button.frame.midX, dy: button.frame.midY)).tap()
        Thread.sleep(forTimeInterval: 1.5)
    }

    @MainActor
    func testCerrarSoloArriba() {
        for name in ["rutinas", "marca", "marcas", "semana", "peso", "series", "historial", "dia"] {
            launch(["-cenitScroll", "como-vas", "-cenitPesoAnotado", "78.6"])
            let source = tile(named: name)
            reach(source)
            source.tap()
            let close = app.buttons["inicio.hoja.cerrar"].firstMatch
            XCTAssertTrue(close.waitForExistence(timeout: 5), name)
            Thread.sleep(forTimeInterval: 1)
            XCTAssertTrue(close.isHittable, name)
            XCTAssertEqual(close.label, "Cerrar")
            XCTAssertFalse(app.buttons["inicio.hoja.pie"].firstMatch.exists, name)
            close.tap()
            XCTAssertTrue(close.waitForNonExistence(timeout: 4), name)
        }
    }

    /// Cada ficha, dos veces y con las dos maneras de cerrarla: la segunda vez es igual que la primera.
    @MainActor
    func testRecorridoFichas() { tour() }

    /// Las doce hojas con meses de entrenamientos, nombres largos y pesos de tres cifras con decimal: hojas altas y listas largas.
    @MainActor
    func testDoceHojas() { twelve() }

    @MainActor
    func testDoceHojasEnIngles() { twelve(language: "en") }

    /// Las recorre todas aunque una falle, y al final dice cuáles.
    @MainActor
    private func twelve(language: String = "es-MX") {
        continueAfterFailure = true
        tour(rich: true, language: language)
        if Self.only.isEmpty { nested() }
        XCTAssertEqual(misread, [], "Hojas con algo que se lee mal en el camino")
    }

    /// Recién lanzada la app, la primera hoja lleva su número y su línea igual que la segunda; también si el teléfono se traba al armarla.
    @MainActor
    func testLaPrimeraViajaComoLaSegunda() {
        continueAfterFailure = true
        for (round, hold) in [0, 0, 0, 0, 0, 300, 1_000].enumerated() {
            launch(["-cenitScroll", "como-vas", "-cenitRevisaViaje", "-cenitTraba", "\(hold)"], today: "2026-12-24", rich: true)
            for (turn, name) in ["marca", "historial"].enumerated() {
                let found = tile(named: name)
                reach(found)
                tap(found, "\(name)-\(round)-\(turn)", wait: 1)
                for _ in 0..<40 where (grown.value as? String ?? "").isEmpty { Thread.sleep(forTimeInterval: 0.1) }
                XCTAssertEqual(grown.value as? String ?? "", "limpio", "\(name), hoja \(turn + 1) desde que se abrió la app, con un trabón de \(hold) ms")
                grown.buttons["inicio.hoja.cerrar"].firstMatch.tap()
                XCTAssertTrue(grown.waitForNonExistence(timeout: 5), "\(name) no se cerró")
            }
        }
    }

    // MARK: El pliegue

    private static let hinge = ProcessInfo.processInfo.environment["CENIT_PLIEGA"].map { URL(fileURLWithPath: $0) }

    /// Pide la postura («open:portrait»): quien corre la prueba mueve la bisagra y escribe «listo».
    @MainActor
    private func pose(_ pose: String, during action: () -> Void = {}) {
        guard let file = Self.hinge else { return }
        try? pose.write(to: file, atomically: true, encoding: .utf8)
        action()
        let end = Date().addingTimeInterval(60)
        while (try? String(contentsOf: file, encoding: .utf8))?.hasPrefix("listo") != true, Date() < end { Thread.sleep(forTimeInterval: 0.2) }
        Thread.sleep(forTimeInterval: 1.5)
        if app.state == .runningForeground { screen = lit() }
    }

    /// Abrir, cerrar y girar el Duo con el Inicio a la vista: todo queda dentro del ancho de esa pantalla, extendido, contraído, sin datos,
    /// con letra máxima, con una hoja abierta y con la hoja a medio camino. Necesita `CENIT_PLIEGA=<archivo>` y quien mueva la bisagra.
    @MainActor
    func testElPliegueNuncaSacaNadaDelAncho() throws {
        guard Self.hinge != nil else { throw XCTSkip("Pide un iPhone Duo y quien mueva la bisagra") }
        continueAfterFailure = true
        let closed = "closed:portrait", open = "open:portrait", turned = "open:landscapeLeft"
        let only = ProcessInfo.processInfo.environment["CENIT_CASOS"].flatMap { $0.isEmpty ? nil : $0.split(separator: ",").map(String.init) }
        let cases: [(name: String, extended: Bool, rich: Bool, extra: [String])] = [
            ("extendido", true, true, []), ("contraido", false, true, []),
            // Cada pantalla recuerda su modo: cerrado, contraído; abierto, extendido.
            ("cada-modo", true, true, []), ("sin-datos", true, true, ["-cenitScreen", "primer-hoy", "-cenitSinPeso", "YES"]),
            ("letra", true, true, ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]),
        ]
        for one in cases where only?.contains(one.name) ?? true {
            pose(closed)
            launch(one.extra, today: "2026-12-24", extended: one.extended, closed: one.name == "cada-modo" ? false : nil, rich: one.rich)
            fits("\(one.name)-0-cerrado")
            for (step, way) in [open, closed, open, turned, open, closed].enumerated() {
                pose(way)
                fits("\(one.name)-\(step + 1)-\(way.replacingOccurrences(of: ":", with: "-"))")
                if one.name == "cada-modo" { XCTAssertEqual(tile(named: "series").exists, way != closed, "\(way): no quedó en el modo de esa pantalla") }
            }
        }
        for (name, open) in [("hojas", foldSheets), ("media", foldMidway)] where only?.contains(name) ?? true {
            pose(closed)
            launch(today: "2026-12-24", rich: true)
            open()
        }
    }

    /// Las doce hojas: abiertas en una postura y dobladas a la otra, de ida y de vuelta. Quedan dentro de la pantalla y su ✕ las cierra.
    @MainActor
    private func foldSheets() {
        func cross(_ name: String, _ path: [() -> XCUIElement]) {
            for way in ["open:portrait", "closed:portrait"] {
                for (step, find) in path.enumerated() {
                    let found = find()
                    // Abajo de la barra de la fecha, que se queda con el toque; y lejos del botón de contraer, que también se arrastra.
                    if step == 0 { reach(found, below: 120, finger: 0.3) }
                    found.tap()
                    Thread.sleep(forTimeInterval: 1.2)
                }
                pose(way)
                sheetFits("\(name)-a-\(way.replacingOccurrences(of: ":portrait", with: ""))")
                for left in path.indices.reversed() {
                    grown.buttons["inicio.hoja.cerrar"].firstMatch.tap()
                    Thread.sleep(forTimeInterval: 1)
                    XCTAssertEqual(app.descendants(matching: .any).matching(identifier: "inicio.hoja").count, left, "\(name), \(way): su ✕ no la cerró")
                }
            }
        }
        for (name, start) in [("aviso", "inicio.aviso")] + Self.tiles { cross(name, [{ self.tile(start) }]) }
        let routines = { self.tile(named: "rutinas") }, programs = { self.inside("inicio.hoja.programas") }
        cross("rutina", [routines, { self.inside("inicio.hoja.rutina") }])
        cross("programas", [routines, programs])
        cross("programa", [routines, programs, { self.inside("inicio.hoja.programa") }])
        fits("hojas-al-final")
    }

    /// La bisagra se mueve mientras la hoja crece y mientras regresa.
    @MainActor
    private func foldMidway() {
        for name in ["marca", "peso", "historial", "rutinas"] {
            let found = tile(named: name)
            reach(found, below: 120, finger: 0.3)
            pose("open:portrait") { found.tap() }
            sheetFits("\(name)-creciendo")
            pose("closed:portrait")
            sheetFits("\(name)-creciendo-cerrado")
            pose("open:portrait") { grown.buttons["inicio.hoja.cerrar"].firstMatch.tap() }
            XCTAssertFalse(grown.exists, "\(name) no se cerró")
            fits("\(name)-regresando")
            pose("closed:portrait")
            fits("\(name)-cerrada")
        }
    }

    @MainActor
    private func sheetFits(_ step: String) {
        guard grown.exists else { return XCTFail("\(step): no hay hoja") }
        let window = app.windows.firstMatch.frame, sheet = grown.frame
        let close = grown.buttons["inicio.hoja.cerrar"].firstMatch.frame
        XCTAssertTrue(close.width >= 44 && close.minX >= window.minX && close.maxX <= window.maxX && close.minY >= window.minY, "\(step): la ✕ mide \(close) en \(window)")
        XCTAssertTrue(sheet.width > 200 && sheet.minX >= window.minX && sheet.maxX <= window.maxX && sheet.maxY <= window.maxY + 1, "\(step): la hoja mide \(sheet) en \(window)")
        save(step)
    }

    /// La fecha, «Tú», el botón de la tarjeta y cada ficha están enteros a lo ancho, y ninguna ficha queda encima de la tarjeta.
    @MainActor
    private func fits(_ step: String) {
        save(step)
        guard let page = try? app.snapshot() else { return XCTFail("\(step): no se pudo leer la pantalla") }
        var buttons: [XCUIElementSnapshot] = [], left: [XCUIElementSnapshot] = [page]
        while let next = left.popLast() {
            if next.elementType == .button { buttons.append(next) }
            left += next.children
        }
        let window = app.windows.firstMatch.frame
        print("PLIEGUE \(step) \(Int(window.width)) x \(Int(window.height))")
        // La de enfrente es la que cabe entera; las de los lados solo se asoman.
        let starts = buttons.filter { $0.label.hasPrefix("Empezar") || $0.label == "Ver resumen" }
        let start = starts.filter { window.insetBy(dx: -1, dy: -10_000).contains($0.frame) }.max { $0.frame.width < $1.frame.width }
        XCTAssertNotNil(start, "\(step): la tarjeta no cabe: \(starts.map(\.frame))")
        XCTAssertGreaterThan(start?.frame.width ?? 0, window.width * 0.2, "\(step): la tarjeta quedó angosta")
        let tiles = buttons.filter { $0.identifier.hasPrefix("inicio.zona.") }, top = buttons.filter { ["inicio.fecha", "inicio.modo"].contains($0.identifier) || $0.label == "Tú, reloj y ajustes" }
        XCTAssertGreaterThan(tiles.count, 2, "\(step): faltan fichas")
        XCTAssertEqual(top.count, 3, "\(step): falta la fecha, «Tú» o el botón de extender")
        for button in top + tiles {
            let frame = button.frame, name = button.identifier + button.label.prefix(20)
            XCTAssertTrue(frame.width > 0 && frame.minX >= window.minX - 1 && frame.maxX <= window.maxX + 1, "\(step): \(name) mide \(frame) en una pantalla de \(Int(window.width))")
            if let start, button.identifier.hasPrefix("inicio.zona.") { XCTAssertFalse(frame.insetBy(dx: 1, dy: 1).intersects(start.frame), "\(step): \(name) está encima de la tarjeta") }
        }
    }

    /// Lo que se leyó mal en el camino, hoja por hoja.
    @MainActor private var misread: [String] = []

    @MainActor
    private func tour(rich: Bool = false, language: String = "es-MX") {
        let long = ["-cenitHoy", "nombres-largos", "-cenitConsejo", "ligera"]
        launch(["-cenitScroll", "como-vas", "-cenitRevisaViaje"] + (rich ? long : []), today: rich ? "2026-12-24" : "2026-12-27", rich: rich, language: language)
        let week = tile(named: "semana").label
        for (name, start) in (rich ? [("aviso", "inicio.aviso")] : []) + Self.tiles where Self.only.isEmpty || Self.only.contains(name) {
            let found = tile(start)
            reach(found)
            twice(found, name, saves: "\(name)-abierta") { XCTAssertEqual(self.tile(named: "semana").label, week, "\(name): solo abrirla cambió tu semana") }
        }
    }

    /// Para volver a ver una sola hoja: `CENIT_HOJAS=marcas,series`.
    private static let only = ProcessInfo.processInfo.environment["CENIT_HOJAS"].map { $0.split(separator: ",").map(String.init) } ?? []

    /// Las que salen de Rutinas: una rutina, los programas y un programa.
    @MainActor
    private func nested() {
        let routines = tile(named: "rutinas")
        // Abajo de la barra de la fecha, que se queda con el toque.
        reach(routines, below: 120)
        tap(routines, "rutinas-abre-3", wait: 1.5)
        twice(inside("inicio.hoja.rutina"), "rutina", saves: "rutina-abierta")
        let programs = inside("inicio.hoja.programas")
        twice(programs, "programas", saves: "programas-abierta")
        tap(programs, "programas-abre-3", wait: 1.5)
        twice(inside("inicio.hoja.programa"), "programa", saves: "programa-abierta")
    }

    /// Con un programa a la mitad, Rutinas empieza con él; de su ficha crece su hoja.
    @MainActor
    func testTuPrograma() {
        launch(["-cenitScroll", "como-vas", "-cenitRevisaViaje", "-cenitHoy", "con-programa"], today: "2026-12-24", rich: true)
        let routines = tile(named: "rutinas")
        reach(routines, below: 120)
        save("inicio-con-programa")
        tap(routines, "rutinas-abre-1", wait: 1.5)
        save("rutinas-con-programa")
        XCTAssertEqual(grown.value as? String ?? "", "limpio")
        let mine = inside("inicio.hoja.tu-programa")
        XCTAssertTrue(mine.label.contains("semana") || mine.label.contains("Semana"), "\(mine.label)")
        twice(mine, "tu-programa", saves: "tu-programa-abierta")
        twice(inside("inicio.hoja.rutina"), "rutina", saves: "rutina-abierta")
    }

    /// Algo de la hoja abierta, ya a la vista.
    @MainActor
    private func inside(_ id: String) -> XCUIElement {
        let found = app.buttons.matching(identifier: id).firstMatch, window = app.windows.firstMatch
        for _ in 0..<8 where !(found.exists && found.isHittable && found.frame.maxY < window.frame.maxY - 40) { grown.swipeUp(velocity: .slow) }
        XCTAssertTrue(found.exists && found.isHittable, "No se llega a \(id)")
        Thread.sleep(forTimeInterval: 1)
        return found
    }

    /// La abre y la cierra dos veces, con la ✕ y con el dedo.
    @MainActor
    private func twice(_ found: XCUIElement, _ name: String, saves: String, after: () -> Void = {}) {
        let place = found.frame, under = grown.exists ? grown.frame : .null
        var sheets: [CGRect] = []
        for turn in 1...2 {
            tap(found, "\(name)-abre-\(turn)", wait: 1.5)
            guard grown.exists else {
                print(app.debugDescription)
                misread.append("\(name): no abrió")
                return XCTFail("\(name) no abrió su hoja")
            }
            XCTAssertTrue(grown.buttons["inicio.hoja.cerrar"].firstMatch.isHittable, name)
            XCTAssertFalse(grown.buttons["inicio.hoja.pie"].firstMatch.exists, name)
            sheets.append(grown.frame)
            let read = grown.value as? String ?? ""
            if read != "limpio" { misread.append("\(name): \(read)") }
            if !continueAfterFailure { XCTAssertEqual(read, "limpio", "\(name): algo se lee mal en el camino") }
            if turn == 1 { save(saves) }
            if turn == 1 { tap(grown.buttons["inicio.hoja.cerrar"].firstMatch, "\(name)-cierra-\(turn)", wait: 1.2) } else { pullDown("\(name)-cierra-\(turn)", wait: 1.2) }
            XCTAssertEqual(grown.exists ? grown.frame : .null, under, "\(name) no se cerró")
            XCTAssertEqual(found.frame, place, "\(name): lo de abajo se movió")
            after()
        }
        XCTAssertEqual(sheets[0], sheets[1], "\(name): la segunda vez quedó en otro lugar")
    }

    @MainActor
    func testRecorridoSemana() {
        launch()
        let line = app.buttons.matching(NSPredicate(format: "label CONTAINS 'diciembre'")).firstMatch
        for turn in 1...3 {
            tap(line, "semana-abre-\(turn)")
            for day in visibleDays() { print("DIA \(turn) | \(day)") }
            tap(line, "semana-cierra-\(turn)")
        }
        tap(line, "semana-abre-4")
        save("semana-abierta")
        // Otro día de la semana; y un miércoles de descanso con el viernes libre: entra su tarjeta.
        for (name, today) in [("dia", "2026-12-27"), ("descanso", "2026-12-23")] {
            launch(today: today)
            tap(app.buttons.matching(NSPredicate(format: "label CONTAINS 'diciembre'")).firstMatch, "semana-abre-\(name)")
            let friday = weekDay("Viernes 25")
            XCTAssertTrue(friday.exists)
            for turn in 1...3 {
                tap(friday, "\(name)-abre-\(turn)")
                if turn == 1 { save("\(name)-abierto") }
                tap(weekDay("Hoy"), "\(name)-cierra-\(turn)")
            }
        }
    }

    /// La semana, otro día, otro descanso, las fichas, tres veces cada cosa: para grabarlo y enseñarlo.
    @MainActor
    func testVideo() {
        launch()
        let line = app.buttons.matching(NSPredicate(format: "label CONTAINS 'diciembre'")).firstMatch
        for turn in 1...3 {
            tap(line, "semana-abre-\(turn)", wait: 1.5)
            tap(line, "semana-cierra-\(turn)", wait: 1.2)
        }
        for name in ["dia", "panel"] {
            if name == "panel" { launch(today: "2026-12-23") }
            tap(line, "semana-abre-\(name)", wait: 1.5)
            for turn in 1...3 {
                tap(button("Viernes 25"), "\(name)-abre-\(turn)", wait: 1.5)
                tap(button("Hoy"), "\(name)-cierra-\(turn)", wait: 1.5)
            }
        }
        launch()
        for (name, start) in Self.tiles { openAndClose(name, start, times: 3) }
    }

    /// La versión única del Inicio, para grabarla: la semana, cada tarjeta con su rutina y cada ficha, dos veces. La segunda
    /// es la que delata lo que se quedó de la primera.
    @MainActor
    func testVideoDosVeces() {
        launch()
        let line = app.buttons.matching(NSPredicate(format: "label CONTAINS 'diciembre'")).firstMatch
        for turn in 1...2 {
            tap(line, "semana-abre-\(turn)", wait: 1.5)
            tap(line, "semana-cierra-\(turn)", wait: 1.2)
        }
        // Los cambios de día, tres veces: a uno con rutina, a un descanso que ya pasó y de regreso.
        tap(line, "semana-abre-dias", wait: 1.5)
        for turn in 1...3 {
            for (name, day) in [("dia-rutina", "Jueves 24"), ("dia-descanso", "Viernes 25"), ("dia-hoy", "Hoy")] {
                tap(weekDay(day), "\(name)-\(turn)", wait: 1.5)
            }
        }
        tap(line, "semana-cierra-dias", wait: 1.2)
        let first = front
        var seen: [[String]] = []
        for turn in 1...2 {
            var cards = [front]
            openFrontRoutine("tarjeta-1", turn)
            while slide(-1, "tarjeta-\(cards.count + 1)-llega-\(turn)"), cards.count < 9 {
                cards.append(front)
                openFrontRoutine("tarjeta-\(cards.count)", turn)
            }
            for card in (1..<cards.count).reversed() { XCTAssertTrue(slide(1, "tarjeta-\(card)-regresa-\(turn)"), "Se atoró en \(front)") }
            XCTAssertEqual(front, first, "Vuelta \(turn): de regreso a la primera")
            seen.append(cards)
        }
        XCTAssertGreaterThan(seen[0].count, 2, "\(seen)")
        XCTAssertEqual(seen[0], seen[1], "La segunda vuelta enseña otras tarjetas")
        for (name, start) in Self.tiles { openAndClose(name, start, times: 2) }
    }

    /// La tarjeta de enfrente, por su aro: «Hoy, Descanso».
    @MainActor
    private var front: String { app.buttons.matching(NSPredicate(format: "isSelected == true AND label CONTAINS ', '")).firstMatch.label }

    /// Pasa a la de al lado; dice si cambió.
    @MainActor
    private func slide(_ way: CGFloat, _ name: String) -> Bool {
        let before = front, start = deck.coordinate(withNormalizedOffset: CGVector(dx: way < 0 ? 0.7 : 0.2, dy: 0.3))
        mark(name)
        start.press(forDuration: 0, thenDragTo: start.withOffset(CGVector(dx: way * deck.frame.width * 0.5, dy: 0)), withVelocity: .default, thenHoldForDuration: 0)
        Thread.sleep(forTimeInterval: 1.2)
        return front != before
    }

    /// Abre la rutina de la de enfrente tocando su foto, y regresa a la misma tarjeta. El descanso no abre nada.
    @MainActor
    private func openFrontRoutine(_ name: String, _ turn: Int) {
        let photo = deck.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Abrir '")).allElementsBoundByIndex.first { $0.isHittable }
        guard let photo else { return XCTAssertTrue(front.contains("Descanso"), "\(front) no se puede abrir") }
        let before = front
        mark("\(name)-abre-\(turn)")
        photo.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.2)).tap()
        // El de iOS, que en el Duo no se llama «Atrás».
        let back = app.buttons.matching(NSPredicate(format: "identifier == 'BackButton' OR label == 'Atrás'")).firstMatch
        XCTAssertTrue(back.waitForExistence(timeout: 5), "\(before): no abrió su rutina")
        Thread.sleep(forTimeInterval: 1.2)
        tap(back, "\(name)-cierra-\(turn)", wait: 1.5)
        XCTAssertEqual(front, before, "Al regresar de su rutina cambió la tarjeta")
    }

    @MainActor
    private func openAndClose(_ name: String, _ start: String, times: Int) {
        let found = tile(start)
        // A la izquierda: a la derecha están las dos flechitas, que se jalan para contraer.
        reach(found, finger: 0.3)
        for turn in 1...times {
            tap(found, "\(name)-abre-\(turn)", wait: 1.5)
            pullDown("\(name)-cierra-\(turn)", wait: 1.2)
            XCTAssertFalse(grown.exists, "\(name) no bajó")
        }
    }

    /// Todo lo demás que se abre desde aquí, una vez cada cosa: lo que se graba. (nombre, lo que se toca, a dónde baja, cómo se
    /// cierra). La sesión va al final: después de abrirla, Inicio ya no es el mismo.
    @MainActor
    func testRecorridoLoDemas() {
        let steps: [(String, String, String?, String)] = [
            ("perfil", "Tú, reloj y ajustes", nil, "hoja"), ("movilidad", "Movilidad 10 min", nil, "hoja"),
            ("entrenar", "Entrenar", nil, "hoja"), ("libre", "Libre", nil, "Bajar la sesión"),
        ]
        for (name, start, scroll, close) in steps {
            launch(scroll.map { ["-cenitScroll", $0] } ?? [])
            // «Entrenar» también es una pestaña de la barra: aquí es la de la tarjeta.
            let found = name == "entrenar" ? deck.buttons[start].firstMatch : button(start)
            XCTAssertTrue(found.exists, "FALTA \(name)")
            reach(found)
            tap(found, "\(name)-abre-1")
            save("\(name)-abierta")
            // La rutina trae el botón de regresar del sistema, que dice otra cosa.
            let system = app.buttons.matching(NSPredicate(format: "identifier == 'BackButton'")).firstMatch
            let back = button(close).exists ? button(close) : system
            switch close {
            case "hoja":
                XCTAssertTrue(grabber.exists, "\(name) no abrió su hoja")
                dragDown("\(name)-cierra-1")
                XCTAssertFalse(grabber.exists, "\(name) no bajó")
            default:
                XCTAssertTrue(back.exists, "FALTA cerrar \(name): \(app.buttons.allElementsBoundByIndex.filter(\.isHittable).map { "\($0.identifier)|\($0.label)" })")
                // `-cenitScroll fondo` también baja la pantalla que se abre; su botón queda arriba.
                for _ in 0..<4 where back.frame.minY < 0 { app.windows.firstMatch.swipeDown() }
                tap(back, "\(name)-cierra-1")
                XCTAssertFalse(back.exists, "\(name) no se cerró")
            }
        }
    }

    /// El Inicio completo, por tramos que se empalman, para capturas.
    @MainActor
    func testTramos() {
        launch()
        let window = app.windows.firstMatch, last = button("Tus rutinas")
        let from = window.coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: 0.82)), to = window.coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: 0.2))
        save("tramo-1")
        for turn in 2...6 {
            let before = last.exists ? last.frame.minY : nil
            from.press(forDuration: 0.05, thenDragTo: to, withVelocity: .slow, thenHoldForDuration: 0.4)
            Thread.sleep(forTimeInterval: 2)
            if let before, abs(last.frame.minY - before) < 2 { break }
            save("tramo-\(turn)")
        }
    }

    // MARK: Lo que no puede volver a pasar

    /// Cuánto cambia lo dibujado en ese lugar de la pantalla, de 0 (liso) a 255.
    @MainActor
    private func contrast(in rect: CGRect) throws -> Int {
        let shot = try upright()
        let window = app.windows.firstMatch.frame
        let scale = CGFloat(shot.width) / window.width
        let area = rect.intersection(window).applying(CGAffineTransform(scaleX: scale, y: scale)).integral
        let crop = try XCTUnwrap(shot.cropping(to: area))
        var pixels = [UInt8](repeating: 0, count: crop.width * crop.height)
        let context = try XCTUnwrap(CGContext(data: &pixels, width: crop.width, height: crop.height, bitsPerComponent: 8, bytesPerRow: crop.width,
                                              space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue))
        context.draw(crop, in: CGRect(x: 0, y: 0, width: crop.width, height: crop.height))
        return Int(pixels.max() ?? 0) - Int(pixels.min() ?? 0)
    }

    /// «Le pico abrir y se abren muchas más. Días de los que son. Y desaparece la pantalla principal de descanso.»
    @MainActor
    func testLaSemanaEnsenaSieteDiasYLaTarjetaSeQueda() throws {
        launch()
        let card = button("Movilidad 10 min")
        XCTAssertTrue(card.exists, "La tarjeta de descanso")
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'diciembre'")).firstMatch.tap()
        let today = weekDay("Hoy")
        XCTAssertTrue(today.waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 1)
        // El hilo sigue después del domingo. Solo cuentan los botones de la semana visible.
        let last = today.frame, mark = last.height / 3
        XCTAssertGreaterThan(try contrast(in: CGRect(x: last.minX, y: last.maxY - mark, width: last.width, height: mark)), 10, "Hoy sí se dibuja")
        let pattern = "^(Hoy|(Lunes|Martes|Miércoles|Jueves|Viernes|Sábado|Domingo) [0-9]+)[^:,]*: .*"
        let days = app.buttons.matching(NSPredicate(format: "label MATCHES %@", pattern))
        let window = app.windows.firstMatch.frame
        let visible = days.allElementsBoundByIndex.filter { window.intersects($0.frame) && $0.isHittable }
        let names = visible.sorted { $0.frame.midX < $1.frame.midX }.map { String($0.label.prefix { $0 != ":" }) }
        let expected = ["Lunes 21", "Martes 22", "Miércoles 23", "Jueves 24", "Viernes 25", "Sábado 26", "Hoy"]
        XCTAssertEqual(names.count, expected.count, "Días visibles: \(names)")
        for (label, day) in zip(names, expected) { XCTAssertTrue(label.hasPrefix(day), label) }
        XCTAssertTrue(card.exists, "La tarjeta de descanso se fue al abrir la semana")
    }

    /// Los números de día (1 a 31) que se leen en ese lugar de la pantalla.
    @MainActor
    private func daysRead(in rect: CGRect) throws -> Set<Int> {
        let shot = try upright()
        let scale = CGFloat(shot.width) / app.windows.firstMatch.frame.width
        let crop = try XCTUnwrap(shot.cropping(to: rect.applying(CGAffineTransform(scaleX: scale, y: scale)).integral))
        let request = VNRecognizeTextRequest()
        request.usesCPUOnly = true
        request.usesLanguageCorrection = false
        request.recognitionLanguages = ["en-US"]
        try VNImageRequestHandler(cgImage: crop).perform([request])
        let words = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }
        return Set(words.flatMap { $0.split { !$0.isNumber } }.filter { $0.count == 2 }.compactMap { Int($0) }.filter { (1...31).contains($0) })
    }

    /// Mientras la semana abre, tampoco pasan corriendo los días de semanas viejas. Doce veces más despacio, para mirarla a la mitad.
    @MainActor
    func testAlAbrirLaSemanaNoPasanSemanasViejas() throws {
        launch(["-cenitLento", "12"])
        let line = app.buttons.matching(NSPredicate(format: "label CONTAINS 'diciembre'")).firstMatch, row = line.frame
        let window = app.windows.firstMatch
        let point = window.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: row.midX, dy: row.midY))
        let place = CGRect(x: 0, y: row.maxY, width: window.frame.width, height: 90)
        // Tres veces: desde la segunda, el carrete ya trae el lugar de la anterior.
        for turn in 1...3 {
            var seen: [Set<Int>] = []
            try withoutWaiting {
                point.tap()
                for _ in 0..<10 { seen.append(try daysRead(in: place)) }
            }
            print("DIAS \(turn) \(seen.map { $0.sorted() })")
            XCTAssertTrue(seen.contains { $0.count >= 4 }, "No se alcanzó a leer la semana: \(seen)")
            // Una semana que pasa trae varios números; uno solo es un 21 a medio tapar por la tarjeta, que se lee 01.
            for days in seen {
                XCTAssertLessThan(days.subtracting(21...27).count, 2, "Vez \(turn): al abrir pasan días de otra semana: \(days.sorted())")
            }
            Thread.sleep(forTimeInterval: 6)
            if turn < 3 { point.tap(); Thread.sleep(forTimeInterval: 8) }
        }
    }

    /// Al elegir otro día y al regresar a hoy, el lugar de la tarjeta nunca se queda sin foto. Doce veces más despacio, desde el
    /// primer cuadro.
    @MainActor
    func testAlCambiarDeDiaLaTarjetaNuncaSeQuedaVacia() throws {
        for today in ["2026-12-27", "2026-12-23"] {
            launch(["-cenitLento", "12"], today: today)
            app.buttons.matching(NSPredicate(format: "label CONTAINS 'diciembre'")).firstMatch.tap()
            Thread.sleep(forTimeInterval: 8)
            let card = deck.frame
            XCTAssertGreaterThan(card.height, 250, "\(today): no se midió la tarjeta")
            // Lo alto de la tarjeta, arriba de sus palabras: ahí solo va la foto.
            let place = CGRect(x: card.minX + 20, y: card.minY + 14, width: card.width - 116, height: card.height * 0.28)
            for (turn, day) in ["Viernes 25", "Hoy", "Viernes 25", "Hoy"].enumerated() {
                let frame = weekDay(day).frame, window = app.windows.firstMatch
                let point = window.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: frame.midX, dy: frame.midY))
                var seen = [try contrast(in: place)]
                try withoutWaiting {
                    point.tap()
                    for _ in 0..<16 { seen.append(try contrast(in: place)) }
                }
                Thread.sleep(forTimeInterval: 5)
                seen.append(try contrast(in: place))
                print("FOTO \(today) \(turn) \(day) \(seen)")
                let full = min(seen[0], seen[seen.count - 1])
                XCTAssertGreaterThan(full, 40, "\(today), \(day): quieta no se ve la foto")
                XCTAssertGreaterThan(seen.min() ?? 0, full * 3 / 10, "\(today), al tocar \(day) la tarjeta se queda vacía: \(seen)")
            }
        }
    }

    /// Elegir otro día se ve igual la primera vez que las demás: a uno que ya pasó llega «Registrar» debajo de las tarjetas y al
    /// regresar se va. Su lugar se mira ya quieto y a medio camino, tres veces.
    @MainActor
    func testOtroDiaSeVeIgualLaPrimeraVez() throws {
        launch(["-cenitLento", "12"])
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'diciembre'")).firstMatch.tap()
        Thread.sleep(forTimeInterval: 10)
        let window = app.windows.firstMatch
        // Mide lo que está debajo de las tarjetas, y eso solo cambia de lugar cerrado. Abierto y acostado se miran en el video.
        try XCTSkipIf(window.frame.width > 500, "Solo se mide con el iPhone cerrado")
        func point(_ day: String) -> XCUICoordinate {
            let frame = weekDay(day).frame
            return window.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: frame.midX, dy: frame.midY))
        }
        let other = point("Viernes 25"), today = point("Hoy")
        let quiet = button("Libre").frame
        var ways: [(day: CGFloat, middle: [Int])] = []
        for turn in 1...3 {
            var seen: [Int] = []
            try withoutWaiting {
                other.tap()
                for _ in 0..<20 { seen.append(try contrast(in: quiet)) }
            }
            Thread.sleep(forTimeInterval: 10)
            XCTAssertTrue(button("Registrar el").exists, "Vez \(turn): un día que ya pasó se puede registrar")
            ways.append((button("Libre").frame.minY, seen))
            print("IDA \(turn) \(seen)")
            today.tap()
            Thread.sleep(forTimeInterval: 10)
            XCTAssertFalse(button("Registrar el").exists, "Vez \(turn): al regresar a hoy sigue «Registrar»")
            XCTAssertEqual(button("Libre").frame.minY, quiet.minY, accuracy: 1, "Vez \(turn): lo de abajo no regresó a su lugar")
        }
        for (turn, way) in ways.enumerated() {
            XCTAssertEqual(way.day, ways[0].day, accuracy: 1, "Vez \(turn + 1): lo de abajo queda en otro lugar")
            XCTAssertGreaterThan(way.middle.min() ?? 0, 30, "Vez \(turn + 1): el lugar de abajo se queda vacío a medio camino: \(way.middle)")
        }
    }

    /// Una costura horizontal cambia de golpe la luz en casi todo el ancho. Una loma solo cambia una parte.
    @MainActor
    private func checkRestPhoto(_ rect: CGRect) throws {
        let shot = try upright()
        let scale = CGFloat(shot.width) / app.windows.firstMatch.frame.width
        let crop = try XCTUnwrap(shot.cropping(to: rect.applying(CGAffineTransform(scaleX: scale, y: scale)).integral))
        let width = crop.width, height = crop.height
        var pixels = [UInt8](repeating: 0, count: width * height)
        try pixels.withUnsafeMutableBytes { buffer in
            let context = try XCTUnwrap(CGContext(data: buffer.baseAddress, width: width, height: height,
                bitsPerComponent: 8, bytesPerRow: width, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue))
            context.draw(crop, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
        let step = max(1, Int(scale.rounded()))
        for y in step..<height {
            var jumps = 0
            for x in 0..<width where abs(Int(pixels[y * width + x]) - Int(pixels[(y - step) * width + x])) > 24 {
                jumps += 1
            }
            XCTAssertLessThan(jumps * 5, width * 4, "Corte horizontal a \(y) píxeles del borde")
        }
        let request = VNRecognizeTextRequest()
        request.recognitionLanguages = ["es-ES"]
        request.usesLanguageCorrection = false
        try VNImageRequestHandler(cgImage: crop).perform([request])
        let words = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }
        XCTAssertTrue(words.contains { $0.contains("Descanso") }, "Título ilegible: \(words)")
    }

    /// Las tres fotos con la tela elevada y la semana cerrada y abierta.
    @MainActor
    func testLaFotoDelDescansoNoSaleCortada() throws {
        for today in ["2026-12-27", "2026-12-28", "2026-12-29"] {
            launch(today: today)
            let line = app.buttons.matching(NSPredicate(format: "label CONTAINS 'diciembre'")).firstMatch
            for open in [false, true] {
                if open {
                    line.tap()
                    Thread.sleep(forTimeInterval: 1.5)
                }
                save("foto-\(today)-\(open ? "abierta" : "cerrada")")
                let card = deck.frame
                XCTAssertGreaterThan(card.height, 250, "\(today): no se midió la tarjeta")
                let inside = CGRect(x: card.minX + 16, y: card.minY + 6, width: card.width - 102, height: card.height - 12)
                let photo = CGRect(x: inside.minX, y: inside.minY, width: inside.width, height: card.height * 0.28)
                XCTAssertGreaterThan(try contrast(in: photo), 40, "\(today): la foto no se ve")
                try checkRestPhoto(inside)
            }
        }
    }

    /// La hoja de Peso abre de una vez aunque Salud tarde, no dé permiso o no tenga nada.
    @MainActor
    func testPesoAbreCompletoAunqueSaludTarde() {
        // (nombre, banderas, lo que llega, el botón principal). Salud tarda más que la prueba en llegar a la ficha: la hoja abre
        // sin saber nada.
        let cases: [(String, [String], String, String?)] = [
                     ("tarda", ["-cenitSaludTarda", "8"], "Últimas lecturas", nil),
                     ("sin-datos", ["-cenitSinPeso", "YES"], "Anotar mi peso", "Conectar Apple Salud"),
                     ("tarda-sin-datos", ["-cenitSinPeso", "YES", "-cenitSaludTarda", "8"], "Anotar mi peso", "Conectar Apple Salud"),
                     ("sin-permiso", ["-cenitSinPeso", "YES", "-cenitSaludNegada", "YES"], "Anotar mi peso", "Traer de Salud"),
                     ("tarda-y-anotado", ["-cenitPesoAnotado", "78.6", "-cenitSaludTarda", "8"], "Últimas lecturas", nil)]
        for (name, flags, inside, main) in cases {
            launch(flags + ["-cenitScroll", "como-vas"])
            let found = tile(named: "peso")
            reach(found)
            found.tap()
            XCTAssertTrue(grown.waitForExistence(timeout: 5))
            XCTAssertTrue(grown.buttons["Anotar peso"].waitForExistence(timeout: 5))
            if name == "tarda" {
                XCTAssertTrue(grown.staticTexts["Cada punto es el promedio de una semana."].waitForExistence(timeout: 15))
            }
            grown.buttons["Tu cuerpo"].firstMatch.tap()
            Thread.sleep(forTimeInterval: 1.5)
            let title = app.staticTexts.matching(NSPredicate(format: "label == 'Cuerpo'")).allElementsBoundByIndex.last
            XCTAssertTrue(title?.waitForExistence(timeout: 5) ?? false, name)
            Thread.sleep(forTimeInterval: 1)
            let top = title?.frame.minY ?? 0
            save("peso-\(name)")
            let known = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", inside)).firstMatch
            // Las cuatro medidas se leen a la vez: con 8 segundos cada una, contesta a los 8 y no a los 32.
            XCTAssertTrue(known.waitForExistence(timeout: 20), "\(name): no llegó «\(inside)»")
            Thread.sleep(forTimeInterval: 1)
            save("peso-\(name)-llego")
            if let main {
                let place = app.buttons[main].firstMatch.frame
                XCTAssertTrue(place.height > 40 && place.maxY <= app.windows.firstMatch.frame.maxY - 10, "\(name): «\(main)» no se ve completo: \(place)")
            }
            XCTAssertEqual(title?.frame.minY ?? 0, top, accuracy: 1, "\(name): la hoja brincó de alto")
        }
    }

    /// El último día con sesión en el mapa de Racha.
    @MainActor
    private func trainedDay() -> XCUIElement? {
        let days = app.descendants(matching: .any).matching(NSPredicate(format: "label MATCHES %@ AND NOT label ENDSWITH 'descanso'", "^[^ ]+ [0-9]+ de [a-z]+, .+"))
        return days.allElementsBoundByIndex.last { $0.isHittable && $0.frame.width < 60 }
    }

    @MainActor
    func testDiaSinRepetir() {
        launch(["-cenitDia", "2026-12-27"])
        let note = app.staticTexts.matching(identifier: "Aún no entrenas hoy.")
        XCTAssertTrue(note.firstMatch.waitForExistence(timeout: 5))
        XCTAssertEqual(note.count, 1)
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Sesiones del día: 0'")).firstMatch.exists)
        XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'días entrenados esa semana' OR label BEGINSWITH 'Días entrenados esa semana'")).firstMatch.exists)
    }

    @MainActor
    func testSoloSeLeeLaHojaSuperior() {
        launch(["-cenitScroll", "como-vas", "-cenitPesoAnotado", "78.6"])
        let brand = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Curlift'")).firstMatch
        XCTAssertTrue(brand.exists)
        openTile("peso")
        XCTAssertFalse(brand.exists)
        followFoot("Tu cuerpo", from: "peso")
        XCTAssertTrue(grown.staticTexts["Cuerpo"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(brand.exists)
        XCTAssertFalse(app.buttons["Tu cuerpo"].firstMatch.exists)
        app.buttons["inicio.hoja.cerrar"].firstMatch.tap()
        XCTAssertTrue(brand.waitForExistence(timeout: 5))
    }

    @MainActor
    func testDetalleEnUnSoloEscenario() throws {
        for (tile, foot, title) in [("marcas", "Tu fuerza", "Tu fuerza"),("peso", "Tu cuerpo", "Cuerpo"), ("semana", "Tu racha", "Racha")] {
            launch(["-cenitScroll", "como-vas", "-cenitPesoAnotado", "78.6"])
            openFrom(tile, foot)
            let sheets = app.descendants(matching: .any).matching(identifier: "inicio.hoja")
            // La de abajo sigue en la lista del simulador aunque esté oculta: la que se lee es la única marcada como principal.
            let front = app.alerts.matching(identifier: "inicio.hoja")
            XCTAssertEqual(front.count, 1)
            XCTAssertTrue(grown.staticTexts[title].firstMatch.exists, title)
            if tile == "semana" {
                try XCTUnwrap(trainedDay()).tap()
                XCTAssertTrue(app.buttons["Registrar en este día"].firstMatch.waitForExistence(timeout: 5))
                let limit = Date().addingTimeInterval(4)
                while front.count != 1, Date() < limit { Thread.sleep(forTimeInterval: 0.2) }
                XCTAssertEqual(front.count, 1)
                XCTAssertTrue(front.firstMatch.buttons["Registrar en este día"].exists)
                pullDown("dia-vuelve")
                XCTAssertTrue(grown.staticTexts[title].firstMatch.waitForExistence(timeout: 5))
            }
            // Tocar arriba la cierra donde hay pantalla que tocar; en un iPhone alto ahí solo queda la hora.
            if tile == "peso", grown.frame.minY - app.windows.firstMatch.frame.minY > 100 {
                let window = app.windows.firstMatch
                let y = (grown.frame.minY - window.frame.minY) / 2
                window.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: window.frame.midX - window.frame.minX, dy: y)).tap()
            } else { pullDown("detalle-baja") }
            XCTAssertTrue(sheets.firstMatch.waitForNonExistence(timeout: 5), title)
        }
    }

    /// Racha, un día, regreso al mapa y sesión de ese día.
    @MainActor
    func testRachaUnDiaYRegresar() {
        launch(["-cenitScroll", "como-vas"])
        openFrom("semana", "Tu racha")
        let map = app.staticTexts.matching(NSPredicate(format: "label == 'Racha'")).firstMatch
        XCTAssertTrue(map.waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 1)
        let day = trainedDay()
        XCTAssertNotNil(day, "El mapa no trae días con sesión")
        day?.tap()
        let log = app.buttons["Registrar en este día"].firstMatch
        XCTAssertTrue(log.waitForExistence(timeout: 5), "La hoja del día")
        Thread.sleep(forTimeInterval: 1)
        save("racha-dia")
        dragDown("racha-dia-baja")
        XCTAssertFalse(log.exists, "La hoja del día no bajó")
        XCTAssertTrue(day?.isHittable ?? false, "Al bajar el día se regresa a Racha")
        day?.tap()
        XCTAssertTrue(log.waitForExistence(timeout: 5))
        let session = app.buttons.matching(NSPredicate(format: "label CONTAINS ' min · '")).firstMatch
        XCTAssertTrue(session.waitForExistence(timeout: 5))
        session.tap()
        XCTAssertTrue(app.buttons["Atrás"].waitForExistence(timeout: 5), "La sesión de ese día no abrió")
        Thread.sleep(forTimeInterval: 1)
        XCTAssertFalse(log.exists, "Las hojas se quedaron encima de la sesión")
        save("racha-sesion")
        app.buttons["Atrás"].firstMatch.tap()
        Thread.sleep(forTimeInterval: 1)
        XCTAssertTrue(tile(named: "semana").isHittable, "Se regresa a Inicio, a la ficha")
    }

    /// Una sesión de otro día se registra desde un día del mapa y desde el «+» del historial.
    @MainActor
    func testRegistrarUnaSesionDeOtroDia() {
        launch(["-cenitScroll", "como-vas"])
        openFrom("semana", "Tu racha")
        Thread.sleep(forTimeInterval: 1.5)
        trainedDay()?.tap()
        let log = app.buttons["Registrar en este día"].firstMatch
        XCTAssertTrue(log.waitForExistence(timeout: 5))
        log.tap()
        Thread.sleep(forTimeInterval: 1.5)
        save("registrar-desde-racha")
        button("Empuje B").tap()
        button("Revisar sesión").tap()
        let register = app.buttons["Registrar"].firstMatch
        XCTAssertTrue(register.waitForExistence(timeout: 5))
        register.tap()
        // Se cierran las tres hojas y queda la sesión de ese día, lista para corregirla.
        XCTAssertTrue(app.buttons["Atrás"].waitForExistence(timeout: 8), "La sesión registrada no abrió")
        Thread.sleep(forTimeInterval: 1.5)
        save("registrada")
        XCTAssertFalse(log.exists, "Las hojas se quedaron encima")
        for button in app.buttons.allElementsBoundByIndex where button.isHittable { print("TOCABLE registrada | \(button.label)") }
        for text in app.staticTexts.allElementsBoundByIndex.prefix(8) { print("TOCABLE texto | \(text.label)") }
        launch(["-cenitScroll", "como-vas"])
        openFrom("historial", "Registrar otro día")
        save("registrar-desde-historial")
    }

    @MainActor
    func testSeriesSinCambiarDeHoja() {
        launch(["-cenitScroll", "como-vas"])
        let source = tile(named: "series")
        reach(source)
        source.tap()
        XCTAssertTrue(grown.waitForExistence(timeout: 5))
        let weekly = grown.staticTexts["Series por semana"].firstMatch
        for _ in 0..<5 where !weekly.isHittable { grown.swipeUp(velocity: .slow) }
        XCTAssertTrue(weekly.isHittable)
        XCTAssertFalse(grown.buttons["Series de cada semana"].firstMatch.exists)
    }

    /// La ficha de Tu fuerza habla de 3 meses: su hoja abre siempre ahí, aunque la vez pasada la dejaras en 1 mes.
    @MainActor
    func testTuFuerzaVuelveAAbrirEnTresMeses() {
        launch(["-cenitScroll", "como-vas"])
        openFrom("marcas", "Tu fuerza")
        let month = app.buttons["1M"].firstMatch, three = app.buttons["3M"].firstMatch
        XCTAssertTrue(month.waitForExistence(timeout: 5))
        XCTAssertTrue(three.isSelected, "Abre en 3 meses")
        month.tap()
        XCTAssertTrue(month.isSelected)
        dragDown("fuerza-baja")
        XCTAssertFalse(month.exists)
        openFrom("marcas", "Tu fuerza")
        XCTAssertTrue(three.waitForExistence(timeout: 5))
        XCTAssertTrue(three.isSelected, "La hoja se quedó en 1 mes y la ficha dice 3")
    }

    /// XCUITest espera a que nada se mueva antes de cada toque; sin esa espera se puede tocar a media animación.
    @MainActor
    private func withoutWaiting(_ body: () throws -> Void) rethrows {
        let name = Selector(("waitForQuiescenceIncludingAnimationsIdle:isPreEvent:"))
        guard let type = NSClassFromString("XCUIApplicationProcess"), let method = class_getInstanceMethod(type, name) else {
            return XCTFail("Esta versión de XCTest ya no espera con ese nombre")
        }
        let skip: @convention(block) (AnyObject, Bool, Bool) -> Bool = { _, _, _ in true }
        let original = method_setImplementation(method, imp_implementationWithBlock(skip))
        defer { method_setImplementation(method, original) }
        try body()
    }

    @MainActor
    func testTodoSeCortaAMitadDeCamino() {
        // La semana: abrir y cerrar antes de que termine de abrir.
        launch()
        let line = app.buttons.matching(NSPredicate(format: "label CONTAINS 'diciembre'")).firstMatch
        let point = line.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        withoutWaiting {
            mark("semana-corta-1")
            point.tap()
            point.tap()
        }
        Thread.sleep(forTimeInterval: Self.pause)
        XCTAssertFalse(weekDay("Hoy").exists, "La semana quedó a medias")
        XCTAssertTrue(button("Movilidad 10 min").exists)
        // Una ficha: dos toques seguidos abren una sola hoja, y su hoja se baja sin esperar a que llegue.
        launch(["-cenitScroll", "como-vas"])
        let found = tile(named: "semana"), window = app.windows.firstMatch
        reach(found)
        let place = found.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        found.tap()
        Thread.sleep(forTimeInterval: Self.pause)
        let sheet = grown.frame, origin = window.coordinate(withNormalizedOffset: .zero)
        pullDown("ficha-antes-1")
        XCTAssertFalse(grown.exists, "La hoja no bajó")
        let hold = origin.withOffset(CGVector(dx: sheet.midX, dy: sheet.minY + 60)), end = origin.withOffset(CGVector(dx: sheet.midX, dy: sheet.maxY - 20))
        withoutWaiting {
            mark("ficha-corta-1")
            place.doubleTap()
            hold.press(forDuration: 0, thenDragTo: end, withVelocity: .fast, thenHoldForDuration: 0)
        }
        Thread.sleep(forTimeInterval: Self.pause)
        XCTAssertFalse(grown.exists, "La hoja no se dejó bajar al llegar")
        XCTAssertTrue(found.isHittable)
        // A menos del 30 % del camino y despacio, se queda.
        found.tap()
        Thread.sleep(forTimeInterval: Self.pause)
        let start = origin.withOffset(CGVector(dx: sheet.midX, dy: sheet.minY + 36))
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: 40)), withVelocity: .slow, thenHoldForDuration: 0.3)
        Thread.sleep(forTimeInterval: Self.pause)
        XCTAssertTrue(grown.exists, "Con un jalón corto la hoja se queda")
        XCTAssertEqual(grown.frame, sheet)
    }

    // MARK: Contraído y extendido

    /// El botón y el dedo cambian de modo, el Inicio lo recuerda y contraído cabe entero en el Duo cerrado.
    @MainActor
    func testContraidoYExtendido() {
        app.launchArguments = ["-cenitToday", "2026-12-27", "-cenitScreen", "hoy", "-cenitHoy", "descansa-hoy", "-AppleLanguages", "(es-MX)", "-AppleLocale", "es_MX"]
        app.launch()
        let mode = app.buttons["inicio.modo"].firstMatch, series = tile(named: "series")
        XCTAssertTrue(mode.waitForExistence(timeout: 30))
        Thread.sleep(forTimeInterval: 2)
        if series.exists { tap(mode, "contrae-0") }
        XCTAssertFalse(series.exists, "Contraído no enseña las series")
        save("contraido")
        let window = app.windows.firstMatch.frame
        if window.width > 440, window.width < 600 {
            let last = button("Libre").frame, bar = app.tabBars.firstMatch, dock = bar.exists ? bar.frame : .zero // con el Duo, las pestañas van a la derecha
            XCTAssertTrue(last.height >= 44 && (dock.isEmpty || last.maxY <= dock.minY), "Contraído no cabe: \(last) y el dock en \(dock)")
        }
        for turn in 1...2 {
            tap(mode, "extiende-\(turn)", wait: 1.5)
            XCTAssertTrue(series.exists, "Extendido enseña las series")
            if turn == 1 { save("extendido") }
            for _ in 0..<4 where !mode.isHittable { app.windows.firstMatch.swipeDown() }
            tap(mode, "contrae-\(turn)", wait: 1.5)
            XCTAssertFalse(series.exists)
        }
        // Con el dedo, desde la franja hacia abajo.
        let week = tile(named: "semana").coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        mark("extiende-dedo")
        week.press(forDuration: 0, thenDragTo: week.withOffset(CGVector(dx: 0, dy: 220)), withVelocity: .default, thenHoldForDuration: 0)
        Thread.sleep(forTimeInterval: 1.5)
        XCTAssertTrue(series.exists, "Jalar la franja la extiende")
        app.terminate()
        app.launch()
        XCTAssertTrue(series.waitForExistence(timeout: 30), "No recordó que quedó extendido")
    }

    @MainActor
    func testCambiarSobreFoto() {
        launch([], today: "2026-10-22", rich: true)
        let change = app.buttons["inicio.cambiar"].firstMatch
        XCTAssertTrue(change.waitForExistence(timeout: 5))
        XCTAssertEqual(change.label, "Cambiar")
        change.tap()
        XCTAssertTrue(app.staticTexts["Hoy mejor hago"].firstMatch.waitForExistence(timeout: 5))
    }

    /// Contraído, cambiar de día o de tarjeta cambia lo de arriba; lo de abajo no se mueve ni un punto.
    @MainActor
    func testCambioDeDia() {
        launch(extended: false)
        let strip = tile(named: "peso"), line = app.buttons.matching(NSPredicate(format: "label CONTAINS 'diciembre'")).firstMatch
        XCTAssertTrue(strip.waitForExistence(timeout: 10))
        var place = strip.frame
        for turn in 1...2 {
            _ = slide(-1, "tarjeta-llega-\(turn)")
            XCTAssertEqual(strip.frame, place, "Al pasar de tarjeta se movió lo de abajo")
            _ = slide(1, "tarjeta-regresa-\(turn)")
            XCTAssertEqual(strip.frame, place, "Al regresar de tarjeta se movió lo de abajo")
        }
        tap(line, "semana-abre-dias", wait: 1.5)
        place = strip.frame
        // Un día que ya pasó trae «Registrar el 24 dic»: su hueco es lo único que baja lo de abajo, y al regresar a hoy se cierra.
        let row = tile(named: "rutinas"), gap = place.minY - row.frame.minY
        for turn in 1...2 {
            for (name, day) in [("dia-rutina", "Jueves 24"), ("dia-descanso", "Viernes 25"), ("dia-hoy", "Hoy")] {
                tap(weekDay(day), "\(name)-\(turn)", wait: 1.5)
                if turn == 1 { save(name) }
                let moved = strip.frame.minY - place.minY
                if button("Registrar el").exists { XCTAssertLessThanOrEqual(moved, 65, "Su hueco es de un botón") } else { XCTAssertEqual(moved, 0, accuracy: 0.5, "Al cambiar a \(day) se movió lo de abajo") }
                XCTAssertEqual(strip.frame.minY - row.frame.minY, gap, accuracy: 0.5)
            }
        }
    }

    /// Recorrer una gráfica no abre su hoja ni baja la página.
    @MainActor
    func testRecorrerUnaGrafica() {
        launch(["-cenitScroll", "como-vas"])
        let found = tile(named: "peso")
        reach(found)
        let place = found.frame, from = found.coordinate(withNormalizedOffset: CGVector(dx: 0.75, dy: 0.65))
        mark("recorre-1")
        from.press(forDuration: 0.05, thenDragTo: found.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.65)), withVelocity: .slow, thenHoldForDuration: 0.6)
        Thread.sleep(forTimeInterval: 1)
        XCTAssertFalse(grown.exists, "Recorrer la gráfica abrió la hoja")
        XCTAssertEqual(found.frame, place)
        tap(found, "recorre-abre", wait: 1.5)
        XCTAssertTrue(grown.exists, "Después de recorrerla, tocarla la abre")
        let chart = grown.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.45))
        mark("recorre-2")
        chart.press(forDuration: 0.05, thenDragTo: grown.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.45)), withVelocity: .slow, thenHoldForDuration: 0.6)
        save("recorre-hoja")
        XCTAssertTrue(grown.exists)
    }
}

extension AperturasUITests {
    @MainActor func testHojasBajoCamara() throws {
        func check() {
            let close = closeFront
            XCTAssertTrue(close.waitForExistence(timeout: 4))
            XCTAssertTrue(close.isHittable)
            XCTAssertEqual(close.label, "Cerrar")
            XCTAssertFalse(app.buttons["inicio.hoja.pie"].firstMatch.exists)
            let edge = grabber.exists ? grabber.frame.minY : grown.frame.minY
            XCTAssertGreaterThanOrEqual(edge - app.windows.firstMatch.frame.minY, 140)
        }
        launch(today: "2026-12-29", closed: true, rich: true)
        let window = app.windows.firstMatch.frame
        let duo = window.size == CGSize(width: 466, height: 678)
        try XCTSkipUnless(window.width < 600 && window.height > window.width)
        button("Cambiar").tap()
        Thread.sleep(forTimeInterval: 1)
        if duo { check() }
        func scrollAndClose(_ title: String, lastID: String, footer: XCUIElement? = nil) {
            let kind: XCUIElement.ElementType = footer == nil ? .button : .staticText
            let list = app.scrollViews.containing(kind, identifier: lastID).firstMatch
            XCTAssertTrue(list.waitForExistence(timeout: 5), title)
            if footer == nil {
                // La tarjeta flota a 8 pt del borde en el Duo. El aire viaja con la última fila.
                XCTAssertGreaterThanOrEqual(list.frame.maxY, window.maxY - 10, title)
            }
            let close = app.buttons["inicio.hoja.cerrar"].firstMatch
            let heading = app.staticTexts[title].firstMatch
            let y = close.frame.midY
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.72))
            let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45))
            start.press(forDuration: 0.08, thenDragTo: end)
            XCTAssertTrue(heading.isHittable, title)
            XCTAssertTrue(close.isHittable, title)
            XCTAssertEqual(close.frame.midY, y, accuracy: 1)
            let last = list.descendants(matching: kind)[lastID].firstMatch
            XCTAssertTrue(last.isHittable, title)
            XCTAssertGreaterThanOrEqual(last.frame.minY, list.frame.minY - 1, title)
            XCTAssertLessThanOrEqual(last.frame.maxY, footer?.frame.minY ?? (list.frame.maxY - 23), title)
            close.tap()
            XCTAssertTrue(close.waitForNonExistence(timeout: 5))
        }
        scrollAndClose("Hoy mejor hago", lastID: "cambiar.programa")
        launch(closed: true)
        button("Movilidad 10 min").tap()
        let next = app.staticTexts["Rotación de espalda"].firstMatch
        XCTAssertTrue(next.waitForExistence(timeout: 5))
        XCTAssertTrue(next.isHittable)
        XCTAssertLessThanOrEqual(next.frame.maxY, button("Empezar").frame.minY)
        scrollAndClose("Movilidad", lastID: "Círculos de hombros", footer: button("Empezar"))
        guard duo else { return }
        for (tile, foot) in [("marcas", "Tu fuerza"), ("series", nil), ("peso", "Tu cuerpo"), ("semana", "Tu racha")] {
            launch(["-cenitScroll", "como-vas", "-cenitPesoAnotado", "78.6"], closed: true)
            if let foot { openFrom(tile, foot) } else { openTile(tile) }
            check()
            if tile == "semana" {
                try XCTUnwrap(trainedDay()).tap()
                Thread.sleep(forTimeInterval: 1)
                check()
            }
            closeFront.tap()
        }
    }
}
