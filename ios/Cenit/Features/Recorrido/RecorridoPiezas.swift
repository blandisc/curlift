import SwiftUI
import CenitDesign

// Las piezas que se repiten en el recorrido.

/// Lo que llega de abajo, uno tras otro, la primera vez que se ve. Con Reducir movimiento ya está en su lugar.
struct RecorridoRise: ViewModifier {
    let seconds: Double
    let delay: Double
    var distance: CGFloat = 16
    var isOn = true
    /// Sin esto solo se mueve: el texto se ve aunque la animación no avance.
    var fades = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var arrived = false

    func body(content: Content) -> some View {
        let rests = !isOn || arrived || reduceMotion
        content
            .opacity(rests || !fades ? 1 : 0)
            .offset(y: rests ? 0 : distance)
            .onAppear {
                guard !arrived else { return }
                withAnimation(CenitMotion.animation(CenitMotion.arrive(seconds, after: delay), reduceMotion: reduceMotion)) { arrived = true }
            }
    }
}

extension View {
    /// - Parameter isOn: solo la primera vez, no al regresar.
    /// - Parameter fades: solo en el recorrido; en las demás pantallas el texto está a la vista desde que abre.
    func recorridoRise(_ seconds: Double, after delay: Double, distance: CGFloat = 16, isOn: Bool = true, fades: Bool = true) -> some View {
        modifier(RecorridoRise(seconds: seconds, delay: delay, distance: distance, isOn: isOn, fades: fades))
    }

    /// En su lugar de la pantalla, desde la esquina de arriba.
    func recorridoPlace(x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat? = nil, alignment: Alignment = .topLeading) -> some View {
        frame(width: max(0, width), height: height.map { max(0, $0) }, alignment: alignment).offset(x: x, y: y)
    }
}

/// Lo de adentro de una tarjeta llena su alto; si con letra grande no cabe, se desliza.
struct RecorridoPane<Content: View>: View {
    let height: CGFloat
    /// Se desvanece en el color de la tarjeta; no sirve sobre una foto ni sobre la pantalla.
    var fades = false
    @ViewBuilder let content: Content

    /// Falta contenido abajo: se desvanece, para que se note que se desliza.
    @State private var hasMore = false
    private static var fade: CGFloat { CenitSpacing.stack }

    var body: some View {
        ScrollView {
            FillsAtLeast(height: height) { content }
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicators(.hidden)
        .onScrollGeometryChange(for: Bool.self) { $0.contentSize.height - $0.visibleRect.maxY > 1 } action: { hasMore = $1 }
        .overlay(alignment: .bottom) {
            LinearGradient(colors: [CenitColor.card.opacity(0), CenitColor.card], startPoint: .top, endPoint: .bottom)
                .frame(height: Self.fade)
                .opacity(fades && hasMore ? 1 : 0)
                .allowsHitTesting(false)
        }
        .frame(height: height)
    }
}

/// Un texto de varios renglones, parejos: el ancho más angosto en el que ocupa los mismos.
struct RecorridoBalance: Layout {
    private static let steps = 6

    private func size(_ proposal: ProposedViewSize, _ subviews: Subviews) -> CGSize {
        guard let text = subviews.first else { return .zero }
        let whole = text.sizeThatFits(proposal)
        guard proposal.width != nil, whole.height > text.sizeThatFits(.unspecified).height + 1 else { return whole }
        var low = whole.width / 2, best = whole.width
        for _ in 0..<Self.steps {
            let middle = (low + best) / 2
            if text.sizeThatFits(ProposedViewSize(width: middle, height: nil)).height <= whole.height { best = middle } else { low = middle }
        }
        return text.sizeThatFits(ProposedViewSize(width: best, height: nil))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { size(proposal, subviews) }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}

/// Mide lo de adentro: si cabe, le da el alto completo; si no, el que pide.
private struct FillsAtLeast: Layout {
    let height: CGFloat

    private func size(_ proposal: ProposedViewSize, _ subviews: Subviews) -> CGSize {
        guard let view = subviews.first else { return .zero }
        let width = proposal.width ?? view.sizeThatFits(.unspecified).width
        return CGSize(width: width, height: max(height, view.sizeThatFits(ProposedViewSize(width: width, height: nil)).height))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { size(proposal, subviews) }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}

/// «Práctica», «Ejemplo»: lo que ves no es tuyo.
struct RecorridoTag: View {
    let text: LocalizedStringResource

    var body: some View {
        Text(text).cenitText(.meta, weight: .semibold)
            .lineLimit(1)
            // Comparte el renglón con «Saltar intro»: crece hasta donde los dos caben.
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            .padding(.horizontal, CenitSpacing.group)
            .padding(.vertical, CenitSpacing.inline)
            .background(CenitFill(), in: Capsule())
    }
}

/// El marco tejido de tu primer día: tres hebras, las mismas de las letras y del hilo.
struct RecorridoWeaveFrame: View {
    let color: Color
    /// Lo que mide una hebra; su hueco mide lo mismo.
    static let strand: CGFloat = 1
    static let strands = 3
    /// Las tres van concéntricas con la esquina de la tarjeta.
    static let corner = CenitRadius.card
    /// Lo que mide de grueso la orilla completa.
    static let line = strand * CGFloat(2 * strands - 1)

    var body: some View {
        ZStack {
            ForEach(0..<Self.strands, id: \.self) { index in
                let inset = CGFloat(index) * 2 * Self.strand
                RoundedRectangle(cornerRadius: Self.corner - inset, style: .continuous)
                    .inset(by: inset)
                    .strokeBorder(color, lineWidth: Self.strand)
            }
        }
        .accessibilityHidden(true)
    }
}

/// La flecha de «esto abre algo».
struct RecorridoChevron: View {
    var body: some View {
        Image(systemName: "chevron.right").cenitIcon(.chevron).foregroundStyle(CenitColor.tertiaryLabel).accessibilityHidden(true)
    }
}

/// La foto de la tarjeta, con su velo para que se lea lo de encima. La primera vez, sus surcos se tejen y se vuelven foto.
struct RecorridoTextile: View, Animatable {
    let type: TrainingType
    /// Dos programas la usan distinta para no verse iguales que sus vecinos.
    let programID: String
    /// Lo que mide la tarjeta.
    var height: CGFloat
    /// 0, hebras sueltas; 1, la foto.
    var woven: CGFloat = 1

    nonisolated var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { .init(woven, height) }
        set { woven = newValue.first; height = newValue.second }
    }

    private static let photos: [TrainingType: String] = [
        .empuje: "empuje-2", .tiron: "tiron-1", .pierna: "pierna-2", .full: "full-1", .rapido: "rapido-2",
    ]
    /// La foto es más alta de lo que se usa: se aprovecha lo de arriba.
    private static let used = CGSize(width: 960, height: 1000)
    private static let whole: CGFloat = 1440
    private static let fromTop: CGFloat = 0.3
    private static let mirrored = "en-casa", close = "musculo-3"
    private static let zoom: CGFloat = 1.5, turn = Angle.degrees(8), corner = UnitPoint(x: 0.78, y: 0.62)

    static func grooves(_ type: TrainingType) -> [[CGFloat]] { photos[type].flatMap { all[$0] } ?? [] }
    private static let all: [String: [[CGFloat]]] = {
        guard let url = Bundle.main.url(forResource: "surcos", withExtension: "json"), let data = try? Data(contentsOf: url) else { return [:] }
        return (try? JSONDecoder().decode([String: [[CGFloat]]].self, from: data)) ?? [:]
    }()

    var body: some View {
        GeometryReader { proxy in
            let scale = max(proxy.size.width / Self.used.width, height / Self.used.height)
            let place = CGRect(x: (proxy.size.width - Self.used.width * scale) / 2, y: (height - Self.used.height * scale) * Self.fromTop,
                               width: Self.used.width * scale, height: Self.whole * scale)
            let photo = Image("hero-\(Self.photos[type] ?? "")")
            ZStack(alignment: .topLeading) {
                CenitColor.Hero.scrim.color
                Group {
                    if woven >= 1 {
                        photo.resizable().frame(width: place.width, height: place.height).offset(x: place.minX, y: place.minY)
                    } else {
                        Canvas { context, size in weave(photo, scale: scale, place: place, in: context, size: size) }
                    }
                }
                .frame(width: proxy.size.width, height: height, alignment: .topLeading)
                .scaleEffect(x: programID == Self.mirrored ? -1 : 1)
                .scaleEffect(programID == Self.close ? Self.zoom : 1, anchor: Self.corner)
                .rotationEffect(programID == Self.close ? Self.turn : .zero, anchor: Self.corner)
                RecorridoVeil().frame(height: height)
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
            .background(CenitColor.Hero.scrim.color)
            .cenitClipped()
        }
        .accessibilityHidden(true)
    }

    // MARK: El tejido

    private static let points = 12

    /// Cada hebra empieza pareja y cae en el surco de la foto; ya en su lugar engorda y deja ver la foto a través.
    private func weave(_ photo: Image, scale: CGFloat, place: CGRect, in context: GraphicsContext, size: CGSize) {
        guard woven > 0 else { return }
        let lines = Self.grooves(type).map { line in
            (0..<Self.points).map { CGPoint(x: place.minX + line[$0 * 2] * 0.96 * scale, y: place.minY + line[$0 * 2 + 1] * scale) }
        }.filter { ($0.map(\.y).min() ?? 0) < size.height }
        guard !lines.isEmpty else { return }
        let count = CGFloat(lines.count), falls = min(1, woven / 0.62), thick = Self.ease3((woven - 0.5) / 0.43)
        var path = Path()
        for (row, line) in lines.enumerated() {
            let turn = CGFloat(row) / count, eased = Self.ease3((falls - turn * 0.34) / 0.66), level = size.height * (0.1 + 0.86 * turn)
            var last = CGPoint.zero
            for (index, point) in line.enumerated() {
                let even = size.width * (CGFloat(index) / CGFloat(Self.points - 1) * 1.1 - 0.05)
                let next = CGPoint(x: point.x * eased + even * (1 - eased), y: level + (point.y - level) * eased)
                if index == 0 { path.move(to: next) } else {
                    path.addQuadCurve(to: CGPoint(x: (last.x + next.x) / 2, y: (last.y + next.y) / 2), control: last)
                }
                last = next
            }
            path.addLine(to: last)
        }
        if thick > 0 {
            context.drawLayer { layer in
                layer.clipToLayer { mask in
                    mask.stroke(path, with: .color(CenitColor.label), style: StrokeStyle(lineWidth: 2 + thick * size.height / count * 2.6, lineCap: .round, lineJoin: .round))
                }
                layer.draw(photo, in: place)
            }
        }
        let thin = min(1, woven / 0.12) * (1 - thick)
        if thin > 0.01 {
            context.stroke(path, with: .color(type.color.opacity(thin)), style: StrokeStyle(lineWidth: 1.7, lineJoin: .round))
        }
        let whole = (woven - 0.86) / 0.14
        if whole > 0 {
            var layer = context
            layer.opacity = whole
            layer.draw(photo, in: place)
        }
    }

    private static func ease3(_ value: CGFloat) -> CGFloat {
        let x = min(max(value, 0), 1)
        return x * x * (3 - 2 * x)
    }
}

/// De transparente arriba al tono de la tarjeta abajo, donde va el texto.
private struct RecorridoVeil: View {
    /// En la altura del segundo renglón, el blanco queda en 4.5 a 1 o más sobre lo más claro de cualquier foto.
    private static let stops: [(place: CGFloat, dark: Double)] = [(0, 0), (0.2, 0.68), (0.44, 0.8), (0.84, 1)]

    var body: some View {
        LinearGradient(stops: Self.stops.map { .init(color: CenitColor.Hero.scrim.color.opacity($0.dark), location: $0.place) },
                       startPoint: .top, endPoint: .bottom)
    }
}

/// El fondo del recorrido: la página con una luz del color de lo que ves y, en oscuro, su grano.
struct RecorridoBackdrop: View {
    let type: TrainingType
    /// En el descanso, un poco más de luz.
    var bright = false
    @Environment(\.colorScheme) private var scheme

    private static let light: (calm: Double, bright: Double, day: Double) = (0.2, 0.3, 0.1)
    private static let fades = UnitPoint(x: 0.5, y: 0.46)
    private static let grain: Double = 0.1

    var body: some View {
        ZStack {
            CenitColor.page
            LinearGradient(colors: [type.color, type.color.opacity(0)], startPoint: .top, endPoint: Self.fades)
                .opacity(scheme == .dark ? (bright ? Self.light.bright : Self.light.calm) : Self.light.day)
            if scheme == .dark { Image("grano").resizable(resizingMode: .tile).opacity(Self.grain) }
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}
