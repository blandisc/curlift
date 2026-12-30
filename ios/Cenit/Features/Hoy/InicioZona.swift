import SwiftUI
import CenitCore
import CenitDesign

// La zona de abajo de las tarjetas: contraída es una franja con tres dibujos; extendida, cada dibujo crece desde su lugar
// hasta ser su ficha. Todo sale de un número, `p`: por eso sigue al dedo y se puede regresar a la mitad.

struct HoyZone: View {
    let facts: HoyFacts
    let motion: HoyModeMotion
    /// Soltar la franja: a dónde va.
    let onMode: (Bool) -> Void

    @Environment(\.hoyStage) private var stage
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .footnote) private var letter: CGFloat = 1
    @State private var board = HoyBoard()
    @State private var longestName: CGFloat = 0
    @State private var names: CGFloat = 0
    @State private var numbers: CGFloat = 0
    /// Récord recién roto: la línea sube del peso de antes (0) al de hoy (1).
    @State private var grow: CGFloat = 1
    @State private var scrub = HoyScrub()

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                HoyZoneList(facts: facts, extended: extended, onOpen: open).id(extended).transition(.opacity)
            } else {
                ZStack(alignment: .top) {
                    HoyZoneStage(p: motion.p, grow: grow, at: scrub.at, on: scrub.on, scrubbed: scrub.id, facts: facts, plan: plan, longestName: longestName, names: names, numbers: numbers,
                                 extended: extended, shown: motion.shown, onOpen: open, onScrub: scrubbing)
                        // Con Reducir movimiento un modo se funde en el otro y nada se mueve.
                        .id(reduceMotion && extended)
                        .transition(.opacity)
                }
                .frame(maxWidth: .infinity, minHeight: HoyZonePlan.least, alignment: .top)
                .background(alignment: .topLeading) { measures }
                .gesture(HoyModePan(isOn: !extended, onlyDown: true, onChange: { motion.hold($0, from: $1, screen: $2) }, onEnd: { released($0) }))
                .task(id: facts.panorama.marks.first?.points.last?.date) { await celebrate() }
            }
        }
        .hoyBoard(board)
        // Un paso por sesión, no por punto de la pantalla.
        .sensoryFeedback(.selection, trigger: scrub.step) { _, new in new != nil }
    }

    private var extended: Bool { motion.isExtended }

    private var plan: HoyZonePlan {
        HoyZonePlan(unit: min(HoyZonePlan.maxUnit, max(1, letter)), marks: facts.panorama.marks.count, weeks: facts.panorama.weeks.count,
                    hasSeries: !facts.muscles.isEmpty, hasDone: facts.series.done > 0)
    }

    /// Lo que miden los nombres y los números de Tus marcas: la línea va justo en medio.
    private var measures: some View {
        ZStack {
            VStack {
                ForEach(facts.panorama.marks) { mark in
                    HoyWordsView(words: HoyWords(text: mark.short, style: .supporting))
                }
            }
            .fixedSize()
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { longestName = $0 }
            VStack {
                ForEach(facts.panorama.marks) { mark in
                    Text(verbatim: facts.when(mark)).cenitFont(.meta, weight: .semibold)
                }
            }
            .fixedSize()
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { names = $0 }
            VStack {
                ForEach(facts.panorama.marks) { mark in
                    HoyWordsView(words: .number(mark.number(mark.last), mark.symbol, style: .dataNumber))
                    HoyWordsView(words: .change(mark.change(to: mark.last), mark))
                }
            }
            .fixedSize()
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { numbers = $0 }
        }
        .hidden()
        .accessibilityHidden(true)
    }

    /// Dos toques seguidos, o uno mientras cambia de modo o se recorre una gráfica, no abren dos cosas.
    private func open(_ route: HoyRoute, _ tile: String) {
        guard !motion.isBusy, scrub.id == nil else { return }
        Self.present(route, stage: stage, board: board, tile: tile)
    }

    static func present(_ route: HoyRoute, stage: HoyStage?, board: HoyBoard, tile: String) {
        guard let stage else { return }
        if case .day(let date) = route, let day = stage.facts?.week.first(where: { $0.date == date }), case .open = day.state {
            stage.finish { stage.actions.show(date) }
        } else {
            stage.open(route, from: board, tile: tile)
        }
    }

    private func released(_ velocity: CGFloat) {
        if let extended = motion.release(velocity: velocity) { onMode(extended) }
    }

    // MARK: El dedo en una gráfica

    private func scrubbing(_ id: String, _ trace: HoyTrace, _ at: CGFloat?) {
        guard let at else { return letGo() }
        guard !motion.isBusy else { return }
        if scrub.id != id { scrub = HoyScrub(id: id, at: 1, on: 0, step: trace.points.count - 1) }
        let step = trace.nearest(at)
        if step != scrub.step { scrub.step = step }
        withAnimation(reduceMotion ? nil : HoyScrub.follow) { scrub.at = min(1, max(0, at)); scrub.on = 1 }
    }

    /// El punto regresa a hoy por la misma línea y el número con él.
    private func letGo() {
        guard let id = scrub.id else { return }
        scrub.turn += 1
        let turn = scrub.turn
        withAnimation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion), completionCriteria: .logicallyComplete) {
            scrub.at = 1
            scrub.on = 0
        } completion: {
            if scrub.id == id, scrub.turn == turn, scrub.on == 0 { scrub = HoyScrub() }
        }
    }

    // MARK: El récord de hoy

    private func celebrate() async {
        guard let mark = facts.panorama.marks.first, let last = mark.points.last, mark.points.count > 1, mark.isRecordToday(facts.now), !reduceMotion,
              CenitOnce.first("inicio.marca", period: "\(mark.id)|\(Int(last.date.timeIntervalSince1970))") else { return }
        grow = 0
        do { try await Task.sleep(for: Self.wait) } catch { grow = 1; return }
        withAnimation(CenitMotion.settle) { grow = 1 } // diseño: libre — con Reducir movimiento no se llega aquí
    }

    static let wait = Duration.milliseconds(500)
}

/// El punto que sigue al dedo por encima de una línea.
struct HoyScrub: Equatable {
    /// La gráfica que se recorre; nil si ninguna.
    var id: String?
    /// En qué parte del ancho va (0 a 1).
    var at: CGFloat = 1
    /// Qué tan puesto está el dedo.
    var on: CGFloat = 0
    /// La sesión más cercana al dedo.
    var step: Int?
    var turn = 0

    /// Pegado al dedo, sin brincar al ponerlo.
    static let follow = Animation.interactiveSpring(response: 0.16, dampingFraction: 1) // diseño: libre — sigue al dedo
}

// MARK: - Cada cosa en su lugar

/// Un lugar en la zona: su esquina, cuánto se corre de su propio ancho (1 la pega a la derecha), su tamaño y lo más que puede medir.
struct HoySpot: Equatable {
    var x: CGFloat = 0
    var y: CGFloat = 0
    var end: CGFloat = 0
    var scale: CGFloat = 1
    var width: CGFloat?
    var height: CGFloat?
}

private struct HoySpotKey: LayoutValueKey { static let defaultValue = HoySpot() }

/// Pone cada pieza en su lugar, midiéndola: un número pasa de estar pegado a la izquierda a estarlo a la derecha sin brincar.
struct HoySpots: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { proposal.replacingUnspecifiedDimensions() }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for view in subviews {
            let spot = view[HoySpotKey.self], proposal = ProposedViewSize(width: spot.width, height: spot.height)
            let width = spot.end == 0 ? 0 : view.sizeThatFits(proposal).width * spot.scale
            view.place(at: CGPoint(x: bounds.minX + spot.x - width * spot.end, y: bounds.minY + spot.y), anchor: .topLeading, proposal: proposal)
        }
    }
}

extension View {
    /// - Parameter fits: lo más que puede medir en la pantalla, ya encogido.
    func hoySpot(x: CGFloat, y: CGFloat, end: CGFloat = 0, scale: CGFloat = 1, fits: CGFloat? = nil) -> some View {
        scaleEffect(scale, anchor: .topLeading).layoutValue(key: HoySpotKey.self, value: HoySpot(x: x, y: y, end: end, scale: scale, width: fits.map { max(1, $0 / scale) }))
    }

    func hoySpot(_ rect: CGRect) -> some View {
        layoutValue(key: HoySpotKey.self, value: HoySpot(x: rect.minX, y: rect.minY, width: max(0, rect.width), height: max(0, rect.height)))
    }
}

/// Los colores que solo usa esta zona: los del diseño.
enum HoyInk {
    static var done: Color { CenitColor.Topic.muscles.color }
    /// Las series que faltan: el mismo verde, casi apagado.
    static var ahead: Color { CenitColor.Topic.musclesAhead.color }
    static var weight: Color { CenitColor.Topic.body.color }
}

/// Un solo tamaño por columna. Al llegar al mínimo, se presta espacio de la gráfica para dos líneas.
struct HoyMarkNames {
    let scale: CGFloat
    let width: CGFloat
    let wraps: Bool

    init(longest: CGFloat, available: CGFloat, limit: CGFloat) {
        scale = max(CenitShrink.standard, min(1, available / max(1, longest)))
        wraps = longest * scale > available + 0.5
        width = wraps ? max(available, min(limit, ceil(longest * scale * 2 / 3))) : available
    }
}

// MARK: - La zona dibujada

/// Lee `p` en cada cuadro y acomoda todo: nada se vuelve a calcular, solo cambia de lugar.
struct HoyZoneStage: View, Animatable {
    var p: CGFloat
    var grow: CGFloat
    var at: CGFloat
    var on: CGFloat
    let scrubbed: String?
    let facts: HoyFacts
    private(set) var plan: HoyZonePlan
    let longestName: CGFloat
    let names: CGFloat
    let numbers: CGFloat
    let extended: Bool
    let shown: HoyModeMotion.Shown
    let onOpen: (HoyRoute, String) -> Void
    let onScrub: (String, HoyTrace, CGFloat?) -> Void

    nonisolated var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, AnimatablePair<CGFloat, CGFloat>> {
        get { AnimatablePair(AnimatablePair(p, grow), AnimatablePair(at, on)) }
        set {
            p = newValue.first.first
            grow = newValue.first.second
            at = newValue.second.first
            on = newValue.second.second
            shown.p = p
        }
    }

    static let weightID = "peso"

    private var panorama: HoyPanorama { facts.panorama }
    private var unit: CGFloat { plan.unit }
    private var third: CGFloat { plan.third }
    /// Se ensancha; el texto de la franja baja a su lugar; lo que solo está en la franja se va; lo que solo está en la ficha llega.
    private var wide: CGFloat { HoyZonePlan.widened(p) }
    private var down: CGFloat { HoyEase.soft(HoyEase.span(p, 0, 0.35)) }
    private var leaving: CGFloat { 1 - HoyEase.span(p, 0, 0.19) }
    private var arriving: CGFloat { HoyEase.span(p, 0.62, 0.86) }
    /// Las líneas se apagan mientras los números las cruzan.
    private var crossing: CGFloat { 1 - 0.9 * HoyEase.span(p, 0.3, 0.42) * (1 - HoyEase.span(p, 0.62, 0.76)) }

    /// Con el dedo puesto, la línea completa se apaga y se ve la parte recorrida.
    private var dim: CGFloat { HoyEase.mix(1, HoyTraceFinger.dim, on) }

    /// El ancho es el del lugar donde está, siempre: medido y guardado, al cerrar el Duo la zona seguía midiendo lo de abierto y empujaba
    /// la página entera.
    var body: some View {
        GeometryReader { place in fitted(place.size.width).drawing }.frame(height: plan.boxes(p).height)
    }

    private func fitted(_ width: CGFloat) -> HoyZoneStage {
        var stage = self
        stage.plan.width = width
        return stage
    }

    @ViewBuilder
    private var drawing: some View {
        let _ = (shown.p = p)
        let box = plan.boxes(p), below = HoyEase.span(p, 0.45, 0.85)
        ZStack(alignment: .topLeading) {
            Group {
                if below > 0 {
                    plate(box.history).opacity(below)
                    plate(box.series).opacity(below)
                }
                plate(box.weight, corners: corners(right: true))
                plate(box.week, corners: corners())
                plate(box.marks, corners: corners(left: true))
                if below > 0 {
                    history(box.history).environment(\.hoyTile, "history").opacity(below).hoyAway("history")
                    series(box.series).environment(\.hoyTile, "series").opacity(below).hoyAway("series")
                    titles(box).opacity(HoyEase.span(p, 0.5, 0.8))
                }
                weight(box.weight).environment(\.hoyTile, "weight").hoyAway("weight")
                week(box.week).environment(\.hoyTile, "week").hoyAway("week")
                marks(box.marks)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            hits(box)
        }
        .frame(width: plan.width, height: box.height, alignment: .topLeading)
    }

    // MARK: Los marcos

    private static let all = RectangleCornerRadii(topLeading: CenitRadius.card, bottomLeading: CenitRadius.card, bottomTrailing: CenitRadius.card, topTrailing: CenitRadius.card)

    /// Pegadas son una sola franja; al separarse, cada una redondea sus cuatro esquinas.
    private func corners(left: Bool = false, right: Bool = false) -> RectangleCornerRadii {
        let inner = CenitRadius.card * HoyEase.soft(HoyEase.span(p, 0, 0.22)) // diseño: libre — la curva de siempre, conforme se separan
        return RectangleCornerRadii(topLeading: left ? CenitRadius.card : inner, bottomLeading: left ? CenitRadius.card : inner,
                                    bottomTrailing: right ? CenitRadius.card : inner, topTrailing: right ? CenitRadius.card : inner)
    }

    private func plate(_ box: CGRect, corners: RectangleCornerRadii = all) -> some View {
        let shape = UnevenRoundedRectangle(cornerRadii: corners, style: .continuous)
        return shape.fill(LinearGradient(colors: [CenitColor.Stage.raisedTop.color, CenitColor.Stage.raisedBottom.color], startPoint: .top, endPoint: .bottom))
            .cenitRaisedShadow()
            .overlay { shape.strokeBorder(CenitColor.Stage.raisedOutline.color, lineWidth: CenitStroke.separator) }
            .frame(width: max(0, box.width), height: max(0, box.height))
            .offset(x: box.minX, y: box.minY)
    }

    /// Una capa de piezas, contadas desde la esquina de su ficha.
    private func layer<Content: View>(_ box: CGRect, @ViewBuilder _ content: () -> Content) -> some View {
        HoySpots { content() }
            .lineLimit(1).minimumScaleFactor(CenitShrink.number)
            .frame(width: max(0, box.width), height: max(0, box.height))
            .offset(x: box.minX, y: box.minY)
    }

    // MARK: Tus marcas

    @ViewBuilder
    private func marks(_ box: CGRect) -> some View {
        let all = panorama.marks, top = max(1, all.map(\.spread).max() ?? 1)
        if all.isEmpty {
            layer(box) {
                Text("Tus marcas").cenitFont(.supporting, weight: .semibold).foregroundStyle(CenitColor.label)
                    // Extendida, su nombre ya es el de la sección.
                    .opacity(leaving).hoySpot(x: HoyEase.mix(14, 16, down), y: 9 * unit, scale: Self.small)
                CenitEmptyNote(Text(verbatim: HoyEmpty.marks)).lineLimit(3)
                    .hoySpot(x: HoyEase.mix(14, 16, down), y: HoyEase.mix(34, 18, down) * unit, scale: HoyEase.mix(Self.smallNote, 1, down), fits: box.width - 28)
            }
        } else {
            ForEach(Array(all.enumerated()), id: \.element.id) { index, mark in
                if index == 0 || arriving > 0.01 { lane(index, mark, box, top: top).transition(.identity) }
            }
        }
    }

    /// 13 en la franja, 15 en la ficha.
    private static let small: CGFloat = 13 / 15
    private static let smallNumber: CGFloat = 22 / 28
    private static let smallNote: CGFloat = 12 / 13

    private var column: HoyMarkNames {
        let gap = CenitSpacing.group
        let limit = plan.width - numbers - 3 * HoyZonePlan.side - 20 - gap
        return HoyMarkNames(longest: longestName, available: plan.width * 0.36, limit: limit)
    }

    /// Dónde va la línea de un ejercicio, contando desde la esquina de la ficha. `spread` es lo que abarcan sus sesiones.
    private func line(_ index: Int, _ mark: HoyLiftMark, width: CGFloat, top: CGFloat) -> CGRect {
        let mix = HoyEase.mix, y = laneTop(index), left = HoyZonePlan.side + min(max(names, longestName), column.width) + HoyZonePlan.side
        let right = max(left + 1, width - HoyZonePlan.side - numbers - 20)
        guard index > 0 else {
            let x = mix(14, left, wide), end = max(x + 1, mix(third - 17, right, wide)), base = mix(44 * unit, y + 57 * unit, wide), high = mix(31 * unit, y + 21 * unit, wide)
            return mark.lineFrame(in: CGRect(x: x, y: high, width: end - x, height: base - high), scale: Double(mix(CGFloat(mark.spread), top, wide)))
        }
        return mark.lineFrame(in: CGRect(x: left, y: y + 21 * unit, width: right - left, height: 36 * unit), scale: Double(top))
    }

    private func laneTop(_ index: Int) -> CGFloat { 4 * unit + plan.lane * CGFloat(index) }

    /// Lo de hoy, o lo de antes mientras la línea todavía sube.
    private func isWaiting(_ mark: HoyLiftMark) -> Bool { grow < 0.92 && mark.points.count > 1 && mark.isRecordToday(facts.now) }

    private func trace(_ index: Int, _ mark: HoyLiftMark) -> HoyTrace {
        let rises = index == 0 && grow < 1 && mark.points.count > 1 && mark.isRecordToday(facts.now)
        let last = rises ? mark.points[mark.points.count - 2].value + (mark.last - mark.points[mark.points.count - 2].value) * Double(grow) : nil
        return HoyTrace(mark.places(last: last), ink: mark.type.color, dot: index == 0 ? HoyEase.mix(2.75, 4, p) : 4)
    }

    private struct Said { var number: String, change: String?, note: String, isGold: Bool }

    /// Lo que dice un ejercicio: su último día o el que está bajo el dedo.
    private func said(_ mark: HoyLiftMark, _ trace: HoyTrace) -> Said {
        if scrubbed == mark.id {
            let point = mark.points[min(mark.points.count - 1, trace.nearest(at))], isLast = point.date == mark.points.last?.date
            let day = isLast && !point.isRecord ? String(localized: "Última vez", comment: "Tus marcas, al recorrer la gráfica: la sesión más reciente") : facts.short(point.date)
            let note = point.isRecord && p > 0.5 ? String(localized: "Récord \(day)", comment: "Tus marcas, bajo el nombre: Récord hoy, Récord 12 dic") : day.sentenceCased
            return Said(number: mark.number(point.value), change: mark.changed(to: point.value) == nil ? nil : mark.change(to: point.value), note: note, isGold: false)
        }
        let value = isWaiting(mark) ? mark.points[mark.points.count - 2].value : mark.last
        return Said(number: mark.number(value), change: mark.changed(to: value) == nil ? nil : mark.change(to: value), note: facts.when(mark),
                    isGold: facts.isLatest(facts.records(mark.id).first) && !isWaiting(mark))
    }

    private func lane(_ index: Int, _ mark: HoyLiftMark, _ box: CGRect, top: CGFloat) -> some View {
        let mix = HoyEase.mix, y = laneTop(index), isFirst = index == 0, q = isFirst ? wide : 1, k = isFirst ? down : 1
        let trace = trace(index, mark), said = said(mark, trace), line = line(index, mark, width: box.width, top: top), right = box.width - HoyZonePlan.side
        let shows = isFirst ? 1 : arriving, isScrubbed = scrubbed == mark.id
        return layer(box) {
            if !isFirst {
                Rectangle().fill(CenitColor.separator).hoySpot(CGRect(x: HoyZonePlan.side, y: y, width: box.width - 2 * HoyZonePlan.side, height: CenitStroke.separator)) // diseño: libre — la raya entre renglones
            }
            if !mark.isSingle { HoyShared("l:\(mark.id)", .trace(trace)).opacity(isScrubbed ? dim : isFirst ? crossing : 1).hoySpot(line) }
            if isScrubbed { HoyTraceFinger(trace: trace, at: at, on: on, reach: mix(3, 8, p)).hoySpot(line) }
            HoyShared("n:\(mark.id)", HoyWords(text: mark.short, style: .supporting, lines: q == 1 ? 2 : 1))
                .minimumScaleFactor(q == 1 ? 1 : CenitShrink.standard)
                .hoySpot(x: mix(14, 16, q), y: mix(9 * unit, y + (column.wraps ? 9 : 17) * unit, k),
                         scale: mix(Self.small, column.scale, k), fits: mix(third - 24, column.width, q))
            HoyShared("k:\(mark.id)", .number(said.number, mark.symbol, style: .dataNumber))
                .minimumScaleFactor(CenitShrink.last)
                .hoySpot(x: mix(14, right, q), y: mix(48 * unit, y + 10 * unit, q), end: q, scale: mix(Self.smallNumber, 1, k), fits: mix(third - 20, plan.width * 0.4, q))
            if arriving > 0.01 {
                Text(verbatim: said.note).cenitFont(.meta, weight: said.isGold ? .semibold : .regular).foregroundStyle(said.isGold ? CenitColor.Topic.record : CenitColor.secondaryLabel)
                    .opacity(arriving).hoySpot(x: HoyZonePlan.side, y: y + (column.wraps ? 45 : 39) * unit, fits: column.width)
                HoyShared("g:\(mark.id)", .change(said.change ?? mark.change(to: mark.first), mark))
                    .opacity(arriving).hoySpot(x: right, y: y + 43 * unit, end: 1)
            }
            if isFirst, p < 0.13 { stripNote(mark, said).opacity(1 - HoyEase.span(p, 0, 0.13)).hoySpot(x: 14, y: 76 * unit, scale: Self.smallNote, fits: third - 22) }
        }
        .opacity(shows)
        .environment(\.hoyTile, "mark:\(mark.id)")
        .hoyAway("mark:\(mark.id)", "marks")
    }

    /// Bajo el número de la franja: «Récord hoy» o lo que cambió.
    private func stripNote(_ mark: HoyLiftMark, _ said: Said) -> some View {
        let isRecord = mark.isRecordToday(facts.now) && !isWaiting(mark) && scrubbed != mark.id
        let change = isWaiting(mark) ? mark.changed(to: mark.points[mark.points.count - 2].value) : mark.changed(to: mark.last)
        let text = scrubbed == mark.id || isRecord ? said.note : mark.isSingle ? mark.change(to: mark.last) : [change ?? String(localized: "Igual", comment: "Tus marcas: el peso no cambió"), panorama.sinceMonth].joined(separator: " ")
        return Text(verbatim: text).cenitFont(.meta, weight: isRecord ? .semibold : .regular, numeric: true).foregroundStyle(isRecord ? CenitColor.Topic.record : CenitColor.secondaryLabel)
    }

    // MARK: Tu semana

    private func week(_ box: CGRect) -> some View {
        let strip = panorama.stripSaid, said = facts.said, room = box.width - 28, header = HoyEase.span(p, 0.2, 0.4)
        return layer(box) {
            if leaving > 0.01 {
                if panorama.isEmpty {
                    CenitEmptyNote(Text(verbatim: HoyEmpty.days)).lineLimit(3).opacity(leaving).hoySpot(x: 14, y: 52 * unit, scale: Self.smallNote, fits: third - 22)
                } else {
                    HoyWordsView(words: .number(strip.number.formatted(), strip.unit, style: .dataNumber)).opacity(leaving).hoySpot(x: 14, y: 47 * unit, scale: Self.smallNumber, fits: third - 20)
                    Text(verbatim: strip.detail).cenitText(.meta).opacity(leaving).hoySpot(x: 14, y: 76 * unit, scale: Self.smallNote, fits: third - 22)
                }
            }
            if header > 0.01 {
                HoyShared("t:sem", HoyWords(text: String(localized: "Tu semana"), style: .supporting)).opacity(header).hoySpot(x: 16, y: 17 * unit, fits: room - 24)
                chevron.opacity(header).hoySpot(x: box.width - HoyZonePlan.side, y: 20 * unit, end: 1)
                HoyShared("k:sem", .number(said.number, "", style: .dataNumber)).opacity(header).hoySpot(x: 16, y: 36 * unit, fits: room)
            }
            if arriving > 0.01 {
                HoyShared("s:sem", HoyWords(text: said.detail, style: .meta, weight: .regular, ink: CenitColor.secondaryLabel)).opacity(arriving).hoySpot(x: 16, y: 73 * unit, fits: room)
                if panorama.streak > 0 {
                    (panorama.streak == 1 ? Text("1 semana seguida") : Text("\(panorama.streak) semanas seguidas")).cenitText(.meta).opacity(arriving).hoySpot(x: 16, y: 164 * unit, fits: room)
                }
                ForEach(Array(facts.week.enumerated()), id: \.element.id) { index, day in
                    Text(verbatim: HoyData.dayInitial(day.date)).cenitFont(.chartLabel, weight: day.isToday ? .bold : .regular)
                        .foregroundStyle(day.isToday ? CenitColor.Progress.advance.color : CenitColor.secondaryLabel)
                        .opacity(arriving).hoySpot(x: 16 + step(box) * (CGFloat(index) + 0.5), y: 144 * unit, end: 0.5)
                }
            }
            dots(box)
        }
    }

    private func step(_ box: CGRect) -> CGFloat { (box.width - 2 * HoyZonePlan.side) / 7 }
    private static let dot: CGFloat = 4.8
    private static let tall: CGFloat = 44

    /// Los puntos de esta semana crecen y son sus días, altos; los de antes se quedan en la franja.
    @ViewBuilder
    private func dots(_ box: CGRect) -> some View {
        let mix = HoyEase.mix, weeks = Array(panorama.weeks.dropLast()) + [facts.week], last = weeks.count - 1, row = 6.8 * unit
        let flies = HoyEase.soft(HoyEase.span(p, 0.02, 0.4)), apart = (third - 28 - Self.dot) / 6, first = 45 * unit - CGFloat(weeks.count) * row
        ForEach(Array(weeks.enumerated()), id: \.offset) { index, week in
            if index == last || leaving > 0.01 {
                ForEach(Array(week.enumerated()), id: \.element.id) { column, day in
                    let isThis = index == last, t = isThis ? flies : 0
                    let x = mix(14 + Self.dot / 2 + apart * CGFloat(column), 16 + step(box) * (CGFloat(column) + 0.5), t), y = mix(first + row * (CGFloat(index) + 0.5), 117 * unit, t)
                    let size = day.isEmpty ? Self.dot : mix(Self.dot, max(Self.dot, min(20 * unit, step(box) - 3)), t), tall = day.isEmpty ? Self.dot : mix(Self.dot, Self.tall * unit, t)
                    HoyShared(HoyFigure.key(day.date), .figure(.day(day, line: mix(CenitStroke.outline, day.isToday ? CenitStroke.curve : CenitStroke.hairline, t))))
                        .opacity(isThis ? 1 : leaving)
                        .hoySpot(CGRect(x: x - size / 2, y: y - tall / 2, width: size, height: tall))
                }
            }
        }
    }

    private var chevron: some View { Image(systemName: "chevron.right").cenitIcon(.chevron).foregroundStyle(CenitColor.secondaryLabel) }

    // MARK: Tu peso

    /// La línea del peso, contando desde la esquina de su ficha.
    private func weightLine(_ weight: HoyWeeklyWeight, width: CGFloat) -> CGRect {
        let mix = HoyEase.mix, middle = mix(37.5, 124, wide) * unit, tall = mix(24, 46, wide) * unit * CGFloat((weight.high - weight.low) / max(HoyWeeklyWeight.least, weight.high - weight.low))
        let x = mix(14, 18, wide)
        return CGRect(x: x, y: middle - tall / 2, width: max(1, mix(third - 17, width - 20, wide) - x), height: tall)
    }

    private var weightTrace: HoyTrace? {
        facts.weight.map { HoyTrace($0.places, ink: HoyInk.weight, dot: HoyEase.mix(2.75, 4, p)) }
    }

    private func weight(_ box: CGRect) -> some View {
        let mix = HoyEase.mix, room = box.width - 28, x = mix(14, 16, down)
        return layer(box) {
            HoyShared("t:peso", HoyWords(text: String(localized: "Tu peso"), style: .supporting)).hoySpot(x: x, y: mix(9, 17, down) * unit, scale: mix(Self.small, 1, down), fits: room - 16)
            chevron.opacity(HoyEase.span(p, 0.4, 0.6)).hoySpot(x: box.width - HoyZonePlan.side, y: 20 * unit, end: 1)
            if let weight = facts.weight, let trace = weightTrace {
                let line = weightLine(weight, width: box.width), isScrubbed = scrubbed == Self.weightID, index = isScrubbed ? trace.nearest(at) : weight.weeks.count - 1
                if weight.weeks.count > 1 { HoyShared("l:peso", .trace(trace)).opacity(isScrubbed ? dim : crossing).hoySpot(line) }
                if isScrubbed { HoyTraceFinger(trace: trace, at: at, on: on, reach: mix(3, 8, p)).hoySpot(line) }
                HoyShared("k:peso", .number(MassText.number(weight.weeks[index].kilograms), MassText.symbol(), style: .dataNumber))
                    .minimumScaleFactor(CenitShrink.last)
                    .hoySpot(x: x, y: mix(47, 36, down) * unit, scale: mix(Self.smallNumber, 1, down), fits: room)
                let note = isScrubbed ? (p > 0.5 ? weight.week(index) : HoyStrengthCard.day(weight.weeks[index].start)) : weight.changed(since: weight.since)
                HoyShared("g:peso", HoyWords(text: note, style: .meta, weight: .regular, ink: CenitColor.secondaryLabel))
                    .hoySpot(x: x, y: mix(76, 73, down) * unit, scale: mix(Self.smallNote, 1, down), fits: room)
                if arriving > 0.01, weight.weeks.count > 1 {
                    ends(weight).opacity(arriving).hoySpot(CGRect(x: 16, y: 164 * unit, width: box.width - 32, height: 20 * unit))
                }
            } else if facts.weightLoaded {
                CenitEmptyNote(Text(verbatim: HoyEmpty.weight)).lineLimit(3).hoySpot(x: x, y: mix(34, 42, down) * unit, scale: mix(Self.smallNote, 1, down), fits: room)
            } else {
                Text("Buscando tu peso…").cenitText(.meta).lineLimit(2)
                    .hoySpot(x: x, y: mix(34, 42, down) * unit, scale: mix(Self.smallNote, 1, down), fits: room)
            }
        }
    }

    /// De cuánto a cuánto, en las orillas de la línea.
    private func ends(_ weight: HoyWeeklyWeight) -> some View {
        HStack(spacing: CenitSpacing.inline) {
            Text("\(Text(verbatim: MassText.number(weight.first)).fontWeight(.semibold).foregroundStyle(CenitColor.label)) \(Text(verbatim: BodyWeightData.month(weight.weeks[0].start)))")
            Spacer(minLength: 0)
            Text("\(Text(verbatim: MassText.number(weight.latest)).fontWeight(.semibold).foregroundStyle(CenitColor.label)) ahora", comment: "Tu peso, al final de la línea: 78.4 ahora")
        }
        .cenitText(.meta, numeric: true)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    // MARK: Series por músculo

    private func series(_ box: CGRect) -> some View {
        let muscles = facts.muscles, step = (box.width - 2 * HoyZonePlan.side + 8) / CGFloat(max(1, muscles.count)), most = max(1, muscles.map(\.total).max() ?? 1)
        let base = HoyZonePlan.side + plan.seriesNumber + HoyZonePlan.column
        return layer(box) {
            if muscles.isEmpty {
                CenitEmptyNote(Text(verbatim: HoyEmpty.series)).lineLimit(2).hoySpot(x: HoyZonePlan.side, y: 18 * unit, fits: box.width - 32)
            }
            ForEach(Array(muscles.enumerated()), id: \.element.id) { index, row in
                let middle = HoyZonePlan.side + step * (CGFloat(index) + 0.5) - 4, tall = HoyZonePlan.column * CGFloat(row.total / most)
                HoyColumn.number(row).hoySpot(x: middle, y: base - tall - (plan.hasDone ? 41 : 26) * unit, end: 0.5, fits: step - 2)
                if plan.hasDone { HoyColumn.note(row).hoySpot(x: middle, y: base - tall - 19 * unit, end: 0.5, fits: step + 2) }
                HoyColumn.bar(row).hoySpot(CGRect(x: middle - HoyColumn.width / 2, y: base - tall, width: HoyColumn.width, height: tall))
                HoyColumn.name(row, crowded: muscles.count > 5).hoySpot(x: middle, y: base + 9, end: 0.5, fits: step + 4)
            }
            if !muscles.isEmpty { HoyColumn.help.cenitText(.chartLabel).hoySpot(x: HoyZonePlan.side, y: box.height - 29 * unit, fits: box.width - 32) }
        }
    }

    // MARK: Historial

    private func history(_ box: CGRect) -> some View {
        let weeks = Array(panorama.weeks.dropLast()) + [facts.week]
        return layer(box) {
            ForEach(Array(facts.week.enumerated()), id: \.offset) { index, day in
                Text(verbatim: HoyData.dayInitial(day.date)).cenitText(.chartLabel).hoySpot(x: plan.cell(week: 0, day: index).midX, y: 13 * unit, end: 0.5)
            }
            ForEach(Array(weeks.enumerated()), id: \.offset) { row, week in
                ForEach(Array(week.enumerated()), id: \.element.id) { column, day in
                    HoyDayCell(day: day, showsMonth: row == 0 && column == 0).hoySpot(plan.cell(week: row, day: column))
                }
            }
        }
    }

    // MARK: Los títulos

    @ViewBuilder
    private func titles(_ box: HoyZonePlan.Boxes) -> some View {
        title(HoyZoneTitle.marks(panorama)).offset(y: 0)
        title(HoyZoneTitle.series(facts.series)).offset(y: box.seriesTitle)
        title(HoyZoneTitle.history(panorama)).offset(y: box.historyTitle)
    }

    private func title(_ title: HoyZoneTitle) -> some View { title.frame(width: plan.width, height: plan.title, alignment: .topLeading) }

    // MARK: Lo que se toca

    @ViewBuilder
    private func hits(_ box: HoyZonePlan.Boxes) -> some View {
        let all = panorama.marks, top = max(1, all.map(\.spread).max() ?? 1)
        // De dónde crecen las hojas que se abren desde un título.
        ForEach([("marks", box.marks), ("series", box.series), ("history", box.history)], id: \.0) { id, box in
            Color.clear.frame(width: max(0, box.width), height: max(0, box.height)).hoyTile(id, isHit: true).offset(x: box.minX, y: box.minY)
        }
        .allowsHitTesting(false).accessibilityHidden(true)
        if extended {
            hit(titleBox(0), HoyZoneTitle.marks(panorama).spoken, .marks, "marks").accessibilityAddTraits(.isHeader)
            // Sin marcas todavía, su tarjeta también abre, como las demás.
            if all.isEmpty { hit(box.marks, "\(String(localized: "Tus marcas")): \(HoyEmpty.marks)", .marks, "marks") }
            ForEach(Array(all.enumerated()), id: \.element.id) { index, mark in
                hit(CGRect(x: 0, y: box.marks.minY + laneTop(index), width: plan.width, height: plan.lane), spoken(mark), .mark(mark.id), "mark:\(mark.id)", isTile: true)
                    .modifier(HoyScrubbed(id: mark.id, trace: trace(index, mark), line: line(index, mark, width: plan.width, top: top), onScrub: onScrub))
            }
            hit(box.week, String(localized: "Tu semana: \("\(facts.said.number) \(facts.said.detail)")", comment: "VoiceOver del Inicio: Tu semana: 3 de 5 para tu meta"), .week, "week", isTile: true)
        } else {
            if let mark = all.first {
                hit(box.marks, spoken(mark), .mark(mark.id), "mark:\(mark.id)", isTile: true)
                    .modifier(HoyScrubbed(id: mark.id, trace: trace(0, mark), line: line(0, mark, width: box.marks.width, top: top), onScrub: onScrub))
            } else { hit(box.marks, "\(String(localized: "Tus marcas")): \(HoyEmpty.marks)", .marks, "marks", isTile: true) }
            let strip = panorama.stripSaid, said = panorama.isEmpty ? HoyEmpty.days : "\(strip.number) \(strip.unit) \(strip.detail)"
            hit(box.week, String(localized: "Historial: \(said)", comment: "VoiceOver de la franja del Inicio: Historial: 6 semanas seguidas"), .history, "week", isTile: true)
        }
        hit(box.weight, weightSpoken, .weight, "weight", isTile: true)
            .modifier(HoyScrubbed(id: Self.weightID, trace: weightTrace, line: facts.weight.map { weightLine($0, width: box.weight.width) } ?? .zero, onScrub: onScrub))
        if extended {
            hit(titleBox(box.seriesTitle), HoyZoneTitle.series(facts.series).spoken, .series, "series").accessibilityAddTraits(.isHeader)
            hit(box.series, seriesSpoken, .series, "series")
            hit(titleBox(box.historyTitle), HoyZoneTitle.history(panorama).spoken, .history, "history").accessibilityAddTraits(.isHeader)
            ForEach(Array((Array(panorama.weeks.dropLast()) + [facts.week]).enumerated()), id: \.offset) { row, week in
                ForEach(Array(week.enumerated()), id: \.element.id) { column, day in
                    if !day.isEmpty {
                        let cell = plan.cell(week: row, day: column).offsetBy(dx: 0, dy: box.history.minY)
                        hit(cell, day.spoken, .day(day.date), "day:\(HoyFigure.key(day.date))", isTile: true, radius: HoyDayCell.radius, reach: HoyZonePlan.cellGap / 2) // diseño: libre — cada día se toca hasta la mitad de su hueco
                    }
                }
            }
        }
    }

    private func titleBox(_ y: CGFloat) -> CGRect { CGRect(x: 0, y: y, width: plan.width, height: plan.title) }

    /// - Parameters:
    ///   - isTile: lo que se toca es también de donde crece su hoja.
    ///   - reach: cuánto se toca de más. Va adentro: puesto después de `offset`, el toque se quedaba en la esquina de la zona.
    private func hit(_ box: CGRect, _ label: String, _ route: HoyRoute, _ tile: String, isTile: Bool = false, radius: CGFloat = CenitRadius.card, reach: CGFloat = 0) -> some View {
        Button { onOpen(route, tile) } label: { Color.clear.contentShape(Rectangle().inset(by: -reach)) }
            .buttonStyle(HoyZonePress(radius: radius))
            .accessibilityLabel(Text(verbatim: label))
            .accessibilityIdentifier("inicio.zona.\(tile)")
            .frame(width: max(0, box.width), height: max(0, box.height))
            .modifier(HoyTileIf(id: isTile ? tile : nil, radius: radius))
            .offset(x: box.minX, y: box.minY)
    }

    private func spoken(_ mark: HoyLiftMark) -> String {
        let change = mark.isSingle ? ", \(mark.change(to: mark.last))" : mark.changed(to: mark.last).map { ", \($0) \(panorama.sinceShort)" } ?? ""
        return "\(mark.name): \(mark.amount(mark.last))\(change)"
    }

    private var weightSpoken: String {
        guard let weight = facts.weight else { return String(localized: "Tu peso: anótalo o conecta Salud", comment: "VoiceOver del Inicio, sin peso anotado") }
        return String(localized: "Tu peso: \("\(MassText.string(weight.latest)), \(weight.changed(since: weight.since))")", comment: "VoiceOver del Inicio: Tu peso: 78.4 kg, −1.2 desde sep")
    }

    private var seriesSpoken: String {
        facts.muscles.isEmpty ? HoyEmpty.series : facts.muscles.map { "\($0.region.localizedName) " + String(localized: "\(HoySeries.exact($0.done)) de \(HoySeries.exact($0.total))", comment: "Series de un músculo: 8½ de 14") }.joined(separator: ", ")
    }
}

private struct HoyTileIf: ViewModifier {
    let id: String?
    let radius: CGFloat
    func body(content: Content) -> some View { if let id { content.hoyTile(id, radius: radius, isHit: true) } else { content } }
}

/// Al tocar una ficha se aclara un poco: el dibujo no se mueve.
private struct HoyZonePress: ButtonStyle {
    let radius: CGFloat
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.background {
            RoundedRectangle(cornerRadius: radius, style: .continuous).fill(CenitColor.label.opacity(configuration.isPressed ? CenitAlpha.trace : 0))
        }
    }
}

// MARK: - Recorrer una línea

/// La parte recorrida, la guía y el punto bajo el dedo, encima de su línea.
struct HoyTraceFinger: View, Animatable {
    let trace: HoyTrace
    var at: CGFloat
    var on: CGFloat
    /// Lo que la guía sale de la línea.
    var reach: CGFloat = 8

    /// El punto crece al ponerle el dedo.
    static let radius: (CGFloat, CGFloat) = (4, 6.5)
    static let dim: CGFloat = 0.32

    nonisolated var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(at, on) }
        set { at = newValue.first; on = newValue.second }
    }

    var body: some View {
        Canvas { context, size in
            let inner = CGSize(width: size.width - 2 * Self.air, height: size.height - 2 * Self.air)
            context.translateBy(x: Self.air, y: Self.air)
            let point = trace.place(at: at, in: inner), radius = HoyEase.mix(Self.radius.0, Self.radius.1, on)
            var guide = Path()
            guide.move(to: CGPoint(x: point.x, y: -reach))
            guide.addLine(to: CGPoint(x: point.x, y: inner.height + reach))
            context.stroke(guide, with: .color(CenitColor.secondaryLabel.opacity(CenitAlpha.half * on)), lineWidth: CenitStroke.outline)
            context.stroke(trace.path(in: inner, until: at), with: .color(trace.ink), style: StrokeStyle(lineWidth: trace.width, lineCap: .round, lineJoin: .round))
            context.fill(Path(ellipseIn: CGRect(x: point.x - radius, y: point.y - radius, width: 2 * radius, height: 2 * radius)), with: .color(trace.ink))
        }
        .padding(-Self.air)
    }

    private static let air: CGFloat = 20
}

private struct HoyScrubbed: ViewModifier {
    let id: String
    /// Con un solo punto no hay qué recorrer.
    let trace: HoyTrace?
    /// Dónde va la línea, desde la orilla de lo que se toca.
    let line: CGRect
    let onScrub: (String, HoyTrace, CGFloat?) -> Void

    func body(content: Content) -> some View {
        if let trace, trace.points.count > 1 {
            content.modifier(HoyScrubGesture { x in onScrub(id, trace, x.map { ($0 - line.minX) / max(1, line.width) }) })
        } else { content }
    }
}

/// De lado, o dejando el dedo puesto, recorre la gráfica. Hacia arriba o abajo mueve la página, y un toque abre.
struct HoyScrubGesture: ViewModifier {
    /// La x del dedo; nil al soltarlo.
    let onChange: (CGFloat?) -> Void

    func body(content: Content) -> some View {
        content.gesture(HoyScrubPan(onChange: onChange)).gesture(HoyScrubHold(onChange: onChange))
    }
}

private struct HoyScrubPan: UIGestureRecognizerRepresentable {
    let onChange: (CGFloat?) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.delegate = context.coordinator
        pan.maximumNumberOfTouches = 1
        return pan
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        switch recognizer.state {
        case .began, .changed: onChange(context.converter.localLocation.x)
        case .ended, .cancelled, .failed: onChange(nil)
        default: break
        }
    }

    @MainActor
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan = recognizer as? UIPanGestureRecognizer else { return false }
            let velocity = pan.velocity(in: pan.view)
            return abs(velocity.x) > abs(velocity.y)
        }

        func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            other is UIPanGestureRecognizer && other.view is UIScrollView
        }
    }
}

private struct HoyScrubHold: UIGestureRecognizerRepresentable {
    let onChange: (CGFloat?) -> Void

    static let wait: TimeInterval = 0.26

    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        let hold = UILongPressGestureRecognizer()
        hold.minimumPressDuration = Self.wait
        return hold
    }

    func handleUIGestureRecognizerAction(_ recognizer: UILongPressGestureRecognizer, context: Context) {
        switch recognizer.state {
        case .began, .changed: onChange(context.converter.localLocation.x)
        case .ended, .cancelled, .failed: onChange(nil)
        default: break
        }
    }
}

// MARK: - Piezas que también usan las hojas

extension HoyFigure {
    static func key(_ date: Date) -> String { "d:\(Int(date.timeIntervalSince1970))" }

    /// Un día: lleno, hecho; con borde, toca; un punto gris, nada.
    static func day(_ day: HoyPatchDay, line: CGFloat, radius: CGFloat? = nil) -> HoyFigure {
        let color = day.type?.color ?? CenitColor.tertiaryLabel
        return switch day.state {
        case .none: HoyFigure(fill: CenitColor.tertiaryLabel, radius: radius)
        case .done: HoyFigure(fill: color, radius: radius)
        case .planned: HoyFigure(fill: .clear, stroke: color, line: line, radius: radius)
        case .open(let share): HoyFigure(fill: .clear, stroke: color, line: line, radius: radius, share: share, shareFill: color)
        }
    }
}

/// Un día del historial: su número, en su color. Una copa si hubo récord.
struct HoyDayCell: View {
    let day: HoyPatchDay
    /// El mes va una sola vez: en el primer día que se ve y cada día 1.
    var showsMonth = false
    var ground = CenitColor.card
    static let radius: CGFloat = 11
    private static let double: CGFloat = 2.5

    /// El número, su copa y su cuadro son una sola pieza: viajan pegados a la hoja y de regreso, y el renglón se mueve parejo.
    var body: some View { HoyShared(HoyFigure.key(day.date), .figure(figure)).frame(maxWidth: .infinity, maxHeight: .infinity) }

    private var figure: HoyFigure {
        let number = WeekPlan.calendar.component(.day, from: day.date), isDone = day.state == .done
        var figure = day.isEmpty ? HoyFigure(fill: .clear, stroke: day.isToday ? CenitColor.secondaryLabel : nil, line: Self.double, radius: Self.radius)
            : HoyFigure.day(day, line: day.isToday ? Self.double : CenitStroke.hairline, radius: Self.radius)
        figure.face = HoyDayFace(number: number, hasRecord: day.hasRecord, month: !day.hasRecord && (showsMonth || number == 1) ? BodyWeightData.month(day.date) : nil,
                                 ink: isDone ? CenitColor.card : day.isEmpty && !day.isToday ? CenitColor.secondaryLabel : CenitColor.label, ring: day.isToday && isDone ? ground : nil)
        return figure
    }
}

/// Lo que se lee en un día del historial.
struct HoyDayFace: Equatable {
    var number: Int
    var hasRecord = false
    var month: String?
    var ink: Color
    /// Hoy ya hecho lleva dos aros; el de adentro, del color de lo que tiene detrás.
    var ring: Color?
    /// Cuánto se ven, a medio camino.
    var share: CGFloat = 1
    var monthShare: CGFloat = 1
}

struct HoyDayFaceView: View {
    let face: HoyDayFace
    /// El mes va pegado a su número.
    private static let month: CGFloat = 12

    var body: some View {
        VStack(spacing: 0) {
            Text(verbatim: face.number.formatted()).cenitFont(.supporting, weight: .semibold, numeric: true, rounded: true)
            // La copa va debajo del número, del tamaño para verse sin leyenda.
            if face.hasRecord {
                Image(systemName: "trophy.fill").cenitIcon(.chevron)
            } else if let month = face.month {
                Text(verbatim: month).cenitFont(.chartLabel, weight: .medium).frame(height: Self.month * face.monthShare, alignment: .top).opacity(face.monthShare)
            }
        }
        .foregroundStyle(face.ink)
        .lineLimit(1).minimumScaleFactor(CenitShrink.number)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay {
            if let ground = face.ring {
                let shape = RoundedRectangle(cornerRadius: HoyDayCell.radius, style: .continuous)
                shape.strokeBorder(CenitColor.label, lineWidth: CenitStroke.now)
                    .overlay { RoundedRectangle(cornerRadius: HoyDayCell.radius - CenitStroke.now, style: .continuous).inset(by: CenitStroke.now).strokeBorder(ground, lineWidth: CenitStroke.now) } // diseño: libre — el aro de adentro sigue la curva del de afuera
            }
        }
        .opacity(face.share)
    }
}

/// Un músculo en Series: su número, su columna y su nombre. Lo lleno ya está hecho.
@MainActor
enum HoyColumn {
    static let width: CGFloat = 40
    static let radius: CGFloat = 9

    /// Cuántas llevas; antes de empezar la semana, cuántas vienen.
    static func number(_ row: HoySeries.Row) -> some View {
        HoyShared("sn:\(row.id)", HoyWords(text: HoySeries.exact(row.done > 0 ? row.done : row.total), style: .cardTitle, weight: .bold, rounded: true, ink: row.done > 0 ? CenitColor.label : CenitColor.secondaryLabel))
    }

    /// Lo que falta, debajo de su número.
    static func note(_ row: HoySeries.Row) -> some View {
        HoyShared("sf:\(row.id)", HoyWords(text: said(row), style: .chartLabel, weight: .regular, ink: CenitColor.secondaryLabel))
    }

    static func said(_ row: HoySeries.Row) -> String {
        row.done == 0 ? String(localized: "por hacer", comment: "Series por músculo, bajo el número: ninguna hecha todavía")
            : row.ahead > 0 ? String(localized: "faltan \(HoySeries.exact(row.ahead))", comment: "Series por músculo, bajo el número: faltan 5½")
            : String(localized: "hechas", comment: "Series por músculo, bajo el número: ya no falta ninguna")
    }

    static func bar(_ row: HoySeries.Row, selected: Bool = false) -> some View {
        HoyShared("co:\(row.id)", .figure(HoyFigure(fill: HoyInk.ahead, stroke: selected ? CenitColor.label : nil, line: selected ? CenitStroke.now : 0,
                                                       radius: radius, share: row.total > 0 ? row.done / row.total : 0, shareFill: HoyInk.done)))
    }

    /// - Parameter crowded: con seis columnas, un punto más chico: todos los nombres igual, y ninguno encogido.
    static func name(_ row: HoySeries.Row, crowded: Bool) -> some View {
        HoyShared("sm:\(row.id)", HoyWords(text: row.region.localizedName, style: crowded ? .chartLabel : .meta, weight: .medium))
    }

    static var help: Text { Text("½ a los músculos que ayudan", comment: "Series por músculo, al pie: lo que cuenta cada serie para un músculo secundario") }
}

// MARK: - El título de una sección

/// La raya, el título y el dato que resume lo de abajo. Toda la fila abre su hoja.
struct HoyZoneTitle: View {
    /// La ficha cuya hoja abre: su título viaja con ella.
    let id: String
    let title: String
    /// El dato, en su color.
    let count: String
    let rest: String
    var tint: Color = CenitColor.label
    var comma = false
    /// Sin su dato: ya lo dice su ficha.
    var isAlone = false

    @MainActor
    static func marks(_ panorama: HoyPanorama) -> HoyZoneTitle {
        guard panorama.recordCount > 0 else {
            return HoyZoneTitle(id: "marks", title: String(localized: "Tus marcas"), count: "", rest: String(localized: "Tu serie más pesada, cada vez", comment: "Tus marcas sin récords todavía: qué enseña la gráfica"))
        }
        let rest = panorama.hasRecordToday ? String(localized: "· el último, hoy") : panorama.sinceTitle
        return HoyZoneTitle(id: "marks", title: String(localized: "Tus marcas"), count: panorama.recordsLine, rest: rest)
    }

    @MainActor
    static func series(_ series: HoySeries) -> HoyZoneTitle {
        let said = HoyPanorama.seriesSaid(series)
        return HoyZoneTitle(id: "series", title: String(localized: "Series por músculo"), count: said.count, rest: said.rest, tint: HoyInk.done, comma: series.done > 0 && series.ahead > 0, isAlone: series.isEmpty)
    }

    @MainActor
    static func history(_ panorama: HoyPanorama) -> HoyZoneTitle {
        panorama.isEmpty ? HoyZoneTitle(id: "history", title: String(localized: "Historial"), count: "", rest: HoyEmpty.history)
            : HoyZoneTitle(id: "history", title: String(localized: "Historial"), count: String(localized: "\(panorama.workoutCount) entrenamientos"), rest: panorama.sinceTitle)
    }

    var line: String { [count, rest].filter { !$0.isEmpty }.joined(separator: comma ? ", " : " ") }
    var spoken: String { "\(title): \(line)" }

    private static let top: CGFloat = 14

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            CenitSectionRule().padding(.top, CenitSpacing.inline)
            HStack(spacing: CenitSpacing.item) {
                VStack(alignment: .leading, spacing: 0) {
                    HoyShared("t:\(id)", HoyWords(text: title, style: .sectionTitle)).environment(\.hoyTile, HoyBoard.title(id))
                    if !isAlone { detail.cenitText(.supporting, numeric: true).hoyAway(id) }
                }
                .padding(.top, isAlone ? CenitSpacing.item : 0)
                .lineLimit(1).minimumScaleFactor(CenitShrink.tight)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").cenitIcon(.chevron).foregroundStyle(CenitColor.secondaryLabel)
            }
            .padding(.top, Self.top)
        }
    }

    private var detail: Text {
        guard !count.isEmpty else { return Text(verbatim: rest) }
        let strong = Text(verbatim: comma ? count + "," : count).fontWeight(.semibold).foregroundStyle(tint)
        return Text("\(strong) \(Text(verbatim: rest))")
    }
}

// MARK: - Mientras se lee tu historial

/// Guarda el lugar de la franja; extendida, el de las fichas.
struct HoyZoneReading: View {
    let extended: Bool

    var body: some View {
        VStack(spacing: HoyRhythm.neighbor) {
            HStack(spacing: CenitSpacing.item) {
                ProgressView()
                Text("Leyendo tu historial…").cenitText(.supporting)
            }
            .frame(maxWidth: .infinity, minHeight: HoyZonePlan.least)
            .cenitRaisedCard()
            .accessibilityElement(children: .combine)
            if extended {
                HoyWaitingCard(height: Self.card)
                HStack(spacing: HoyRhythm.neighbor) { HoyWaitingCard(height: Self.half); HoyWaitingCard(height: Self.half) }
            }
        }
    }

    private static let card: CGFloat = 320
    private static let half: CGFloat = 194
}

// MARK: - Letra enorme

/// Con letra de accesibilidad no hay franja: cada cosa es un renglón, con las mismas palabras y las mismas hojas.
struct HoyZoneList: View {
    let facts: HoyFacts
    let extended: Bool
    let onOpen: (HoyRoute, String) -> Void

    var body: some View {
        let panorama = facts.panorama, strip = panorama.stripSaid
        VStack(alignment: .leading, spacing: HoyRhythm.neighbor) {
            if extended {
                title(HoyZoneTitle.marks(panorama), .marks, "marks")
                ForEach(panorama.marks) { mark($0) }
                if panorama.marks.isEmpty { CenitEmptyNote(Text(verbatim: HoyEmpty.marks)) }
                row(String(localized: "Tu semana"), facts.said.number, facts.said.detail, .week, "week")
            } else {
                if let first = panorama.marks.first { mark(first) } else { row(String(localized: "Tus marcas"), nil, HoyEmpty.marks, .marks, "marks") }
                if panorama.isEmpty { row(String(localized: "Historial"), nil, HoyEmpty.days, .history, "week") } else { row(String(localized: "Historial"), "\(strip.number) \(strip.unit)", strip.detail, .history, "week") }
            }
            if let weight = facts.weight {
                row(String(localized: "Tu peso"), MassText.string(weight.latest), weight.changed(since: weight.since), .weight, "weight")
            } else {
                row(String(localized: "Tu peso"), nil, facts.weightLoaded ? HoyEmpty.weight : String(localized: "Buscando tu peso…"), .weight, "weight")
            }
            if extended {
                title(HoyZoneTitle.series(facts.series), .series, "series")
                if facts.muscles.isEmpty { CenitEmptyNote(Text(verbatim: HoyEmpty.series)) }
                ForEach(facts.muscles) { muscle in
                    row(muscle.region.localizedName, HoySeries.exact(muscle.done), String(localized: "de \(HoySeries.exact(muscle.total))", comment: "Series por músculo: 8½ de 14"), .series, "series:\(muscle.region)")
                }
                title(HoyZoneTitle.history(panorama), .history, "history")
            }
        }
    }

    private func mark(_ mark: HoyLiftMark) -> some View {
        row(mark.name, mark.amount(mark.last), [mark.changed(to: mark.last), facts.panorama.sinceShort].compactMap(\.self).joined(separator: " "), .mark(mark.id), "mark:\(mark.id)")
    }

    private func row(_ name: String, _ value: String?, _ detail: String, _ route: HoyRoute, _ id: String) -> some View {
        let tile = "\(route)|\(name)"
        return Button { onOpen(route, tile) } label: {
            VStack(alignment: .leading, spacing: CenitSpacing.inline) {
                Text(verbatim: name).cenitFont(.supporting, weight: .semibold)
                if let value { Text(verbatim: value).cenitFont(.rowNumber) }
                Text(verbatim: detail).cenitText(.meta, numeric: true)
            }
            .multilineTextAlignment(.leading)
            .padding(CenitSpacing.cardPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cenitRaisedCard()
            .contentShape(Rectangle())
        }
        .buttonStyle(.cenitPress)
        .hoyTile(tile)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("inicio.zona.\(id)")
    }

    private func title(_ title: HoyZoneTitle, _ route: HoyRoute, _ id: String) -> some View {
        Button { onOpen(route, title.title) } label: {
            VStack(alignment: .leading, spacing: HoyRhythm.neighbor) {
                CenitSectionRule()
                Text(verbatim: title.title).cenitText(.sectionTitle)
                Text(verbatim: title.line).cenitText(.supporting)
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.cenitPress)
        .hoyTile(title.title)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: title.spoken))
        .accessibilityAddTraits([.isHeader, .isButton])
        .accessibilityIdentifier("inicio.zona.\(id)")
    }
}
