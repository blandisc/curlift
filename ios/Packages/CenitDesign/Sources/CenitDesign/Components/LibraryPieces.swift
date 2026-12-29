import SwiftUI

// Piezas de la Biblioteca v4 y de la Ficha v6: las caras de un músculo, la figura grande en dos fases, el mapa de músculos y
// las barras de la evolución. Los textos (y sus etiquetas de VoiceOver) los pone la pantalla.

// MARK: - Caras de un músculo

/// Tres imágenes de ejercicio de 36 encimadas, cada una con un aro del color de la tarjeta (tarjeta "Por músculo").
public struct ExerciseImageStack: View {
    /// Cuánto se encima cada una sobre la anterior.
    private static let overlap: CGFloat = 10
    /// El aro que las separa.
    private static let ring: CGFloat = 2

    public var poses: [ExercisePose]
    /// La figura de cada cara, si tiene (en el mismo orden que `poses`).
    public var artworks: [ExerciseArtwork?]

    public init(_ poses: [ExercisePose], artworks: [ExerciseArtwork?] = []) {
        self.poses = poses
        self.artworks = artworks
    }

    public var body: some View {
        HStack(spacing: -Self.overlap) {
            ForEach(Array(poses.enumerated()), id: \.offset) { index, pose in
                ExerciseImage(size: .stack, pose: pose, artwork: index < artworks.count ? artworks[index] : nil)
                    .padding(Self.ring)
                    .background(CenitColor.card, in: Circle())
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Figura de la ficha

/// La figura grande de la ficha: el movimiento en dos fases (inicio y final). Con `artwork`, el maniquí 3D teñido con el
/// color del tipo, con un fundido entre las fases cuando cambian con animación. Sin figura, el dibujo de respaldo en
/// línea fina (solo el press tiene sus dos fases; los demás muestran su pictograma).
public struct ExerciseFigure: View {
    public enum Phase: Int, CaseIterable, Sendable {
        case start, end
    }

    /// Caja del dibujo.
    private static let box: CGFloat = 120

    public var pose: ExercisePose
    public var phase: Phase
    public var artwork: ExerciseArtwork?

    @Environment(\.trainingType) private var type

    public init(pose: ExercisePose, phase: Phase, artwork: ExerciseArtwork? = nil) {
        self.pose = pose
        self.phase = phase
        self.artwork = artwork
    }

    /// Tiene dos fases que alternar.
    public static func isAnimated(_ pose: ExercisePose) -> Bool { pose == .press }

    /// Tiene dos fases que alternar: toda figura del maniquí, o el press dibujado.
    public static func isAnimated(_ pose: ExercisePose, artwork: ExerciseArtwork?) -> Bool {
        artwork != nil || isAnimated(pose)
    }

    public var body: some View {
        if let artwork {
            // Las dos fases encimadas: el cambio de fase con animación se ve como un fundido.
            ExerciseArtworkCrossfade(artwork, showsEnd: phase == .end)
                .clipShape(Circle())
            .background(CenitFill(), in: Circle())
        } else if Self.isAnimated(pose) {
            Canvas { context, size in
                let k = min(size.width, size.height) / Self.box
                context.translateBy(x: (size.width - Self.box * k) / 2, y: (size.height - Self.box * k) / 2)
                context.scaleBy(x: k, y: k)
                let fine = StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round)
                var legs = Path()
                legs.addLines([CGPoint(x: 14, y: 104), CGPoint(x: 64, y: 62)])
                legs.addLines([CGPoint(x: 58, y: 104), CGPoint(x: 58, y: 70)])
                context.stroke(legs, with: .color(CenitColor.tertiaryLabel), style: fine)
                context.stroke(Circle().path(in: CGRect(x: 70, y: 38, width: 16, height: 16)), with: .color(CenitColor.label), style: fine)
                var body = Path()
                body.addLines([CGPoint(x: 70, y: 56), CGPoint(x: 36, y: 84), CGPoint(x: 30, y: 104)])
                if phase == .start {
                    body.addLines([CGPoint(x: 70, y: 56), CGPoint(x: 66, y: 66), CGPoint(x: 54, y: 60)])
                } else {
                    body.addLines([CGPoint(x: 68, y: 58), CGPoint(x: 60, y: 24)])
                }
                context.stroke(body, with: .color(CenitColor.label), style: fine)
                context.fill(Ellipse().path(in: CGRect(x: 53, y: 56, width: 18, height: 12)), with: .color(type.color.opacity(CenitAlpha.half)))
                var load = Path()
                if phase == .start {
                    load.addLines([CGPoint(x: 46, y: 56), CGPoint(x: 62, y: 56)])
                } else {
                    load.addLines([CGPoint(x: 50, y: 22), CGPoint(x: 70, y: 22)])
                }
                context.stroke(load, with: .color(type.color), style: StrokeStyle(lineWidth: 5, lineCap: .round))
            }
        } else {
            ExercisePictogram(pose)
                .padding(Self.box / 6)
        }
    }
}

// MARK: - Mapa de músculos

/// Una zona del cuerpo en el mapa de músculos.
public enum MuscleZone: String, CaseIterable, Sendable {
    case chest, shoulders, triceps, back, biceps, legs, core, glutes
}

/// El cuerpo de frente y de espalda, con el músculo principal lleno del color del tipo y los secundarios al 45 %. Lo demás,
/// en gris de relleno.
public struct MuscleMap: View {
    public enum Side: Sendable { case front, back }

    /// Caja de cada figura.
    private static let box = CGSize(width: 68, height: 150)
    public static let figureSize = CGSize(width: 64, height: 140)

    public var primary: Set<MuscleZone>
    public var secondary: Set<MuscleZone>
    public var frontLabel: Text
    public var backLabel: Text

    @Environment(\.trainingType) private var type

    public init(primary: Set<MuscleZone>, secondary: Set<MuscleZone>, frontLabel: Text, backLabel: Text) {
        self.primary = primary
        self.secondary = secondary
        self.frontLabel = frontLabel
        self.backLabel = backLabel
    }

    public var body: some View {
        HStack(spacing: CenitSpacing.xxs) {
            figure(.front).accessibilityLabel(frontLabel)
            figure(.back).accessibilityLabel(backLabel)
        }
    }

    private func figure(_ side: Side) -> some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / Self.box.width, y: size.height / Self.box.height)
            for part in Self.parts(side) {
                context.fill(part.path, with: .color(color(part.zone)))
            }
        }
        .frame(width: Self.figureSize.width, height: Self.figureSize.height)
        .accessibilityElement()
        .accessibilityAddTraits(.isImage)
    }

    private func color(_ zone: MuscleZone?) -> Color {
        guard let zone else { return CenitColor.fill }
        if primary.contains(zone) { return type.color }
        if secondary.contains(zone) { return type.color(opacity: .next) }
        return CenitColor.fill
    }

    private struct Part {
        var path: Path
        var zone: MuscleZone?
    }

    private static func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat, _ zone: MuscleZone? = nil) -> Part {
        Part(path: Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r), zone: zone)
    }

    private static func ellipse(_ cx: CGFloat, _ cy: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ zone: MuscleZone?) -> Part {
        Part(path: Path(ellipseIn: CGRect(x: cx - rx, y: cy - ry, width: rx * 2, height: ry * 2)), zone: zone)
    }

    private static func polygon(_ points: [CGPoint], _ zone: MuscleZone?) -> Part {
        var path = Path()
        path.addLines(points)
        path.closeSubpath()
        return Part(path: path, zone: zone)
    }

    /// Las piezas del diseño, con la zona que pinta cada una.
    private static func parts(_ side: Side) -> [Part] {
        let head = Part(path: Path(ellipseIn: CGRect(x: 25, y: 3, width: 18, height: 18)), zone: nil)
        let shoulders = [ellipse(17, 33, 7, 6, .shoulders), ellipse(51, 33, 7, 6, .shoulders)]
        let forearms = [rect(7, 62, 7, 20, 3.5), rect(54, 62, 7, 20, 3.5)]
        let calves = [rect(23, 116, 9, 26, 4.5, .legs), rect(36, 116, 9, 26, 4.5, .legs)]
        switch side {
        case .front:
            return [head, rect(29, 21, 10, 6, 3)] + shoulders
                + [rect(23, 28, 10.5, 14, 4, .chest), rect(34.5, 28, 10.5, 14, 4, .chest),
                   rect(9, 40, 8, 20, 4, .biceps), rect(51, 40, 8, 20, 4, .biceps)] + forearms
                + [rect(25, 44, 18, 24, 5, .core), rect(23, 70, 22, 9, 4),
                   rect(22, 81, 11, 32, 5.5, .legs), rect(35, 81, 11, 32, 5.5, .legs)] + calves
        case .back:
            return [head, polygon([CGPoint(x: 24, y: 22), CGPoint(x: 44, y: 22), CGPoint(x: 48, y: 31), CGPoint(x: 20, y: 31)], .back)]
                + shoulders
                + [polygon([CGPoint(x: 22, y: 32), CGPoint(x: 46, y: 32), CGPoint(x: 43, y: 56), CGPoint(x: 25, y: 56)], .back),
                   rect(9, 40, 8, 20, 4, .triceps), rect(51, 40, 8, 20, 4, .triceps)] + forearms
                + [rect(26, 58, 16, 10, 4, .back), rect(22, 70, 11, 12, 5, .glutes), rect(35, 70, 11, 12, 5, .glutes),
                   rect(22, 84, 11, 29, 5.5, .legs), rect(35, 84, 11, 29, 5.5, .legs)] + calves
        }
    }
}

// MARK: - Evolución

/// Una barra por sesión con el peso de tu mejor serie; la última, en el color del tipo. El número va arriba de la primera,
/// de la última y de cada cambio. Sin ejes.
public struct EvolutionBars: View {
    /// Alto del área de las barras y ancho de cada una.
    private static let barArea: CGFloat = 100
    private static let barWidth: CGFloat = 8
    /// Alto de una barra cuando todas valen lo mismo.
    private static let flat: CGFloat = 0.7

    /// En kilos (lo guardado); los números salen en la unidad que se muestra.
    public var values: [Double]
    public var accessibilityLabel: Text
    /// Nil: la unidad del entorno (`\.weightUnit`).
    public var unit: UnitMass?

    @Environment(\.trainingType) private var type
    @Environment(\.weightUnit) private var environmentUnit

    public init(values: [Double], unit: UnitMass? = nil, accessibilityLabel: Text) {
        self.values = values
        self.unit = unit
        self.accessibilityLabel = accessibilityLabel
    }

    /// Alto de una barra en 0 (o casi): un punto, para que se vea que hubo sesión.
    private static let minimum: CGFloat = 0.06

    /// Alto relativo: la menor queda a la mitad de la mayor (diseño: (v − 22) / 12 con 28 a 34). El piso nunca baja de 0:
    /// una sesión en 0 kg es la barra más baja, no una a media altura.
    static func heights(_ values: [Double]) -> [CGFloat] {
        guard let low = values.min(), let high = values.max() else { return [] }
        guard high > low else { return values.map { _ in high > 0 ? flat : minimum } }
        let floor = max(0, low - (high - low))
        return values.map { max(minimum, CGFloat(($0 - floor) / (high - floor))) }
    }

    /// Lleva número: la primera, la última y cada cambio.
    static func showsLabel(_ values: [Double], at index: Int) -> Bool {
        index == 0 || index == values.count - 1 || values[index - 1] != values[index]
    }

    public var body: some View {
        let heights = Self.heights(values)
        HStack(alignment: .bottom, spacing: CenitSpacing.xs) {
            ForEach(Array(values.enumerated()), id: \.offset) { index, value in
                let last = index == values.count - 1
                VStack(spacing: CenitSpacing.xxs) {
                    Text(Self.showsLabel(values, at: index) ? CenitFormat.weight(value, unit: unit ?? environmentUnit) : "")
                        .cenitFont(.legend, numeric: true)
                        .foregroundStyle(last ? AnyShapeStyle(type.color) : AnyShapeStyle(CenitColor.secondaryLabel))
                        .lineLimit(1)
                        .fixedSize()
                        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                    Capsule()
                        .fill(last ? AnyShapeStyle(type.color) : AnyShapeStyle(CenitColor.tertiaryLabel))
                        .frame(width: Self.barWidth, height: Self.barArea * heights[index])
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, CenitSpacing.xxs)
        .accessibilityElement()
        .accessibilityLabel(accessibilityLabel)
    }
}

// MARK: - Vistas previas

#Preview("Biblioteca y ficha · claro") {
    LibraryPiecesPreview()
}

#Preview("Biblioteca y ficha · oscuro") {
    LibraryPiecesPreview().preferredColorScheme(.dark)
}

struct LibraryPiecesPreview: View {
    private static let figure: CGFloat = 96
    private static let bars: CGFloat = 130

    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.l) {
            HStack(spacing: CenitSpacing.s) {
                ForEach(ExercisePose.allCases, id: \.self) { pose in
                    ExerciseImage(size: .top, isRecord: pose == .press, pose: pose)
                }
            }
            HStack(spacing: CenitSpacing.l) {
                ExerciseImageStack([.press, .press, .row]).trainingType(.empuje)
                ExerciseImageStack([.pullUp, .row, .row]).trainingType(.tiron)
                ExerciseImage(size: .library, pose: .squat).trainingType(.pierna)
            }
            // Cabe en 390 (y en la galería): tres figuras de 96.
            HStack(spacing: CenitSpacing.m) {
                ExerciseFigure(pose: .press, phase: .start).frame(width: Self.figure, height: Self.figure)
                ExerciseFigure(pose: .press, phase: .end).frame(width: Self.figure, height: Self.figure)
                ExerciseFigure(pose: .squat, phase: .start).frame(width: Self.figure, height: Self.figure)
            }
            MuscleMap(primary: [.chest], secondary: [.shoulders, .triceps],
                      frontLabel: Text(verbatim: "Frente"), backLabel: Text(verbatim: "Espalda"))
            EvolutionBars(values: [28, 28, 30, 30, 30, 30, 32, 32, 32, 32, 32, 34], accessibilityLabel: Text(verbatim: "Evolución"))
                .frame(height: Self.bars, alignment: .bottom)
        }
        .padding()
        .trainingType(.empuje)
        .cenitScreenBackground()
    }
}
