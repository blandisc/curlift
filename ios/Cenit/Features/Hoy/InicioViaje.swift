import SwiftUI
import CenitDesign

// Lo que viaja entre una ficha del Inicio y su hoja: un texto, una figura o una línea. La ficha y la hoja dibujan cada pieza con el
// mismo `HoyShared` y la misma llave; al abrir, `HoyJourney` sabe de dónde a dónde va y `HoyFlier` la dibuja en medio.
//
// Todo sale de un número, `p` (0 la ficha, 1 la hoja): por eso sigue al dedo y se puede regresar a la mitad.

// MARK: - Qué es una pieza

/// Unas letras con su unidad («100 kg»).
struct HoyWords: Equatable {
    var text: String
    /// Más chica y en gris, pegada al número.
    var unit = ""
    var style = CenitTextStyle.rowTitle
    var weight = Font.Weight.semibold
    var rounded = false
    var ink = CenitColor.label
    var lines: Int? = 1

    /// El número grande de una ficha o de una hoja.
    static func number(_ text: String, _ unit: String, style: CenitTextStyle, ink: Color = CenitColor.label) -> HoyWords {
        HoyWords(text: text, unit: unit, style: style, weight: .bold, rounded: true, ink: ink)
    }

    /// Lo que cambió un ejercicio, en el color de su rutina; gris si sigue igual.
    static func change(_ text: String, _ mark: HoyLiftMark, large: Bool = false) -> HoyWords {
        let same = mark.changed(to: mark.last) == nil
        return HoyWords(text: text, style: large ? .sectionTitle : .rowNumber, weight: same ? .semibold : .bold, rounded: true, ink: same ? CenitColor.secondaryLabel : mark.type.color)
    }

    /// La letra de la unidad: poco más de la mitad del número.
    var unitStyle: CenitTextStyle {
        switch style {
        case .stageNumber: .sectionTitle
        case .heroNumber, .rowTitle: .bodyText
        case .dataNumber: .supporting
        default: .meta
        }
    }
}

/// Una figura: un círculo, una columna, una portada.
struct HoyFigure: Equatable {
    var fill: Color?
    var stroke: Color?
    var line: CGFloat = 0
    /// Nil: redonda.
    var radius: CGFloat?
    /// Una portada, en lugar del color.
    var cover: String?
    /// Lo lleno de abajo hacia arriba, de otro color (las series ya hechas).
    var share: CGFloat = 0
    var shareFill: Color?
    /// El número de un día del historial.
    var face: HoyDayFace?
}

/// Una línea recta de sesión en sesión, con un punto al final. Sus puntos van de 0 a 1 en los dos sentidos: así la misma línea cabe en
/// la franja, en la ficha y en la hoja.
struct HoyTrace: Equatable {
    var points: [CGPoint]
    var ink: Color
    var width = CenitStroke.now
    var dot: CGFloat = 4
    /// Los puntos de la gráfica de una hoja. Son de la línea: nacen sobre ella y viajan con ella.
    var marks: [Mark] = []

    struct Mark: Equatable { var index: Int, radius: CGFloat, ink: Color, edge: CGFloat }

    /// - Parameter values: el lugar de cada sesión (0 a 1) y su valor.
    init(_ values: [(at: CGFloat, value: Double)], ink: Color, width: CGFloat = CenitStroke.now, dot: CGFloat = 4) {
        let low = values.map(\.value).min() ?? 0, high = values.map(\.value).max() ?? 0, span = high - low
        points = values.map { CGPoint(x: $0.at, y: span > 0 ? 1 - CGFloat(($0.value - low) / span) : 0) }
        self.ink = ink
        self.width = width
        self.dot = dot
    }

    var onlyMarks: HoyTrace {
        var trace = self
        trace.ink = .clear
        return trace
    }

    func place(_ index: Int, in size: CGSize) -> CGPoint {
        guard points.indices.contains(index) else { return .zero }
        return CGPoint(x: points[index].x * size.width, y: points[index].y * size.height)
    }

    /// Dónde va el punto a esa parte del ancho, siempre encima de la línea.
    func place(at x: CGFloat, in size: CGSize) -> CGPoint {
        guard let first = points.first, let last = points.last, points.count > 1 else { return place(0, in: size) }
        let x = min(max(x, first.x), last.x), next = points.dropFirst().firstIndex { $0.x >= x } ?? points.count - 1
        let a = points[next - 1], b = points[next], share = b.x > a.x ? (x - a.x) / (b.x - a.x) : 1
        return CGPoint(x: x * size.width, y: (a.y + (b.y - a.y) * share) * size.height)
    }

    /// La sesión más cercana.
    func nearest(_ x: CGFloat) -> Int { points.indices.min { abs(points[$0].x - x) < abs(points[$1].x - x) } ?? 0 }

    /// Hasta `x`, o completa.
    func path(in size: CGSize, until x: CGFloat = 1) -> Path {
        var path = Path()
        guard !points.isEmpty else { return path }
        path.move(to: place(0, in: size))
        for index in points.indices.dropFirst() where points[index].x <= x { path.addLine(to: place(index, in: size)) }
        if x < 1 { path.addLine(to: place(at: x, in: size)) }
        return path
    }
}

enum HoyLook: Equatable {
    case words(HoyWords), figure(HoyFigure), trace(HoyTrace)
}

struct HoyWordsView: View {
    let words: HoyWords

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.line) {
            Text(verbatim: words.text).cenitFont(words.style, weight: words.weight, numeric: true, rounded: words.rounded).foregroundStyle(words.ink)
            if !words.unit.isEmpty {
                Text(verbatim: words.unit).cenitFont(words.unitStyle, weight: .semibold).foregroundStyle(CenitColor.secondaryLabel)
            }
        }
        .lineLimit(words.lines)
    }
}

struct HoyFigureView: View {
    let figure: HoyFigure

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: figure.radius ?? .greatestFiniteMagnitude, style: .continuous)
        ZStack(alignment: .bottom) {
            if let cover = figure.cover {
                HoyCover(name: cover)
            } else {
                Rectangle().fill(figure.fill ?? .clear)
                if let fill = figure.shareFill, figure.share > 0 {
                    GeometryReader { proxy in
                        Rectangle().fill(fill).frame(height: proxy.size.height * min(1, figure.share)).frame(maxHeight: .infinity, alignment: .bottom)
                    }
                }
            }
        }
        .cenitClip(shape)
        .overlay { if let stroke = figure.stroke { shape.strokeBorder(stroke, lineWidth: figure.line) } }
        .overlay { if let face = figure.face { HoyDayFaceView(face: face) } }
    }
}

struct HoyTraceView: View {
    let trace: HoyTrace

    var body: some View {
        Canvas { context, size in
            // El lienzo mide un punto de más por lado para no recortar el grueso ni el punto.
            let inner = CGSize(width: size.width - 2 * Self.air, height: size.height - 2 * Self.air)
            context.translateBy(x: Self.air, y: Self.air)
            context.stroke(trace.path(in: inner), with: .color(trace.ink), style: StrokeStyle(lineWidth: trace.width, lineCap: .round, lineJoin: .round))
            for mark in trace.marks where mark.radius > 0 {
                let place = trace.place(mark.index, in: inner)
                let ring = Path(ellipseIn: CGRect(x: place.x - mark.radius, y: place.y - mark.radius, width: 2 * mark.radius, height: 2 * mark.radius))
                context.stroke(ring, with: .color(CenitColor.sheet), lineWidth: 2 * mark.edge)
                context.fill(ring, with: .color(mark.ink))
            }
            let end = trace.place(trace.points.count - 1, in: inner)
            guard !trace.marks.contains(where: { $0.index == trace.points.count - 1 && $0.radius > trace.dot }) else { return }
            context.fill(Path(ellipseIn: CGRect(x: end.x - trace.dot, y: end.y - trace.dot, width: 2 * trace.dot, height: 2 * trace.dot)), with: .color(trace.ink))
        }
        .padding(-Self.air)
    }

    static let air: CGFloat = 8
}

struct HoyLookView: View {
    let look: HoyLook

    var body: some View {
        switch look {
        case .words(let words): HoyWordsView(words: words)
        case .figure(let figure): HoyFigureView(figure: figure)
        case .trace(let trace): HoyTraceView(trace: trace)
        }
    }
}

// MARK: - Dónde está cada pieza

/// Un tablero: una pantalla o una hoja con sus fichas y sus piezas. Las mide en su propio lugar; al bajar la página solo cambia el del
/// tablero.
@MainActor @Observable
final class HoyBoard: Identifiable {
    struct Tile: Equatable {
        var rect: CGRect
        var radius: CGFloat
    }

    /// Una pieza y la ficha en que se dibuja: el día de hoy está en «Tu semana» y también en el historial.
    struct Name: Hashable {
        var tile: String
        var key: String
    }

    struct Piece: Equatable {
        var rect: CGRect
        var look: HoyLook
        /// Lo que mide sin encoger: en la franja los números se ven más chicos que en su ficha.
        var natural: CGSize

        init(rect: CGRect, look: HoyLook, natural: CGSize? = nil) {
            self.rect = rect
            self.look = look
            self.natural = natural ?? rect.size
        }

        func moved(by point: CGPoint) -> Piece { Piece(rect: rect.offsetBy(dx: point.x, dy: point.y), look: look, natural: natural) }
    }

    let id = UUID().uuidString
    /// Dónde está en la pantalla, y en su hoja.
    @ObservationIgnored var onScreen = CGPoint.zero
    @ObservationIgnored var inSheet = CGPoint.zero
    @ObservationIgnored var tiles: [String: Tile] = [:]
    @ObservationIgnored var pieces: [Name: Piece] = [:]
    /// Cambia cuando la página se corre de lado: lo que se midió a medio acomodo se vuelve a medir.
    private(set) var turn = 0
    /// Las piezas que van de viaje: aquí no se dibujan.
    var hidden: Set<Name> = []
    /// La hoja que salió de cada ficha.
    var out: [String: HoyPane] = [:]

    func placed(_ onScreen: CGPoint, inSheet: CGPoint, isPage: Bool) {
        if isPage, abs(onScreen.x - self.onScreen.x) > 0.5 { turn += 1 }
        self.onScreen = onScreen
        self.inSheet = inSheet
        #if DEBUG
        if isPage { Self.pages.add(self) }
        #endif
    }

    /// Hasta dónde puede subir el título de una sección sin pasar sobre la ficha de arriba. La primera tiene arriba la fila del aviso y
    /// Rutinas, que lleva su propio tablero: su tope es donde empieza este.
    func ceiling(over tile: String) -> CGFloat? {
        guard let title = pieces.first(where: { $0.key.tile == Self.title(tile) })?.value.rect else { return nil }
        return tiles.values.filter { $0.rect.maxY <= title.minY && $0.rect.minX < title.maxX && $0.rect.maxX > title.minX }.map(\.rect.maxY).max() ?? min(0, title.minY)
    }

    /// El título de una sección va afuera de su ficha.
    static func title(_ tile: String) -> String { "title:\(tile)" }

    /// La primera sección tiene a un lado, con la pantalla ancha, la tarjeta del día: dónde acaba.
    func aside(of tile: String) -> CGFloat? {
        guard let title = pieces.first(where: { $0.key.tile == Self.title(tile) })?.value.rect, !tiles.values.contains(where: { $0.rect.maxY <= title.minY }) else { return nil }
        return -Self.apart
    }

    /// Lo que separa las dos columnas de la pantalla ancha.
    static let apart = CenitSpacing.stack

    /// Las piezas de una ficha y el título de su sección, si lo tiene.
    func pieces(of tile: String, in rect: CGRect) -> [String: (name: Name, piece: Piece)] {
        var all = pieces(in: rect)
        for (name, piece) in pieces where name.tile == Self.title(tile) { all[name.key] = (name, piece) }
        return all
    }

    /// Las piezas que se ven adentro de una ficha, con el nombre que usa su hoja.
    func pieces(in rect: CGRect) -> [String: (name: Name, piece: Piece)] {
        Dictionary(pieces.filter { rect.insetBy(dx: -1, dy: -1).contains(CGPoint(x: $0.value.rect.midX, y: $0.value.rect.midY)) }
            .map { ($0.key.key, (name: $0.key, piece: $0.value)) }, uniquingKeysWith: { a, _ in a })
    }
}

extension EnvironmentValues {
    @Entry var hoyBoard: HoyBoard? = nil
    /// La ficha en la que se está dibujando.
    @Entry var hoyTile: String = ""
}

/// Una pieza que la ficha y su hoja tienen en común.
struct HoyShared: View {
    let key: String
    let look: HoyLook
    @Environment(\.hoyBoard) private var board
    @Environment(\.hoyTile) private var tile

    init(_ key: String, _ look: HoyLook) {
        self.key = key
        self.look = look
    }

    init(_ key: String, _ words: HoyWords) { self.init(key, .words(words)) }

    private var name: HoyBoard.Name { .init(tile: tile, key: key) }
    private var isDay: Bool { key.hasPrefix("d:") }

    private struct Measure: Equatable { var rect: CGRect, natural: CGSize, turn: Int }

    var body: some View {
        if let board {
            HoyLookView(look: look)
                .opacity(board.hidden.contains(name) ? 0 : 1)
                .modifier(HoyDayRests(p: isDay ? board.out[tile]?.p ?? 0 : 0, clears: isDay ? board.out[tile]?.journey?.rests : nil))
                .onGeometryChange(for: Measure.self) { [id = board.id, turn = board.turn] in Measure(rect: $0.frame(in: .named(id)), natural: $0.size, turn: turn) } action: {
                    board.pieces[name] = .init(rect: $0.rect, look: look, natural: $0.natural)
                }
                .onChange(of: look) { board.pieces[name]?.look = look }
                .onDisappear { board.pieces[name] = nil }
        } else {
            HoyLookView(look: look)
        }
    }
}

/// Un día que se queda en su ficha no se enseña mientras los que viajan le pasan por encima: aparece cuando ya libraron su lugar.
private struct HoyDayRests: ViewModifier, Animatable {
    var p: CGFloat
    let clears: CGFloat?
    nonisolated var animatableData: CGFloat { get { p } set { p = newValue } }
    func body(content: Content) -> some View { content.opacity(Double(HoyJourney.shows(p, past: clears))) }
}

extension View {
    /// Un tablero, con su propio lugar para medir. `sheet` es la hoja que lo contiene.
    func hoyBoard(_ board: HoyBoard, sheet: String? = nil) -> some View {
        environment(\.hoyBoard, board)
            .coordinateSpace(.named(board.id))
            .onGeometryChange(for: [CGPoint].self) { [sheet] proxy in
                [proxy.frame(in: .global).origin, sheet.map { proxy.frame(in: .named($0)).origin } ?? .zero]
            } action: { [isPage = sheet == nil] in board.placed($0[0], inSheet: $0[1], isPage: isPage) }
    }

    /// Una ficha: de aquí crece su hoja y aquí regresa. `isHit` es solo lo que se toca; lo que enseña se dibuja aparte (`hoyAway`).
    func hoyTile(_ id: String, radius: CGFloat = CenitRadius.card, isHit: Bool = false) -> some View {
        modifier(HoyTileMark(id: id, radius: radius, isHit: isHit))
    }

    /// Lo que enseña una ficha: se va mientras su hoja está fuera.
    func hoyAway(_ tiles: String...) -> some View { modifier(HoyAway(tiles: tiles)) }
}

private struct HoyTileMark: ViewModifier {
    let id: String
    let radius: CGFloat
    let isHit: Bool
    @Environment(\.hoyBoard) private var board
    private struct Place: Equatable { var rect: CGRect, turn: Int }

    func body(content: Content) -> some View {
        if let board {
            content
                .modifier(HoyAway(tiles: isHit ? [] : [id]))
                .onGeometryChange(for: Place.self) { [space = board.id, turn = board.turn] in Place(rect: $0.frame(in: .named(space)), turn: turn) } action: { board.tiles[id] = .init(rect: $0.rect, radius: radius) }
                .onDisappear { board.tiles[id] = nil }
        } else { content }
    }
}

private struct HoyAway: ViewModifier {
    let tiles: [String]
    @Environment(\.hoyBoard) private var board
    func body(content: Content) -> some View { content.modifier(HoyTileAway(p: tiles.compactMap { board?.out[$0]?.p }.max() ?? 0)) }
}

/// Mientras su hoja está fuera, la ficha no se ve dos veces.
private struct HoyTileAway: ViewModifier, Animatable {
    var p: CGFloat
    nonisolated var animatableData: CGFloat { get { p } set { p = newValue } }
    func body(content: Content) -> some View { content.opacity(Double(1 - HoyEase.span(p, HoyPaneMotion.covers, HoyPaneMotion.covers + HoyPaneMotion.fades))) }
}

// MARK: - El viaje

/// Con qué baja algo de la hoja mientras lo que viaja sigue más abajo de su lugar.
enum HoyWaits { case title, list }

/// De dónde a dónde va cada cosa al crecer una ficha. Se calcula una vez, al salir y al regresar.
struct HoyJourney: Equatable {
    struct Trip: Equatable, Identifiable {
        var id: String
        var from: HoyBoard.Piece
        var to: HoyBoard.Piece
        /// Un cambio («+7.5 kg») que cruzaría a su número: se apaga y aparece cuando ya pasó.
        var passes: CGFloat?
        /// En qué punto un texto distinto toma el lugar del de la ficha: cuando ya cabe en la hoja que crece.
        var swaps = HoyPaneMotion.swapAt

        /// Comparte orilla izquierda con su título en la ficha y en la hoja: va derecho, y la comparte todo el camino.
        var isAligned = false

        /// El nombre de un número que lo alcanzaría: va a su paso, se pone debajo y luego se corre.
        var pace: Pace?

        struct Pace: Equatable {
            var from: CGPoint
            var to: CGPoint
            /// Qué tan pronto baja: lo justo para librarlo.
            var bend: CGFloat
        }

        /// El título de una hoja alta sube más despacio al principio: la hoja lo alcanza antes de que pase sobre la ficha de arriba.
        /// Si algo de su ficha lo alcanzaría, todo sube a su paso, como bloque.
        var lag: CGFloat = 1

        /// El remate de una línea pasaría sobre su número: los dos bajan con la misma curva, y la línea se le pone debajo antes de alcanzarlo.
        var dives: CGFloat?

        /// La orilla de abajo de su hoja, en la ficha y completa. La línea baja antes que la hoja y no puede salirse de ella.
        var floor: Pace?

        /// La línea crece más tarde: lo justo para caber entre su número y la orilla.
        var stretch: CGFloat = 1

        /// Visibilidad en los dos extremos cuando la lista está desplazada.
        var starts: CGFloat = 1
        var lands: CGFloat = 1

        var isRoutineName: Bool { id.hasPrefix("rn:") }

        /// También se relevan los renglones de la fila y el título si cambia su proporción.
        var changes: Bool {
            guard case .words(let a) = from.look, case .words(let b) = to.look else { return false }
            if isRoutineName, from.natural.height > to.natural.height { return true }
            return a.text != b.text || a.unit != b.unit
        }

        var isBar: Bool { if case .figure = to.look { true } else { false } }

        /// Los números bajan primero y luego se corren: no cruzan lo que tienen junto.
        var isNumber: Bool { id.hasPrefix("k:") }

        /// Un día del calendario.
        var isDay: Bool { id.hasPrefix("d:") }

        /// La línea de un ejercicio.
        var isLine: Bool { id.hasPrefix("l:") }

        /// Trae letras o un número.
        var isRead: Bool {
            switch to.look {
            case .words: true
            case .figure(let figure): figure.face != nil
            case .trace: false
            }
        }

        /// El título de su hoja.
        var isTitle: Bool { ["t:", "n:", "rn:", "pn:"].contains { id.hasPrefix($0) } }
        /// El color de una rutina: el círculo se encoge a un punto y de ahí se abre su barra, ya debajo del nombre.
        var isInk: Bool { id.hasPrefix("rc:") }
        private static let shrinks: (CGFloat, CGFloat) = (0, 0.4)
        private static let opens: (CGFloat, CGFloat) = (0.5, 1)

        func center(_ p: CGFloat) -> CGPoint {
            if isInk {
                let t = min(1, max(0, p)), inset = (from.rect.width - size(t).height) / 2 * (1 - t)
                return CGPoint(x: HoyEase.mix(from.rect.minX + inset, to.rect.minX, t), y: HoyEase.mix(from.rect.midY, to.rect.midY, t))
            }
            let t = min(1, max(0, p)), rise = pow(t, lag), turns = isNumber && !isAligned, bend = dives ?? pace?.bend ?? 1, x = turns ? pow(t, 1.35 * bend) : t, y = turns ? 1 - pow(1 - rise, 1.6 * bend) : isLine && dives != nil ? 1 - pow(1 - rise, 1.6 * bend) : rise
            let a = pace?.from ?? .zero, b = pace?.to ?? .zero
            let height = HoyEase.mix(a.y, b.y, rise) + HoyEase.mix(from.rect.midY - a.y, to.rect.midY - b.y, y)
            return CGPoint(x: HoyEase.mix(a.x, b.x, t) + HoyEase.mix(from.rect.minX - a.x, to.rect.minX - b.x, x), y: min(height, lowest(t)))
        }

        /// Lo más abajo que puede ir una línea sin salirse de su hoja. En los extremos, donde ya está.
        private func lowest(_ t: CGFloat) -> CGFloat {
            guard isLine, let floor else { return .infinity }
            let air = min(CenitSpacing.line, floor.from.y - from.rect.maxY, floor.to.y - to.rect.maxY)
            return HoyEase.mix(floor.from.y, floor.to.y, t) - air - size(t).height / 2
        }

        func size(_ p: CGFloat) -> CGSize {
            let t = min(1, max(0, p))
            if isInk {
                let height = HoyEase.mix(from.rect.height, to.rect.height, HoyEase.soft(HoyEase.span(t, Self.shrinks.0, Self.shrinks.1)))
                return CGSize(width: HoyEase.mix(height, to.rect.width, HoyEase.soft(HoyEase.span(t, Self.opens.0, Self.opens.1))), height: height)
            }
            // Una barra crece al paso al que sube: su orilla no alcanza a lo que lleva encima.
            var grows = pow(t, lag)
            if case .words = to.look { grows = t }
            if stretch > 1 { grows = pow(t, max(lag, stretch)) }
            return CGSize(width: HoyEase.mix(from.rect.width, to.rect.width, t), height: HoyEase.mix(from.rect.height, to.rect.height, grows))
        }

        /// El mismo ajuste al dibujar y al medir. Una segunda línea no duplica el ancho del título.
        func wordScale(_ natural: CGSize, in box: CGSize) -> CGFloat {
            let scale = natural.height > 0 ? box.height / natural.height : 1
            guard isRoutineName, natural.width > 0 else { return scale }
            return min(scale, box.width / natural.width)
        }

        /// Dónde se lee algo suyo en ese punto: el texto de la ficha o el de la hoja.
        func reads(_ p: CGFloat) -> [CGRect] {
            guard case .words = from.look, case .words = to.look else { return [] }
            let shown = passes.map { max(1 - HoyEase.span(p, 0, 0.028), HoyEase.span(p, $0, $0 + 0.1)) } ?? 1
            func rect(_ piece: HoyBoard.Piece) -> CGRect {
                let ink = ink(p), scale = wordScale(piece.natural, in: size(p))
                return CGRect(x: ink.minX, y: ink.minY, width: piece.natural.width * scale, height: ink.height)
            }
            var rects: [CGRect] = []
            if changes, shown * HoyPaneMotion.leaves(p, swaps: swaps) > 0.05 { rects.append(rect(from)) }
            if shown * (changes ? HoyPaneMotion.enters(p, swaps: swaps) : 1) > 0.05 { rects.append(rect(to)) }
            return rects
        }

        /// Todo lo que ocupa en ese punto: letras, figura o línea.
        func covers(_ p: CGFloat) -> [CGRect] {
            if case .words = to.look { return reads(p) }
            let center = center(p), size = size(p)
            return [CGRect(x: center.x, y: center.y - size.height / 2, width: size.width, height: size.height)]
        }

        /// La tinta de las letras: su renglón mide más de lo que se lee.
        func ink(_ p: CGFloat) -> CGRect {
            let center = center(p), size = size(p)
            return CGRect(x: center.x, y: center.y - size.height * 0.35, width: size.width, height: size.height * 0.7)
        }
    }

    var from: CGRect
    var radius: CGFloat
    var trips: [Trip]
    /// Dónde empieza la lista de la hoja, en la pantalla.
    var list: CGFloat?
    /// Los días que se quedan en la ficha esperan a que lo que viaja baje de aquí.
    private(set) var rests: CGFloat?
    /// Dónde acaba la ficha de arriba.
    private var ceiling: CGFloat?
    private var stops = Stops()

    /// La hoja y lo que viaja, punto por punto. Se calcula una vez: contra esto se mide cada texto de adentro.
    private struct Stops: Equatable {
        struct Stop { var p: CGFloat, origin: CGPoint, scale: CGFloat, push: CGFloat, under: CGFloat, covers: [CGRect], ink: [CGRect] }
        var all: [Stop] = []
        /// Sale de los viajes, que ya se comparan.
        static func == (a: Stops, b: Stops) -> Bool { true }
    }

    init(origin: CGRect, radius: CGFloat, pieces: [String: HoyBoard.Piece]) {
        from = origin
        self.radius = radius
        trips = pieces.map { Trip(id: $0.key, from: $0.value, to: $0.value) }.sorted { $0.id < $1.id }
    }

    init(from: CGRect, to end: CGRect = .null, radius: CGFloat, list: CGFloat? = nil, ceiling: CGFloat? = nil, aside: CGFloat? = nil, start: [String: HoyBoard.Piece], end ends: [String: HoyBoard.Piece]) {
        self.from = from
        self.radius = radius
        self.list = list
        self.ceiling = ceiling
        trips = ends.compactMap { key, piece in start[key].map { Trip(id: key, from: $0, to: piece) } }.sorted { $0.id < $1.id }
        dropCrossedDays()
        for index in trips.indices where !end.isNull && trips[index].isLine {
            trips[index].floor = .init(from: CGPoint(x: from.midX, y: from.maxY), to: CGPoint(x: end.midX, y: end.maxY), bend: 1)
        }
        for index in trips.indices where !end.isNull {
            let trip = trips[index]
            guard case .words(let a) = trip.from.look, case .words(let b) = trip.to.look, a.text != b.text, trip.to.natural.height > 0 else { continue }
            let steps = 50, air = CenitSpacing.item, fits = (0...steps).map { CGFloat($0) / CGFloat(steps) }.first { p in
                trip.center(p).x + trip.to.natural.width * trip.size(p).height / trip.to.natural.height <= HoyEase.mix(from.maxX - air, end.maxX - air, p)
            }
            trips[index].swaps = min(HoyPaneMotion.latestSwap, max(HoyPaneMotion.swapAt, fits ?? 0))
        }
        for index in trips.indices where trips[index].id.hasPrefix("t:") && trips[index].from.rect.minY < from.minY {
            guard let ceiling, !end.isNull else { continue }
            let slower = Self.lags.map { lag in
                var title = trips[index]
                title.lag = lag
                return title
            }
            let free = slower.filter { Self.stays($0, under: ceiling, from: from, end: end) }
            // Con algo a un lado, el que menos tiempo le pasa por encima.
            let beside = aside.map { side in free.map { Self.time($0, past: side, from: from, end: end) } } ?? []
            trips[index] = beside.min().flatMap { least in beside.firstIndex(of: least) }.map { free[$0] } ?? free.first ?? trips[index]
        }
        paceNumbers()
        if let title = trips.first(where: { $0.id.hasPrefix("t:") && $0.lag > 1 }), trips.contains(where: { $0.id != title.id && Self.reaches($0, title) }) {
            for index in trips.indices { trips[index].lag = title.lag }
            paceNumbers()
        }
        dipLines()
        for index in trips.indices where trips[index].id.hasPrefix("g:") {
            guard let number = trips.first(where: { $0.id == "k:" + trips[index].id.dropFirst(2) }) else { continue }
            let steps = 20, crossed = (0...steps).last { trips[index].ink(CGFloat($0) / CGFloat(steps)).intersects(number.ink(CGFloat($0) / CGFloat(steps))) }
            trips[index].passes = crossed.map { min(0.9, CGFloat($0 + 1) / CGFloat(steps)) }
        }
        rests = firstCrossed(over: start.filter { key, _ in key.hasPrefix("d:") && !trips.contains { $0.id == key } }.map(\.value.rect))
        guard !end.isNull else { return }
        let steps = 40
        stops.all = (0...steps).map { step in
            let p = CGFloat(step) / CGFloat(steps), scale = HoyPaneMotion.scale(HoyEase.mix(from.width, end.width, p), of: end.width)
            return .init(p: p, origin: CGPoint(x: HoyEase.mix(from.minX, end.minX, p) + shift(p, scale: scale, end: end), y: HoyEase.mix(from.minY, end.minY, p)),
                         scale: scale, push: push(p, end: end), under: push(p, end: end, onlyTitle: true), covers: trips.flatMap { $0.covers(p) }, ink: trips.flatMap { $0.shapes(p) })
        }
    }

    /// Si la hoja pone los meses al revés que la ficha, los días de uno cruzarían a los del otro: el mes que acaba más abajo no viaja,
    /// aparece con la hoja.
    private mutating func dropCrossedDays() {
        let days = trips.filter(\.isDay)
        let crossing = days.filter { one in
            days.contains { abs($0.from.rect.midX - one.from.rect.midX) < one.from.rect.width / 2 && $0.from.rect.midY > one.from.rect.midY && $0.to.rect.midY < one.to.rect.midY }
        }
        guard !crossing.isEmpty else { return }
        let ids = Set(crossing.map(\.id))
        trips.removeAll { ids.contains($0.id) }
    }

    /// Al regresar, el último punto en que algo que viaja pasa sobre los días que se quedan en la ficha. Nil: nada los tapa mientras se ven.
    private func firstCrossed(over days: [CGRect]) -> CGFloat? {
        let steps = 200, seen = Int((HoyPaneMotion.covers + HoyPaneMotion.fades) * CGFloat(steps))
        return days.isEmpty ? nil : (0...seen).first { step in
            trips.flatMap { $0.covers(CGFloat(step) / CGFloat(steps)) }.contains { box in
                days.contains { !$0.intersection(box).isNull && $0.intersection(box).width > 1 && $0.intersection(box).height > 1 }
            }
        }.map { CGFloat($0) / CGFloat(steps) }
    }

    /// Cuánto se ve un día que se queda en la ficha: nada mientras le pasan por encima.
    static func shows(_ p: CGFloat, past clears: CGFloat?) -> CGFloat {
        guard let clears else { return 1 }
        return clears > 0 ? 1 - HoyEase.span(p, 0, clears) : p > 0 ? 0 : 1
    }

    /// En algún punto del camino uno pasa por encima del otro.
    private static func crosses(_ one: Trip, _ two: Trip) -> Bool {
        (0...20).contains { step in
            let p = CGFloat(step) / 20
            return one.covers(p).contains { box in two.covers(p).contains { !$0.intersection(box).isNull && $0.intersection(box).width > 2 && $0.intersection(box).height > 2 } }
        }
    }

    /// El número que alcanzaría a un nombre va a su paso hasta librarlo.
    private mutating func paceNumbers() {
        let titles = trips.filter { $0.id.hasPrefix("t:") || $0.id.hasPrefix("n:") }
        for index in trips.indices where trips[index].isNumber {
            let number = trips[index]
            trips[index].isAligned = titles.contains { abs($0.from.rect.minX - number.from.rect.minX) < 3 && abs($0.to.rect.minX - number.to.rect.minX) < 3 }
            guard !trips[index].isAligned, let name = titles.first(where: { Self.meets(trips[index], $0) }), let place = trips.firstIndex(where: { $0.id == name.id }) else { continue }
            // Primero al paso del nombre; si el nombre completo es largo, también espera a que el número ya haya bajado.
            let waits = [name.swaps] + (name.changes ? [0.12, 0.18, 0.24, 0.32, HoyPaneMotion.latestSwap].filter { $0 > name.swaps } : [])
            search: for wait in waits {
                for bend in Self.bends {
                    var number = trips[index], title = name
                    title.swaps = wait
                    number.pace = .init(from: CGPoint(x: name.from.rect.minX, y: name.from.rect.midY), to: CGPoint(x: name.to.rect.minX, y: name.to.rect.midY), bend: bend)
                    if Self.meets(number, title) { continue }
                    trips[index] = number
                    trips[place] = title
                    break search
                }
            }
        }
    }

    /// Desde qué punto ya nada le pasa por encima a algo de adentro; nil si nada lo cruza y puede entrar con la hoja.
    /// - Parameters:
    ///   - rect: su lugar en la hoja quieta.
    ///   - waits: si baja con la lista, o solo con el título (lo que va justo debajo de él).
    func clears(_ rect: CGRect, waits: HoyWaits = .title) -> CGFloat? {
        // Lo que queda en el hueco de una línea se mide contra la línea, no contra su caja.
        var isFine = false
        func isCrossed(_ stop: Stops.Stop) -> Bool {
            let place = CGRect(x: stop.origin.x + rect.minX * stop.scale, y: stop.origin.y + (rect.minY + (waits == .list ? stop.push : stop.under)) * stop.scale,
                               width: rect.width * stop.scale, height: rect.height * stop.scale).insetBy(dx: 0, dy: 2)
            return !place.isNull && (isFine ? stop.ink : stop.covers).contains { $0.intersects(place) }
        }
        isFine = stops.all.last.map(isCrossed) ?? false
        // Lo que se toca aun en reposo va junto por diseño.
        guard let last = stops.all.last, !isCrossed(last), let crossed = stops.all.last(where: isCrossed) else { return nil }
        return crossed.p < HoyPaneMotion.content.0 ? nil : min(HoyPaneMotion.latest, crossed.p + 1 / CGFloat(stops.all.count - 1))
    }

    private static let lags: [CGFloat] = [1, 1.15, 1.3, 1.5, 1.75, 2, 2.5, 3]

    /// Mientras va afuera de la hoja no sube de ahí; adentro, la hoja ya tapa lo de abajo.
    private static func stays(_ title: Trip, under ceiling: CGFloat, from: CGRect, end: CGRect) -> Bool {
        (0...100).allSatisfy { step in
            let p = CGFloat(step) / 100, top = title.ink(p).minY
            return top >= ceiling || top >= HoyEase.mix(from.minY, end.minY, p)
        }
    }

    /// Cuánto del camino va afuera de la hoja y sobre lo que tiene a un lado.
    private static func time(_ title: Trip, past side: CGFloat, from: CGRect, end: CGRect) -> Int {
        (0...100).count { step in
            let p = CGFloat(step) / 100, ink = title.ink(p)
            return ink.minX < side && ink.minY < HoyEase.mix(from.minY, end.minY, p)
        }
    }

    private static let bends: [CGFloat] = [1, 1.25, 1.5, 2, 3]
    private static let stretches: [CGFloat] = [1, 1.5, 2]

    /// En algún punto del camino uno se lee encima del otro.
    private static func meets(_ one: Trip, _ two: Trip) -> Bool {
        (0...100).contains { step in
            let p = CGFloat(step) / 100, other = two.reads(p)
            return one.reads(p).contains { rect in other.contains { !$0.intersection(rect).isNull && $0.intersection(rect).width > 1 && $0.intersection(rect).height > 1 } }
        }
    }

    private mutating func dipLines() {
        let titles = trips.filter { $0.id.hasPrefix("t:") || $0.id.hasPrefix("n:") }
        for index in trips.indices where trips[index].isLine {
            guard let place = trips.firstIndex(where: { $0.id == "k:" + trips[index].id.dropFirst(2) }), !trips[place].isAligned, Self.brushes(trips[index], trips[place]) else { continue }
            search: for stretch in Self.stretches {
                for bend in Self.bends where bend >= trips[place].pace?.bend ?? 1 {
                    var line = trips[index], number = trips[place]
                    line.pace = number.pace
                    line.dives = bend
                    line.stretch = stretch
                    number.dives = bend
                    if Self.brushes(line, number) || titles.contains(where: { Self.meets(number, $0) }) { continue }
                    trips[index] = line
                    trips[place] = number
                    break search
                }
            }
        }
    }

    /// La línea de un ejercicio toca su número.
    private static func brushes(_ line: Trip, _ number: Trip) -> Bool {
        (0...50).contains { step in
            let p = CGFloat(step) / 50, reads = number.reads(p)
            return line.shapes(p).contains { box in reads.contains { $0.intersects(box) } }
        }
    }

    /// Una letra o una figura pasa por donde se lee el título.
    private static func reaches(_ piece: Trip, _ title: Trip) -> Bool {
        (0...100).contains { step in
            let p = CGFloat(step) / 100, reads = title.reads(p)
            return piece.covers(p).contains { rect in reads.contains { !$0.intersection(rect).isNull && $0.intersection(rect).width > 1 && $0.intersection(rect).height > 1 } }
        }
    }

    /// Cuánto se ve la manija: nada mientras el título que viene de afuera la cruza.
    func grab(_ p: CGFloat, end: CGRect, room: CGFloat) -> CGFloat {
        guard let title = trips.first(where: { $0.id.hasPrefix("t:") }), title.from.rect.minY < from.minY else { return 1 }
        let t = min(1, max(0, p)), scale = HoyPaneMotion.scale(HoyEase.mix(from.width, end.width, t), of: end.width)
        let low = HoyEase.mix(from.minY, end.minY, t) + room * scale
        return t == 1 ? 1 : HoyEase.span(title.ink(t).minY, low - room / 4, low)
    }

    /// Lo que se leería mal a medio camino: un texto fuera de la hoja que crece o encima de otro. Vacío, el viaje está limpio.
    func faults(to end: CGRect) -> [String] {
        var faults: [String] = []
        let days = trips.filter(\.isDay)
        for (index, one) in days.enumerated() { for two in days[(index + 1)...] where (one.isRead || two.isRead) && Self.crosses(one, two) { faults.append("\(one.id) cruza \(two.id)") } }
        if let ceiling, let title = trips.first(where: { $0.id.hasPrefix("t:") }), title.from.rect.minY < from.minY, !Self.stays(title, under: ceiling, from: from, end: end) { faults.append("\(title.id) sobre la ficha de arriba") }
        for step in 0...100 {
            let p = CGFloat(step) / 100, right = HoyEase.mix(from.maxX, end.maxX, p), left = HoyEase.mix(from.minX, end.minX, p)
            let read = trips.flatMap { trip in trip.reads(p).map { (id: trip.id, rect: $0) } }
            for bar in trips where bar.isInk {
                let center = bar.center(p), size = bar.size(p), box = CGRect(x: center.x, y: center.y - size.height / 2, width: size.width, height: size.height)
                for one in read where one.rect.insetBy(dx: 1, dy: 1).intersects(box) { faults.append("\(step) \(bar.id) detrás de \(one.id)") }
            }
            let low = HoyEase.mix(from.maxY, end.maxY, p)
            for line in trips where line.isLine && line.shapes(p).contains(where: { $0.maxY > low + 1 || $0.maxX > right + 1 || $0.minX < left - 1 }) { faults.append("\(step) \(line.id) se sale") }
            for one in read where one.rect.maxX > right + 1 || one.rect.minX < left - 1 { faults.append("\(step) \(one.id) se sale") }
            for (index, one) in read.enumerated() {
                for two in read[(index + 1)...] where one.id != two.id {
                    let shared = one.rect.intersection(two.rect)
                    if !shared.isNull, shared.width > 1, shared.height > 1 { faults.append("\(step) \(one.id) sobre \(two.id)") }
                }
            }
        }
        return faults
    }

    /// Lo que viaja en el encabezado va a su tamaño y la hoja crece más chica: la lista espera debajo de ello, sin quedar tapada.
    /// - Parameter onlyTitle: lo que va justo debajo del título solo lo espera a él.
    func push(_ p: CGFloat, end: CGRect, onlyTitle: Bool = false) -> CGFloat {
        guard let list else { return 0 }
        let t = min(1, max(0, p)), top = HoyEase.mix(from.minY, end.minY, t), scale = HoyPaneMotion.scale(HoyEase.mix(from.width, end.width, t), of: end.width)
        // También la barra de color, que cruza toda la hoja y es lo primero de la lista de un día.
        let over = trips.filter { onlyTitle ? $0.isTitle : $0.to.rect.maxY <= list + 1 || $0.isBar && $0.to.rect.width > end.width / 2 }.map { trip in
            trip.center(t).y + trip.size(t).height / 2 - top - (trip.to.rect.maxY - end.minY) * scale
        }.max() ?? 0
        return max(0, over) / scale
    }

    /// Cuánto se ve el pie: nada mientras la orilla de la hoja lo cortaría.
    func foot(_ p: CGFloat, end: CGRect, air: CGFloat) -> CGFloat {
        let t = min(1, max(0, p)), scale = HoyPaneMotion.scale(HoyEase.mix(from.width, end.width, t), of: end.width)
        let room = HoyEase.mix(from.height, end.height, t), low = (end.height + push(t, end: end)) * scale
        return t == 1 || low <= room ? 1 : max(0, 1 - (low - room) / (air * scale))
    }

    /// Cuánto se corre lo de adentro de la hoja para compartir orilla con el título que viaja.
    func shift(_ p: CGFloat, scale: CGFloat, end: CGRect) -> CGFloat {
        guard let title = trips.first(where: { $0.id.hasPrefix("t:") || $0.id.hasPrefix("n:") }) else { return 0 }
        let t = min(1, max(0, p)), last = title.to.rect.minX - end.minX
        return HoyEase.mix(title.from.rect.minX - from.minX, last, t) - last * scale
    }
}

extension HoyJourney.Trip {
    /// Su tinta: las letras, la figura, o la línea punto por punto con su remate.
    func shapes(_ p: CGFloat) -> [CGRect] {
        guard case .trace(let trace) = to.look else { return covers(p) }
        let size = size(p), corner = CGPoint(x: center(p).x, y: center(p).y - size.height / 2)
        func box(_ at: CGPoint, _ radius: CGFloat) -> CGRect { CGRect(x: corner.x + at.x - radius, y: corner.y + at.y - radius, width: 2 * radius, height: 2 * radius) }
        return (0...16).map { box(trace.place(at: CGFloat($0) / 16, in: size), 1) } + [box(trace.place(trace.points.count - 1, in: size), trace.dot)]
    }
}

#if DEBUG
/// Lo que no viaja mientras crece una hoja: lo que sigue en la página y lo que entra con la hoja. Solo para las pruebas (`-cenitRevisaViaje`).
struct HoyQuiet {
    var outside: [String: CGRect] = [:]
    var inside: [(rect: CGRect, waits: HoyWaits)] = []
    /// Los días que no viajan: los que se quedan en la ficha, en la pantalla, y los que se quedan en la hoja, en su lugar de adentro.
    var tileDays: [String: CGRect] = [:]
    var sheetDays: [String: CGRect] = [:]
}

extension HoyJourney {
    /// Todo lo que viaja, contra lo demás que viaja y contra lo quieto. Lo que ya se toca en reposo va junto por diseño.
    func crossings(to end: CGRect, quiet: HoyQuiet) -> [String] {
        // Cuadro por cuadro a 60 por segundo, al abrir y al cerrar: cuenta lo que se alcanza a ver, tres cuadros o más.
        let opening = (0...36).map { frame in
            let turn = Double(frame) / 60 * 2 * .pi / 0.4
            return CGFloat(1 - (1 + turn) * exp(-turn))
        }
        let steps = opening + opening.map { 1 - $0 } + [0, 1], still = steps.count - 2, open = steps.count - 1, shapes = trips.map { trip in steps.map { trip.shapes($0) } }
        var found: [String] = []
        func overlap(_ one: [CGRect], _ two: [CGRect], past least: CGFloat = 1) -> CGRect? {
            for a in one { for b in two { let shared = a.intersection(b); if !shared.isNull, shared.width > least, shared.height > least { return shared } } }
            return nil
        }
        func note(_ name: String, _ hits: [(step: Int, shared: CGRect)]) {
            let up = hits.filter { $0.step < opening.count }.count, down = hits.filter { $0.step >= opening.count && $0.step < still }.count
            guard max(up, down) >= 3 else { return }
            let width = hits.map(\.shared.width).max() ?? 0, height = hits.map(\.shared.height).max() ?? 0
            found.append("\(name): \(up) cuadros al abrir y \(down) al cerrar (\(Int(width.rounded())) × \(Int(height.rounded())))")
        }
        for one in trips.indices {
            for two in trips.indices where two > one {
                // Dos colores sin letras (los días de tu semana, que pasan de renglón a lista) no tapan nada que se lea.
                guard trips[one].isRead || trips[two].isRead, overlap(shapes[one][still], shapes[two][still]) == nil, overlap(shapes[one][open], shapes[two][open]) == nil else { continue }
                note("\(trips[one].id) con \(trips[two].id)", steps.indices.compactMap { step in overlap(shapes[one][step], shapes[two][step]).map { (step, $0) } })
            }
            for (name, place) in quiet.outside {
                // Una línea sin letras sobre el fondo de otra ficha: cuenta desde cuatro puntos, que es lo que se alcanza a ver.
                let hasLetters = trips[one].isRead || !(name.hasPrefix("ficha ") || name.contains("/l:"))
                note("\(trips[one].id) sobre \(name)", steps.indices.compactMap { step in
                    let p = steps[step], sheet = CGRect(x: HoyEase.mix(from.minX, end.minX, p), y: HoyEase.mix(from.minY, end.minY, p), width: HoyEase.mix(from.width, end.width, p), height: HoyEase.mix(from.height, end.height, p))
                    let bare = shapes[one][step].filter { !sheet.insetBy(dx: -1, dy: -1).contains($0.intersection(place)) }
                    return overlap(bare, [place], past: hasLetters ? 1 : 4).map { (step, $0) }
                })
            }
            for (name, place) in quiet.tileDays {
                note("\(trips[one].id) sobre \(name), que se queda en la ficha", steps.indices.compactMap { step in
                    let p = steps[step], shown = (1 - HoyEase.span(p, HoyPaneMotion.covers, HoyPaneMotion.covers + HoyPaneMotion.fades)) * Self.shows(p, past: rests)
                    return shown < 0.05 ? nil : overlap(shapes[one][step], [place]).map { (step, $0) }
                })
            }
            for (name, rect) in quiet.sheetDays {
                note("\(trips[one].id) sobre \(name), que se queda en la hoja", steps.indices.compactMap { step in
                    let p = steps[step], scale = HoyPaneMotion.scale(HoyEase.mix(from.width, end.width, p), of: end.width)
                    let place = CGRect(x: HoyEase.mix(from.minX, end.minX, p) + shift(p, scale: scale, end: end) + rect.minX * scale, y: HoyEase.mix(from.minY, end.minY, p) + (rect.minY + push(p, end: end)) * scale,
                                       width: rect.width * scale, height: rect.height * scale)
                    return HoyEase.span(p, HoyPaneMotion.content.0, HoyPaneMotion.content.1) < 0.05 ? nil : overlap(shapes[one][step], [place]).map { (step, $0) }
                })
            }
            for item in quiet.inside {
                let enters = (clears(item.rect, waits: item.waits) ?? HoyPaneMotion.content.0) + HoyPaneMotion.clearing / 2
                func place(_ p: CGFloat) -> CGRect {
                    let scale = HoyPaneMotion.scale(HoyEase.mix(from.width, end.width, p), of: end.width), down = push(p, end: end, onlyTitle: item.waits == .title)
                    return CGRect(x: HoyEase.mix(from.minX, end.minX, p) + shift(p, scale: scale, end: end) + item.rect.minX * scale, y: HoyEase.mix(from.minY, end.minY, p) + (item.rect.minY + down) * scale,
                                  width: item.rect.width * scale, height: item.rect.height * scale).insetBy(dx: 0, dy: 2)
                }
                guard overlap(shapes[one][open], [place(1)]) == nil else { continue }
                note("\(trips[one].id) sobre lo de adentro en \(Int(item.rect.minX)), \(Int(item.rect.minY))", steps.indices.compactMap { step in steps[step] < enters ? nil : overlap(shapes[one][step], [place(steps[step])]).map { (step, $0) } })
            }
        }
        return found.sorted()
    }
}

extension HoyBoard {
    /// Los tableros de la página y lo demás que se queda en ella.
    static let pages = NSHashTable<HoyBoard>.weakObjects()
    static var still: [String: CGRect] = [:]

    /// Las fichas y piezas de este tablero que no salen de viaje, en la pantalla.
    func quiet(around from: CGRect, moving: Set<Name>) -> [String: CGRect] {
        var all: [String: CGRect] = [:]
        for (id, tile) in tiles {
            let rect = tile.rect.offsetBy(dx: onScreen.x, dy: onScreen.y)
            guard !from.insetBy(dx: -2, dy: -2).contains(rect), !rect.insetBy(dx: -2, dy: -2).contains(from) else { continue }
            all["ficha \(id)"] = rect
        }
        for (name, piece) in pieces where !moving.contains(name) {
            let rect = piece.rect.offsetBy(dx: onScreen.x, dy: onScreen.y)
            if !from.contains(CGPoint(x: rect.midX, y: rect.midY)) { all["\(name.tile)/\(name.key)"] = rect }
        }
        return all
    }
}
#endif

extension View {
    /// Algo de la página que no es ficha y sobre lo que nada debe pasar. Solo se mide en las pruebas.
    @ViewBuilder
    func hoyStill(_ name: String) -> some View {
        #if DEBUG
        onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: {
            // En su orilla se asoma la foto del día que sigue, sin letras: ahí la primera letra de un título puede pasar un cuadro.
            HoyBoard.still[name] = CGRect(x: $0.minX, y: $0.minY, width: $0.width - HoyBoard.apart, height: $0.height)
        }
        #else
        self
        #endif
    }
}

/// Los tramos en que se ve cada cosa mientras crece una hoja.
enum HoyPaneMotion {
    /// Qué tan chico se ve lo de adentro mientras la hoja crece.
    static func scale(_ width: CGFloat, of full: CGFloat) -> CGFloat { full > 0 ? min(1, max(0.55, width / full)) : 1 }
    /// El fondo de la hoja ya tapó a su ficha.
    static let covers: CGFloat = 0.06
    /// Lo que tarda la ficha en irse debajo de él.
    static let fades: CGFloat = 0.03
    /// Lo de adentro de la hoja, y lo que llega al final (lo que las piezas cruzan de camino).
    static let content: (CGFloat, CGFloat) = (0.2, 0.6)
    static let late: (CGFloat, CGFloat) = (0.9, 1)
    /// Lo que algo cruza de camino entra en cuanto queda libre, en este tramo y nunca después de `latest`.
    static let clearing: CGFloat = 0.06
    static let latest: CGFloat = 0.94
    /// Un texto distinto cambia de golpe: dos nombres nunca se leen a la vez.
    static let swapAt: CGFloat = 0.06
    static let latestSwap: CGFloat = 0.4
    static func leaves(_ p: CGFloat, swaps: CGFloat) -> CGFloat { 1 - HoyEase.span(p, swaps - 0.045, swaps) }
    static func enters(_ p: CGFloat, swaps: CGFloat) -> CGFloat { HoyEase.span(p, swaps, swaps + 0.06) }
    /// Soltar: a qué velocidad y en qué punto se cierra, y desde qué velocidad hacia arriba se queda.
    static let closeSpeed: CGFloat = 550
    static let closeAt: CGFloat = 0.7
    static let keepSpeed: CGFloat = -200

    /// Lo que la trae corrida el dedo. Se acaba antes de que la hoja se vuelva transparente: llega derecha a su ficha y no le pasa por
    /// encima a la de al lado.
    static func pull(_ pull: CGFloat, p: CGFloat, dropped: CGFloat?) -> CGFloat {
        guard let dropped, dropped > 0 else { return pull }
        return pull * HoyEase.span(p, min(covers * 1.5, dropped * 0.6), dropped)
    }

    static func closes(p: CGFloat, speed: CGFloat) -> Bool { speed > closeSpeed || (p < closeAt && speed > keepSpeed) }
}

/// Una pieza a medio camino.
struct HoyFlier: View, Animatable {
    var p: CGFloat
    var pull: CGFloat
    let dropped: CGFloat?
    let trip: HoyJourney.Trip

    nonisolated var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(p, pull) }
        set { p = newValue.first; pull = newValue.second }
    }

    var body: some View {
        let center = trip.center(p), size = trip.size(p)
        Group {
            switch (trip.from.look, trip.to.look) {
            case (.words(let a), .words(let b)): words(a, b, center: center, size: size)
            case (.figure(let a), .figure(let b)):
                HoyFigureView(figure: figure(a, b)).frame(width: max(0, size.width), height: max(0, size.height)).offset(x: center.x, y: center.y - size.height / 2)
            case (.trace(let a), .trace(let b)):
                HoyTraceView(trace: trace(a, b)).frame(width: max(0, size.width), height: max(0, size.height)).offset(x: center.x, y: center.y - size.height / 2)
            default: EmptyView()
            }
        }
        .opacity(Double(HoyEase.mix(trip.starts, 1, HoyEase.span(p, 0, HoyPaneMotion.content.0))))
        .opacity(Double(HoyEase.mix(1, trip.lands, HoyEase.span(p, HoyPaneMotion.content.1, 1))))
        .offset(y: HoyPaneMotion.pull(pull, p: p, dropped: dropped))
    }

    private var share: CGFloat { min(1, max(0, p)) }

    @ViewBuilder
    private func words(_ a: HoyWords, _ b: HoyWords, center: CGPoint, size: CGSize) -> some View {
        let changes = trip.changes
        let hides = trip.passes.map { max(1 - HoyEase.span(p, 0, 0.028), HoyEase.span(p, $0, $0 + 0.1)) } ?? 1
        if changes {
            word(a, natural: trip.from.natural, center: center, size: size).opacity(Double(hides * HoyPaneMotion.leaves(p, swaps: trip.swaps)))
        }
        word(inked(b, from: a.ink), natural: trip.to.natural, center: center, size: size).opacity(Double(hides * (changes ? HoyPaneMotion.enters(p, swaps: trip.swaps) : 1)))
    }

    /// El color cambia de camino.
    private func inked(_ words: HoyWords, from ink: Color) -> HoyWords {
        var words = words
        if ink != words.ink { words.ink = ink.mix(with: words.ink, by: share, in: .device) }
        return words
    }

    private func word(_ words: HoyWords, natural: CGSize, center: CGPoint, size: CGSize) -> some View {
        let scale = trip.wordScale(natural, in: size)
        // La fila conserva sus saltos de línea y la hoja su ajuste de título.
        let width = trip.isRoutineName ? natural.width : natural.width + 1
        let shrink = trip.isRoutineName ? (words.lines == 1 ? CenitShrink.tight : 1) : CenitShrink.last
        return HoyWordsView(words: words).minimumScaleFactor(shrink).frame(width: width, alignment: .leading).fixedSize()
            .scaleEffect(scale, anchor: .topLeading)
            .offset(x: center.x, y: center.y - natural.height * scale / 2)
    }

    private func figure(_ a: HoyFigure, _ b: HoyFigure) -> HoyFigure {
        func mixed(_ a: Color?, _ b: Color?) -> Color? {
            guard let a, let b, a != b else { return b ?? (share < 0.5 ? a : nil) }
            return a.mix(with: b, by: share, in: .device)
        }
        let size = trip.size(p), round = min(size.width, size.height) / 2
        return HoyFigure(fill: mixed(a.fill, b.fill), stroke: mixed(a.stroke, b.stroke), line: HoyEase.mix(a.line, b.line, share),
                         radius: HoyEase.mix(min(a.radius ?? round, round), min(b.radius ?? round, round), share), cover: b.cover ?? a.cover,
                         share: HoyEase.mix(a.share, b.share, share), shareFill: b.shareFill ?? a.shareFill, face: face(a.face, b.face))
    }

    /// El número se ve todo el camino. Lo que solo está en un lado (el mes, o el número al abrir ese día) se funde.
    private func face(_ a: HoyDayFace?, _ b: HoyDayFace?) -> HoyDayFace? {
        guard var face = b ?? a else { return nil }
        if a == nil || b == nil { face.share = a == nil ? HoyEase.span(p, 1 - HoyPaneMotion.content.0, 1) : 1 - HoyEase.span(p, 0, HoyPaneMotion.content.0) }
        guard let a, let b else { return face }
        face.month = b.month ?? a.month
        if a.month != b.month { face.monthShare = b.month == nil ? 1 - share : share }
        if a.ink != b.ink { face.ink = a.ink.mix(with: b.ink, by: share, in: .device) }
        return face
    }

    private func trace(_ a: HoyTrace, _ b: HoyTrace) -> HoyTrace {
        var trace = b
        if a.points.count == b.points.count { trace.points = zip(a.points, b.points).map { CGPoint(x: HoyEase.mix($0.x, $1.x, share), y: HoyEase.mix($0.y, $1.y, share)) } }
        trace.width = HoyEase.mix(a.width, b.width, share)
        trace.dot = HoyEase.mix(a.dot, b.dot, share)
        let grown = HoyEase.span(p, HoyPaneMotion.content.0, HoyPaneMotion.content.1)
        for index in trace.marks.indices { trace.marks[index].radius *= grown; trace.marks[index].edge *= grown }
        return trace
    }
}
