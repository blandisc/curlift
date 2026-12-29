import SwiftUI
import CenitDesign

/// La portada: el nombre se cose, sube el campo de color, entra la figura y la frase llega renglón por renglón. Al empezar, el
/// campo sube y se guarda.
struct RecorridoCover: View {
    let frame: RecorridoFrame
    /// Ya va de salida.
    let isLeaving: Bool
    let onStart: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var arrived = false
    @State private var phrase: CGFloat = 0

    private static let largest: (tall: CGFloat, short: CGFloat) = (58, 48)
    /// Lo que la separa del botón y del campo de color.
    private static let air: (tall: CGFloat, short: CGFloat) = (26, 16)
    /// El piso que se ve debajo de los pies, y lo menos que puede medir la figura.
    private static let ground: CGFloat = 16, least: CGFloat = 120
    /// Con letra grande la figura es más chica y su barra llegaba al nombre de la app: empieza debajo.
    private static let clear: CGFloat = 42
    private static let glow = UnitPoint(x: 0.5, y: 0.42)
    private static let spread: CGFloat = 0.7
    private static let rises: CGFloat = 56, leaves: CGFloat = 70

    private var air: CGFloat { frame.isShort ? Self.air.short : Self.air.tall }
    /// Donde acaba el campo de color.
    private var field: CGFloat { max(0, frame.button - 2 * air - phrase) }

    var body: some View {
        let figure = field - frame.top - (frame.isLargeType ? Self.clear : Self.air.tall)
        ZStack(alignment: .topLeading) {
            RadialGradient(colors: [Color(darkPlate: CenitColor.Cover.glow), Color(darkPlate: CenitColor.Cover.field)], center: Self.glow,
                           startRadius: 0, endRadius: max(frame.size.width, field) * Self.spread)
                .frame(width: frame.size.width, height: field)
                .mask { RecorridoField(share: reduceMotion || (arrived && !isLeaving) ? 1 : 0, toTop: isLeaving) }
                .opacity(reduceMotion && (!arrived || isLeaving) ? 0 : 1)
                .animation(moves(0.72, after: 0.06, leaving: 0.46), value: arrived)
                .animation(moves(0.72, after: 0.06, leaving: 0.46), value: isLeaving)
                .accessibilityHidden(true)
            if figure > Self.least {
                Maniqui(key: "overhead-press", floor: Self.ground)
                    // Al centro del botón: en el Duo, eso la aleja de la cámara y de la hora.
                    .frame(width: frame.width, height: figure)
                    .offset(x: frame.x, y: field - figure)
                    .offset(y: reduceMotion ? 0 : isLeaving ? -Self.leaves : arrived ? 0 : Self.rises)
                    .opacity(arrived && !isLeaving ? 1 : 0)
                    .animation(moves(0.76, after: 0.24, leaving: 0.24), value: arrived)
                    .animation(moves(0.76, after: 0.24, leaving: 0.24), value: isLeaving)
            }
            VStack(alignment: .leading, spacing: 0) {
                CenitCoverPhrase(lines, width: min(frame.width, RecorridoFrame.widest), limit: frame.isShort ? Self.largest.short : Self.largest.tall,
                                 arrived: arrived, reduceMotion: reduceMotion)
                Text("Programas basados en ciencia").cenitFont(.cardTitle, weight: .bold).foregroundStyle(CenitColor.label)
                    .padding(.top, CenitSpacing.group)
                    .recorridoRise(0.52, after: 0.9, distance: 14)
                Text("Te dicen qué toca hoy y cuándo subir el peso").cenitText(.supporting)
                    .padding(.top, CenitSpacing.inline)
                    .recorridoRise(0.52, after: 0.98, distance: 14)
            }
            .frame(width: frame.width, alignment: .leading)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { phrase = $0 }
            .offset(x: frame.x, y: frame.button - air - phrase)
            .modifier(RecorridoLeaves(isLeaving: isLeaving))
            CapsuleButton("Empezar", fullWidth: true, action: onStart)
                .accessibilityIdentifier("recorrido.empezar")
                .recorridoRise(0.42, after: 1.08, distance: 0)
                .recorridoPlace(x: frame.x, y: frame.button, width: frame.width)
                .modifier(RecorridoLeaves(isLeaving: isLeaving))
        }
        .opacity(phrase > 0 ? 1 : 0)
        .allowsHitTesting(!isLeaving)
        .accessibilityHidden(isLeaving)
        .onAppear { arrived = true }
    }

    private var lines: [String] {
        AppLanguage.isEnglish ? ["Strength training", "without the", "guesswork"] : ["Entrena fuerza", "sin adivinar"]
    }

    private func moves(_ seconds: Double, after delay: Double, leaving: Double) -> Animation {
        CenitMotion.animation(isLeaving ? CenitMotion.arrive(leaving) : CenitMotion.arrive(seconds, after: delay), reduceMotion: reduceMotion)
    }
}

/// El campo de color: entra desde su orilla de abajo y se guarda hacia arriba, pegado a la orilla de la pantalla.
private struct RecorridoField: Shape {
    var share: CGFloat
    let toTop: Bool
    nonisolated var animatableData: CGFloat { get { share } set { share = newValue } }

    func path(in rect: CGRect) -> Path {
        let height = rect.height * min(max(share, 0), 1)
        return Path(CGRect(x: rect.minX, y: toTop ? rect.minY : rect.maxY - height, width: rect.width, height: height))
    }
}

/// Lo que se quita de en medio enseguida, para que nada se lea encima de lo que llega.
private struct RecorridoLeaves: ViewModifier {
    let isLeaving: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.opacity(isLeaving ? 0 : 1)
            .animation(CenitMotion.animation(CenitMotion.arrive(0.14), reduceMotion: reduceMotion), value: isLeaving)
    }
}

/// El nombre de la app, tejido como en Entrenar.
struct RecorridoBrand: View {
    let color: Color
    /// Se cose una vez, en la portada.
    var sews = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var arrived: CGFloat = 0

    static let height: CGFloat = 25

    var body: some View {
        color
            .frame(width: HoyBrand.current.width(Self.height), height: Self.height)
            .mask { HoyBrandShape(weave: .woven, height: Self.height, arrived: sews ? arrived : 1, reduceMotion: reduceMotion) }
            .accessibilityElement()
            .accessibilityLabel(Text(verbatim: HoyBrand.current.name))
            .onAppear {
                guard sews else { return }
                withAnimation(CenitMotion.animation(CenitMotion.draw(1.6, after: 0.26), reduceMotion: reduceMotion)) { arrived = 1 }
            }
    }
}
