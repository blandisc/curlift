import SwiftUI
import CenitDesign

// La entrada del Inicio: el nombre tejido a la izquierda, tu foto a la derecha, la fecha con un círculo por día de rutina y
// el hilo que los ensarta hasta tu tarjeta.
//
// Todo se mueve con tres números: qué tarjeta va enfrente (pegado al dedo), cuánto bajó la página y cuánto lleva la apertura.
// Al bajar, el nombre se encoge y se queda arriba con la fecha y tu foto. El dibujo del hilo vive aparte, en `InicioHilo`.

/// Las partes del Inicio, en el orden en que se arman detrás del recorrido. Siempre completo en cualquier otro momento.
enum HoyPart: Int, Comparable {
    case tabs, page, entry, day, row, zones
    static let all = HoyPart.zones
    static func < (one: Self, other: Self) -> Bool { one.rawValue < other.rawValue }
    var next: HoyPart? { HoyPart(rawValue: rawValue + 1) }
}

/// Tiempos de la apertura: cada pieza llega en su tramo de un mismo reloj, de 0 a 1.
enum HoyEntryRamp {
    /// Menos de un segundo, y la pantalla se puede tocar desde el principio.
    static let opening = Animation.linear(duration: 0.85) // diseño: libre — un solo reloj; cada pieza trae su propia curva
    /// Lo que todavía no llega ya está dibujado, sin que se note. Con cero, el sistema no lo dibuja hasta que aparece: las
    /// tarjetas y sus fotos se dibujaban de golpe al empezar y la apertura se atoraba medio segundo.
    static let unseen: CGFloat = 0.012
    /// Se ve una vez por cada vez que abres la app, no al regresar a la pestaña.
    @MainActor static var played = false

    /// Cuándo termina la apertura en curso: lo que redibuja toda la página espera hasta entonces.
    @MainActor private(set) static var ends: ContinuousClock.Instant?

    @MainActor static func start(reduceMotion: Bool) {
        if !reduceMotion { ends = .now + .milliseconds(900) }
    }

    /// Lo que llegue a media apertura la detendría: espera a que acabe.
    @MainActor static func finish() async {
        guard let ends, ends > .now else { return }
        try? await Task.sleep(until: ends)
    }

    /// Espera a que pase lo pesado de abrir la app (`read`: el historial ya está puesto): si el reloj corre mientras tanto, la
    /// apertura se salta. Después bastan dos cuadros a tiempo. Al historial lo espera medio segundo, y a que la app esté libre un
    /// poco más: arrancar ocupada se comía las primeras letras.
    @MainActor static func ready(_ read: () -> Bool) async {
        let clock = ContinuousClock(), start = clock.now
        var last = start, calm = 0
        while calm < 2, clock.now - start < .milliseconds(read() ? 900 : 500) {
            try? await Task.sleep(for: .milliseconds(16))
            let now = clock.now
            calm = read() && now - last < .milliseconds(30) ? calm + 1 : 0
            last = now
        }
    }

    static func unit(_ value: CGFloat, _ from: CGFloat, _ to: CGFloat) -> CGFloat { min(1, max(0, (value - from) / (to - from))) }
    static func eased(_ value: CGFloat) -> CGFloat {
        let t = min(1, max(0, value))
        return t * t * (3 - 2 * t)
    }
}

/// Cuánto lleva la apertura, de 0 a 1. Aparte de la página: si ella lo leyera, se rehacía completa al empezar y se comía las
/// primeras letras.
@MainActor @Observable final class HoyOpening {
    var arrived: CGFloat = HoyEntryRamp.played ? 1 : 0
    /// Ya acabó: todo se ve completo aunque el sistema haya soltado la animación a la mitad (bajar la página mientras llegaba
    /// dejaba lo de abajo casi invisible).
    var isDone = HoyEntryRamp.played
}

/// Una pieza de la página que llega con la apertura.
struct HoyArrives: ViewModifier {
    let opening: HoyOpening
    let from: CGFloat
    let to: CGFloat
    var rise: CGFloat = 0
    func body(content: Content) -> some View { content.modifier(HoyArrival(arrived: opening.arrived, from: from, to: to, rise: rise, isDone: opening.isDone)) }
}

/// Lo que llega durante la apertura: sube un poco y aparece en su tramo. Con Reducir movimiento solo aparece.
struct HoyArrival: ViewModifier, Animatable {
    var arrived: CGFloat
    let from: CGFloat
    let to: CGFloat
    var rise: CGFloat = 0
    var isDone = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    nonisolated var animatableData: CGFloat { get { arrived } set { arrived = newValue } }

    func body(content: Content) -> some View {
        content
            .opacity(isDone ? 1 : max(HoyEntryRamp.unseen, HoyEntryRamp.unit(arrived, from, from + min(0.2, to - from))))
            .offset(y: reduceMotion || isDone ? 0 : (1 - HoyEntryRamp.eased(HoyEntryRamp.unit(arrived, from, to))) * rise)
    }
}

/// Dónde va cada pieza de la entrada, y dónde se detiene al bajar la página.
struct HoyEntryPlace: Equatable, Sendable {
    /// El aire de arriba de la pantalla.
    let top: CGFloat
    /// El Duo cerrado: los mismos renglones, más juntos, para que contraído quepa todo.
    var isShort = false

    /// A la mitad de esta altura quedan el nombre y tu foto; ya abajo, también la fecha.
    static let line: CGFloat = 24
    static let pinnedLine: CGFloat = 26
    /// La fecha empieza aquí, debajo del nombre.
    static let date: CGFloat = 48
    static let shortDate: CGFloat = 42
    /// La mitad de lo que se toca: tu foto y la fecha van centradas en su línea.
    static let half = CenitButtonHeight.minTapTarget / 2 // diseño: libre — la mitad del toque mínimo
    /// Lo que se encoge el nombre al irse, y tu foto.
    static let shrunk: CGFloat = 0.6
    static let face: CGFloat = 0.82
    /// Lo que baja la página para terminar de encogerse.
    static let travel: CGFloat = 72
    /// Lo que baja la página para que se apaguen los círculos y el hilo.
    static let fades: CGFloat = 20
    /// El nombre chico, liso, y su aire hasta la fecha.
    static let small: CGFloat = 12.5
    static let smallGap: CGFloat = 14
    /// El velo de atrás del encabezado cuando algo pasa por debajo.
    static let veil: CGFloat = 76
    /// Lo que se baja la tarjeta para que se vea el hilo que llega a ella.
    static let drop: CGFloat = 12
    /// La vuelta del hilo: de la orilla derecha de la tarjeta hacia adentro, y su aire con tu foto y con el último círculo.
    static let turn: CGFloat = 20
    static let faceAir: CGFloat = 16
    static let marksAir: CGFloat = 4

    /// Cuánto lleva encogido el encabezado.
    static func pinned(_ scrolled: CGFloat) -> CGFloat { HoyEntryRamp.eased(scrolled / travel) }
    /// Cuánto se ha corrido la fecha: empieza cuando los círculos y su hilo ya se apagaron, para que no se despeguen.
    static func slid(_ scrolled: CGFloat) -> CGFloat { HoyEntryRamp.eased(HoyEntryRamp.unit(scrolled, fades, travel)) }
    /// Donde da la vuelta el hilo: libra tu foto, también cuando hay una sola tarjeta y llega hasta la orilla.
    static func turn(card: CGFloat, room: CGFloat) -> CGFloat { min(card - turn, room - CenitButtonHeight.minTapTarget - faceAir) } // diseño: libre — lo que libra
    /// Lo que se detiene una pieza que va en `y` para no pasar de `stop`.
    static func hold(_ y: CGFloat, scrolled: CGFloat, stop: CGFloat) -> CGFloat { max(0, stop - (y - scrolled)) }

    func name(_ height: CGFloat) -> CGFloat { top + (Self.line - height / 2).rounded(.down) }
    var face: CGFloat { top + Self.line - Self.half }
    var date: CGFloat { top + (isShort ? Self.shortDate : Self.date) }
    /// De la fecha a la tarjeta.
    var fall: CGFloat { isShort ? CenitSpacing.line : Self.drop }
}

struct HoyEntry: View {
    /// El color de una tarjeta y lo que mide su orilla.
    typealias Ink = HoyThread.Ink

    /// Lo que dice en vez de la fecha mientras mueves un día.
    let asks: String?
    private var spoken: String { slots.indices.contains(at) ? slots[at].day.date.formatted(date: .complete, time: .omitted) : "" }
    let isOpen: Bool
    let isScrolled: Bool
    let slots: [HoySlot]
    let settled: Int
    let motion: HoyDeckMotion
    private var at: Int { motion.front(settled) }
    /// Nil antes de tu primera rutina: el nombre va liso de color y sin hilo.
    let ink: ((HoySlot) -> Ink)?
    let mark: (HoySlot) -> HoyMarks<HoySlot>.Mark
    let opening: HoyOpening
    /// A dos columnas, la tarjeta solo mide la suya.
    let wide: Bool
    let top: CGFloat
    var isShort = false
    /// «Volver a hoy» de la semana abierta, y lo que dice VoiceOver de dónde estás. Nil si ya estás en hoy.
    let back: String?
    let onWeek: () -> Void
    let onSelect: (HoySlot) -> Void
    let onToday: () -> Void

    var brand = HoyBrand.current
    @Environment(\.displayScale) private var displayScale
    @State private var size = CGSize.zero
    /// Lo que miden la fecha, su renglón y los círculos: de ahí sale por dónde pasa el hilo.
    @State private var dateWidth: CGFloat = 0
    @State private var rowHeight = CenitButtonHeight.minTapTarget
    @State private var marksWidth: CGFloat = 0
    @State private var marksHeight = CenitButtonHeight.minTapTarget
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var place: HoyEntryPlace { HoyEntryPlace(top: top, isShort: isShort) }
    /// Con letra de accesibilidad los círculos van abajo de la fecha.
    private var isStacked: Bool { typeSize.isAccessibilitySize }
    private var card: CGFloat {
        HoyCardPose.card(in: wide ? max(0, size.width - CenitSpacing.stack) / 2 : size.width, count: slots.count) // diseño: libre — lo que mide la tarjeta de enfrente
    }

    private var arrived: CGFloat { opening.arrived }

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: place.date)
            Color.clear.frame(height: max(isStacked ? HoyEntryPlace.half * 4 : CenitButtonHeight.minTapTarget, rowHeight) + place.fall)
        }
        .frame(maxWidth: .infinity)
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
        .overlay(alignment: .topLeading) {
            ZStack(alignment: .topLeading) {
                veil
                if let ink { thread(ink).modifier(HoyLands(beat: RecorridoLanding.Beat.line)) }
                name.modifier(HoyLands(beat: RecorridoLanding.Beat.lands))
                small
                dateRow.modifier(HoyLands(beat: RecorridoLanding.Beat.line))
                HoyProfileButton()
                    .modifier(HoyLands(beat: RecorridoLanding.Beat.enters))
                    .modifier(HoyArrival(arrived: arrived, from: 0.1, to: 0.4, isDone: opening.isDone))
                    .modifier(HoyPin(y: place.face, stop: HoyEntryPlace.pinnedLine - HoyEntryPlace.half * HoyEntryPlace.face,
                                     shrinks: HoyEntryPlace.face, anchor: .topTrailing))
                    .padding(.top, place.face)
                    .frame(maxWidth: .infinity, alignment: .topTrailing)
            }
        }
        .accessibilityElement(children: .contain)
    }

    // MARK: El nombre

    private var name: some View {
        paint(HoyBrandShape(brand: brand, weave: .woven, height: brand.height, arrived: arrived, reduceMotion: reduceMotion))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: brand.name))
            .accessibilityAddTraits(.isHeader)
            .modifier(HoyPin(y: place.name(brand.height), stop: HoyEntryPlace.pinnedLine, centered: true,
                             shrinks: HoyEntryPlace.shrunk, leaves: 0.55))
            .padding(.top, place.name(brand.height))
    }

    /// Ya abajo, el mismo nombre en chico: a ese tamaño las hebras no se leen.
    private var small: some View {
        paint(HoyBrandShape(brand: brand, weave: .plain, height: HoyEntryPlace.small, arrived: 1, reduceMotion: reduceMotion))
            .accessibilityHidden(true)
            .visualEffect { [y = place.top] content, proxy in
                let scrolled = y - proxy.frame(in: .scrollView(axis: .vertical)).minY
                return content.offset(y: HoyEntryPlace.pinnedLine - HoyEntryPlace.small / 2 - (y - scrolled))
                    .opacity(HoyEntryRamp.unit(HoyEntryPlace.pinned(scrolled), 0.55, 0.95))
            }
            .padding(.top, place.top)
            .allowsHitTesting(false)
    }

    @ViewBuilder
    private func paint(_ shape: HoyBrandShape) -> some View {
        if let ink {
            HoyEntryInks(colors: slots.map { ink($0).color }, at: at, motion: motion)
                .frame(width: shape.brand.width(shape.height), height: shape.height)
                .mask { shape }
        } else {
            CenitColor.label.frame(width: shape.brand.width(shape.height), height: shape.height).mask { shape }
        }
    }

    // MARK: El hilo

    private var turn: CGFloat { HoyEntryPlace.turn(card: card, room: size.width) }

    private func route() -> HoyThreadRoute {
        func crisp(_ value: CGFloat) -> CGFloat { HoyThreadRoute.crisp(value, scale: displayScale) }
        let tail = brand.place(brand.tail, height: brand.height), step = slots.isEmpty ? 0 : marksWidth / CGFloat(slots.count)
        return HoyThreadRoute(
            start: CGPoint(x: tail.x, y: place.name(brand.height) + tail.y), gap: HoyBrandShape.strandGap * brand.height / brand.box.height,
            turn: crisp(turn), row: crisp(place.date + (isStacked ? rowHeight - marksHeight / 2 : rowHeight / 2)), // diseño: libre — la mitad de los círculos
            first: crisp((isStacked ? 0 : dateWidth + CenitSpacing.item) + step / 2), // diseño: libre — el centro del primer círculo
            step: step, ring: HoyMarks<HoySlot>.ring(step: step),
            edge: size.height, card: card, count: slots.count)
    }

    /// Está desde el primer cuadro, aunque todavía no se sepa cuánto mide la pantalla: si llega después, ya no crece con la apertura.
    private func thread(_ ink: @escaping (HoySlot) -> Ink) -> some View {
        HoyEntryThread(route: route(), inks: slots.map(ink), at: at, motion: motion, arrived: arrived, isOpen: isOpen, reduceMotion: reduceMotion)
            .frame(width: size.width, height: size.height + place.fall, alignment: .topLeading) // diseño: libre — hasta adentro de la orilla
            .visualEffect { content, proxy in
                content.opacity(1 - HoyEntryRamp.unit(-proxy.frame(in: .scrollView(axis: .vertical)).minY, 0, HoyEntryPlace.fades))
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    // MARK: La fecha

    private var dateRow: some View {
        let layout = isStacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
        return layout {
            date.onGeometryChange(for: CGFloat.self) { $0.size.width } action: { dateWidth = $0 }
            ZStack(alignment: .leading) {
                marks
                // Con la semana abierta los círculos no están; ahí sale «Hoy» si ves otro día u otra semana.
                todayButton.opacity(returns ? 1 : 0).allowsHitTesting(returns).accessibilityHidden(!returns)
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { marksHeight = $0 }
            .animation(CenitMotion.animation(CenitWeekStrip.glide, reduceMotion: reduceMotion), value: returns)
            .opacity(isStacked && isScrolled ? 0 : 1)
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { rowHeight = $0 }
        .frame(width: max(0, turn - HoyThreadRoute.bend - HoyEntryPlace.marksAir), alignment: .leading) // diseño: libre — hasta donde da la vuelta el hilo
        .modifier(HoyPin(y: place.date, stop: HoyEntryPlace.pinnedLine - HoyEntryPlace.half, slides: slides, fits: fits))
        .padding(.top, place.date)
    }

    /// Lo que se corre la fecha al encogerse el encabezado, y cuánto se achica para no quedar detrás de tu foto con letra de accesibilidad.
    private var slides: CGFloat { brand.width(HoyEntryPlace.small) + HoyEntryPlace.smallGap }
    private var fits: CGFloat {
        let room = size.width - slides - 2 * HoyEntryPlace.half * HoyEntryPlace.face - CenitSpacing.item // diseño: libre — hasta la orilla de tu foto
        return dateWidth > 0 && room > 0 ? min(1, room / dateWidth) : 1
    }

    private var date: some View {
        Button(action: onWeek) {
            Group {
                if let asks {
                    HStack(spacing: CenitSpacing.inline) { Text(verbatim: asks).lineLimit(1).minimumScaleFactor(CenitShrink.last); chevron }
                } else {
                    // Su lugar es el de la fecha más larga: al pasar de día los círculos no se mueven.
                    HStack(spacing: CenitSpacing.inline) {
                        ZStack { ForEach(slots) { Text(verbatim: HoyView.horizonDate($0.day.date)) } }
                        chevron
                    }
                    .lineLimit(1).minimumScaleFactor(CenitShrink.last)
                    .hidden()
                    .overlay(alignment: .leading) {
                        HStack(spacing: CenitSpacing.inline) {
                            HoyDateRoll(slots: slots, at: at, motion: motion, arrived: arrived)
                            chevron.modifier(HoyArrival(arrived: arrived, from: 0.5, to: 0.75, isDone: opening.isDone))
                        }
                    }
                }
            }
            .cenitFont(.supporting, weight: .medium)
            .foregroundStyle(CenitColor.label)
            .frame(minHeight: CenitButtonHeight.minTapTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.cenitPress)
        .accessibilityLabel(Text(verbatim: asks ?? spoken))
        .accessibilityHint(Text(isOpen ? "Esconde la semana" : "Muestra la semana"))
        .accessibilityIdentifier("inicio.fecha")
        .layoutPriority(1)
    }

    private var chevron: some View {
        Image(systemName: "chevron.down").cenitIcon(.chevron).rotationEffect(.degrees(isOpen ? 180 : 0))
            .foregroundStyle(CenitColor.secondaryLabel)
    }

    private var returns: Bool { isOpen && back != nil }

    /// Un círculo por día de rutina. El de hoy, en otro día, te regresa.
    private var marks: some View {
        let shows = !isOpen && !isScrolled && ink != nil
        // El paso más ancho que quepa junto a la fecha; apretados ya no llevan letra.
        return ViewThatFits(in: .horizontal) {
            ForEach(HoyMarks<HoySlot>.steps, id: \.self) { step in
                HoyMarks(slots: ink == nil ? [] : slots, at: at, step: step, isLive: shows, motion: motion, mark: mark, onSelect: onSelect)
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { marksWidth = $0 }
        .padding(.leading, isStacked ? 0 : CenitSpacing.item)
        .modifier(HoyArrival(arrived: arrived, from: 0.45, to: 0.7, isDone: opening.isDone))
        .modifier(HoyEntryUnstrung(kept: isOpen ? 0 : 1))
        .visualEffect { [y = place.date] content, proxy in
            content.opacity(1 - HoyEntryRamp.unit(y - proxy.frame(in: .scrollView(axis: .vertical)).minY, 0, HoyEntryPlace.fades))
        }
    }

    private var todayButton: some View {
        ViewThatFits(in: .horizontal) {
            CapsuleButton(.secondary, size: .filter, action: onToday) {
                Label { Text("Hoy") } icon: { Image(systemName: "calendar").cenitIcon(.chevron) }
            }
            RoundIconButton(Text("Volver a hoy"), systemImage: "calendar", action: onToday)
        }
        .padding(.leading, isStacked ? 0 : CenitSpacing.group)
        .accessibilityLabel(Text("Volver a hoy"))
        .accessibilityHint(Text(verbatim: back ?? ""))
    }

    // MARK: El velo

    /// Oscurece lo que pasa por debajo del encabezado, también detrás de la hora. Lo que tapa tampoco se toca: un toque junto a la
    /// fecha abría la hoja de un aviso que ya no se veía.
    private var veil: some View {
        LinearGradient(stops: [.init(color: CenitColor.page, location: 0), .init(color: CenitColor.page, location: 0.9), .init(color: CenitColor.page.opacity(0), location: 1)],
                       startPoint: .top, endPoint: .bottom)
            .frame(height: Self.above + HoyEntryPlace.veil)
            // Antes de moverse: puesto después, lo que detiene el toque se queda donde estaba al empezar.
            .contentShape(Rectangle())
            .onTapGesture {}
            .allowsHitTesting(isScrolled)
            .visualEffect { content, proxy in
                let scrolled = -Self.above - proxy.frame(in: .scrollView(axis: .vertical)).minY
                return content.offset(y: max(0, scrolled)).opacity(HoyEntryPlace.pinned(scrolled))
            }
            .padding(.top, -Self.above) // diseño: libre — sube por detrás de la hora
            .padding(.horizontal, -Self.above)
            .accessibilityHidden(true)
    }

    nonisolated private static let above: CGFloat = 200
}

// MARK: - Lo que se detiene arriba

/// Una pieza que sube con la página hasta su lugar y ahí se queda. Se calcula en el mismo cuadro en que la página se mueve.
private struct HoyPin: ViewModifier {
    /// Dónde va cuando la página está arriba, y dónde se detiene.
    let y: CGFloat
    let stop: CGFloat
    /// `stop` es su mitad, no su orilla de arriba.
    var centered = false
    var shrinks: CGFloat = 1
    var anchor = UnitPoint.topLeading
    /// Lo que se corre a la derecha, para dejarle lugar al nombre chico.
    var slides: CGFloat = 0
    /// Lo que se achica para caber en su nuevo lugar, también con Reducir movimiento.
    var fits: CGFloat = 1
    /// Desde cuánto encogido empieza a apagarse. Nil: no se apaga.
    var leaves: CGFloat?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.visualEffect { [self, still = reduceMotion] content, proxy in
            let scrolled = y - proxy.frame(in: .scrollView(axis: .vertical)).minY, pinned = HoyEntryPlace.pinned(scrolled)
            let scale = (still ? 1 : 1 - (1 - shrinks) * pinned) * (1 - (1 - fits) * HoyEntryPlace.slid(scrolled))
            return content.scaleEffect(scale, anchor: anchor)
                .offset(x: slides * HoyEntryPlace.slid(scrolled), y: HoyEntryPlace.hold(y, scrolled: scrolled, stop: centered ? stop - proxy.size.height * scale / 2 : stop))
                .opacity(leaves.map { 1 - HoyEntryRamp.unit(pinned, still ? 0.1 : $0, still ? 0.5 : 0.95) } ?? 1)
        }
    }
}

// MARK: - Lo que va pegado al dedo

/// Lo que le falta a cada tarjeta para ser la de enfrente. Leer el dedo aquí evita rehacer el resto de la entrada.
@MainActor private func ahead(_ index: Int, at: Int, count: Int, motion: HoyDeckMotion) -> CGFloat {
    CGFloat(index) - min(max(CGFloat(at) + motion.drag, 0), CGFloat(max(0, count - 1)))
}

private struct HoyEntryInks: View {
    let colors: [Color]
    let at: Int
    let motion: HoyDeckMotion

    var body: some View { HoyBrandInk(at: -ahead(0, at: at, count: colors.count, motion: motion), colors: colors) }
}

private struct HoyEntryThread: View {
    let route: HoyThreadRoute
    let inks: [HoyThread.Ink]
    let at: Int
    let motion: HoyDeckMotion
    let arrived: CGFloat
    let isOpen: Bool
    let reduceMotion: Bool

    var body: some View {
        HoyThread(at: -ahead(0, at: at, count: inks.count, motion: motion), arrived: arrived, kept: isOpen ? 0 : 1,
                  route: route, inks: inks, reduceMotion: reduceMotion)
    }
}

/// Al abrir la semana el hilo se va de los círculos y entonces ellos se apagan; al cerrarla están antes de que llegue.
private struct HoyEntryUnstrung: ViewModifier, Animatable {
    var kept: CGFloat
    nonisolated var animatableData: CGFloat { get { kept } set { kept = newValue } }
    func body(content: Content) -> some View { content.opacity(HoyEntryRamp.unit(kept, 0.3, 0.65)) }
}

// MARK: - La fecha rueda

/// La fecha de cada tarjeta, una encima de otra: rueda con el dedo.
private struct HoyDateRoll: View {
    let slots: [HoySlot]
    let at: Int
    let motion: HoyDeckMotion
    let arrived: CGFloat
    @ScaledMetric(relativeTo: .subheadline) private var step: CGFloat = 24
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HoyRollLayout {
            ForEach(Array(slots.enumerated()), id: \.element.id) { index, slot in
                HoyRollLine(ahead: ahead(index, at: at, count: slots.count, motion: motion), arrived: arrived,
                            text: HoyView.horizonDate(slot.day.date), step: step, reduceMotion: reduceMotion)
                    .transition(HoyTakesPlace.turn)
            }
        }
        .frame(height: step)
        .mask {
            LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.14), .init(color: .black, location: 0.86), .init(color: .clear, location: 1)],
                           startPoint: .top, endPoint: .bottom)
        }
    }
}

struct HoyRollLine: View, Animatable {
    var ahead: CGFloat
    var arrived: CGFloat
    let text: String
    let step: CGFloat
    let reduceMotion: Bool

    nonisolated var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(ahead, arrived) }
        set { ahead = newValue.first; arrived = newValue.second }
    }

    var body: some View {
        let came = HoyEntryRamp.eased(HoyEntryRamp.unit(arrived, 0, 0.45))
        Text(verbatim: text).lineLimit(1).minimumScaleFactor(CenitShrink.last)
            .offset(y: reduceMotion ? 0 : (ahead + 1 - came) * step)
            .opacity(HoyCardPose.unit(1 - abs(ahead) * 1.35) * came)
            .layoutValue(key: HoyRollLayout.Ahead.self, value: ahead)
    }
}

/// Tan ancha como la fecha que se ve; entre una y otra, a medio camino: la flecha la sigue sin brincar.
struct HoyRollLayout: Layout {
    struct Ahead: LayoutValueKey { static let defaultValue: CGFloat = 1 }

    static func width(_ lines: [(width: CGFloat, ahead: CGFloat)]) -> CGFloat {
        let near = lines.map { max(0, 1 - abs($0.ahead)) }, all = near.reduce(0, +)
        guard all > 0 else { return lines.first?.width ?? 0 }
        return zip(lines, near).reduce(0) { $0 + $1.0.width * $1.1 } / all
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = subviews.map { $0.sizeThatFits(proposal) }
        return CGSize(width: Self.width(zip(sizes, subviews).map { ($0.width, $1[Ahead.self]) }), height: sizes.map(\.height).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for subview in subviews { subview.place(at: CGPoint(x: bounds.minX, y: bounds.midY), anchor: .leading, proposal: proposal) }
    }
}
