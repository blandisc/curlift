import SwiftUI
import CenitDesign

// El mazo del Inicio: una tarjeta por entrenamiento, pegadas al dedo. La de enfrente ocupa casi todo el ancho; la que sigue
// se asoma entera, con sus cuatro esquinas y su día.
//
// Cada tarjeta mide siempre lo mismo. Lo que cambia al deslizar es la ventana por la que se ve y dónde queda: nada se
// vuelve a acomodar en cada cuadro.

// MARK: - Dónde va cada tarjeta

/// Cuánto va abierta una tarjeta y dónde queda, según lo que le falta para ser la de enfrente.
struct HoyCardPose: Equatable, Sendable {
    /// 0: solo se asoma. 1: es la de enfrente. Va pegado al dedo.
    var open: CGFloat
    var x: CGFloat = 0
    var opacity: CGFloat = 1

    /// Lo que se ve de la que se asoma.
    static let peek: CGFloat = 48
    static let gap = CenitSpacing.item
    /// Lo que se aleja la que sale por la izquierda y la que espera a la derecha.
    static let away = CenitSpacing.stack
    /// Lo que cede el mazo al jalarlo de más, por tarjeta.
    static let give: CGFloat = 90

    /// Su lugar en la fila: al final, la penúltima se queda asomada a la izquierda.
    enum Place: Sendable { case only, inner, nextToLast, last }

    /// - Parameters:
    ///   - ahead: cuántas tarjetas le faltan para ser la de enfrente (0 es la de enfrente, 1 la que sigue, −1 la de antes).
    ///   - left: cuántas quedan después de la de enfrente.
    ///   - over: cuánto se jaló de más, en tarjetas.
    init(ahead: CGFloat, left: CGFloat, over: CGFloat = 0, place: Place, card: CGFloat) {
        let peek = Self.peek, gap = Self.gap, waiting = card + gap
        switch place {
        case .only: open = 1
        case .last where ahead <= 1:
            open = Self.unit(1 - ahead)
            x = Self.mix(waiting, peek + gap, open)
        case .nextToLast where ahead <= 0 && left <= 1:
            open = Self.unit(1 + ahead)
        case _ where ahead <= 0:
            let gone = Self.unit(-ahead)
            open = 1 - gone
            x = Self.mix(0, -(peek + Self.away), gone)
            opacity = 1 - Self.unit((gone - 0.55) / 0.45)
        case _ where ahead <= 1:
            open = 1 - ahead
            x = Self.mix(waiting, 0, open)
        default:
            let near = Self.unit(2 - ahead)
            open = 0
            x = Self.mix(waiting + peek + Self.away, waiting, near)
            opacity = Self.unit(near * 1.6)
        }
        x -= over * Self.give
    }

    /// Las palabras se desvanecen poco a poco con el dedo y viajan con su tarjeta: nunca queda una tarjeta vacía. El día de abajo
    /// aparece cuando ellas ya se fueron.
    var words: CGFloat { HoyClothMotion.eased((open - Self.hands) / 0.4) }
    var label: CGFloat { Self.unit((Self.hands - open) / 0.1) }
    /// Donde las palabras le dejan su lugar al día.
    static let hands: CGFloat = 0.55
    /// El marco de color va a media luz mientras la tarjeta solo se asoma, y se enciende con la misma curva con la que cambian las letras
    /// y el hilo. Se mezcla con su fondo, nunca se transparenta.
    var frameShade: CGFloat { (1 - HoyTone.share(open)) / 2 }
    /// Si está tan cerca que puede verse en la siguiente deslizada.
    static func isNear(_ ahead: CGFloat) -> Bool { abs(ahead) <= 2 }

    func width(card: CGFloat) -> CGFloat { Self.mix(Self.peek, card, open) }

    static func card(in room: CGFloat, count: Int) -> CGFloat { count > 1 ? max(0, room - peek - gap) : room }
    static func unit(_ value: CGFloat) -> CGFloat { min(1, max(0, value)) }
    static func mix(_ from: CGFloat, _ to: CGFloat, _ share: CGFloat) -> CGFloat { from + (to - from) * share }
}

// MARK: - El dedo

/// Cuánto lleva movido el dedo, en tarjetas, y dónde van de verdad en la pantalla, también a media animación.
@MainActor @Observable
final class HoyDeckMotion {
    // Solo lo observan las piezas que siguen al dedo. La raíz recibe una única llegada.
    var destination: Int?
    @ObservationIgnored private var turn = 0

    func front(_ settled: Int) -> Int { destination ?? settled }

    @discardableResult func interrupt() -> Int {
        turn += 1
        return turn
    }

    func cancel() {
        interrupt()
        destination = nil
        left = nil
        drag = 0
        grab = nil
    }

    func land(_ ticket: Int, select: (Int) -> Void) {
        guard turn == ticket else { return }
        left = nil
        guard let destination else { return }
        // Todo en un paso y sin animación: si el destino se suelta antes de que el Inicio elija, la tarjeta brinca y llega dos veces.
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            self.destination = nil
            select(destination)
        }
    }

    var drag: CGFloat = 0
    /// Con Reducir movimiento, dónde se quedó el mazo que se va: se funde ahí, sin regresar a su tarjeta.
    var left: (at: Int, drag: CGFloat)?
    @ObservationIgnored let shown = Shown()
    @ObservationIgnored var room: CGFloat = 0
    @ObservationIgnored fileprivate var grab: (from: CGFloat, at: CGFloat)?

    /// Lo último que se dibujó. Solo lo escribe la animación y solo lo lee el dedo al agarrar el mazo.
    final class Shown: @unchecked Sendable { var drag: CGFloat = 0 }

    /// El mazo de esa tarjeta se funde donde está. El que llega empieza en su lugar: sin esto se agarraba desde donde se soltó el otro.
    func leave(_ at: Int) {
        left = (at, drag)
        shown.drag = 0
    }
    func drag(at: Int) -> CGFloat { left?.at == at ? left?.drag ?? drag : drag }

    /// Fuera de las orillas el dedo jala un tercio.
    static let resistance: CGFloat = 0.35
    /// Lo que cuenta la velocidad del dedo al soltar.
    static let throwShare: CGFloat = 0.18

    /// A qué tarjeta se va al soltar: la más cercana según el dedo y su velocidad, y nunca salta más de una.
    static func landing(at: Int, drag: CGFloat, velocity: CGFloat, count: Int) -> Int {
        let target = Int((CGFloat(at) + drag + velocity * throwShare).rounded())
        return min(max(target, at - 1, 0), at + 1, max(0, count - 1))
    }

    /// Hasta dónde llega el mazo con el dedo ahí.
    static func pull(at: Int, drag: CGFloat, count: Int) -> CGFloat {
        let position = CGFloat(at) + drag, end = CGFloat(max(0, count - 1))
        if position < 0 { return position * resistance - CGFloat(at) }
        if position > end { return end + (position - end) * resistance - CGFloat(at) }
        return drag
    }
}

// MARK: - El mazo

struct HoyDeck<Slot: Identifiable, Card: View, Menu: View>: View {
    let slots: [Slot]
    let settled: Int
    private var at: Int { motion.front(settled) }
    let motion: HoyDeckMotion
    let look: (Slot) -> HoyCardLook
    /// El día que solo está de visita usa siempre la misma tarjeta: al elegir otro cambian su foto y sus palabras, y nunca se leen dos.
    var isVisit: (Slot) -> Bool = { _ in false }
    /// La de hoy: de ahí sale y ahí regresa la sesión.
    let zooms: (Slot) -> Bool
    let onSelect: (Slot) -> Void
    /// Con el dedo, el Inicio se entera cuando la tarjeta ya llegó: enterarse a medio camino la frenaba. Nil: se entera al soltar.
    var onLand: ((Slot) -> Void)?
    /// Tocar la foto de la que está enfrente.
    let onPhoto: (Slot) -> Void
    @ViewBuilder let menu: (Slot) -> Menu
    @ViewBuilder let card: (Slot) -> Card
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            cards
                // Con Reducir movimiento el mazo no se desliza solo: una tarjeta se funde en la otra.
                .id(reduceMotion && slots.indices.contains(at) ? AnyHashable(slots[at].id) : AnyHashable(0))
                .transition(.opacity)
        }
        .contentShape(Rectangle())
        .gesture(HorizontalPan(onChange: pulled, onEnd: released))
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { motion.room = $0 }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Tus entrenamientos", comment: "VoiceOver: el mazo de tarjetas del Inicio"))
    }

    private var cards: some View {
        HoyDeckLayout {
            ForEach(slots.enumerated().map { Place(id: isVisit($1) ? "visita" : AnyHashable($1.id), index: $0, slot: $1) }) { place in
                let index = place.index, slot = place.slot
                HoyDeckCard(index: index, settled: settled, count: slots.count, motion: motion, look: look(slot), zooms: zooms(slot),
                            onSelect: { onSelect(slot) }, onPhoto: { onPhoto(slot) }) { card(slot) }
                    .contextMenu { menu(slot) }
                    .transition(.opacity)
            }
        }
    }

    private struct Place: Identifiable { let id: AnyHashable, index: Int, slot: Slot }

    private var step: CGFloat { max(1, HoyCardPose.card(in: motion.room, count: slots.count) + HoyCardPose.gap) } // diseño: libre — de una tarjeta a la otra

    /// El mazo se agarra donde va, aunque todavía se esté acomodando.
    private func pulled(_ translation: CGFloat) {
        if motion.grab == nil { motion.interrupt() }
        let grab = motion.grab ?? (from: motion.shown.drag, at: translation)
        motion.grab = grab
        if motion.left != nil { motion.left = nil }
        var transaction = Transaction()
        transaction.tracksVelocity = true
        withTransaction(transaction) {
            motion.drag = HoyDeckMotion.pull(at: at, drag: grab.from - (translation - grab.at) / step, count: slots.count)
        }
    }

    private func released(_ translation: CGFloat, _ velocity: CGFloat) {
        guard motion.grab != nil else { return }
        motion.grab = nil
        let target = HoyDeckMotion.landing(at: at, drag: motion.drag, velocity: -velocity / step, count: slots.count)
        let ticket = motion.interrupt()
        if reduceMotion, target != at { motion.leave(at) }
        withAnimation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion), completionCriteria: .logicallyComplete) {
            motion.drag = 0
            if target != at {
                if onLand != nil { motion.destination = target } else if slots.indices.contains(target) { onSelect(slots[target]) }
            }
        } completion: {
            motion.land(ticket) { index in
                if slots.indices.contains(index) { onLand?(slots[index]) }
            }
        }
    }
}

/// Todas las tarjetas miden lo mismo: el ancho de la de enfrente y el alto de la que más pide.
struct HoyDeckLayout: Layout {
    func makeCache(subviews: Subviews) -> CGSize? { nil }
    func updateCache(_ cache: inout CGSize?, subviews: Subviews) { cache = nil }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout CGSize?) -> CGSize {
        let room = proposal.replacingUnspecifiedDimensions().width
        if let cache, room == cache.width { return cache }
        let card = ProposedViewSize(width: HoyCardPose.card(in: room, count: subviews.count), height: nil)
        let size = CGSize(width: room, height: subviews.map { $0.sizeThatFits(card).height }.max() ?? 0)
        cache = size
        return size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout CGSize?) {
        let card = ProposedViewSize(width: HoyCardPose.card(in: bounds.width, count: subviews.count), height: bounds.height)
        for subview in subviews { subview.place(at: bounds.origin, proposal: card) }
    }
}

private struct HoyZoomSource: ViewModifier {
    let isOn: Bool
    func body(content: Content) -> some View {
        if isOn { content.sessionZoomSource(cornerRadius: CenitRadius.card) } else { content }
    }
}

// MARK: - Una tarjeta

/// Lo que se ve de una tarjeta sin contar sus palabras.
struct HoyCardLook: Equatable {
    var art: HoyCardArt.Picture
    /// El marco, del color de su rutina. Nil: el contorno tenue.
    var frame: Color?
    /// Lo que mide: más grueso el día que toca.
    var line: CGFloat = CenitStroke.today
    /// Rompiste un récord ese día: su marco va en dorado y la primera vez se dibuja.
    var record: String?
    /// Su día, cuando solo se asoma: «Lun».
    var label: String
    /// Lo que dice VoiceOver al traerla al frente.
    var spoken: String
    /// Lo que abre su foto, si abre algo.
    var opens: String?
}

/// Lee el dedo y se lo pasa a la tarjeta. Solo esto se rehace en cada cuadro, no las palabras de adentro.
private struct HoyDeckCard<Content: View>: View {
    let index: Int
    let settled: Int
    private var at: Int { motion.front(settled) }
    let count: Int
    let motion: HoyDeckMotion
    let look: HoyCardLook
    let zooms: Bool
    let onSelect: () -> Void
    let onPhoto: () -> Void
    @ViewBuilder let content: Content
    @Environment(\.hoyLanding) private var landing

    var body: some View {
        let end = CGFloat(max(0, count - 1)), position = CGFloat(at) + motion.drag(at: at)
        let inside = min(max(position, 0), end), lands = landing.beat(ahead: index - at)
        HoyCardFrame(ahead: CGFloat(index) - inside, left: end - inside, over: position - inside,
                     place: count < 2 ? .only : index == count - 1 ? .last : index == count - 2 ? .nextToLast : .inner,
                     isFront: index == at, look: look, zooms: zooms, shown: motion.left?.at == at ? nil : motion.shown, onSelect: onSelect, onPhoto: onPhoto, content: content)
            .modifier(HoyLands(beat: lands.beat, slides: lands.enters ? HoyCardPose.away : 0))
    }
}

/// La tarjeta con su foto, su marco y sus palabras, vista por su ventana.
struct HoyCardFrame<Content: View>: View, Animatable {
    var ahead: CGFloat
    var left: CGFloat
    var over: CGFloat
    let place: HoyCardPose.Place
    let isFront: Bool
    let look: HoyCardLook
    let zooms: Bool
    /// Nil en el mazo que se va: ya no dice dónde está el dedo.
    let shown: HoyDeckMotion.Shown?
    let onSelect: () -> Void
    let onPhoto: () -> Void
    let content: Content
    @Environment(\.hoyCardHeight) private var height

    nonisolated var animatableData: AnimatablePair<CGFloat, AnimatablePair<CGFloat, CGFloat>> {
        get { AnimatablePair(ahead, AnimatablePair(left, over)) }
        set {
            ahead = newValue.first
            left = newValue.second.first
            over = newValue.second.second
            report()
        }
    }

    /// La de enfrente dice dónde va, para poder agarrar el mazo a medio camino.
    nonisolated private func report() { if isFront { shown?.drag = over - ahead } }

    /// El alto de una tarjeta; con letra grande crece con sus palabras.
    static var height: CGFloat { 348 }

    /// En el Duo cerrado la tarjeta cede o toma lo que dejan la fila y los inicios rápidos: contraído, todo cabe en 678 puntos exactos.
    nonisolated static var shortest: CGFloat { 334 }
    static func short(notice: Bool, quick: Bool) -> CGFloat { shortest + (notice ? 0 : 32) - (quick ? 68 : 0) }
    static var inset: CGFloat { 22 }

    var body: some View {
        let _ = report()
        let motion = HoyCardMove(ahead: ahead, left: left, over: over, place: place)
        // El ancho no importa para saber qué tan abierta va.
        let pose = motion.pose(card: height)
        let window = HoyCardWindow(open: pose.open)
        content
            .frame(maxWidth: .infinity, minHeight: height, maxHeight: .infinity, alignment: .bottomLeading)
            .modifier(HoyCardShift(move: motion, words: true))
            .opacity(pose.words)
            .allowsHitTesting(isFront)
            // Agrupado antes: un «no está escondido» suelto por fuera destapa todo lo que adentro sí lo está.
            .accessibilityElement(children: .contain)
            .accessibilityHidden(!isFront)
            .background {
                Button(action: onPhoto) { HoyCardArt(picture: look.art, open: pose.open, side: ahead > 0 ? 1 : -1, isNear: HoyCardPose.isNear(ahead)) }
                    .buttonStyle(.cenitPress)
                    .disabled(look.opens == nil || !isFront)
                    .accessibilityLabel(Text(verbatim: look.opens ?? ""))
                    .accessibilityHidden(look.opens == nil || !isFront)
            }
            .overlay(alignment: .bottom) {
                Text(verbatim: look.label).cenitFont(.meta, weight: .semibold).foregroundStyle(CenitColor.label)
                    .lineLimit(1).minimumScaleFactor(CenitShrink.last)
                    // Lo que se asoma mide siempre lo mismo: con letra enorme el día tocaba las dos orillas.
                    .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                    .frame(width: HoyCardPose.peek - CenitSpacing.item) // diseño: libre — el día cabe en lo que se asoma
                    .padding(.bottom, Self.inset)
                    .opacity(pose.label)
                    .accessibilityHidden(true)
            }
            .overlay {
                if !isFront {
                    Button(action: onSelect) { Color.clear.contentShape(Rectangle()) }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text(verbatim: look.spoken))
                }
            }
            .cenitClip(window)
            // Por dentro la tarjeta siempre es oscura; su marco va con la página: en claro, el mismo tono que el hilo que llega a él.
            .environment(\.colorScheme, .dark)
            .overlay {
                if let record = look.record { HoyRecordFrame(period: record, open: pose.open) } else {
                    window.stroke(look.frame.map { $0.mix(with: CenitColor.Hero.scrim.color, by: pose.frameShade) } ?? CenitColor.Stage.raisedClose.color, inset: look.frame == nil ? CenitStroke.outline : look.line)
                        .allowsHitTesting(false)
                }
            }
            .background { window.fill(CenitColor.Hero.scrim.color).cenitRaisedShadow().environment(\.colorScheme, .dark) }
            .contentShape(.contextMenuPreview, RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
            // Por dentro del movimiento: el sistema recorta lo que marca como origen, y corrida a la derecha salía cortada.
            .modifier(HoyZoomSource(isOn: zooms))
            .modifier(HoyCardShift(move: motion, words: false))
            .opacity(pose.opacity)
            .allowsHitTesting(pose.opacity > CenitAlpha.half)
            .accessibilityElement(children: .contain)
            .accessibilityHidden(pose.opacity < CenitAlpha.half)
    }
}

/// Lo que le falta a una tarjeta, sin saber todavía cuánto mide.
struct HoyCardMove: Equatable, Sendable {
    var ahead: CGFloat
    var left: CGFloat
    var over: CGFloat
    var place: HoyCardPose.Place

    func pose(card: CGFloat) -> HoyCardPose { HoyCardPose(ahead: ahead, left: left, over: over, place: place, card: card) }
}

/// Pone la tarjeta en su lugar o deja sus palabras pegadas a la orilla izquierda de la ventana.
private struct HoyCardShift: GeometryEffect {
    let move: HoyCardMove
    let words: Bool

    nonisolated func effectValue(size: CGSize) -> ProjectionTransform {
        let pose = move.pose(card: size.width)
        let margin = (size.width - pose.width(card: size.width)) / 2
        return ProjectionTransform(CGAffineTransform(translationX: words ? margin : pose.x - margin, y: 0))
    }
}

/// La ventana: al centro de la tarjeta, tan ancha como va abierta.
struct HoyCardWindow: Shape {
    let open: CGFloat
    var inset: CGFloat = 0

    nonisolated func path(in rect: CGRect) -> Path {
        let width = HoyCardPose.mix(min(HoyCardPose.peek, rect.width), rect.width, open)
        let window = CGRect(x: rect.midX - width / 2, y: rect.minY, width: width, height: rect.height).insetBy(dx: inset, dy: inset)
        return RoundedRectangle(cornerRadius: max(0, CenitRadius.card - inset), style: .continuous).path(in: window) // diseño: libre — la curva de adentro sigue a la de afuera
    }

    func stroke(_ color: Color, inset line: CGFloat) -> some View {
        HoyCardWindow(open: open, inset: line / 2).stroke(color, lineWidth: line)
    }
}

// MARK: - La imagen

/// **El único lugar que dibuja la imagen de una tarjeta.** Recibe cuánto va abierta (0 asomada, 1 enfrente, pegado al dedo)
/// y sus portadas de atrás hacia adelante. Las telas que se abren al pasar viven en `InicioCapas`.
struct HoyCardArt: View {
    struct Picture: Equatable {
        var layers: [String]
        /// La foto del descanso es más oscura: se aclara para que se lea su loma.
        var lifted = false
    }

    let picture: Picture
    let open: CGFloat
    /// 1 si espera a la derecha, −1 si ya pasó a la izquierda: hacia ahí se adelantan sus telas.
    var side: CGFloat = 1
    /// Las que quedan lejos no cargan sus telas.
    var isNear = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // Con Reducir movimiento no hay telas moviéndose: la tarjeta solo descubre más de su portada.
        let theme = reduceMotion ? nil : picture.layers.last.flatMap(HoyCloth.theme)
        ZStack {
            ForEach(picture.layers, id: \.self) { name in
                HoyPhoto(name: name)
                    .contrast(picture.lifted ? Self.lift : 1)
                    .brightness(picture.lifted ? (Self.lift - 1) / 2 : 0)
                    .transition(.opacity)
            }
            if let theme, let cover = picture.layers.last {
                CenitColor.Hero.scrim.color.opacity(1 - HoyClothMotion.coverLight(open)).allowsHitTesting(false)
                if isNear { HoyCloths(cover: cover, theme: theme, open: open, side: side).id(cover).transition(.opacity) }
            }
            HoyCardVeil(back: theme == nil ? 1 : HoyClothMotion.veil(open))
        }
        // Negro detrás de toda la pila: mientras una foto se funde en la otra, la tarjeta no se pone gris. Adentro taparía de golpe
        // la que se va.
        .background(CenitColor.Hero.scrim.color)
        .cenitClipped()
    }

    /// Cuánta luz gana la foto del descanso.
    static let lift = 1.32
}

/// El velo: transparente arriba, oscuro abajo, donde va el texto. Con letra grande el texto sube, y el velo con él. Mientras
/// no hay texto (`back` en 0) se queda abajo, detrás del día.
private struct HoyCardVeil: View {
    let back: CGFloat
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let raised = typeSize.isAccessibilitySize, large = typeSize > .xLarge
        LinearGradient(stops: [
            .init(color: CenitColor.Hero.scrim.color.opacity(0), location: HoyCardPose.mix(0.56, raised ? 0 : large ? 0.12 : 0.26, back)),
            .init(color: CenitColor.Hero.scrim.color.opacity(CenitAlpha.scrim), location: HoyCardPose.mix(0.94, raised ? 0.2 : large ? 0.45 : 0.66, back)),
            .init(color: CenitColor.Hero.scrim.color, location: HoyCardPose.mix(1, 0.92, back)),
        ], startPoint: .top, endPoint: .bottom)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// La foto de una tarjeta, con sus lomas completas. Las fotos son verticales y la tarjeta baja: puesta al centro perdía lo
/// de arriba y las lomas salían mochas contra la orilla. Aquí la loma más alta queda siempre con aire arriba; lo que no cabe
/// es lo de abajo, que ya es negro.
struct HoyPhoto: View {
    let name: String

    /// A qué altura de cada foto empieza su loma más alta, de 0 (arriba) a 1. Lo cuida `AperturasTests` midiendo la foto.
    nonisolated static let crests: [String: CGFloat] = [
        "descanso-1": 0.20, "descanso-2": 0.115, "descanso-3": 0.12,
        "hero-brazos-1": 0.025, "hero-brazos-2": 0.11, "hero-cardio-1": 0.11, "hero-cardio-2": 0.07, "hero-core-1": 0.125, "hero-core-2": 0.145,
        "hero-empuje-1": 0.07, "hero-empuje-2": 0.05, "hero-espalda-1": 0.13, "hero-espalda-2": 0.155, "hero-full-1": 0.155, "hero-full-2": 0.14,
        "hero-gluteo-1": 0.125, "hero-gluteo-2": 0.08, "hero-hombros-1": 0.13, "hero-hombros-2": 0, "hero-pecho-1": 0.085, "hero-pecho-2": 0,
        "hero-pierna-1": 0.11, "hero-pierna-2": 0.095, "hero-rapido-1": 0.085, "hero-rapido-2": 0.13, "hero-tiron-1": 0.11, "hero-tiron-2": 0.095,
    ]
    /// Alto entre ancho de las fotos.
    nonisolated static let proportion: CGFloat = 1.5
    /// El aire entre la orilla de arriba de la tarjeta y la loma más alta.
    nonisolated static let air: CGFloat = 20

    /// Cuánto se sube la foto en una tarjeta de ese tamaño, sin dejar hueco abajo.
    nonisolated static func lift(_ name: String, in card: CGSize) -> CGFloat {
        let height = max(card.height, card.width * proportion)
        // En una tarjeta baja las palabras empiezan casi arriba: la tela sube lo mismo y lo más claro no les queda detrás.
        return min(max(0, height * (crests[name] ?? 0) - air + max(0, HoyCardFrame<EmptyView>.shortest - card.height)), height - card.height)
    }

    var body: some View {
        GeometryReader { proxy in
            Image(name).resizable().scaledToFill()
                .frame(width: proxy.size.width, height: proxy.size.height, alignment: .top)
                .offset(y: -Self.lift(name, in: proxy.size))
        }
        .accessibilityHidden(true)
    }
}

extension EnvironmentValues {
    /// Lo que mide la tarjeta del día.
    @Entry var hoyCardHeight: CGFloat = 348
}

// MARK: - Los círculos

/// Un círculo por día de rutina, junto a la fecha: la letra dice cuál y el color, qué toca. Lleno, ya lo hiciste; con orilla
/// gruesa, es hoy; delgada, lo que viene; gris, descanso.
struct HoyMarks<Slot: Identifiable>: View {
    struct Mark {
        var color: Color
        var style: Style
        /// La letra del día.
        var letter: String
        var spoken: String
        enum Style { case done, today, planned, rest }
    }

    let slots: [Slot]
    let at: Int
    /// De un círculo al otro. Apretados van más chicos y sin letra.
    let step: CGFloat
    /// Apagados no se tocan ni los lee VoiceOver. Va en cada uno: escondidos desde afuera, VoiceOver los seguía encontrando.
    let isLive: Bool
    let motion: HoyDeckMotion
    let mark: (Slot) -> Mark
    let onSelect: (Slot) -> Void

    static var steps: [CGFloat] { [30, 28, 26, 24, 23, 22, 20, 17, 14] }
    static var ring: CGFloat { 18 }
    static var smallRing: CGFloat { 10 }
    /// La orilla del de hoy y la del descanso.
    static var now: CGFloat { 2.5 }

    /// Entre un círculo y otro siempre se ve hilo. Más chico que con letra, ya no la lleva.
    static func ring(step: CGFloat) -> CGFloat { step >= 22 ? min(ring, step - 7) : smallRing }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(slots.enumerated()), id: \.element.id) { index, slot in
                let mark = mark(slot)
                Button { onSelect(slot) } label: {
                    HoyMarkGlow(index: index, at: at, motion: motion) { dot(mark) }
                        .frame(width: step, height: CenitButtonHeight.minTapTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(verbatim: mark.spoken))
                .accessibilityHidden(!isLive)
                .allowsHitTesting(isLive)
                .accessibilityAddTraits(index == at ? .isSelected : [])
                .transition(.opacity)
            }
        }
    }

    private func dot(_ mark: Mark) -> some View {
        let ring = Self.ring(step: step)
        return Circle().fill(mark.style == .done ? mark.color : .clear)
            .overlay { Circle().strokeBorder(mark.color, lineWidth: mark.style == .planned ? CenitStroke.hairline : mark.style == .done ? 0 : Self.now) }
            .overlay {
                if ring > Self.smallRing {
                    Text(verbatim: mark.letter).cenitFont(.chartLabel, weight: .semibold)
                        .foregroundStyle(mark.style == .done ? CenitColor.page : CenitColor.label)
                        .lineLimit(1).minimumScaleFactor(CenitShrink.last)
                        // El círculo mide siempre lo mismo.
                        .dynamicTypeSize(...DynamicTypeSize.large)
                }
            }
            .frame(width: ring, height: ring)
    }
}

/// Cuánto crece un círculo conforme su tarjeta llega al frente.
enum HoyMarkSize {
    nonisolated static func scale(_ near: CGFloat) -> CGFloat { HoyCardPose.mix(0.92, 1.1, HoyCardPose.unit(near)) }
}

private struct HoyMarkGlow<Dot: View>: View {
    let index: Int
    let at: Int
    let motion: HoyDeckMotion
    @ViewBuilder let dot: Dot
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        // Crece y se enciende conforme su tarjeta llega al frente. En claro no se apaga: su letra dejaría de leerse.
        let near = HoyCardPose.unit(1 - abs(CGFloat(index - at) - motion.drag)), light = HoyTone.share(near)
        dot.scaleEffect(HoyMarkSize.scale(near)).opacity(HoyCardPose.mix(scheme == .dark ? 0.8 : 1, 1, light)) // diseño: libre — la luz va pegada al dedo
    }
}
