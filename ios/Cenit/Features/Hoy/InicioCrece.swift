import SwiftUI
import CenitCore
import CenitDesign

// Las hojas del Inicio. Cada una crece desde la ficha que tocaste y regresa a esa misma ficha, igual la primera vez que la
// segunda. Una sola curva para abrir y cerrar; se agarra a medio camino y se cierra con ✕, tocando afuera o arrastrando. Lo
// que lleva adentro cada hoja está en `InicioContenido`.

/// Lo que se puede abrir.
enum HoyRoute: Hashable {
    case notice, routines, programs, program(String), routine(String), mark(String), marks, weight, week, series, history, day(Date)
}

#if DEBUG
extension HoyRoute {
    /// Para las capturas: el nombre de cada hoja.
    @MainActor
    init?(demo name: String, facts: HoyFacts?) {
        let last = facts?.panorama.weeks.joined().last { $0.state == .done }?.date
        let all: [String: HoyRoute?] = [
            "aviso": .notice, "rutinas": .routines, "programas": .programs, "programa": .program("fuerza-3"), "rutina": facts?.routines.first.map { .routine($0.key) },
            "marca": facts?.panorama.marks.first.map { .mark($0.id) }, "marcas": .marks, "peso": .weight, "semana": .week, "series": .series, "historial": .history, "dia": last.map { .day($0) }]
        guard let route = all[name] ?? nil else { return nil }
        self = route
    }
}
#endif

// MARK: - Una hoja

@MainActor @Observable
final class HoyPane: Identifiable {
    nonisolated let id = UUID().uuidString
    let route: HoyRoute
    /// De dónde salió.
    @ObservationIgnored let board: HoyBoard?
    @ObservationIgnored let tile: String

    /// 0 es la ficha; 1, la hoja.
    var p: CGFloat = 0
    /// Lo que la separa el dedo de su camino.
    var pull: CGFloat = 0
    /// Lo que viaja; nil en reposo.
    var journey: HoyJourney?
    /// Desde dónde crece, en la pantalla.
    var start = CGRect.zero
    var startRadius = CenitRadius.sheet
    /// Lo que mide la hoja completa.
    var height: CGFloat = 0
    var isClosing = false
    /// Lo que se alcanza a ver de su lista, arriba del pie; sin pie, no importa.
    var room = CGFloat.infinity

    /// Las piezas de su encabezado y las de su lista, que se desplaza.
    let head = HoyBoard()
    let list = HoyBoard()
    /// La parte de la lista que se ve, en la hoja.
    @ObservationIgnored var window = CGRect.zero
    /// Cuánto se desvanece la lista arriba del pie: 0 cuando ya no queda nada por ver.
    @ObservationIgnored var fades: CGFloat = 0
    @ObservationIgnored let shown = Shown()
    @ObservationIgnored var grab: Grab?
    /// Cuál animación es la última: las de antes ya no avisan que terminaron.
    @ObservationIgnored var turn = 0

    #if DEBUG
    /// Solo para las pruebas (`-cenitRevisaViaje`): qué se leería mal en el camino.
    var faults: String?
    /// Lo de adentro que no viaja, donde queda.
    @ObservationIgnored var inside: [ObjectIdentifier: (rect: CGRect, waits: HoyWaits)] = [:]
    #endif

    struct Grab { var p: CGFloat, top: CGFloat, travel: CGFloat }
    /// En qué punto la soltó el dedo al cerrarla.
    fileprivate(set) var dropped: CGFloat?

    /// Lo último que se dibujó. Solo lo escribe la animación y solo lo lee el dedo.
    final class Shown: @unchecked Sendable {
        var p: CGFloat = 0
        var pull: CGFloat = 0
        #if DEBUG
        /// Cuadros a medio camino con sus piezas de viaje, y con la hoja creciendo sin ellas.
        var flown = 0
        var bare = 0
        func saw(_ next: CGFloat, isFlying: Bool) {
            guard next != p, next > 0.05, next < 0.95 else { return }
            if isFlying { flown += 1 } else { bare += 1 }
        }
        #endif
    }

    init(_ route: HoyRoute, from board: HoyBoard?, tile: String) {
        self.route = route
        self.board = board
        self.tile = tile
    }

    /// Lo que lleva adentro ya se ve entero y se puede tocar.
    var isResting: Bool { p == 1 && journey == nil && !isClosing }
}

// MARK: - El escenario

/// Las hojas abiertas del Inicio, de la primera a la que está encima. Vive en la raíz para pasar por arriba del dock.
@MainActor @Observable
final class HoyStage {
    private(set) var panes: [HoyPane] = []
    /// Lo que enseñan las hojas. Lo pone el Inicio.
    var facts: HoyFacts?
    var notice: HoyNoticeDetail?
    @ObservationIgnored var actions = HoyStageActions()
    @ObservationIgnored var reduceMotion = false
    @ObservationIgnored fileprivate(set) var screen = CGSize.zero
    @ObservationIgnored fileprivate(set) var tallest: CGFloat = 0

    var top: HoyPane? { panes.last { !$0.isClosing } }
    var isOpen: Bool { top != nil }

    /// En el Duo abierto la hoja no se estira a todo lo ancho.
    static let widest = CenitWidth.form
    static let margin = CenitSpacing.item

    /// El lugar de una hoja completa. Al dibujarla se le da la pantalla de ese momento: con la guardada, al cerrar el Duo se quedaba donde
    /// iba abierto.
    func end(_ pane: HoyPane) -> CGRect { Self.end(pane, in: screen) }
    static func end(_ pane: HoyPane, in screen: CGSize) -> CGRect {
        let width = min(widest, screen.width - 2 * margin)
        return CGRect(x: (screen.width - width) / 2, y: screen.height - margin - pane.height, width: width, height: pane.height)
    }

    // MARK: Abrir

    /// Crece desde esa ficha. Dos toques seguidos no abren dos hojas; tocar la que se va la trae de regreso.
    func open(_ route: HoyRoute, from board: HoyBoard?, tile: String) {
        if let back = panes.last(where: { $0.isClosing && $0.board === board && $0.tile == tile && $0.route == route }) { return settle(back, open: true) }
        guard !panes.contains(where: { !$0.isClosing && $0.board === board }) else { return }
        panes.append(HoyPane(route, from: board, tile: tile))
    }

    /// Ya se sabe cuánto mide: arma sus piezas sobre la ficha, donde no se nota, y sale cuando ese cuadro ya se dibujó. La primera vez
    /// armarlas tarda; si saliera antes, la hoja crecería sin ellas.
    func leave(_ pane: HoyPane) async {
        guard pane.p == 0, pane.journey == nil, !pane.isClosing else { return }
        depart(pane)
        guard pane.journey != nil else { return settle(pane, open: true) }
        pane.turn += 1
        let turn = pane.turn
        await HoyFrame.drawn()
        // Mientras tanto pudo cerrarse o agarrarse.
        guard pane.turn == turn else { return }
        settle(pane, open: true)
    }

    /// Arma el viaje con la ficha y la hoja como están ahora.
    private func depart(_ pane: HoyPane) {
        let end = end(pane)
        arrive(pane)
        guard !reduceMotion, let board = pane.board, let tile = board.tiles[pane.tile] else {
            // Su ficha ya no está: baja y se va.
            pane.start = end.offsetBy(dx: 0, dy: end.height + Self.margin * 2) // diseño: libre — justo afuera de la pantalla
            pane.startRadius = CenitRadius.sheet
            return
        }
        let from = tile.rect.offsetBy(dx: board.onScreen.x, dy: board.onScreen.y)
        let start = board.pieces(of: pane.tile, in: tile.rect)
        // Lo que no cabe en la hoja no viaja: aparece con ella.
        var ends: [String: (name: HoyBoard.Name, piece: HoyBoard.Piece)] = [:]
        for (name, piece) in pane.list.pieces {
            let placed = piece.moved(by: pane.list.inSheet)
            if pane.window.isEmpty || (placed.rect.midY > pane.window.minY && placed.rect.midY < pane.window.maxY) { ends[name.key] = (name, placed) }
        }
        for (name, piece) in pane.head.pieces { ends[name.key] = (name, piece.moved(by: pane.head.inSheet)) }
        var journey = HoyJourney(from: from, to: end, radius: tile.radius, list: end.minY + pane.window.minY, ceiling: board.ceiling(over: pane.tile).map { $0 + board.onScreen.y },
                                 aside: board.aside(of: pane.tile).map { $0 + board.onScreen.x }, start: start.mapValues { $0.piece.moved(by: board.onScreen) },
                                 end: ends.mapValues { $0.piece.moved(by: end.origin) })
        for index in journey.trips.indices {
            let trip = journey.trips[index]
            guard ends[trip.id].map({ pane.list.pieces[$0.name] != nil }) == true else { continue }
            journey.trips[index].lands = HoyListFade.shown(trip.to.rect.midY - end.minY, bottom: pane.window.maxY, share: pane.fades)
        }
        pane.start = from
        pane.startRadius = tile.radius
        pane.journey = journey
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-cenitRevisaViaje") {
            // De otra hoja, lo que hay en ella; de la página, lo que hay en la página.
            let parent = panes.first { $0.list === board || $0.head === board }
            let moving = Set(journey.trips.compactMap { start[$0.id]?.name })
            var quiet = HoyQuiet(outside: parent == nil ? HoyBoard.still : [:], inside: pane.inside.values.filter { $0.waits != .list || pane.window.isEmpty || pane.window.contains(CGPoint(x: pane.window.midX, y: $0.rect.midY)) })
            let staying = Set(journey.trips.map(\.id))
            quiet.tileDays = start.filter { $0.key.hasPrefix("d:") && !staying.contains($0.key) }.mapValues { $0.piece.rect.offsetBy(dx: board.onScreen.x, dy: board.onScreen.y) }
            quiet.sheetDays = ends.filter { $0.key.hasPrefix("d:") && !staying.contains($0.key) }.mapValues(\.piece.rect)
            for one in parent.map({ [$0.head, $0.list] }) ?? HoyBoard.pages.allObjects { quiet.outside.merge(one.quiet(around: from, moving: moving)) { a, _ in a } }
            // Se revisa ya abierta: aquí alentaría lo que se está midiendo.
            Task { [journey, quiet] in
                while pane.journey != nil { try? await Task.sleep(for: .milliseconds(50)) }
                let travel = pane.shown.bare > 2 || pane.shown.flown < 3 ? ["no viajó: \(pane.shown.flown) cuadros con sus piezas y \(pane.shown.bare) sin ellas"] : []
                pane.faults = "limpio" + (travel + journey.faults(to: end) + journey.crossings(to: end, quiet: quiet)).map { "; " + $0 }.joined()
            }
        }
        #endif
        let keys = Set(journey.trips.map(\.id))
        board.out[pane.tile] = pane
        board.hidden = Set(keys.compactMap { start[$0]?.name })
        let arriving = Set(keys.compactMap { ends[$0]?.name })
        pane.head.hidden = arriving
        pane.list.hidden = arriving
    }

    /// Llegó: se quitan las piezas de viaje y queda la hoja de verdad.
    private func arrive(_ pane: HoyPane) {
        guard pane.journey != nil else { return }
        pane.journey = nil
        pane.board?.hidden = []
        pane.head.hidden = []
        pane.list.hidden = []
    }

    // MARK: Cerrar

    func close(_ pane: HoyPane? = nil, velocity: CGFloat = 0) {
        guard let pane = pane ?? top, !pane.isClosing else { return }
        if pane.journey == nil { depart(pane) }
        settle(pane, open: false, velocity: velocity)
    }

    /// Todas a la vez; `then` pasa cuando ya no hay ninguna.
    func closeAll(then: @escaping () -> Void = {}) {
        guard !panes.isEmpty else { return then() }
        after = then
        for pane in panes.reversed() { close(pane) }
    }

    @ObservationIgnored private var after: (() -> Void)?

    /// La única curva, de ida y de regreso. Si se agarró, sigue con la velocidad del dedo.
    static func curve(velocity: CGFloat = 0) -> Animation {
        velocity == 0 ? CenitMotion.settle : .interpolatingSpring(duration: 0.4, bounce: 0, initialVelocity: velocity) // diseño: libre — el mismo `settle`, con la velocidad del dedo
    }

    private func settle(_ pane: HoyPane, open: Bool, velocity: CGFloat = 0) {
        let end: CGFloat = open ? 1 : 0, left = end - pane.shown.p
        pane.isClosing = !open
        pane.turn += 1
        let turn = pane.turn, speed = abs(left) > 0.01 ? min(20, max(-20, velocity / left)) : 0
        withAnimation(CenitMotion.animation(Self.curve(velocity: speed), reduceMotion: reduceMotion), completionCriteria: .logicallyComplete) {
            pane.p = end
            pane.pull = 0
        } completion: { [weak self] in self?.land(pane, open: open, turn: turn) }
    }

    /// Llegó. En la primera hoja después de abrir la app, el aviso sonaba en cuanto salía: se espera a que de verdad haya llegado, y
    /// solo si después de 240 cuadros no llega se da por terminado.
    private func land(_ pane: HoyPane, open: Bool, turn: Int, frames: Int = 0) {
        guard pane.turn == turn else { return }
        if !reduceMotion, abs(pane.shown.p - (open ? 1 : 0)) > 0.02, frames < 240 {
            Task { [weak self] in
                await HoyFrame.next()
                self?.land(pane, open: open, turn: turn, frames: frames + 1)
            }
            return
        }
        arrive(pane)
        guard !open else { return }
        pane.board?.out[pane.tile] = nil
        panes.removeAll { $0 === pane }
        if panes.isEmpty { after?(); after = nil }
    }

    // MARK: El dedo

    /// El dedo la lleva: su orilla de arriba va pegada a él y la hoja se encoge hacia su ficha.
    func hold(_ pane: HoyPane, _ translation: CGFloat) {
        if pane.grab == nil {
            // Si se agarra de regreso, lo que se veía corrida es lo que sigue.
            pane.shown.pull = HoyPaneMotion.pull(pane.shown.pull, p: pane.shown.p, dropped: pane.dropped)
            pane.dropped = nil
            if pane.journey == nil { depart(pane) }
            let end = end(pane), p = pane.shown.p
            pane.turn += 1
            pane.isClosing = false
            pane.grab = .init(p: p, top: HoyEase.mix(pane.start.minY, end.minY, p) + pane.shown.pull - translation,
                              travel: max(pane.start.minY - end.minY, end.height * 0.6, 220))
        }
        guard let grab = pane.grab else { return }
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            if reduceMotion { return pane.pull = max(0, translation) }
            let place = Self.held(p: grab.p, translation: translation, travel: grab.travel)
            pane.p = place
            pane.pull = place >= 1 ? 0 : grab.top + translation - HoyEase.mix(pane.start.minY, end(pane).minY, place)
        }
        pane.shown.p = pane.p
        pane.shown.pull = pane.pull
    }

    /// Hasta dónde llega con el dedo ahí. Hacia arriba casi no cede, y nunca se vuelve su ficha en la mano.
    nonisolated static func held(p: CGFloat, translation: CGFloat, travel: CGFloat) -> CGFloat {
        let place = p - translation / travel
        return max(0.12, place > 1 ? 1 + (place - 1) * 0.12 : place)
    }

    func release(_ pane: HoyPane, velocity: CGFloat) {
        guard let grab = pane.grab else { return }
        pane.grab = nil
        let speed = -velocity / grab.travel
        if reduceMotion { return pane.pull > 120 || velocity > HoyPaneMotion.closeSpeed ? settle(pane, open: false) : settle(pane, open: true) }
        let closes = HoyPaneMotion.closes(p: pane.p, speed: velocity)
        pane.dropped = closes ? pane.p : nil
        settle(pane, open: !closes, velocity: speed)
    }

    /// Se agarró mientras se iba o llegaba.
    func reopen(_ pane: HoyPane) { if pane.isClosing { settle(pane, open: true) } }
}

extension EnvironmentValues {
    @Entry var hoyStage: HoyStage? = nil
    /// La hoja en la que se está dibujando.
    @Entry var hoyPane: HoyPane? = nil
}

// MARK: - Dibujarlas

/// Todas las hojas del Inicio, encima de la app.
struct HoyStageLayer: View {
    let stage: HoyStage
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Lo que siempre se ve de la pantalla arriba de una hoja.
    static let sky: CGFloat = 52
    /// En el Duo cerrado la hora y la señal van a la derecha, encima de todo: una hoja más alta les ponía la ✕ debajo, y tocarla abría
    /// el Centro de control.
    static let camera: CGFloat = 158

    var body: some View {
        GeometryReader { proxy in
            let safe = proxy.safeAreaInsets
            let screen = CGSize(width: proxy.size.width + safe.leading + safe.trailing, height: proxy.size.height + safe.top + safe.bottom)
            let tallest = screen.height - HoyStage.margin - max(Self.sky, safe.top, safe.trailing > 0 && screen.width < screen.height ? Self.camera : 0)
            ZStack(alignment: .topLeading) {
                ForEach(stage.panes) { pane in HoyPaneView(stage: stage, pane: pane, screen: screen, tallest: tallest) }
            }
            .frame(width: screen.width, height: screen.height, alignment: .topLeading)
            .ignoresSafeArea()
            .onChange(of: screen, initial: true) { stage.screen = screen }
            .onChange(of: tallest, initial: true) { stage.tallest = tallest }
        }
        .onChange(of: reduceMotion, initial: true) { stage.reduceMotion = reduceMotion }
        .environment(\.hoyStage, stage)
        .allowsHitTesting(!stage.panes.isEmpty)
    }
}

private struct HoyPaneView: View {
    let stage: HoyStage
    let pane: HoyPane
    let screen: CGSize
    let tallest: CGFloat

    var body: some View {
        let isTop = stage.top === pane, end = HoyStage.end(pane, in: screen)
        ZStack(alignment: .topLeading) {
            CenitColor.scrim
                .modifier(HoySpan(p: pane.p, from: 0, to: 1))
                .contentShape(Rectangle())
                // Mientras va abriendo, el segundo de dos toques seguidos no la cierra.
                .onTapGesture { if pane.journey == nil { stage.close(pane) } }
                .allowsHitTesting(!pane.isClosing)
                .accessibilityHidden(true)
            HoyPaneBox(p: pane.p, pull: pane.pull, dropped: pane.dropped, start: pane.start, end: end, radius: pane.startRadius, isStill: stage.reduceMotion, journey: pane.journey, shown: pane.shown,
                       content: HoyContent(stage: stage, pane: pane, tallest: tallest)
                           .allowsHitTesting(isTop && pane.journey == nil))
                .gesture(HoySheetPan(onChange: { stage.hold(pane, $0) }, onEnd: { stage.release(pane, velocity: $0) }))
                .simultaneousGesture(TapGesture().onEnded { stage.reopen(pane) })
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("inicio.hoja")
                #if DEBUG
                .accessibilityValue(Text(verbatim: pane.faults ?? ""))
                #endif
                .accessibilityAddTraits(.isModal)
                .accessibilityAction(.escape) { stage.close(pane) }
                .accessibilityHidden(!isTop)
            if let journey = pane.journey {
                HoyFliers(p: pane.p, pull: pane.pull, dropped: pane.dropped, trips: journey.trips)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .environment(\.hoyPane, pane)
        .task {
            // Dos cuadros para medirse: después sale, igual la primera vez que la segunda.
            var tall: CGFloat = 0, steady = 0
            while steady < 2, !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(8))
                steady = pane.height > 0 && pane.height == tall ? steady + 1 : 0
                tall = pane.height
            }
            await stage.leave(pane)
        }
    }
}

/// Los cuadros de la pantalla.
@MainActor
enum HoyFrame {
    private final class Tick: NSObject {
        var link: CADisplayLink?
        let done: () -> Void
        init(_ done: @escaping () -> Void) { self.done = done }
        @objc func fire() {
            link?.invalidate()
            done()
        }
    }

    /// El siguiente cuadro.
    static func next() async {
        await withCheckedContinuation { (wait: CheckedContinuation<Void, Never>) in
            let tick = Tick { wait.resume() }
            tick.link = CADisplayLink(target: tick, selector: #selector(Tick.fire))
            tick.link?.add(to: .main, forMode: .common)
        }
    }

    /// Lo que se acaba de poner ya se dibujó: el segundo cuadro no llega hasta que termina el primero, tarde lo que tarde.
    static func drawn() async {
        await next()
        await next()
    }

    #if DEBUG
    /// `-cenitTraba 300`: cada hoja tarda eso en armar sus piezas, como la primera vez en un teléfono ocupado. Solo para las pruebas.
    private static let hold = UserDefaults.standard.double(forKey: "cenitTraba")
    private static var last: [HoyJourney.Trip] = []
    static func stall(_ trips: [HoyJourney.Trip]) {
        guard hold > 0, trips != last else { return }
        last = trips
        Thread.sleep(forTimeInterval: hold / 1000)
    }
    #endif
}

/// Las piezas que van de la ficha a la hoja. El avance llega como valor: leído dentro del `ForEach` se quedaban quietas en su ficha.
private struct HoyFliers: View {
    let p: CGFloat
    let pull: CGFloat
    let dropped: CGFloat?
    let trips: [HoyJourney.Trip]

    var body: some View {
        #if DEBUG
        let _ = HoyFrame.stall(trips)
        #endif
        ForEach(trips) { [p, pull, dropped] trip in HoyFlier(p: p, pull: pull, dropped: dropped, trip: trip) }
    }
}

/// Aparece en su tramo del camino.
struct HoySpan: ViewModifier, Animatable {
    var p: CGFloat
    let from: CGFloat
    let to: CGFloat
    nonisolated var animatableData: CGFloat { get { p } set { p = newValue } }
    func body(content: Content) -> some View { content.opacity(Double(HoyEase.span(p, from, to))) }
}

/// Lo de adentro que alguna pieza cruza de camino espera a que termine de pasar. Lo demás entra con la hoja.
private struct HoyClears: ViewModifier {
    @Environment(\.hoyPane) private var pane
    @Environment(\.hoyBoard) private var board
    @State private var place = Place()
    /// No se observa: al desplazar la lista cambia en cada cuadro y solo importa al salir y al regresar.
    private final class Place { var rect = CGRect.zero }

    func body(content: Content) -> some View {
        if let pane {
            let waits: HoyWaits = board === pane.list ? .list : .title, from = pane.journey.flatMap { $0.clears(place.rect, waits: waits) }
            content
                .onGeometryChange(for: CGRect.self) { [id = pane.id] in $0.frame(in: .named(id)) } action: {
                    place.rect = $0
                    #if DEBUG
                    pane.inside[ObjectIdentifier(place)] = ($0, waits)
                    #endif
                }
                .modifier(HoySpan(p: pane.p, from: from ?? -1, to: from.map { $0 + HoyPaneMotion.clearing } ?? 0))
        } else { content }
    }
}

/// La lista que sigue hacia abajo se desvanece arriba del pie: no parte un renglón.
struct HoyListFade: ViewModifier {
    let share: CGFloat
    static let height: CGFloat = 36

    /// Cuánto se ve algo a esa altura.
    static func shown(_ y: CGFloat, bottom: CGFloat, share: CGFloat) -> CGFloat { 1 - share * (1 - HoyEase.span(bottom - y, 0, height)) }

    func body(content: Content) -> some View {
        content.mask {
            VStack(spacing: 0) {
                Rectangle()
                LinearGradient(colors: [.black, .black.opacity(Double(1 - share))], startPoint: .top, endPoint: .bottom).frame(height: Self.height)
            }
        }
    }
}

private struct HoyWithPane: ViewModifier {
    let range: (CGFloat, CGFloat)
    @Environment(\.hoyPane) private var pane
    func body(content: Content) -> some View { content.modifier(HoySpan(p: pane?.p ?? 1, from: range.0, to: range.1)) }
}

extension View {
    /// Nada se lee mientras otra cosa le pasa por encima: si algo lo cruza, espera a que pase.
    func hoyClears() -> some View { modifier(HoyClears()) }
    /// Lo de una gráfica llega al final, cuando su línea ya está en su lugar.
    func hoyLate() -> some View { modifier(HoyWithPane(range: HoyPaneMotion.late)) }
}

/// Baja la lista y el pie lo que falte para no quedar debajo de lo que viaja. Solo al dibujarse: medir la hoja no cambia.
private struct HoyWaitsBelow: GeometryEffect {
    var p: CGFloat
    let journey: HoyJourney?
    let end: CGRect
    var onlyTitle = false
    var animatableData: CGFloat { get { p } set { p = newValue } }
    func effectValue(size: CGSize) -> ProjectionTransform { ProjectionTransform(CGAffineTransform(translationX: 0, y: journey?.push(p, end: end, onlyTitle: onlyTitle) ?? 0)) }
}

/// La manija espera a que el título que viene de la página ya haya bajado.
private struct HoyGrabWaits: ViewModifier, Animatable {
    var p: CGFloat
    let journey: HoyJourney?
    let end: CGRect
    let room: CGFloat
    nonisolated var animatableData: CGFloat { get { p } set { p = newValue } }
    func body(content: Content) -> some View { content.opacity(Double(journey?.grab(p, end: end, room: room) ?? 1)) }
}

/// El pie aparece cuando ya cabe completo en la hoja que crece: la orilla no corta su botón a la mitad.
private struct HoyFootFits: ViewModifier, Animatable {
    var p: CGFloat
    let journey: HoyJourney?
    let end: CGRect
    let air: CGFloat
    nonisolated var animatableData: CGFloat { get { p } set { p = newValue } }
    func body(content: Content) -> some View { content.opacity(Double(journey?.foot(p, end: end, air: air) ?? 1)) }
}

/// La caja que crece. Lo de adentro no se vuelve a acomodar: mide siempre lo de la hoja completa y se ve más chico.
private struct HoyPaneBox<Content: View>: View, Animatable {
    var p: CGFloat
    var pull: CGFloat
    let dropped: CGFloat?
    let start: CGRect
    let end: CGRect
    let radius: CGFloat
    /// Reducir movimiento: solo aparece.
    let isStill: Bool
    let journey: HoyJourney?
    let shown: HoyPane.Shown
    let content: Content

    nonisolated var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(p, pull) }
        set {
            p = newValue.first
            pull = newValue.second
            #if DEBUG
            shown.saw(p, isFlying: journey != nil)
            #endif
            shown.p = p
            shown.pull = pull
        }
    }

    var body: some View {
        let q = isStill ? 1 : max(0, p), t = min(1, q)
        let rect = CGRect(x: HoyEase.mix(start.minX, end.minX, q), y: HoyEase.mix(start.minY, end.minY, q),
                          width: max(1, HoyEase.mix(start.width, end.width, q)), height: max(1, HoyEase.mix(start.height, end.height, q)))
        let shape = RoundedRectangle(cornerRadius: HoyEase.mix(radius, CenitRadius.sheet, t), style: .continuous)
        let scale = HoyPaneMotion.scale(rect.width, of: end.width), isFlying = journey != nil
        content
            .frame(width: end.width, height: max(1, end.height), alignment: .top)
            .opacity(isFlying ? Double(HoyEase.span(p, HoyPaneMotion.content.0, HoyPaneMotion.content.1)) : 1)
            .scaleEffect(scale, anchor: .topLeading)
            .offset(x: journey?.shift(p, scale: scale, end: end) ?? 0)
            .frame(width: rect.width, height: rect.height, alignment: .topLeading)
            .cenitClip(shape)
            .background {
                shape.fill(CenitColor.sheet)
                    .overlay { shape.strokeBorder(CenitColor.cardFrame, lineWidth: CenitStroke.separator) }
                    .cenitRaisedShadow()
                    .opacity(isFlying ? Double(HoyEase.span(p, 0, HoyPaneMotion.covers)) : 1)
            }
            .contentShape(shape)
            // Antes de medirse todavía no está.
            .opacity(isStill ? Double(min(1, max(0, p))) : p > 0 || isFlying ? 1 : 0)
            .offset(x: rect.minX, y: rect.minY + HoyPaneMotion.pull(pull, p: p, dropped: dropped))
    }
}

/// Reparte un texto en renglones parejos: lo más angosto que se puede sin agregar un renglón, para que el último no se quede con una palabra.
struct HoyEvenLines: Layout {
    private func width(_ proposal: ProposedViewSize, _ text: LayoutSubview) -> CGFloat? {
        guard let full = proposal.width, full.isFinite, full > 0 else { return proposal.width }
        let height = text.sizeThatFits(.init(width: full, height: nil)).height
        guard height > text.sizeThatFits(.unspecified).height * 1.5 else { return full }
        var low = full / 2, high = full
        while high - low > 2 {
            let middle = (low + high) / 2
            if text.sizeThatFits(.init(width: middle, height: nil)).height > height { low = middle } else { high = middle }
        }
        return high
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let text = subviews.first else { return .zero }
        return text.sizeThatFits(.init(width: width(proposal, text), height: nil))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: .init(width: bounds.width, height: nil))
    }
}

// MARK: - La forma de toda hoja

/// El encabezado, la lista que se desplaza si no cabe y el pie. La ✕ va siempre en el mismo lugar.
struct HoySheet<Head: View, List: View, Foot: View>: View {
    let pane: HoyPane
    let tallest: CGFloat
    let title: String
    /// La pieza que comparte su título con la ficha.
    var titleKey: String?
    var subtitle: String?
    /// Llega siempre hasta arriba (las listas largas).
    var isTall = false
    var hasFoot = true
    @ViewBuilder let head: Head
    @ViewBuilder let list: List
    @ViewBuilder let foot: Foot

    @Environment(\.hoyStage) private var stage
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var headHeight: CGFloat = 0
    @State private var listHeight: CGFloat = 0
    @State private var footHeight: CGFloat = 0
    /// Lo que se desvanece la lista: nada si ya no sigue.
    @State private var fades: CGFloat = 0

    private static var side: CGFloat { CenitSpacing.stack }
    private static var grab: CGSize { CGSize(width: 36, height: 5) }
    private static var top: CGFloat { 28 }
    /// Lo que el título le deja a la ✕.
    private static var closeRoom: CGFloat { 64 }
    private static var listTop: CGFloat { 18 }

    private var room: CGFloat {
        let free = max(0, tallest - headHeight - footHeight)
        return isTall ? free : min(listHeight, free)
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                Capsule().fill(CenitColor.tertiaryLabel).frame(width: Self.grab.width, height: Self.grab.height)
                    .frame(maxWidth: .infinity).frame(height: Self.top)
                    .modifier(HoyGrabWaits(p: pane.p, journey: pane.journey, end: stage?.end(pane) ?? .zero, room: Self.top))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    VStack(alignment: .leading, spacing: 0) {
                        Group {
                            if let titleKey { HoyShared(titleKey, HoyWords(text: title, style: .sectionTitle)) } else { Text(verbatim: title).cenitText(.sectionTitle) }
                        }
                        .minimumScaleFactor(CenitShrink.tight)
                        .accessibilityAddTraits(.isHeader)
                        if let subtitle { HoyEvenLines { Text(verbatim: subtitle).cenitText(.supporting, numeric: true).fixedSize(horizontal: false, vertical: true) }.hoyClears().modifier(waits(onlyTitle: true)) }
                    }
                    .padding(.trailing, Self.closeRoom - Self.side)
                    .frame(minHeight: CenitButtonHeight.roundInRow, alignment: .topLeading)
                    head.modifier(waits(onlyTitle: true))
                }
                .padding(.horizontal, Self.side)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            // Se mide a su tamaño: antes de saber cuánto mide la hoja, sin esto las letras se encogían y así se quedaban.
            .fixedSize(horizontal: false, vertical: true)
            .hoyBoard(pane.head, sheet: pane.id)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { headHeight = $0 }
            ScrollView {
                VStack(alignment: .leading, spacing: 0) { list }
                    .padding(.horizontal, Self.side).padding(.top, Self.listTop).padding(.bottom, hasFoot ? CenitSpacing.group : Self.side)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .hoyBoard(pane.list, sheet: pane.id)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { listHeight = $0 }
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
            .frame(height: room)
            .onGeometryChange(for: CGRect.self) { [id = pane.id] in $0.frame(in: .named(id)) } action: { pane.window = $0 }
            .onScrollGeometryChange(for: CGFloat.self) { HoyEase.span($0.contentSize.height - $0.contentOffset.y - $0.containerSize.height, 0, HoyListFade.height) } action: { _, share in
                fades = hasFoot ? share : 0
                pane.fades = fades
            }
            .modifier(HoyListFade(share: fades))
            .modifier(waits())
            VStack(spacing: CenitSpacing.item) { foot }
                .padding(.horizontal, Self.side)
                .padding(.vertical, hasFoot ? CenitSpacing.rowInset : 0)
                .frame(maxWidth: .infinity)
                .fixedSize(horizontal: false, vertical: true)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { footHeight = $0 }
                .modifier(HoyFootFits(p: pane.p, journey: pane.journey, end: stage?.end(pane) ?? .zero, air: CenitSpacing.rowInset))
                .modifier(waits())
        }
        .onChange(of: headHeight > 0 && footHeight > 0 && hasFoot ? tallest - headHeight - footHeight : .infinity, initial: true) { _, room in pane.room = room }
        .overlay(alignment: .topTrailing) { close }
        .coordinateSpace(.named(pane.id))
        .foregroundStyle(CenitColor.label)
        .onChange(of: headHeight + room + footHeight, initial: true) { _, height in
            guard headHeight > 0, listHeight > 0 else { return }
            guard pane.isResting else { return pane.height = height }
            withAnimation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion)) { pane.height = height }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(verbatim: title))
    }

    private func waits(onlyTitle: Bool = false) -> some GeometryEffect {
        HoyWaitsBelow(p: pane.p, journey: pane.journey, end: stage?.end(pane) ?? .zero, onlyTitle: onlyTitle).ignoredByLayout()
    }

    private var close: some View {
        Button { stage?.close(pane) } label: {
            Image(systemName: CenitSymbol.close).cenitIcon(.chevron).foregroundStyle(CenitColor.secondaryLabel)
                .frame(width: CenitButtonHeight.roundInRow, height: CenitButtonHeight.roundInRow)
                .background(CenitColor.fill, in: Circle())
                .padding(CenitButtonHeight.touchInset(CenitButtonHeight.roundInRow))
                .contentShape(Rectangle())
        }
        .buttonStyle(.cenitPress)
        .padding(CenitSpacing.group)
        .accessibilityLabel(Text("Cerrar"))
        .accessibilityIdentifier("inicio.hoja.cerrar")
    }
}

// MARK: - Arrastrar para cerrar

/// Baja la hoja desde cualquier parte. Si la lista está desplazada, el dedo mueve la lista.
struct HoySheetPan: UIGestureRecognizerRepresentable {
    var onChange: (CGFloat) -> Void
    var onEnd: (CGFloat) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.delegate = context.coordinator
        pan.maximumNumberOfTouches = 1
        return pan
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        let window = recognizer.view?.window
        switch recognizer.state {
        case .began, .changed: onChange(recognizer.translation(in: window).y)
        case .ended: onEnd(recognizer.velocity(in: window).y)
        case .cancelled, .failed: onEnd(0)
        default: break
        }
    }

    @MainActor
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan = recognizer as? UIPanGestureRecognizer, let view = pan.view else { return false }
            let velocity = pan.velocity(in: view)
            guard velocity.y > abs(velocity.x) else { return false }
            var under = view.hitTest(pan.location(in: view), with: nil)
            while let current = under {
                if let scroll = current as? UIScrollView, scroll.contentSize.height > scroll.bounds.height + 1 {
                    return scroll.contentOffset.y <= 1 - scroll.adjustedContentInset.top
                }
                under = current.superview
            }
            return true
        }

        func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            other is UIPanGestureRecognizer && other.view is UIScrollView
        }
    }
}
