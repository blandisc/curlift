import Foundation
import SwiftUI
import Testing
import CenitConnect
import CenitCore
import CenitDesign
@testable import Cenit

/// «Cómo usar Curlift»: cada tema se explica con una pieza que de verdad hace lo que dice.
@MainActor
@Suite("Cómo usar Curlift")
struct GuideTests {
    @Test("La guía usa la unidad elegida también al tocar el peso y al cargar la barra")
    func exampleLoads() {
        WeightDisplay.$scope.withValue(WeightDisplay.Box(.pounds)) {
            var session = GuideSession(), run = GuideRun()
            #expect(GuideText.mass(34) == "75 lb")
            #expect(session.weight == 75)
            _ = session.tap(GuideKey("kg:1"), &run)
            #expect(session.weight == 80)
            var history = GuideHistory()
            for expected in stride(from: 75, through: 105, by: 5) {
                _ = history.tap(GuideKey("kg:1"), &run)
                #expect(history.weight == Double(expected))
            }
            _ = history.tap(GuideKey("kg:-1"), &run)
            #expect(history.weight == 100)
            let perSide: Double = GuideSession.plates(for: 175).reduce(0, +)
            #expect(perSide * 2 == 130)
        }
        WeightDisplay.$scope.withValue(WeightDisplay.Box(.kilograms)) {
            #expect(GuideText.mass(34) == "34 kg")
            #expect(GuideSession().weight == 34)
        }
    }


    private nonisolated static let ids = Array(Set(GuideBook.whole.topics.map(\.id))).sorted()

    @Test("El libro se lee completo: nueve capítulos con temas y ningún id repetido a la vez")
    func bookLoads() {
        let book = GuideBook.whole
        #expect(book.groups.count == 9)
        for group in book.groups { #expect(!book.topics(in: group.id).isEmpty, "\(group.id) sin temas") }
        #expect(Set(book.topics.map(\.group)).isSubset(of: Set(book.groups.map(\.id))))
        for isOn in [true, false] {
            let shown = book.showing { _ in isOn }.topics.map(\.id)
            #expect(shown.count == Set(shown).count, "Un tema sale dos veces con las funciones en \(isOn)")
            #expect(shown.count >= 60)
        }
    }

    /// El servicio solo propone peso, reps o número de series de un ejercicio, y mover un día.
    @Test("Lo que se le pide al asistente en el ejemplo es algo que el servicio sabe proponer")
    func askIsPossible() throws {
        guard case .sets(_, let exercise, _, let before, let after) = GuideAsk.change else { Issue.record("El ejemplo ya no cambia series"); return }
        #expect(exercise == GuideAsk.exercise.rawValue, "El ejemplo cambia un ejercicio por otro")
        #expect(after.count == before.count + 1 && Set(after) == Set(before), "«Una serie más» no es una serie más")
        for (language, name, more) in [("es", "sentadilla", "una serie más"), ("en", "squat", "one more set")] {
            let bundle = try #require(Bundle.main.path(forResource: language, ofType: "lproj").flatMap(Bundle.init(path:)))
            let said = bundle.localizedString(forKey: GuideAsk.text.key, value: nil, table: nil).lowercased()
            #expect(said.contains(name) && said.contains(more), "En \(language) pide «\(said)»")
        }
        // La guía, Novedades, Conexiones y el recorrido: nada de cambiar, quitar o crear ejercicios y rutinas hablando con el asistente.
        let beyond = try Regex(#"(?i)(cambia|reemplaza|quita|agrega|crea|borra|swap|replace|remove|add|create|delete) [^".]*\b(por|for|rutina|rutinas|ejercicio|ejercicios|routines?|exercises?)\b"#)
        let features = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appending(path: "Cenit/Features")
        for folder in ["Guia", "Novedades", "Asistente", "Recorrido"] {
            let files = (try? FileManager.default.contentsOfDirectory(at: features.appending(path: folder), includingPropertiesForKeys: nil)) ?? []
            #expect(!files.isEmpty, "No está \(folder)")
            for file in files where file.pathExtension == "swift" {
                let code = try String(contentsOf: file, encoding: .utf8)
                for line in code.split(separator: "\n") where line.contains("let ask = ") || line.contains("Claude") || line.contains("asistente") {
                    let texts = line.split(separator: "//", omittingEmptySubsequences: false)[0]
                    #expect(texts.firstMatch(of: beyond) == nil, "\(file.lastPathComponent) ofrece algo que el asistente no hace: \(line)")
                }
            }
        }
        for topic in GuideBook.whole.topics where ["claude", "preguntale"].contains(topic.id) {
            for text in topic.steps + [topic.title] { #expect("\(text.es) | \(text.en)".firstMatch(of: beyond) == nil, "\(topic.id): \(text.es)") }
        }
    }

    /// En el Duo abierto la tarjeta es angosta y «Aplicar el cambio» salía «Aplicar el ca…».
    @Test("Los dos botones de una propuesta miden al menos lo que su texto, o van uno sobre otro")
    func pairFits() throws {
        for width in stride(from: CGFloat(180), through: 420, by: 7) {
            var widths: [String: CGFloat] = [:]
            func cell(_ text: String) -> some View {
                Text(verbatim: text).font(.headline).lineLimit(1).frame(maxWidth: .infinity).onGeometryChange(for: CGFloat.self) { $0.size.width } action: { widths[text] = $0 }
            }
            let texts = ["Descartar", "Aplicar el cambio"], font = UIFont.preferredFont(forTextStyle: .headline)
            let window = try host(GuidePair { cell(texts[0]); cell(texts[1]) }.frame(width: width))
            window.layoutIfNeeded()
            for text in texts { #expect(try #require(widths[text]) >= (text as NSString).size(withAttributes: [.font: font]).width, "A \(width) se corta «\(text)»") }
            window.isHidden = true
        }
    }

    private func host(_ view: some View) throws -> UIWindow {
        let window = UIWindow(windowScene: try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first))
        window.rootViewController = UIHostingController(rootView: view)
        window.isHidden = false
        return window
    }

    @Test("Todo está en español y en inglés, con pasos y lugar")
    func bilingual() {
        func check(_ text: ProgramText, _ where_: String) {
            #expect(!text.es.trimmingCharacters(in: .whitespaces).isEmpty, "\(where_) sin español")
            #expect(!text.en.trimmingCharacters(in: .whitespaces).isEmpty, "\(where_) sin inglés")
            for word in ["especialista", "specialist", "expert"] {
                #expect(!"\(text.es) \(text.en)".localizedCaseInsensitiveContains(word), "\(where_) promete revisión de expertos")
            }
        }
        for group in GuideBook.whole.groups { check(group.title, group.id); check(group.subtitle, group.id) }
        for topic in GuideBook.whole.topics {
            check(topic.title, topic.id)
            check(topic.place, topic.id)
            #expect(!topic.steps.isEmpty)
            for step in topic.steps { check(step, topic.id) }
            if let note = topic.note { check(note, topic.id) }
        }
        for release in NewsBook.whole.releases {
            check(release.month, "novedades \(release.number)")
            for item in release.items { check(item.title, item.id); check(item.gain, item.id) }
        }
    }

    @Test("Cada tema tiene su pieza", arguments: ids)
    func everyTopicMoves(id: String) throws {
        let script = try #require(GuideScript.of(id), "«\(id)» no enseña nada")
        for topic in GuideBook.whole.topics where topic.id == id {
            let steps = Set(script.beats.compactMap(\.step))
            #expect(steps.isSubset(of: Set(topic.steps.indices)), "«\(id)» enciende un paso que no existe")
            if topic.steps.count > 1 { #expect(steps.count == topic.steps.count, "«\(id)» no enseña todos sus pasos") }
        }
    }

    /// Una tecla mal escrita o un toque sin efecto dejaría al dedo tocando la nada.
    @Test("Cada toque del dedo existe y cambia algo", arguments: ids)
    func everyTouchWorks(id: String) throws {
        let script = try #require(GuideScript.of(id))
        var piece = script.piece
        for beat in script.beats {
            let before = String(reflecting: piece)
            switch beat.touch {
            case .none: continue
            case .tap(let key), .hold(let key):
                var probe = piece, run = GuideRun(isFast: true)
                let exists = probe.tap(GuideKey(key), &run)
                #expect(exists, "«\(id)»: no existe «\(key)»")
            case .drag(let key, let x, let y):
                let drags = Self.drags(piece, GuideKey(key), x, y)
                #expect(drags, "«\(id)»: no se arrastra «\(key)»")
            }
            piece = GuidePlayer.applied(beat.touch, to: piece, width: 330)
            #expect(String(reflecting: piece) != before, "«\(id)»: \(beat.touch) no cambia nada")
        }
    }

    private static func drags<Piece: GuidePiece>(_ piece: Piece, _ key: GuideKey, _ x: CGFloat, _ y: CGFloat) -> Bool {
        piece.dragged(key, by: CGSize(width: x, height: y), width: 330) != nil
    }

    @Test("Los ejercicios de los ejemplos tienen muñeco")
    func exercises() {
        for exercise in GuideExercise.allCases {
            #expect(ManiquiLibrary.pieces[exercise.rawValue] != nil, "\(exercise.rawValue) sin muñeco")
        }
    }

    @Test("La búsqueda entiende palabras de todos los días, sin acentos y en los dos idiomas", arguments: [
        ("maquina ocupada", "ocupada"), ("descansar", "descansar"), ("cuánto descanso", "cuantodescanso"), ("mover rutina otro dia", "nopuedo"),
        ("record", "records"), ("libras", "libras"), ("reloj", "reloj"), ("respaldo", "respaldo"), ("backup", "respaldo"), ("superset", "superserie"),
        ("rest", "descansar"), ("siri", "siri"), ("borrar mis datos", "borrar"),
    ])
    func search(asked: String, expected: String) {
        let found = GuideSearch.results(asked, in: .whole).map(\.id)
        #expect(found.prefix(4).contains(expected), "«\(asked)» dio \(found)")
    }

    @Test("Lo que no existe no inventa resultados y lo vacío tampoco")
    func searchNothing() {
        #expect(GuideSearch.results("xilófono").isEmpty)
        #expect(GuideSearch.results("   ").isEmpty)
        #expect(GuideBook.shared.mostAsked.count == 6)
    }

    @Test("Lo que decía la hoja de Ayuda sigue en la guía")
    func helpStays() throws {
        let book = GuideBook.shared
        let said = { (id: String) -> String in
            let topic = try #require(book.topic(id))
            return (topic.steps + [topic.note].compactMap { $0 }).map(\.es).joined(separator: " ")
        }
        #expect(try said("cuanto").contains("reps"))
        #expect(try said("cuantodescanso").contains("Descanso"))
        #expect(try said("salud").contains("Apps"))
        #expect(try said("exportar").contains("iPhone"))
    }

    @Test("El reproductor llega a un paso de un salto y se detiene cuando lo tocas")
    func player() throws {
        let player = GuidePlayer(try #require(GuideScript.of("anotar")))
        player.start()
        #expect(player.piece is GuideSession)
        player.touched("kg:1")
        #expect(!player.isAuto)
        #expect((player.piece as? GuideSession)?.weight == 36)
        player.reduceMotion = true
        player.jump(to: 1)
        #expect(player.step == 1)
        #expect((player.piece as? GuideSession)?.logged.count == 1)
        player.stop()
    }
}

/// Lo que se cuenta tiene que estar en la app, y lo que está en la app se tiene que contar.
@Suite("Interruptores de la guía")
struct GuideFeatureTests {
    private static let features = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "Cenit/Features")

    /// Un archivo con ese nombre en cualquier carpeta de la app.
    private static func exists(_ name: String) -> Bool {
        guard let files = FileManager.default.enumerator(at: features, includingPropertiesForKeys: nil) else { return false }
        return files.contains { ($0 as? URL)?.lastPathComponent == name }
    }

    @Test("Programas y notas: prendido solo si ya están en la app")
    func programs() throws { try expect(.libraryPrograms, when: "RoutineNotesCard.swift", reads: "true") }

    /// Claude y ChatGPT además necesitan la dirección del servicio: sin ella, Ajustes no trae su renglón y la guía no lo cuenta.
    @Test("Claude y ChatGPT: al llegar a la app se cuentan solo si su renglón existe")
    func assistants() throws { try expect(.assistants, when: "AssistantsSheets.swift", reads: "AssistantServices.address != nil") }

    private func expect(_ feature: GuideFeature, when file: String, reads value: String) throws {
        // En un teléfono no está el código: solo se revisa en la Mac.
        try #require(FileManager.default.fileExists(atPath: Self.features.path()), "No encuentro el código en \(Self.features.path())")
        let content = try String(contentsOf: Self.features.appending(path: "Guia/GuideContent.swift"), encoding: .utf8)
        let isThere = Self.exists(file), right = "case .\(feature.rawValue): \(isThere ? value : "false")"
        #expect(content.contains(right), "\(file) \(isThere ? "ya está" : "no está") en la app. En Guia/GuideContent.swift va «\(right)»")
    }
}

@MainActor
@Suite("Novedades")
struct NewsTests {
    private func item(_ id: String, _ weight: Int, needs: GuideFeature? = nil) -> NewsItem {
        NewsItem(id: id, weight: weight, topic: "empezar", title: .init(id, en: id), gain: .init(id, en: id), needs: needs)
    }

    private func release(_ number: Int, _ items: [NewsItem]) -> NewsRelease {
        NewsRelease(number: number, month: .init("Mes", en: "Month"), version: "1.\(number)", items: items)
    }

    private func seen() throws -> NewsSeen {
        let name = "novedades-\(UUID().uuidString)"
        return NewsSeen(defaults: try #require(UserDefaults(suiteName: name)))
    }

    @Test("Quien viene de una versión sin Novedades las ve, una sola vez")
    func updatesOnce() throws {
        let seen = try seen(), book = NewsBook.shared
        #expect(!NewsGate.items(NewsMoment(), seen: seen.number, in: book).isEmpty)
        seen.mark(book.latest)
        #expect(NewsGate.items(NewsMoment(), seen: seen.number, in: book).isEmpty)
    }

    @Test("Un número viejo no borra lo que ya viste")
    func neverGoesBack() throws {
        let seen = try seen()
        seen.mark(5)
        seen.mark(2)
        #expect(seen.number == 5)
    }

    @Test("Nunca sale recién instalada, entrenando, con otra hoja ni si llegaste por algo")
    func neverInTheWay() {
        let book = NewsBook.shared
        for moment in [NewsMoment(isWelcoming: true), NewsMoment(hasSession: true), NewsMoment(isCovered: true), NewsMoment(cameFromOutside: true)] {
            #expect(NewsGate.items(moment, seen: 0, in: book).isEmpty)
        }
    }

    @Test("Una versión de puros arreglos no avisa")
    func onlyFixes() {
        let book = NewsBook(releases: [release(2, []), release(1, [item("a", 1)])])
        #expect(NewsGate.items(NewsMoment(), seen: 1, in: book).isEmpty)
        #expect(book.latest == 2)
    }

    @Test("Si saltaste versiones, primero lo que más importa")
    func skippedVersions() {
        let book = NewsBook(releases: [release(3, [item("c", 2), item("d", 9)]), release(2, [item("b", 5)]), release(1, [item("a", 5)])])
        #expect(book.news(since: 0).map(\.id) == ["d", "b", "a", "c"])
        #expect(book.news(since: 2).map(\.id) == ["d", "c"])
    }

    @Test("Los números no se repiten, van de nuevo a viejo y solo la última puede ir sin versión")
    func numbers() {
        let releases = NewsBook.whole.releases
        #expect(releases.map(\.number) == Array((1...releases.count).reversed()))
        #expect(releases.dropFirst().allSatisfy { $0.version != nil })
        let ids = releases.flatMap(\.items).map(\.id)
        #expect(ids.count == Set(ids).count)
    }

    @Test("Cada novedad lleva a un tema que existe, con las funciones prendidas o apagadas")
    func topicsExist() {
        for isOn in [true, false] {
            let guide = GuideBook.whole.showing { _ in isOn }
            for item in NewsBook.whole.showing({ _ in isOn }).releases.flatMap(\.items) {
                #expect(guide.topic(item.topic) != nil, "«\(item.id)» lleva a «\(item.topic)», que no sale")
                #expect(GuideScript.of(item.topic) != nil)
            }
        }
    }

    @Test("Lo que dice de los programas es cierto: cuántos son y que traen estudios")
    func programsClaim() throws {
        let item = try #require(NewsBook.whole.releases.flatMap(\.items).first { $0.id == "programas-ciencia" })
        #expect(item.title.es.hasPrefix("\(ProgramCatalog.all.count) "))
        #expect(!ProgramLibrary.shared.studies.isEmpty)
    }

    @Test("Llegar por el widget o la isla queda anotado, y Tú abre directo en su pantalla")
    func routes() throws {
        let app = AppModel()
        #expect(!app.isCovered && !app.cameFromOutside && !app.tellsNews)
        app.open(try #require(URL(string: "cenit://sesion")))
        #expect(app.cameFromOutside)
        app.openTu(at: [.guideTopic("reloj")])
        #expect(app.showsTu && app.isCovered)
        #expect(app.tuRoutes == [.guideTopic("reloj")])
    }
}

/// Lo que se va sale antes de que entre lo nuevo: a media animación no hay dos textos en el mismo lugar.
@MainActor
@Suite("Los cambios de escena de la guía", .serialized)
struct GuideRelayTests {
    /// Un texto dibujado en la pantalla en este instante.
    private struct Drawn { var frame: CGRect; var order: Int }
    /// Todo lo que se dibujó, en orden: explica una falla.
    @MainActor private static var seen: [String] = []

    private static let size = CGSize(width: 402, height: 348)
    /// Menos visible que esto no se alcanza a leer.
    private static let readable: Float = 0.12

    private func host(_ view: some View) throws -> UIWindow {
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(origin: .zero, size: Self.size)
        window.windowLevel = .alert
        window.rootViewController = UIHostingController(rootView: view.frame(width: Self.size.width, height: Self.size.height)
            .background(Color.black).ignoresSafeArea().environment(\.colorScheme, .dark))
        window.isHidden = false
        window.layoutIfNeeded()
        return window
    }

    /// Los textos que se ven, y los fondos grandes que tapan lo que quedó atrás.
    private func drawn(in window: UIWindow) -> (texts: [Drawn], covers: [Drawn]) {
        var texts: [Drawn] = [], covers: [Drawn] = [], order = 0
        Self.seen = [""]
        let root = window.layer.presentation() ?? window.layer
        func visit(_ layer: CALayer, _ opacity: Float) {
            let seen = opacity * layer.opacity
            guard !layer.isHidden, seen > Self.readable else { return }
            order += 1
            let frame = layer.convert(layer.bounds, to: root), kind = String(describing: type(of: layer))
            Self.seen.append("\(kind) \(frame.integral) \(seen)")
            if kind.contains("Drawing") || kind.contains("Text") {
                // Los dígitos que ruedan van cada uno por su lado: no son dos textos.
                if frame.width > 40, frame.height > 8, frame.height < 90 { texts.append(Drawn(frame: frame, order: order)) }
            } else if frame.width > 300, frame.height > 60, seen > 0.98 {
                covers.append(Drawn(frame: frame, order: order))
            }
            for child in layer.sublayers ?? [] { visit(child, seen) }
        }
        visit(root, 1)
        return (texts, covers)
    }

    private func overlap(in window: UIWindow) -> String? {
        let (texts, covers) = drawn(in: window)
        let screen = CGRect(origin: .zero, size: Self.size)
        for (index, first) in texts.enumerated() {
            for second in texts[(index + 1)...] {
                let shared = first.frame.intersection(second.frame).intersection(screen)
                guard !shared.isNull, shared.width > 16, shared.height > 0.4 * min(first.frame.height, second.frame.height) else { continue }
                if covers.contains(where: { $0.order > first.order && $0.order < second.order && $0.frame.insetBy(dx: -1, dy: -1).contains(shared) }) { continue }
                let between = covers.filter { $0.order > first.order && $0.order < second.order }.map(\.frame)
                return "\(first.frame.integral) y \(second.frame.integral), con \(between) en medio; \(Self.seen[first.order...second.order].joined(separator: " | "))"
            }
        }
        return nil
    }

    /// Mira muchos instantes de lo que dura un cambio.
    private func watch(_ window: UIWindow, for milliseconds: Int = 650) async -> String? {
        let end = ContinuousClock.now + .milliseconds(milliseconds)
        while ContinuousClock.now < end {
            if let found = overlap(in: window) {
                // El cuadro de ese instante queda guardado con la falla.
                let picture = UIGraphicsImageRenderer(bounds: window.bounds).pngData { _ in window.drawHierarchy(in: window.bounds, afterScreenUpdates: false) }
                Attachment.record(picture, named: "encimado.png")
                return found
            }
            try? await Task.sleep(for: .milliseconds(12))
        }
        return nil
    }

    private struct Control: View {
        let relays: Bool
        let start: AsyncStream<Void>
        @State private var isOn = false

        var body: some View {
            ZStack {
                if isOn {
                    Text(verbatim: "Entrenar sin rutina").font(.title).transition(relays ? GuideRelay.swap : .opacity)
                } else {
                    Text(verbatim: "Empuje B, 55 minutos").font(.title).transition(relays ? GuideRelay.swap : .opacity)
                }
            }
            .task {
                for await _ in start {
                    withAnimation(.smooth(duration: 0.4)) { isOn = true }
                }
            }
        }
    }

    private func measure(relays: Bool) async throws -> String? {
        let (start, signal) = AsyncStream<Void>.makeStream()
        let window = try host(Control(relays: relays, start: start))
        defer { signal.finish(); window.isHidden = true }
        // El primer cuadro puede tardar más cuando se monta la segunda ventana.
        let deadline = ContinuousClock.now + .seconds(2)
        await HoyFrame.drawn()
        while drawn(in: window).texts.count != 1 && ContinuousClock.now < deadline {
            await HoyFrame.next()
        }
        let initial = drawn(in: window).texts.count
        try #require(initial == 1, "La medida ve el texto inicial")
        signal.yield(())
        return await watch(window)
    }

    @Test("La medida ve dos textos encimados cuando los hay, y con el relevo no los hay")
    func measureWorks() async throws {
        let crossed = try await measure(relays: false)
        #expect(crossed != nil, "Un fundido cruzado encima dos textos y la medida no lo vio")
        let relayed = try await measure(relays: true)
        #expect(relayed == nil)
    }

    @Test("En ningún momento hay dos textos en el mismo lugar", arguments: ["empezar", "anotar", "ocupada", "corregir", "nota", "pausar", "libre", "cuantodescanso",
          "sinlimite", "aviso", "nopuedo", "crear", "notarutina", "programas", "pausarprog", "corregirpasado", "olvide", "metas", "inicio", "compartir", "planai",
          "claude", "preguntale", "buscar", "superserie", "movilidad"])
    func neverTwoTexts(_ id: String) async throws {
        let script = try #require(GuideScript.of(id))
        let player = GuidePlayer(script, mode: .free)
        let window = try host(GuideStageView(player: player, height: Self.size.height))
        defer { player.stop(); window.isHidden = true }
        try await Task.sleep(for: .milliseconds(250))
        #expect(!drawn(in: window).texts.isEmpty, "No se vio ningún texto")
        if let found = overlap(in: window) { Issue.record("\(id): quieta ya tiene dos textos: \(found)") }
        for beat in script.beats {
            let key: String
            switch beat.touch {
            case .tap(let raw), .hold(let raw): key = raw
            case .none, .drag: continue
            }
            player.touched(key)
            if let found = await watch(window) { Issue.record("\(id), al tocar «\(key)»: dos textos: \(found)") }
        }
    }

    @Test("Lo que se va termina de salir antes de que entre lo nuevo, y todas las escenas usan el mismo relevo")
    func oneRelay() throws {
        #expect(GuideRelay.leaves > 0 && GuideRelay.settles > 0)
        let features = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appending(path: "Cenit/Features")
        for folder in ["Guia", "Novedades"] {
            let files = (try? FileManager.default.contentsOfDirectory(at: features.appending(path: folder), includingPropertiesForKeys: nil)) ?? []
            for file in files where file.pathExtension == "swift" {
                let code = try String(contentsOf: file, encoding: .utf8)
                #expect(!code.contains(".transition(.opacity)"), "\(file.lastPathComponent) funde dos cosas a la vez: usa GuideRelay")
            }
        }
    }
}

/// Cuenta los cuadros que de verdad se dibujan: con la Mac cargada, esperar un tiempo fijo no basta para saber que algo ya llegó.
@MainActor
private final class DrawnFrames {
    private(set) var count = 0
    private var link: CADisplayLink?

    init() {
        link = CADisplayLink(target: self, selector: #selector(tick))
        link?.add(to: .main, forMode: .common)
    }

    @objc private func tick() { count += 1 }
    func stop() { link?.invalidate() }
}

/// Con una hoja del dibujo abierta, al cerrar el Duo la pieza se quedaba con el ancho de abierto y ya no lo soltaba.
@MainActor
@Suite("Al doblar el Duo, el dibujo de cada tema toma el ancho de ese momento")
struct GuideFoldTests {
    private static let closed: CGFloat = 466, open: CGFloat = 951
    private static let stage: CGFloat = 300
    /// Cuántas ventanas a la vez, y cuántos cuadros sin cambiar cuentan como quieto.
    private static let atOnce = 10, still = 10

    private struct Reach: Equatable {
        var widest: CGFloat = 0, left: CGFloat = 0, right: CGFloat = 0
        func matches(_ other: Reach) -> Bool { abs(widest - other.widest) <= 1 && abs(left - other.left) <= 1 && abs(right - other.right) <= 1 }
    }

    private struct Case { let topic: String, first: CGFloat, second: CGFloat, isMoving: Bool }

    /// Los temas que dibujan una hoja: es lo que se quedaba con el ancho de antes. Aparte: `CENIT_TEMAS=todos` revisa todos, y
    /// `CENIT_TEMAS=programas,nota`, solo esos.
    private static func topics() -> [String] {
        let all = GuideBook.whole.topics.map(\.id), asked = ProcessInfo.processInfo.environment["CENIT_TEMAS"] ?? ""
        if asked == "todos" { return all }
        if !asked.isEmpty { return asked.split(separator: ",").map(String.init) }
        return all.filter { id in GuideScript.of(id).map { GuidePlayer.rehearsal($0, width: closed).contains { $0.showsSheet } } ?? false }
    }

    /// Lo más ancho que se ve y hasta dónde llega. Lo que un recorte deja completo afuera no cuenta: nadie lo ve.
    private func reach(_ window: UIWindow) -> Reach {
        var found: [CGRect] = []
        func visit(_ layer: CALayer, _ opacity: Float, _ clip: CGRect) {
            let seen = opacity * layer.opacity
            guard !layer.isHidden, seen > 0.05 else { return }
            let frame = layer.convert(layer.bounds, to: window.layer)
            if frame.width > 1, frame.height > 1, frame.intersects(clip), !(layer.sublayers ?? []).contains(where: { $0.bounds == layer.bounds }) {
                found.append(frame.integral)
            }
            var inside = layer.masksToBounds ? clip.intersection(frame) : clip
            if let mask = layer.mask {
                let shape = (mask as? CAShapeLayer)?.path?.boundingBoxOfPath ?? mask.bounds
                inside = inside.intersection(mask.convert(shape, to: window.layer))
            }
            for child in layer.sublayers ?? [] { visit(child, seen, inside) }
        }
        visit(window.layer, 1, .infinite)
        return Reach(widest: found.map(\.width).max() ?? 0, left: found.map(\.minX).min() ?? 0, right: found.map(\.maxX).max() ?? 0)
    }

    /// La medida cuando ya nada se mueve: igual durante varios cuadros dibujados.
    private func settled(_ window: UIWindow, _ frames: DrawnFrames) async throws -> Reach {
        var last = reach(window), since = frames.count
        let limit = ContinuousClock.now + .seconds(6)
        while frames.count - since < Self.still, ContinuousClock.now < limit {
            try await Task.sleep(for: .milliseconds(30))
            let now = reach(window)
            if now != last { (last, since) = (now, frames.count) }
        }
        return last
    }

    @Test("Cada tema con hoja, quieto y mientras se mueve", .timeLimit(.minutes(3)))
    func followsItsPlace() async throws {
        let topics = Self.topics(), frames = DrawnFrames()
        defer { frames.stop() }
        if (ProcessInfo.processInfo.environment["CENIT_TEMAS"] ?? "").isEmpty { #expect(topics.count >= 20, "Se quedaron temas sin revisar") }
        let cases = topics.flatMap { topic in
            [(Self.closed, Self.open), (Self.open, Self.closed)].flatMap { first, second in
                [false, true].map { Case(topic: topic, first: first, second: second, isMoving: $0) }
            }
        }
        // Varias ventanas a la vez, que no se tocan: casi todo el tiempo es esperar a que algo llegue.
        let lanes = (0..<Self.atOnce).map { lane in
            Task { for index in stride(from: lane, to: cases.count, by: Self.atOnce) { try await folds(cases[index], frames) } }
        }
        for lane in lanes { try await lane.value }
    }

    private func folds(_ one: Case, _ frames: DrawnFrames) async throws {
        let script = try #require(GuideScript.of(one.topic)), scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let player = GuidePlayer(script, mode: .free), window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: one.first, height: 700)
        window.windowLevel = .alert
        // Como en Novedades: dentro de algo que se desliza, y un poco salido de sus márgenes.
        window.rootViewController = UIHostingController(rootView: ScrollView {
            VStack(alignment: .leading) { GuideStageView(player: player, height: Self.stage).padding(.horizontal, -12) }.padding(.horizontal, 20)
        }.background(Color.black).ignoresSafeArea())
        window.isHidden = false
        window.layoutIfNeeded()
        defer { player.stop(); window.isHidden = true }
        func fold(to width: CGFloat) {
            window.frame.size.width = width
            window.layoutIfNeeded()
        }
        _ = try await settled(window, frames)
        var wasOpen = false
        for beat in [GuideBeat(0)] + script.beats {
            switch beat.touch {
            case .tap(let key), .hold(let key): player.touched(key)
            case .drag(let key, let x, let y): player.dragged(key, by: CGSize(width: x, height: y)); player.dropped(key)
            case .none: if beat != GuideBeat(0) { continue }
            }
            let isOpen = player.piece.showsSheet
            defer { wasOpen = isOpen }
            guard isOpen != wasOpen || beat == GuideBeat(0) else { continue }
            // Quieto: todo llegó. En movimiento: la hoja va a la mitad.
            var before: Reach?
            if one.isMoving {
                try await Task.sleep(for: .milliseconds(90))
            } else {
                before = try await settled(window, frames)
                player.stop()
            }
            fold(to: one.second)
            _ = try await settled(window, frames)
            fold(to: one.first)
            let after = try await settled(window, frames)
            let place = "\(one.topic), «\(beat.touch)», de \(Int(one.first)) a \(Int(one.second)) y de regreso\(one.isMoving ? ", en movimiento" : "")"
            if let before {
                #expect(after.matches(before), "\(place): medía \(before) y quedó en \(after)")
            } else if isOpen {
                #expect(after.widest <= one.first + 1, "\(place): lo más ancho mide \(after.widest)")
            }
        }
    }
}

@MainActor
@Suite("Palabras completas con la letra más grande")
struct GuideWordsTests {
    /// iPhone de 6.1 pulgadas y iPhone Duo cerrado, sin los márgenes ni la flecha de la derecha.
    private nonisolated static let widths: [CGFloat] = [402 - 40 - 40, 360 - 40 - 40]

    @Test("Ningún título, paso ni correo se parte a media palabra", arguments: widths)
    func neverSplits(_ width: CGFloat) {
        var texts: [(String, CenitTextStyle)] = [("¿Algo más? Escríbenos a \(SupportMail.address).", .meta)]
        for topic in GuideBook.whole.topics {
            for title in [topic.title.es, topic.title.en] { texts.append((title, .sectionTitle)) }
            for step in topic.steps { texts += [(step.es, .bodyText), (step.en, .bodyText)] }
        }
        for item in NewsBook.shared.releases.flatMap(\.items) { texts += [(item.title.es, .cardTitle), (item.title.en, .cardTitle)] }
        for (text, style) in texts {
            let size = GuideWords.size(for: text, style, width: width, upTo: .accessibility5)
            let words = text.split(whereSeparator: \.isWhitespace).map(String.init)
            #expect(GuideWords.widest(words, style, size) <= width, "«\(text)» se parte")
            #expect(size >= .xLarge, "«\(text)» queda demasiado chico")
        }
    }

    @Test("Con letra normal nada baja de tamaño")
    func keepsNormal() {
        #expect(GuideWords.size(for: "Calentamiento, al fallo y otros tipos", .sectionTitle, width: 322, upTo: .large) == .large)
        #expect(GuideWords.widest(["Calentamiento,"], .sectionTitle, .accessibility5) > 322, "Sin bajar, sí se partía")
    }
}

@Suite("Novedades no se adelanta a la persona")
struct NewsPaceTests {
    private let ids = ["a", "b", "c"]

    @Test("Pasa sola una tras otra y se queda en la última")
    func goesOn() {
        #expect(NewsPace.next(after: "a", in: ids, isTouched: false, reduceMotion: false, speaks: false) == 1)
        #expect(NewsPace.next(after: "c", in: ids, isTouched: false, reduceMotion: false, speaks: false) == nil)
    }

    @Test("Se detiene si tocas, si pediste menos movimiento o si VoiceOver lee")
    func stops() {
        #expect(NewsPace.next(after: "a", in: ids, isTouched: true, reduceMotion: false, speaks: false) == nil)
        #expect(NewsPace.next(after: "a", in: ids, isTouched: false, reduceMotion: true, speaks: false) == nil)
        #expect(NewsPace.next(after: "a", in: ids, isTouched: false, reduceMotion: false, speaks: true) == nil)
    }
}
