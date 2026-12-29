import SwiftUI

// La Live Activity y la isla expandida: las dos se arman con las MISMAS
// tres piezas, en el orden de la app
// 1. La fila del ejercicio (`ActivityPlateHeader`): la figura en círculo, el nombre y una línea de lo que toca, y el número
//    grande a la derecha (el tiempo del descanso en el color del tipo, «34 kg × 10» o el pulso).
// 2. La barra de avance (`ActivityPlateProgressBar`): el descanso que corre solo, la bajada del pulso o las series hechas.
// 3. La fila de botones (`ActivityPlateActions`): en descanso «+30 s» · «Saltar descanso» · «−30 s»; en serie
//    «Saltar serie» (gris) y «Hecha · 34 × 10» (blanco, el doble de ancho).
// En la isla, arriba van «Descanso» o «Serie 2 de 3» y el reloj de la sesión, a los lados de la cámara. Todo cabe en los
// 160 de alto que da el sistema. La placa usa siempre el valor oscuro del color del tipo, sobre una base sólida.

// MARK: - Medidas

/// Medidas de la Live Activity y la isla expandida.
public enum ActivityPlateMetrics {
    /// Alto máximo que el sistema da a la Live Activity en la pantalla bloqueada y a la isla expandida.
    public static let systemMaxHeight: CGFloat = 160
    /// Relleno de la placa en la pantalla bloqueada.
    public static let padding: CGFloat = CenitSpacing.m
    /// Entre la fila del ejercicio, la barra y los botones de la pantalla bloqueada.
    public static let rowSpacing: CGFloat = CenitSpacing.xs
    /// La figura: 52 en la pantalla bloqueada y 48 en la isla.
    public static let lockFigure: ExerciseImage.Size = .activity
    public static let islandFigure: ExerciseImage.Size = .library
    /// Entre la figura, el nombre y el número.
    public static let headerSpacing: CGFloat = CenitSpacing.s
    /// Entre los botones.
    public static let actionsSpacing: CGFloat = CenitSpacing.xs
    /// Los botones se tocan en 44.
    public static let buttonHeight: CGFloat = CenitButtonHeight.compact
    /// Lo ancho de cada botón: en descanso «Saltar descanso» 2.4 veces los de ±30 s (con 1.6 se cortaba con letra grande);
    /// en serie «Hecha» el doble de «Saltar serie».
    public static let restSkipWeight: CGFloat = 2.4
    public static let primaryWeight: CGFloat = 2
    /// El punto del color del tipo.
    public static let dot: CGFloat = 8
    /// Entre el punto y su texto.
    public static let dotSpacing: CGFloat = 6
    /// Entre el número y su unidad.
    public static let numberUnitSpacing: CGFloat = CenitSpacing.xxs
    /// Isla expandida: relleno, la fila de la cámara y la separación entre lo de abajo.
    public static let islandPadding = EdgeInsets(top: CenitSpacing.xs, leading: 20, bottom: CenitSpacing.s, trailing: 20) // diseño: libre — medida con nombre de la isla
    public static let islandTopRow: CGFloat = 37
    public static let islandCameraWidth: CGFloat = 126
    public static let islandRowSpacing: CGFloat = CenitSpacing.xxs
    /// Radio de la isla expandida (lo dibuja el sistema; aquí para la galería y los snapshots).
    public static let islandRadius: CGFloat = 44
    /// Anillo de la isla compacta (izquierda) y de la mínima.
    public static let compactRing: CGFloat = 26
    public static let minimalRing: CGFloat = 28
    public static let narrowIslandReadingWidth: CGFloat = minimalRing
    /// El tamaño de letra más grande con el que la placa cabe en 160 sin cortar nada (probado en
    /// `CenitActivityTests.FitsSystemTests`). Más allá, el sistema la recortaría.
    public static let maxDynamicType: DynamicTypeSize = .xLarge
}

// MARK: - Contenido

extension TrainingType {
    /// El color del tipo sobre la placa oscura: siempre su valor oscuro, que se lee mejor sobre negro,
    /// con la pantalla en claro o en oscuro.
    public var plateColor: Color { Color(darkPlate: hex.dark) }
}

/// Series por ejercicio y cuántas van hechas: un tramo de la barra de avance de la sesión
/// (la hoja del plan; la Live Activity lo guarda en su estado).
public struct ActivityExerciseProgress: Sendable, Hashable, Codable {
    public var sets: Int
    public var done: Int
    public init(sets: Int, done: Int) {
        self.sets = sets
        self.done = done
    }
}

/// Lo que muestra la placa de la Live Activity y de la isla. Todo texto llega ya localizado como `Text`,
/// así la extensión puede pasar temporizadores (`Text(timerInterval:)`) que corren solos.
public struct ActivityPlateContent {
    /// Cuánto va: lo que llena la barra.
    public enum Progress {
        /// Una fracción quieta (0 a 1): las series hechas, la bajada del pulso o un descanso congelado (snapshots).
        case fraction(Double)
        /// Un descanso por tiempo, vivo: la barra se llena sola entre las dos fechas.
        case timer(ClosedRange<Date>)
        /// Lecturas recientes y línea de meta, con el mínimo separado del pulso actual.
        case pulse(samples: [Int], goal: Int, peak: Int, elapsed: Text, minimum: Text?, clockLabel: Text, waitsForPulse: Bool)
    }

    /// La figura del ejercicio (encuadre cerrado), o nil para el pictograma de respaldo.
    public var artwork: ExerciseArtwork?
    /// "Press inclinado".
    public var exercise: String
    /// "Descanso · sigue la serie 3" o "Serie 2 de 3 · antes 32 × 10 · sube 2 kg".
    public var line: Text
    /// La línea en la isla, sin lo que ya dice arriba junto a la cámara ("sigue la serie 3", "antes 32 × 10 · sube 2 kg").
    public var islandLine: Text
    /// Si `islandLine` no cabe en la isla (la isla angosta del iPhone Duo): solo lo que sube ("sube 2 kg").
    public var islandShortLine: Text?
    /// El número grande: el tiempo del descanso, el peso o el pulso.
    public var big: Text
    /// Si `big` es un temporizador, un texto con su ancho máximo ("0:00"). Ver `TimerSafeText`.
    public var bigTemplate: String?
    /// "kg" o "lpm"; nil junto al tiempo del descanso.
    public var unit: Text?
    /// En serie, las reps: "× 10".
    public var reps: Text?
    /// El número va en el color del tipo (descanso) o en blanco (en serie).
    public var bigIsAccent: Bool
    /// Lo que lee VoiceOver del número con su unidad ("34 kilos, 10 repeticiones").
    public var bigAccessibility: Text?
    public var progress: Progress

    // Isla expandida
    /// A la izquierda de la cámara: "Descanso" o "Serie 2 de 3".
    public var phaseLabel: Text
    /// A la derecha de la cámara: el tiempo de la sesión, que corre solo.
    public var sessionClock: Text
    public var sessionClockTemplate: String?

    public init(artwork: ExerciseArtwork? = nil, exercise: String, line: Text, islandLine: Text? = nil, islandShortLine: Text? = nil, big: Text, bigTemplate: String? = nil,
                unit: Text? = nil, reps: Text? = nil, bigIsAccent: Bool, bigAccessibility: Text? = nil, progress: Progress,
                phaseLabel: Text, sessionClock: Text, sessionClockTemplate: String? = nil) {
        self.artwork = artwork
        self.exercise = exercise
        self.line = line
        self.islandLine = islandLine ?? line
        self.islandShortLine = islandShortLine
        self.big = big
        self.bigTemplate = bigTemplate
        self.unit = unit
        self.reps = reps
        self.bigIsAccent = bigIsAccent
        self.bigAccessibility = bigAccessibility
        self.progress = progress
        self.phaseLabel = phaseLabel
        self.sessionClock = sessionClock
        self.sessionClockTemplate = sessionClockTemplate
    }
}

// MARK: - Pantalla bloqueada

/// Dónde va la placa.
public enum ActivityPlateStyle: Sendable {
    /// Dibujada dentro de la app (galería, vistas previas y snapshots): con su forma de 24, filo y sombra.
    case lockScreen
    /// La Live Activity real: el sistema pone la forma; aquí solo el fondo.
    case liveActivity
}

/// La placa de la pantalla bloqueada: la fila del ejercicio, la barra y los botones.
public struct ActivityPlate<Actions: View>: View {
    public var content: ActivityPlateContent
    public var style: ActivityPlateStyle
    public var actions: Actions

    public init(_ content: ActivityPlateContent, style: ActivityPlateStyle = .lockScreen, @ViewBuilder actions: () -> Actions) {
        self.content = content
        self.style = style
        self.actions = actions()
    }

    private var showsPulseTrend: Bool {
        if case .pulse = content.progress { return true }
        return false
    }

    public var body: some View {
        VStack(spacing: showsPulseTrend ? CenitSpacing.xxs : ActivityPlateMetrics.rowSpacing) {
            ActivityPlateHeader(content, figure: ActivityPlateMetrics.lockFigure)
            ActivityPlateProgressBar(content.progress)
            actions
        }
        .padding(.horizontal, ActivityPlateMetrics.padding)
        .padding(.vertical, showsPulseTrend ? CenitSpacing.xs : ActivityPlateMetrics.padding)
        // Llena los 160 del sistema; si la letra no cupiera, crecería (y la prueba `lockScreenFits` lo atrapa).
        .frame(maxWidth: .infinity, minHeight: ActivityPlateMetrics.systemMaxHeight)
        .dynamicTypeSize(...ActivityPlateMetrics.maxDynamicType)
        .foregroundStyle(Color(darkPlate: CenitColor.DarkPlate.label))
        .background { ActivityPlateBackground(style: style) }
        .environment(\.colorScheme, .dark)
    }
}

extension ActivityPlate where Actions == ActivityPlateSampleActions {
    /// La placa con botones de muestra (galería y vistas previas).
    public init(_ content: ActivityPlateContent, style: ActivityPlateStyle = .lockScreen) {
        self.init(content, style: style) { ActivityPlateSampleActions(resting: content.bigIsAccent) }
    }
}

/// El fondo de la placa: el tinte del tipo desde arriba a la izquierda sobre la base sólida `#0E0E10`.
///
/// La base va siempre debajo: en claro, el fondo de pantalla no se transparenta.
public struct ActivityPlateBackground: View {
    public var style: ActivityPlateStyle
    @Environment(\.trainingType) private var type

    public init(style: ActivityPlateStyle) { self.style = style }

    public var body: some View {
        let accent = type.plateColor
        let base = Color(darkPlate: CenitColor.DarkPlate.base)
        // Canvas: radial-gradient(120% 110% at 0% 0%, E 38 % 0%, E 10 % 40%, #0E0E10 72%), #0E0E10.
        let fill = ZStack {
            base
            EllipticalGradient(stops: [
                .init(color: accent.opacity(CenitOpacity.darkPlateGlow.rawValue), location: 0),
                .init(color: accent.opacity(CenitOpacity.darkPlateFade.rawValue), location: 0.4),
                .init(color: base, location: 0.72),
            ], center: .topLeading, startRadiusFraction: 0, endRadiusFraction: 1.15)
        }
        switch style {
        case .liveActivity:
            fill
        case .lockScreen:
            let shape = RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous)
            fill
                .clipShape(shape)
                .overlay(shape.strokeBorder(Color(darkPlate: CenitColor.DarkPlate.hairline), lineWidth: 0.5))
                .cenitShadow(.activity)
        }
    }
}

/// El punto del color del tipo.
struct ActivityPlateDot: View {
    @Environment(\.trainingType) private var type
    var body: some View {
        Circle().fill(type.plateColor)
            .frame(width: ActivityPlateMetrics.dot, height: ActivityPlateMetrics.dot)
            .accessibilityHidden(true)
    }
}

/// La fila del ejercicio: la figura, el nombre con su línea («Descanso · sigue la serie 3») y el número a la derecha.
/// La misma en la pantalla bloqueada (figura de 52) y en la isla (48).
public struct ActivityPlateHeader: View {
    public var content: ActivityPlateContent
    public var figure: ExerciseImage.Size
    /// En la isla: un renglón (tiene menos alto) y la línea sin lo que ya dice arriba.
    public var isIsland: Bool

    public init(_ content: ActivityPlateContent, figure: ExerciseImage.Size = ActivityPlateMetrics.lockFigure,
                isIsland: Bool = false) {
        self.content = content
        self.figure = figure
        self.isIsland = isIsland
    }

    private func lineText(_ text: Text) -> some View {
        text
            .cenitFont(.meta, numeric: true)
            .foregroundStyle(Color(darkPlate: CenitColor.DarkPlate.secondary))
            .lineLimit(isIsland ? 1 : 2)
            .minimumScaleFactor(CenitShrink.slight)
    }

    public var body: some View {
        HStack(spacing: ActivityPlateMetrics.headerSpacing) {
            // Sin animar: la Live Activity no anima, y así es igual en la isla y en los snapshots.
            ExerciseImage(size: figure, isElevated: false, artwork: content.artwork, exerciseName: content.exercise)
            VStack(alignment: .leading, spacing: 0) {
                // El peso va en el texto: dentro de la Live Activity el sistema no respeta el del estilo.
                Text(verbatim: content.exercise).fontWeight(.semibold)
                    .cenitFont(.rowTitle, weight: .semibold)
                    .foregroundStyle(Color(darkPlate: CenitColor.DarkPlate.label))
                    .cenitExerciseName(.shrinks)
                // Si la línea no cabe en la isla, la corta (ViewThatFits del sistema): nunca "sube 2…".
                ViewThatFits(in: .horizontal) {
                    lineText(isIsland ? content.islandLine : content.line)
                    if isIsland, let short = content.islandShortLine { lineText(short) }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            ActivityPlateNumber(content)
                .layoutPriority(1)
        }
    }
}

/// El número grande con su unidad y, en serie, las reps: "34 kg × 10", "0:48", "118 lpm". Cifras de ancho fijo.
public struct ActivityPlateNumber: View {
    public var content: ActivityPlateContent
    @Environment(\.trainingType) private var type
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isLuminanceReduced) private var luminanceReduced

    public init(_ content: ActivityPlateContent) { self.content = content }

    @ViewBuilder
    private var reading: some View {
        let text = TimerSafeText(text: content.big.fontWeight(.bold), template: content.bigTemplate)
            .cenitFont(.heroNumber, weight: .bold, numeric: true)
            .foregroundStyle(content.bigIsAccent ? type.plateColor : Color(darkPlate: CenitColor.DarkPlate.label))
        if case .pulse = content.progress {
            text.contentTransition(reduceMotion || luminanceReduced ? .identity : .numericText())
        } else {
            text
        }
    }

    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: ActivityPlateMetrics.numberUnitSpacing) {
            reading
            if let unit = content.unit {
                unit
                    .cenitFont(.supporting, numeric: true)
                    .foregroundStyle(Color(darkPlate: CenitColor.DarkPlate.secondary))
            }
            if let reps = content.reps {
                reps.fontWeight(.bold).cenitFont(.dataNumber, weight: .bold, numeric: true)
            }
        }
        .lineLimit(1)
        .fixedSize()
        .accessibilityElement(children: content.bigAccessibility == nil ? .combine : .ignore)
        .modifier(OptionalAccessibilityLabel(label: content.bigAccessibility))
    }
}

private struct OptionalAccessibilityLabel: ViewModifier {
    var label: Text?
    func body(content: Content) -> some View {
        if let label { content.accessibilityLabel(label) } else { content }
    }
}

/// La barra de avance: el descanso (que se llena solo), la bajada del pulso hacia la meta o las series hechas.
public struct ActivityPlateProgressBar: View {
    public var progress: ActivityPlateContent.Progress
    @Environment(\.trainingType) private var type
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isLuminanceReduced) private var luminanceReduced

    public init(_ progress: ActivityPlateContent.Progress) { self.progress = progress }

    private var isRest: Bool { if case .timer = progress { true } else { false } }
    private var hidesProgressFromAccessibility: Bool {
        if case .pulse = progress { return false }
        return true
    }

    private func pulseTrend(_ samples: [Int], goal: Int, peak: Int) -> some View {
        Canvas { context, size in
            // La escala sigue el pico de todo el descanso, aunque salga de la ventana de muestras.
            let span = max(peak - goal, 12)
            let low = Double(goal) - Double(span) / 4
            let high = Double(goal + span) + Double(span) / 8
            let inset = CenitSpacing.xxs
            func y(_ bpm: Int) -> CGFloat {
                inset + (size.height - 2 * inset) * (high - min(high, max(low, Double(bpm)))) / (high - low)
            }
            let markerEnd = size.width - inset
            let markerStart = markerEnd - CenitSpacing.item // diseño: libre — ancho de la marca dentro del diseño
            let trendEnd = markerStart - CenitSpacing.item // diseño: libre — separación del punto y la meta dentro del diseño
            guard trendEnd > inset else { return }
            let line = Path { path in
                path.move(to: CGPoint(x: markerStart, y: y(goal)))
                path.addLine(to: CGPoint(x: markerEnd, y: y(goal)))
            }
            context.stroke(line, with: .color(type.plateColor.opacity(CenitAlpha.soft)),
                           style: StrokeStyle(lineWidth: CenitStroke.outline, lineCap: .round))
            let points = samples.enumerated().map { index, sample in
                CGPoint(x: samples.count == 1 ? trendEnd :
                        inset + (trendEnd - inset) * CGFloat(index) / CGFloat(max(samples.count - 1, 1)), y: y(sample))
            }
            guard let first = points.first, let last = points.last else { return }
            let trend = Path { path in
                path.move(to: first)
                for (previous, next) in zip(points, points.dropFirst()) {
                    let middle = (previous.x + next.x) / 2
                    path.addCurve(to: next, control1: CGPoint(x: middle, y: previous.y),
                                  control2: CGPoint(x: middle, y: next.y))
                }
            }
            context.stroke(trend, with: .color(type.plateColor),
                           style: StrokeStyle(lineWidth: CenitStroke.now, lineCap: .round, lineJoin: .round))
            let radius = CenitStroke.curve
            let dot = CGRect(x: last.x - radius, y: last.y - radius, width: 2 * radius, height: 2 * radius)
            context.fill(Path(ellipseIn: dot), with: .color(type.plateColor))
        }
        .frame(height: CenitSpacing.stack)
        .accessibilityHidden(true)
    }

    public var body: some View {
        Group {
            switch progress {
            case .fraction(let value):
                ProgressView(value: min(max(value, 0), 1))
            case .timer(let interval):
                // Corre solo en la Live Activity, sin que la app la actualice cada segundo. El descanso se vacía, en lila.
                ProgressView(timerInterval: interval, countsDown: true) { EmptyView() } currentValueLabel: { EmptyView() }
            case .pulse(let samples, let goal, let peak, let elapsed, let minimum, let clockLabel, let waitsForPulse):
                HStack(spacing: CenitSpacing.group) {
                    HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.xxs) {
                        if waitsForPulse {
                            Image(systemName: "heart").foregroundStyle(Color(darkPlate: CenitColor.DarkPlate.secondary))
                            clockLabel.fontWeight(.semibold)
                        } else {
                            Image(systemName: "timer").foregroundStyle(Color(darkPlate: CenitColor.DarkPlate.secondary))
                            TimerSafeText(text: elapsed.fontWeight(.semibold), template: "00:00", alignment: .leading)
                            if let minimum {
                                Text(verbatim: "/").foregroundStyle(Color(darkPlate: CenitColor.DarkPlate.secondary))
                                minimum.foregroundStyle(Color(darkPlate: CenitColor.DarkPlate.secondary))
                            }
                        }
                    }
                    .cenitFont(.meta, numeric: true)
                    .lineLimit(1)
                    .fixedSize()
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(clockLabel)
                    pulseTrend(samples, goal: goal, peak: peak)
                        .id(samples)
                        .transition(reduceMotion || luminanceReduced ? .identity : .opacity)
                }
            }
        }
        .progressViewStyle(.linear)
        .tint(isRest ? CenitColor.restOnPlate : type.plateColor)
        .accessibilityHidden(hidesProgressFromAccessibility)
    }
}

/// Lo ancho de un botón en la fila (ver `ActivityPlateMetrics.restSkipWeight`).
private struct ActivityButtonWeight: LayoutValueKey {
    static let defaultValue: CGFloat = 1
}

/// La fila de botones: cada uno se lleva lo ancho que le toca según su peso.
private struct WeightedRow: Layout {
    var spacing: CGFloat

    private func widths(_ total: CGFloat, _ subviews: Subviews) -> [CGFloat] {
        let weights = subviews.map { $0[ActivityButtonWeight.self] }
        let sum = weights.reduce(0, +)
        let free = max(0, total - spacing * CGFloat(max(subviews.count - 1, 0)))
        return weights.map { sum > 0 ? free * $0 / sum : 0 }
    }

    // WidgetKit también pregunta por el tamaño de una fila con ancho infinito. En ese
    // caso usamos el tamaño natural, antes de repartir espacio y calcular posiciones.
    private func finite(_ value: CGFloat?) -> CGFloat? {
        guard let value, value.isFinite, value >= 0 else { return nil }
        return value
    }

    private func idealWidth(_ subviews: Subviews) -> CGFloat {
        subviews.reduce(0) { $0 + (finite($1.sizeThatFits(.unspecified).width) ?? 0) }
            + spacing * CGFloat(max(subviews.count - 1, 0))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = finite(proposal.width) ?? idealWidth(subviews)
        let height = zip(subviews, widths(width, subviews))
            .compactMap { finite($0.sizeThatFits(ProposedViewSize(width: $1, height: nil)).height) }.max() ?? 0
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let width = finite(bounds.width) ?? finite(proposal.width) ?? idealWidth(subviews)
        let height = finite(bounds.height)
        var x = bounds.minX.isFinite ? bounds.minX : 0
        let y = bounds.midY.isFinite ? bounds.midY : 0
        for (subview, width) in zip(subviews, widths(width, subviews)) {
            subview.place(at: CGPoint(x: x, y: y), anchor: .leading,
                          proposal: ProposedViewSize(width: width, height: height))
            x += width + spacing
        }
    }
}

/// La fila de botones de la pantalla bloqueada y de la isla: en descanso «+30 s» · «Saltar descanso» · «−30 s»; en serie
/// «Saltar serie» y «Hecha · 34 × 10». Cada botón lleva `.activityPlateButton(_:weight:)`.
///
/// Recibe cualquier vista para que la extensión ponga `Button(intent:)`; el estilo se aplica en cada botón.
public struct ActivityPlateActions<Content: View>: View {
    public var content: Content

    public init(@ViewBuilder _ content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        WeightedRow(spacing: ActivityPlateMetrics.actionsSpacing) { content }
    }
}

extension View {
    /// Un botón de la fila de la placa: cápsula blanca (`.primary`) o translúcida (`.secondary`) de 44, y lo ancho que se
    /// lleva respecto a los demás.
    public func activityPlateButton(_ role: ActivityPlateButtonStyle.Role, weight: CGFloat = 1) -> some View {
        buttonStyle(ActivityPlateButtonStyle(role))
            .layoutValue(key: ActivityButtonWeight.self, value: weight)
    }
}

/// Cápsula blanca (principal) o translúcida (secundaria) de la placa oscura.
public struct ActivityPlateButtonStyle: ButtonStyle {
    public enum Role: Sendable { case primary, secondary }
    public var role: Role
    public var height: CGFloat

    public init(_ role: Role, height: CGFloat = ActivityPlateMetrics.buttonHeight) {
        self.role = role
        self.height = height
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .cenitFont(.supporting, weight: .semibold, numeric: true)
            .lineLimit(1)
            .minimumScaleFactor(CenitShrink.tight)
            .padding(.horizontal, CenitSpacing.xs)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .foregroundStyle(Color(darkPlate: role == .primary ? CenitColor.DarkPlate.buttonLabel : CenitColor.DarkPlate.label))
            .background(Color(darkPlate: role == .primary ? CenitColor.DarkPlate.button : CenitColor.DarkPlate.ghostButton),
                        in: Capsule())
            .opacity(configuration.isPressed ? CenitAlpha.pressed : 1)
            .contentShape(Capsule())
    }
}

/// Los botones de muestra (galería, vistas previas y snapshots del sistema de diseño).
public struct ActivityPlateSampleActions: View {
    var resting: Bool

    public init(resting: Bool) { self.resting = resting }

    public var body: some View {
        ActivityPlateActions {
            if resting {
                Button(action: {}) { Text("+30 s", bundle: .module) }.activityPlateButton(.secondary)
                Button(action: {}) { Text("Saltar descanso", bundle: .module) }
                    .activityPlateButton(.primary, weight: ActivityPlateMetrics.restSkipWeight)
                Button(action: {}) { Text("−30 s", bundle: .module) }.activityPlateButton(.secondary)
            } else {
                Button(action: {}) { Text("Saltar serie", bundle: .module) }.activityPlateButton(.secondary)
                Button(action: {}) { Text("Hecha · 34 × 10", bundle: .module) }
                    .activityPlateButton(.primary, weight: ActivityPlateMetrics.primaryWeight)
            }
        }
    }
}

// MARK: - Isla expandida

/// Isla, a la izquierda de la cámara: el punto y "Descanso" o "Serie 2 de 3".
public struct ActivityIslandSetLabel: View {
    public var content: ActivityPlateContent
    public init(_ content: ActivityPlateContent) { self.content = content }

    public var body: some View {
        HStack(spacing: ActivityPlateMetrics.dotSpacing) {
            ActivityPlateDot()
            // El peso va en el texto: en la isla real el sistema no respeta el de la fuente.
            content.phaseLabel.fontWeight(.semibold)
                .cenitFont(.meta, weight: .semibold, numeric: true)
                .foregroundStyle(Color(darkPlate: CenitColor.DarkPlate.label))
                .lineLimit(1)
                .minimumScaleFactor(CenitShrink.standard)
        }
        .dynamicTypeSize(...ActivityPlateMetrics.maxDynamicType)
    }
}

/// Isla, a la derecha de la cámara: el tiempo de la sesión, que corre solo.
public struct ActivityIslandClock: View {
    public var content: ActivityPlateContent
    public init(_ content: ActivityPlateContent) { self.content = content }

    public var body: some View {
        TimerSafeText(text: content.sessionClock, template: content.sessionClockTemplate)
            .cenitFont(.meta, numeric: true)
            .foregroundStyle(Color(darkPlate: CenitColor.DarkPlate.secondary))
            .lineLimit(1)
            .dynamicTypeSize(...ActivityPlateMetrics.maxDynamicType)
    }
}

/// Isla, abajo: la fila del ejercicio (figura de 48) y los botones, las mismas piezas que la pantalla bloqueada.
public struct ActivityIslandBottom<Actions: View>: View {
    public var content: ActivityPlateContent
    public var actions: Actions

    public init(_ content: ActivityPlateContent, @ViewBuilder actions: () -> Actions) {
        self.content = content
        self.actions = actions()
    }

    public var body: some View {
        VStack(spacing: ActivityPlateMetrics.islandRowSpacing) {
            ActivityPlateHeader(content, figure: ActivityPlateMetrics.islandFigure, isIsland: true)
            actions
        }
        .dynamicTypeSize(...ActivityPlateMetrics.maxDynamicType)
        .foregroundStyle(Color(darkPlate: CenitColor.DarkPlate.label))
    }
}

/// La isla expandida entera, como la acomoda el sistema: la fase y el tiempo a los lados de la cámara y, abajo, la fila
/// del ejercicio con los botones. Para la galería, las vistas previas y los snapshots; en la extensión las piezas van en
/// las regiones de `DynamicIsland`.
public struct ActivityIslandPlate<Actions: View>: View {
    public var content: ActivityPlateContent
    public var actions: Actions

    public init(_ content: ActivityPlateContent, @ViewBuilder actions: () -> Actions) {
        self.content = content
        self.actions = actions()
    }

    public var body: some View {
        VStack(spacing: ActivityPlateMetrics.islandRowSpacing) {
            HStack(spacing: CenitSpacing.xs) {
                ActivityIslandSetLabel(content).frame(maxWidth: .infinity, alignment: .leading)
                Capsule()
                    .fill(Color(darkPlate: CenitColor.DarkPlate.island))
                    .overlay(Capsule().strokeBorder(Color(darkPlate: CenitColor.DarkPlate.hairline), lineWidth: 1))
                    .frame(width: ActivityPlateMetrics.islandCameraWidth)
                    .accessibilityHidden(true)
                ActivityIslandClock(content).frame(maxWidth: .infinity, alignment: .trailing)
            }
            .frame(height: ActivityPlateMetrics.islandTopRow)
            ActivityIslandBottom(content) { actions }
                .frame(maxHeight: .infinity)
        }
        .padding(ActivityPlateMetrics.islandPadding)
        .frame(height: ActivityPlateMetrics.systemMaxHeight)
        .background(Color(darkPlate: CenitColor.DarkPlate.island),
                    in: RoundedRectangle(cornerRadius: ActivityPlateMetrics.islandRadius, style: .continuous))
        .cenitShadow(.activity)
        .environment(\.colorScheme, .dark)
    }
}

extension ActivityIslandPlate where Actions == ActivityPlateSampleActions {
    /// La isla con botones de muestra (galería y vistas previas).
    public init(_ content: ActivityPlateContent) {
        self.init(content) { ActivityPlateSampleActions(resting: content.bigIsAccent) }
    }
}

// MARK: - Isla compacta y mínima

/// El anillo de la serie en la isla compacta y en la mínima. La isla mínima (el circulito del Duo cerrado) y la compacta
/// (BA): en el descanso, el reloj del descanso en lila que se vacía solo; en series, el avance de toda la sesión por número
/// de series.
public struct ActivityRestRing: View {
    public var interval: ClosedRange<Date>
    public var diameter: CGFloat
    /// En el descanso también va la figura adentro, como en la serie.
    public var artwork: ExerciseArtwork?
    public var tint: Color

    public init(interval: ClosedRange<Date>, diameter: CGFloat, artwork: ExerciseArtwork? = nil,
                tint: Color = CenitColor.restOnPlate) {
        self.interval = interval
        self.diameter = diameter
        self.artwork = artwork
        self.tint = tint
    }

    public var body: some View {
        let unit = diameter / 40
        ProgressView(timerInterval: interval, countsDown: true) { EmptyView() } currentValueLabel: { EmptyView() }
            .progressViewStyle(.circular)
            .tint(tint)
            .frame(width: diameter, height: diameter)
            .overlay {
                if let artwork {
                    Circle()
                        .fill(Color(darkPlate: CenitColor.DarkPlate.thumb))
                        .overlay {
                            ExerciseArtworkView(artwork, framing: .closed)
                                .padding(diameter * ExerciseArtwork.circleInset) // diseño: libre — el aire de la figura, a escala del aro
                        }
                        .clipShape(Circle())
                        .padding(5 * unit) // diseño: libre — dentro del aro del sistema (viewBox de 40)
                        .accessibilityHidden(true)
                }
            }
    }
}

public struct ActivityPlateRing: View {
    public var progress: Double
    public var diameter: CGFloat
    /// La figura del ejercicio dentro del aro (encuadre cerrado), como en la mini barra; sin figura, el centro va lleno.
    public var artwork: ExerciseArtwork?
    /// El aro en rayitas, una por serie del ejercicio (2 a 12); fuera de eso, continuo.
    public var segments: Int?
    public var tint: Color?
    @Environment(\.trainingType) private var type

    public init(progress: Double, diameter: CGFloat = ActivityPlateMetrics.compactRing, artwork: ExerciseArtwork? = nil,
                segments: Int? = nil, tint: Color? = nil) {
        self.progress = progress
        self.diameter = diameter
        self.artwork = artwork
        self.segments = segments
        self.tint = tint
    }

    private var dash: [CGFloat]? {
        guard let segments, (2...12).contains(segments) else { return nil }
        let circumference = CGFloat.pi * (diameter - 3 * diameter / 40) // diseño: libre — el aro dentro de su margen
        let piece = circumference / CGFloat(segments)
        let gap = min(piece * 0.35, diameter * 0.12) // diseño: libre — el hueco entre rayitas, a escala del aro
        return [piece - gap, gap]
    }

    public var body: some View {
        // Canvas: aro de 2 en un viewBox de 40 (radio 18.5), con el centro lleno a 4 del borde.
        let unit = diameter / 40
        ZStack {
            Circle().stroke(Color(darkPlate: CenitColor.DarkPlate.track),
                            style: StrokeStyle(lineWidth: 2 * unit, dash: dash ?? []))
                .rotationEffect(.degrees(-90))
                .padding(1.5 * unit) // diseño: libre — proporcional al aro del diseño (viewBox de 40)
            Circle()
                .trim(from: 0, to: min(max(progress, 0), 1))
                .stroke(tint ?? type.plateColor, style: StrokeStyle(lineWidth: 2 * unit, lineCap: dash == nil ? .round : .butt,
                                                            dash: dash ?? []))
                .rotationEffect(.degrees(-90))
                .padding(1.5 * unit) // diseño: libre — proporcional al aro del diseño (viewBox de 40)
            Circle()
                .fill(Color(darkPlate: CenitColor.DarkPlate.thumb))
                .overlay {
                    if let artwork {
                        // «En el círculo chiquito no aparece el símbolo del ejercicio».
                        ExerciseArtworkView(artwork, framing: .closed)
                            .padding(diameter * ExerciseArtwork.circleInset) // diseño: libre — el aire de la figura, a escala del aro
                    }
                }
                .clipShape(Circle())
                .padding(4 * unit) // diseño: libre — proporcional al aro del diseño (viewBox de 40)
        }
        .frame(width: diameter, height: diameter)
        .accessibilityHidden(true)
    }
}

/// Isla compacta, derecha: las marcas del descanso, la curva del pulso o nada, y el número.
public struct ActivityCompactTrailing: View {
    public enum Glyph {
        case none
        case ready
    }

    public var glyph: Glyph
    public var value: Text
    public var isAccent: Bool
    /// El número del descanso va en lila, como el circulito.
    public var isRest: Bool = false
    /// Plantilla de ancho si `value` es un temporizador (ver `TimerSafeText`).
    public var template: String?
    public var isNarrow: Bool
    @Environment(\.trainingType) private var type

    public init(glyph: Glyph, value: Text, isAccent: Bool, isRest: Bool = false, template: String? = nil, isNarrow: Bool = false) {
        self.glyph = glyph
        self.value = value
        self.isAccent = isAccent
        self.isRest = isRest
        self.template = template
        self.isNarrow = isNarrow
    }

    public var body: some View {
        let accent = type.plateColor
        HStack(spacing: ActivityPlateMetrics.dotSpacing) {
            switch glyph {
            case .none:
                EmptyView()
            case .ready:
                Image(systemName: "checkmark")
                    .cenitFont(.supporting, weight: .semibold)
                    .foregroundStyle(CenitColor.Progress.week.color)
            }
            if case .ready = glyph {
                EmptyView()
            } else {
                TimerSafeText(text: value, template: template, alignment: .center)
                    .cenitFont(isNarrow ? .meta : .supporting, weight: .semibold, numeric: true)
                    .minimumScaleFactor(CenitShrink.tight)
                    .foregroundStyle(isRest ? CenitColor.restOnPlate : isAccent ? accent : Color(darkPlate: CenitColor.DarkPlate.label))
                    .lineLimit(1)
                    .multilineTextAlignment(.trailing)
            }
        }
    }
}

/// Un texto que puede ser temporizador: si hay plantilla, el ancho sale de ella (oculta) y el texto va encima,
/// alineado a la derecha. Sin plantilla, el texto tal cual.
///
/// En la Live Activity un temporizador (`Text(timerInterval:)`) no tiene ancho ideal acotado: con `fixedSize`
/// pide ancho infinito y el sistema termina colocando vistas en NaN (la extensión se cae). Con la plantilla,
/// el ancho sale de este texto oculto y el temporizador se dibuja encima.
struct TimerSafeText: View {
    /// Lo más que se encoge el temporizador si aun así no cabe (nunca «0:…»).
    static let lastResortScale: CGFloat = 0.7 // diseño: libre — último recurso, la plantilla ya reserva el ancho
    var text: Text
    var template: String?
    /// Dónde queda el tiempo dentro del ancho reservado. En la isla va centrado: en el Duo cerrado la isla está de pie y el
    /// tiempo pegado a la derecha se veía corrido y cortado contra el borde.
    var alignment: Alignment = .trailing

    var body: some View {
        if let template {
            // El ancho es el del valor más ancho («00:00», cifras del mismo ancho); el temporizador se encoge como último
            // recurso antes de cortarse en «0:…».
            Text(verbatim: template)
                .monospacedDigit()
                .fixedSize()
                .hidden()
                .overlay(alignment: alignment) {
                    text.monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(TimerSafeText.lastResortScale)
                        .multilineTextAlignment(alignment == .center ? .center : .trailing)
                }
                .accessibilityRepresentation { text }
        } else {
            text.multilineTextAlignment(.trailing)
        }
    }
}

// MARK: - Ejemplos (lienzo «Pulido de la sesión activa»: Press inclinado, serie 2 de 3)

extension ActivityPlateContent {
    private static func sample(resting: Bool, line: Text, big: Text, unit: Text?, progress: Double) -> ActivityPlateContent {
        ActivityPlateContent(
            exercise: String(localized: "Press inclinado", bundle: .module),
            line: line,
            big: big,
            unit: unit,
            reps: resting ? nil : Text(verbatim: "× 10"),
            bigIsAccent: resting,
            progress: .fraction(progress),
            phaseLabel: resting ? Text("Descanso", bundle: .module) : Text("Serie 2 de 3", bundle: .module),
            sessionClock: Text(CenitFormat.minutesSeconds(.seconds(31 * 60 + 5)))
        )
    }

    private static var sampleDelta: Text {
        Text("sube 2 kg", bundle: .module).fontWeight(.semibold).foregroundStyle(TrainingType.empuje.plateColor)
    }

    /// En serie: 34 kg × 10; antes 32 × 10, sube 2 kg.
    public static var sampleWorking: ActivityPlateContent {
        sample(resting: false, line: Text("Serie 2 de 3 · antes 32 × 10 · \(sampleDelta)", bundle: .module),
               big: Text(verbatim: "34"), unit: Text(verbatim: "kg"), progress: 7.0 / 19)
    }

    /// Descanso por tiempo: quedan 0:48 de 2:00.
    public static var sampleTicks: ActivityPlateContent {
        sample(resting: true, line: Text("Descanso · sigue la serie 3", bundle: .module),
               big: Text(CenitFormat.minutesSeconds(.seconds(48))), unit: nil, progress: 72.0 / 120)
    }

    /// Descanso por pulso: 118 lpm, meta 112.
    public static var samplePulse: ActivityPlateContent {
        sample(resting: true, line: Text("Descanso por pulso · meta 112", bundle: .module),
               big: Text(verbatim: "118"), unit: Text("lpm", bundle: .module), progress: 42.0 / 48)
    }
}

#Preview("Live Activity · LS-C e IS-C") {
    ScrollView {
        VStack(spacing: CenitSpacing.l) {
            ActivityPlate(.sampleWorking)
            ActivityPlate(.sampleTicks)
            ActivityPlate(.samplePulse)
            ActivityIslandPlate(.sampleWorking)
            ActivityIslandPlate(.samplePulse)
        }
        .padding(CenitSpacing.s)
    }
    .cenitScreenBackground()
}
