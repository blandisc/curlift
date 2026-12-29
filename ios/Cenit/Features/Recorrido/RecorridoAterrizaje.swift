import SwiftUI
import UIKit
import CenitDesign

// Del recorrido al Inicio sin corte: el Inicio se arma completo debajo del recorrido y, ya listo, la tarjeta de tu primer
// día viaja a su lugar en el mazo y tu programa se vuelve su renglón. Lo único que entra de nuevo es la tarjeta del día
// siguiente y tu foto. En ningún cuadro falta la tarjeta: la del recorrido no se apaga hasta que la del Inicio ya está
// debajo, del mismo tamaño y en el mismo lugar (`RecorridoTests.theCardIsNeverMissing`).

/// La salida a medio camino. Vive en `AppModel` desde que dejas el recorrido hasta que el Inicio queda solo.
@MainActor @Observable
final class RecorridoLanding {
    /// Lo que mide el Inicio en la pantalla mientras espera debajo.
    struct Places: Equatable {
        /// El mazo completo, la fila de abajo y el nombre de la app.
        var deck = CGRect.zero, row = CGRect.zero, brand = CGPoint.zero
        /// «Empezar» en la tarjeta de tu primer día; vacío si no lo trae (hoy no toca).
        var button = CGRect.zero
        /// Cuántas tarjetas hay y cuántas faltan para la de tu primer día: 0 es la de enfrente; 1, la que se asoma.
        var count = 1, ahead = 0

        var isMeasured: Bool { deck.width > 0 && row.width > 0 }

        /// Dónde queda la tarjeta de tu primer día.
        @MainActor var card: CGRect {
            let front = HoyCardPose.card(in: deck.width, count: count)
            return ahead == 0 ? CGRect(x: deck.minX, y: deck.minY, width: front, height: deck.height)
                : CGRect(x: deck.minX + front + HoyCardPose.gap, y: deck.minY, width: HoyCardPose.peek, height: deck.height)
        }
    }

    let model: RecorridoModel
    /// Con Reducir movimiento nada viaja: se van las palabras y luego una pantalla se funde en la otra, sin leer dos a la vez.
    let isStill: Bool
    /// Las medidas del recorrido; nil si no hay una tarjeta que llevar (llegaste por un respaldo o tu historial): solo se funde.
    private(set) var frame: RecorridoFrame?
    /// El Inicio ya está completo debajo: el recorrido se puede quitar.
    private(set) var isReady = false
    /// El recorrido ya no está encima: puede empezar el viaje.
    var isBare = false
    /// Cuánto lleva el viaje, de 0 a 1.
    var p: CGFloat = 0
    /// A dónde va cada pieza. Se fija al arrancar: nada cambia de rumbo.
    private(set) var goal: Places?
    /// La pantalla de ahora: si abres o cierras el Duo mientras espera, ya no es la de la tarjeta.
    @ObservationIgnored var screen: CGSize
    /// Lo último que midió el Inicio.
    @ObservationIgnored var places = Places()

    init(model: RecorridoModel, frame: RecorridoFrame?, isStill: Bool = false) {
        self.model = model
        self.isStill = isStill
        self.frame = frame
        screen = frame?.size ?? .zero
    }

    /// Hay una tarjeta que llevar a su lugar.
    var carries: Bool { frame != nil }

    /// El Inicio avisa que ya está. `keeps`: la pantalla es la misma en que quedó la tarjeta y se puede viajar.
    func ready(keeps: Bool) {
        if !keeps || !places.isMeasured { frame = nil }
        goal = places
        isReady = true
    }

    // MARK: Los tiempos

    /// Todo sale de un mismo reloj.
    static let seconds = 0.62

    /// Primero cada pieza llega a su lugar; las palabras de antes se van y, ya encima de la del Inicio, la foto se apaga.
    enum Beat {
        static let travel: ClosedRange<CGFloat> = 0...0.45
        static let page: ClosedRange<CGFloat> = 0...0.45
        static let words: ClosedRange<CGFloat> = 0.2...0.46
        static let cover: ClosedRange<CGFloat> = 0.46...0.74
        /// Lo que dice la tarjeta se cruza con lo de ahora en el mismo lugar, y su botón no se apaga hasta que todo lo demás llegó.
        static let talk: ClosedRange<CGFloat> = 0.46...0.68
        static let button: ClosedRange<CGFloat> = 0.76...0.78
        /// Con Reducir movimiento: primero las palabras, luego todo lo demás.
        static let stillWords: ClosedRange<CGFloat> = 0...0.4, still: ClosedRange<CGFloat> = 0.36...0.85
        /// Las piezas del Inicio que esperan a la suya aparecen ya cubiertas por ella.
        static let lands: ClosedRange<CGFloat> = 0.45...0.46
        /// La fecha, los círculos y su hilo; lo de abajo; y lo único que entra: la tarjeta que sigue y tu foto.
        static let line: ClosedRange<CGFloat> = 0.3...0.6
        static let below: ClosedRange<CGFloat> = 0.4...0.75
        static let enters: ClosedRange<CGFloat> = 0.5...0.95
    }

    nonisolated static func share(_ p: CGFloat, _ beat: ClosedRange<CGFloat>) -> CGFloat {
        HoyEntryRamp.eased(HoyEntryRamp.unit(p, beat.lowerBound, beat.upperBound))
    }

    /// Dónde va una pieza a esa altura del viaje.
    nonisolated static func place(_ p: CGFloat, from: CGRect, to: CGRect) -> CGRect {
        let share = share(p, Beat.travel)
        func mix(_ a: CGFloat, _ b: CGFloat) -> CGFloat { HoyCardPose.mix(a, b, share) }
        return CGRect(x: mix(from.minX, to.minX), y: mix(from.minY, to.minY), width: mix(from.width, to.width), height: mix(from.height, to.height))
    }
}

// MARK: - El cambio

/// Tapa el cambio con una foto de lo que se ve. En cuanto hay dos juegos de pestañas, el sistema le quita su lugar al de encima, y
/// el del Inicio tarda unos cuadros en acomodarse: en el Duo abierto salían abajo y luego brincaban al lado.
@MainActor
final class RecorridoCurtain {
    fileprivate(set) weak var window: UIWindow?
    private var photo: UIView?
    /// La foto cubre solo las pestañas.
    private var isPartial = false
    /// Lo que tardan las pestañas en quedar en su lugar.
    private static let settles = 300
    private static let fades = 0.3
    /// Lo que mide la orilla de abajo donde el sistema las pone un instante.
    private static let edge: CGFloat = 84

    /// Antes de que exista lo de abajo: después, la foto ya saldría con las pestañas fuera de su lugar.
    /// - Parameter onlyTabs: la foto cubre solo las pestañas y donde brincarían; lo demás sigue vivo y se puede mover.
    func close(onlyTabs: Bool = false) {
        // Una foto entera reemplaza a la de las pestañas; la de las pestañas nunca se repite.
        guard photo == nil || (isPartial && !onlyTabs), let window, let photo = window.snapshotView(afterScreenUpdates: false) else { return }
        let before = self.photo
        isPartial = onlyTabs
        photo.accessibilityElementsHidden = true
        if onlyTabs {
            let path = UIBezierPath(rect: CGRect(x: 0, y: window.bounds.maxY - Self.edge, width: window.bounds.width, height: Self.edge))
            for bar in Self.tabBars(in: window) { path.append(UIBezierPath(rect: bar.convert(bar.bounds, to: window))) }
            let mask = CAShapeLayer()
            mask.path = path.cgPath
            photo.layer.mask = mask
            photo.isUserInteractionEnabled = false
        }
        window.addSubview(photo)
        self.photo = photo
        before?.removeFromSuperview()
    }

    /// Ya no hubo cambio: la foto se quita sin más.
    func drop() {
        photo?.removeFromSuperview()
        photo = nil
    }

    private static func tabBars(in view: UIView) -> [UIView] {
        view.isHidden || view.alpha == 0 ? [] : view is UITabBar ? [view] : view.subviews.flatMap(tabBars)
    }

    /// Con el cambio hecho, espera a las pestañas y quita la foto: de golpe si lo de abajo es idéntico (`isSame`), o fundiéndose.
    func open(isSame: Bool) {
        Task {
            try? await Task.sleep(for: .milliseconds(Self.settles))
            guard let photo else { return }
            self.photo = nil
            if isSame { photo.removeFromSuperview() } else {
                UIView.animate(withDuration: Self.fades, delay: 0, options: .curveEaseOut) { photo.alpha = 0 } completion: { _ in photo.removeFromSuperview() }
            }
        }
    }
}

/// Le dice a la cortina en qué ventana está.
struct RecorridoCurtainAnchor: UIViewRepresentable {
    let curtain: RecorridoCurtain

    final class Anchor: UIView {
        var curtain: RecorridoCurtain?
        override func didMoveToWindow() {
            super.didMoveToWindow()
            if let window { curtain?.window = window }
        }
    }

    func makeUIView(context: Context) -> Anchor {
        let anchor = Anchor()
        anchor.curtain = curtain
        anchor.isUserInteractionEnabled = false
        return anchor
    }

    func updateUIView(_ anchor: Anchor, context: Context) {}
}

// MARK: - Lo que se mueve

/// Una pieza que viaja de su lugar en el recorrido al suyo en el Inicio, y ya encima se apaga.
struct RecorridoCarried<Content: View>: View, Animatable {
    var p: CGFloat
    let from: CGRect
    let to: CGRect
    var fades = RecorridoLanding.Beat.cover
    @ViewBuilder let content: (CGSize) -> Content

    nonisolated var animatableData: CGFloat { get { p } set { p = newValue } }

    var body: some View {
        let place = RecorridoLanding.place(p, from: from, to: to)
        content(place.size)
            .recorridoPlace(x: place.minX, y: place.minY, width: place.width, height: place.height)
            .opacity(1 - RecorridoLanding.share(p, fades))
    }
}

/// Lo que se acomoda dentro de una pieza mientras ella viaja.
struct RecorridoShifts: ViewModifier, Animatable {
    var p: CGFloat
    let by: CGSize
    nonisolated var animatableData: CGFloat { get { p } set { p = newValue } }
    func body(content: Content) -> some View {
        let share = RecorridoLanding.share(p, RecorridoLanding.Beat.travel)
        content.offset(x: by.width * share, y: by.height * share)
    }
}

/// Lo que se va en su tramo del viaje.
struct RecorridoFadesOut: ViewModifier, Animatable {
    var p: CGFloat
    let beat: ClosedRange<CGFloat>
    nonisolated var animatableData: CGFloat { get { p } set { p = newValue } }
    func body(content: Content) -> some View { content.opacity(1 - RecorridoLanding.share(p, beat)) }
}

/// Lo que llega al Inicio en su tramo. Fuera del viaje no hace nada.
struct HoyLands: ViewModifier {
    let beat: ClosedRange<CGFloat>
    /// Lo que se corre al entrar.
    var slides: CGFloat = 0
    @Environment(\.hoyLanding) private var landing
    func body(content: Content) -> some View { content.modifier(Arrival(p: landing.p, beat: beat, slides: slides)) }

    private struct Arrival: ViewModifier, Animatable {
        var p: CGFloat
        let beat: ClosedRange<CGFloat>
        let slides: CGFloat
        nonisolated var animatableData: CGFloat { get { p } set { p = newValue } }

        func body(content: Content) -> some View {
            let share = RecorridoLanding.share(p, beat)
            // Lo que espera ya está dibujado: aparecer de golpe costaba un cuadro.
            content.opacity(max(HoyEntryRamp.unseen, share)).offset(x: (1 - share) * slides)
        }
    }
}

/// Cuánto lleva el viaje para el Inicio, y cuál de sus tarjetas recibe a la de tu primer día.
struct HoyLandingShare: Equatable {
    var p: CGFloat = 1
    var ahead = 0
    /// Con letra grande tu programa va dentro de la tarjeta: nada viaja a su renglón, y solo aparece.
    var carriesRow = true

    var row: ClosedRange<CGFloat> { carriesRow ? RecorridoLanding.Beat.lands : RecorridoLanding.Beat.below }

    /// Cuándo se ve una tarjeta: la que recibe, ya cubierta; la de enfrente nunca falta; las demás entran.
    func beat(ahead index: Int) -> (beat: ClosedRange<CGFloat>, enters: Bool) {
        if index == ahead { return (RecorridoLanding.Beat.lands, false) }
        return index == 0 ? (-1...0, false) : (RecorridoLanding.Beat.enters, true)
    }
}

extension EnvironmentValues {
    @Entry var hoyLanding = HoyLandingShare()
}

// MARK: - En el Inicio

/// Dice dónde quedó una pieza en la pantalla, solo mientras hace falta.
struct HoyPlace: ViewModifier {
    let isOn: Bool
    let onPlace: (CGRect) -> Void
    func body(content: Content) -> some View {
        content.onGeometryChange(for: CGRect.self) { [isOn] proxy in isOn ? proxy.frame(in: .global) : .zero } action: { if isOn { onPlace($0) } }
    }
}

/// Dónde quedó el «Empezar» de tu primer día, para que el del recorrido llegue justo ahí.
struct HoyButtonPlace: ViewModifier {
    let routineKey: String
    @Environment(AppModel.self) private var app: AppModel?
    func body(content: Content) -> some View {
        content.modifier(HoyPlace(isOn: app?.landing?.model.firstRoutineKey == routineKey) { app?.landing?.places.button = $0 })
    }
}

/// La última pantalla del recorrido, dibujada dentro del Inicio y debajo de sus pestañas: idéntica a la que se quita, y de ahí viaja.
struct RecorridoLandingLayer: View {
    let landing: RecorridoLanding
    let app: AppModel

    var body: some View {
        if let frame = landing.frame {
            GeometryReader { proxy in
                let origin = proxy.frame(in: .global).origin
                RecorridoStage(model: landing.model, app: app, frame: frame, session: nil, onStart: {}, onLater: {}, onEmpty: {}, onFirstSet: {}, onClose: {},
                               sheet: .constant(nil), landing: landing)
                    .offset(x: -origin.x, y: -origin.y)
            }
            .ignoresSafeArea()
            .dynamicTypeSize(...RecorridoRoot.largest)
            .tint(CenitColor.label)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}
