import SwiftUI

/// Una pastilla de `SquareRing`: su color y cuánto está llena (0 a 1).
public struct RingPill: Sendable {
    public var color: Color
    public var fill: Double

    public init(_ color: Color, fill: Double = 1) {
        self.color = color
        self.fill = min(max(fill, 0), 1)
    }
}

/// Un marco de pastillas alrededor de un dato: un cuadro de esquinas redondas hecho de tramos que empiezan arriba al centro
/// y siguen como las manecillas. Cada tramo lleva su color y cuánto está lleno (0 a 1); lo que falta es la pista gris. El
/// dato va centrado adentro.
///
/// Con letra de accesibilidad el marco se quita y queda solo el dato: un cuadro del ancho de la pantalla no ayuda a leer.
public struct SquareRing<Content: View>: View {
    /// El grueso de la línea, el aire entre tramos y lo redondo de las esquinas, del diseño del 26 nov.
    static var lineWidth: CGFloat { 6 }
    static var gap: CGFloat { 4 }
    static var cornerRadius: CGFloat { CenitRadius.card }

    private let pills: [RingPill]
    private let track: Color
    private let content: Content
    @Environment(\.dynamicTypeSize) private var typeSize
    /// Crece con la letra: el dato nunca toca el marco.
    @ScaledMetric(relativeTo: .title) private var height = SquareRingSize.height

    /// `track` es el color de lo que falta (la pista gris; el tiempo lo tiñe cuando ya dio una vuelta).
    public init(_ pills: [RingPill], track: Color = CenitColor.Chart.track.color, @ViewBuilder content: () -> Content) {
        self.pills = pills
        self.track = track
        self.content = content()
    }

    public var body: some View {
        if typeSize.isAccessibilitySize {
            content
        } else {
            // Un cuadro fijo, ahora más bajo, centrado en su parte de la fila, con el dato centrado adentro.
            Color.clear
                .frame(height: height)
                .frame(minWidth: SquareRingSize.minWidth, idealWidth: SquareRingSize.width, maxWidth: SquareRingSize.width)
                .overlay {
                    content
                        .lineLimit(1)
                        .minimumScaleFactor(CenitShrink.tight)
                        .padding(.horizontal, CenitSpacing.inline)
                        .padding(Self.lineWidth)
                }
                .background { GeometryReader { ring(in: $0.size) } }
                .frame(maxWidth: .infinity)
        }
    }

    private func ring(in size: CGSize) -> some View {
        let shape = SquareRingPath(inset: Self.lineWidth / 2, cornerRadius: Self.cornerRadius)
        let perimeter = shape.perimeter(in: CGRect(origin: .zero, size: size))
        let count = max(pills.count, 1)
        let slot = 1 / Double(count)
        // Con punta redonda, cada tramo crece medio grueso de cada lado: se recorta eso más el aire.
        let trim = perimeter > 0 ? (Self.gap + Self.lineWidth) / perimeter : 0
        let length = max(slot - trim, 0.0001)
        let stroke = StrokeStyle(lineWidth: Self.lineWidth, lineCap: .round)
        // Con demasiadas pastillas (más de ~30 series) cada una sería un punto y se verían como polvo:
        // el marco se vuelve una sola línea que se llena con lo hecho.
        let tooMany = perimeter * slot - Self.gap < Self.lineWidth
        let done = pills.reduce(0) { $0 + $1.fill } / Double(count)
        return ZStack {
            if tooMany {
                shape.stroke(track, style: stroke)
                if done > 0, let color = pills.first?.color {
                    shape.trim(from: 0, to: done).stroke(color, style: stroke)
                }
            } else {
                pillsView(slot: slot, trim: trim, length: length, stroke: stroke, shape: shape)
            }
        }
        .accessibilityHidden(true)
    }

    private func pillsView(slot: Double, trim: Double, length: Double, stroke: StrokeStyle,
                           shape: SquareRingPath) -> some View {
        ZStack {
            ForEach(pills.indices, id: \.self) { index in
                let start = Double(index) * slot + trim / 2
                shape.trim(from: start, to: start + length).stroke(track, style: stroke)
                if pills[index].fill > 0 {
                    shape.trim(from: start, to: start + length * pills[index].fill)
                        .stroke(pills[index].color, style: stroke)
                }
            }
        }
    }
}

/// El cuadro de esquinas redondas que empieza arriba al centro y va como las manecillas. Más ancho que alto: tres caben con
/// aire en un iPhone chico y «sigue solo» cabe entero.
private enum SquareRingSize {
    static let minWidth: CGFloat = 88
    static let width: CGFloat = 104
    static let height: CGFloat = 72
}

struct SquareRingPath: Shape {
    let inset: CGFloat
    let cornerRadius: CGFloat

    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: inset, dy: inset)
        let radius = min(cornerRadius, r.width / 2, r.height / 2)
        var path = Path()
        path.move(to: CGPoint(x: r.midX, y: r.minY))
        path.addLine(to: CGPoint(x: r.maxX - radius, y: r.minY))
        path.addArc(center: CGPoint(x: r.maxX - radius, y: r.minY + radius), radius: radius,
                    startAngle: .degrees(-90), endAngle: .degrees(0), clockwise: false)
        path.addLine(to: CGPoint(x: r.maxX, y: r.maxY - radius))
        path.addArc(center: CGPoint(x: r.maxX - radius, y: r.maxY - radius), radius: radius,
                    startAngle: .degrees(0), endAngle: .degrees(90), clockwise: false)
        path.addLine(to: CGPoint(x: r.minX + radius, y: r.maxY))
        path.addArc(center: CGPoint(x: r.minX + radius, y: r.maxY - radius), radius: radius,
                    startAngle: .degrees(90), endAngle: .degrees(180), clockwise: false)
        path.addLine(to: CGPoint(x: r.minX, y: r.minY + radius))
        path.addArc(center: CGPoint(x: r.minX + radius, y: r.minY + radius), radius: radius,
                    startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false)
        path.closeSubpath()
        return path
    }

    func perimeter(in rect: CGRect) -> CGFloat {
        let r = rect.insetBy(dx: inset, dy: inset)
        guard r.width > 0, r.height > 0 else { return 0 }
        let radius = min(cornerRadius, r.width / 2, r.height / 2)
        return 2 * (r.width + r.height) - 8 * radius + 2 * .pi * radius
    }
}

private struct SquareRingSample: View {
    let pulseZone: Int
    let minutes: Double
    let clock: String
    let done: Int
    let total: Int

    var body: some View {
        let type = TrainingType.empuje
        let timePills = (0..<12).map { RingPill(CenitColor.label, fill: (minutes.truncatingRemainder(dividingBy: 60) - Double($0) * 5) / 5) }
        let setPills = (0..<total).map { RingPill($0 == done ? type.color(opacity: .next) : type.color, fill: $0 <= done ? 1 : 0) }
        HStack(alignment: .top, spacing: CenitSpacing.item) {
            SquareRing((0..<5).map { RingPill(CenitColor.Intensity.color($0), fill: $0 < pulseZone ? 1 : 0) }) {
                CenitStat(value: Text("138").foregroundStyle(CenitColor.Intensity.pulse), unit: Text("lpm"),
                          caption: Text("pulso"), size: .data, alignment: .center)
            }
            SquareRing(timePills, track: minutes >= 60 ? CenitColor.Chart.muted.color : CenitColor.Chart.track.color) {
                CenitStat(value: Text(clock), caption: Text("en sesión"), size: .data, alignment: .center)
            }
            SquareRing(setPills) {
                CenitStat(value: Text(done.formatted()), unit: Text(verbatim: "/\(total)"), caption: Text("series"),
                          size: .data, alignment: .center)
            }
        }
        .padding()
        .cenitScreenBackground()
    }
}

#Preview("Marcos · claro") {
    SquareRingSample(pulseZone: 3, minutes: 31, clock: "31:05", done: 7, total: 21)
}

#Preview("Marcos · oscuro, segunda hora") {
    SquareRingSample(pulseZone: 5, minutes: 91, clock: "1:31:05", done: 3, total: 4)
        .preferredColorScheme(.dark)
}
