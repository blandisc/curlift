import SwiftUI

// Hoy v11 y Sistema v5: la semana en pistas como pieza del sistema.

/// Un día de la semana en pistas: lo que se dibuja y lo que dice VoiceOver. Los datos los arma la pantalla.
public struct CenitWeekDay: Identifiable, Hashable, Sendable {
    public enum State: Hashable, Sendable {
        /// Hecho: la pista llena del color de la rutina.
        case done
        /// Hoy: contorno del color de la rutina.
        case today
        /// Lo que viene: contorno tenue del color de la rutina.
        case planned
        /// Tocaba un día que ya pasó y no se hizo: contorno tenue con el número apagado (sigue planeado, no es descanso).
        case missed
        /// Descanso: un puntito.
        case rest
    }

    public var id: Int
    /// La inicial del día ("L", "M"…).
    public var initial: String
    /// El número del día ("29").
    public var number: String
    /// El día de la semana (1 = lunes).
    public var weekday: Int
    public var state: State
    /// El tipo de la rutina de ese día (color de la pista y de la franja). Nil: descanso.
    public var type: TrainingType?
    /// Es hoy (en la semana actual): el número en negrita.
    public var isToday: Bool
    /// Se puede levantar para moverlo (hoy y lo que viene, en la semana actual).
    public var canLift: Bool
    /// Lo que dice VoiceOver ("Jueves: Empuje B").
    public var accessibilityLabel: String

    public init(id: Int, initial: String, number: String, weekday: Int, state: State, type: TrainingType?,
                isToday: Bool, canLift: Bool = false, accessibilityLabel: String) {
        self.id = id
        self.initial = initial
        self.number = number
        self.weekday = weekday
        self.state = state
        self.type = type
        self.isToday = isToday
        self.canLift = canLift
        self.accessibilityLabel = accessibilityLabel
    }
}

/// La semana: siete columnas con la inicial, el número y una marca que se lee sola. Hecho es un círculo del color de su tipo
/// con palomita; hoy dice "Hoy" en lugar de la inicial y lleva un anillo de su color; lo que viene, un aro de su color;
/// descanso, un puntito. El nombre de la rutina lo dice VoiceOver y su tarjeta. La franja del día elegido es neutra y, en
/// hoy, cálida.
///
/// Nada brinca: el día elegido lleva una sola franja que se desliza al día nuevo con un resorte suave (no desaparece en uno
/// para aparecer en otro), y el número no cambia de peso al elegirlo (solo hoy va en negrita). Mantener presionado levanta
/// un día para moverlo (`moving`); entonces los días a los que puede ir se marcan. Deslizar de lado cambia de semana.
public struct CenitWeekStrip: View {
    public let days: [CenitWeekDay]
    public let selected: Int?
    public let moving: Int?
    public var canMove: (Int, Int) -> Bool
    public var onSelect: (Int) -> Void
    public var onLift: (Int) -> Void
    /// Deslizar de lado cambia de semana. Nil: la franja no lo escucha (va dentro de un carrete que se desliza solo).
    public var onSwipe: ((Int) -> Void)?
    /// Los días que, al tocarlos, abren un menú del sistema en lugar de elegirse (Entrenar: asignarle una rutina a un
    /// descanso). Nil: ninguno.
    public var menu: ((Int) -> AnyView?)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public static let height: CGFloat = 88
    /// La marca del día: un círculo de 22.
    public static let mark: CGFloat = 22
    public nonisolated static let gap: CGFloat = 4
    /// El renglón de la inicial arriba del número.
    static let initialRow: CGFloat = 14
    /// El punto de un día de descanso.
    static let restDot: CGFloat = 4
    /// La palomita de un día hecho, dentro de su círculo.
    static let check: CGFloat = 10
    /// El anillo de hoy y el punteado de lo que viene.
    static let todayRing: CGFloat = 2.25
    static let plannedDash: [CGFloat] = [3, 2.5]
    /// Hoy elegido: la franja en ámbar tenue.
    static let todayBand: Double = 0.14
    /// Un día levantado para moverlo: su círculo en ámbar tenue.
    static let liftedFill: Double = 0.25
    /// La franja se desliza con este resorte (sin rebote).
    public static let glide = CenitMotion.settle

    public init(days: [CenitWeekDay], selected: Int?, moving: Int? = nil, canMove: @escaping (Int, Int) -> Bool = { _, _ in false },
                onSelect: @escaping (Int) -> Void = { _ in }, onLift: @escaping (Int) -> Void = { _ in },
                onSwipe: ((Int) -> Void)? = nil, menu: ((Int) -> AnyView?)? = nil) {
        self.days = days
        self.menu = menu
        self.selected = selected
        self.moving = moving
        self.canMove = canMove
        self.onSelect = onSelect
        self.onLift = onLift
        self.onSwipe = onSwipe
    }

    public var body: some View {
        HStack(spacing: Self.gap) {
            ForEach(days) { day in column(day).modifier(InsideReel()) }
        }
        .background(alignment: .leading) { band }
        .modifier(WeekSwipe(onSwipe: onSwipe))
    }

    // MARK: Franja

    /// Una sola franja detrás de las columnas, colocada por índice: al cambiar de día se desliza.
    private var band: some View {
        GeometryReader { proxy in
            let count = CGFloat(max(days.count, 1))
            let width = (proxy.size.width - Self.gap * (count - 1)) / count
            let index = selected.flatMap { i in days.indices.contains(i) ? i : nil }
            let shown = index != nil && moving == nil
            RoundedRectangle(cornerRadius: CenitRadius.row, style: .continuous)
                .fill(bandStyle(index.map { days[$0] }))
                .frame(width: width, height: proxy.size.height)
                .offset(x: CGFloat(index ?? 0) * (width + Self.gap))
                .opacity(shown ? 1 : 0)
                .animation(reduceMotion ? nil : Self.glide, value: index)
                .animation(reduceMotion ? nil : Self.glide, value: shown)
        }
        .accessibilityHidden(true)
    }

    /// Neutra; en hoy, cálida (ámbar tenue).
    private func bandStyle(_ day: CenitWeekDay?) -> AnyShapeStyle {
        day?.isToday == true ? AnyShapeStyle(Color(dynamic: CenitColor.Progress.advance).opacity(Self.todayBand))
            : AnyShapeStyle(CenitColor.fill)
    }

    // MARK: Columna

    @ViewBuilder
    private func column(_ day: CenitWeekDay) -> some View {
        #if os(iOS)
        if moving == nil, let items = menu?(day.id) {
            // Un descanso con menú: tocarlo abre el menú del sistema (con su título y las opciones).
            Menu { items } label: { columnFace(day) }
                .menuStyle(.button)
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: day.accessibilityLabel))
                .accessibilityAddTraits(.isButton)
        } else {
            plainColumn(day)
        }
        #else
        plainColumn(day)
        #endif
    }

    private func plainColumn(_ day: CenitWeekDay) -> some View {
        columnFace(day)
            .onTapGesture { onSelect(day.id) }
            .onLongPressGesture(minimumDuration: 0.45) { onLift(day.id) }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: day.accessibilityLabel))
            .accessibilityAddTraits(day.id == selected && moving == nil ? [.isButton, .isSelected] : .isButton)
            .accessibilityHint((moving.map { canMove($0, day.id) } ?? false) ? Text("Mover aquí", bundle: .module) : Text(verbatim: ""))
            .accessibilityAction { onSelect(day.id) }
            .accessibilityActions {
                if moving == nil, day.canLift {
                    Button { onLift(day.id) } label: { Text("Mover este día", bundle: .module) }
                }
            }
    }

    private func columnFace(_ day: CenitWeekDay) -> some View {
        let index = day.id
        let target = moving.map { canMove($0, index) } ?? false
        return VStack(spacing: CenitSpacing.xxs) {
            Group {
                if day.isToday {
                    Text("Hoy", bundle: .module)
                        .cenitFont(.chartLabel, weight: .semibold)
                        .foregroundStyle(Color(dynamic: CenitColor.Progress.advance))
                } else {
                    Text(verbatim: day.initial)
                        .cenitFont(.chartLabel)
                        .foregroundStyle(CenitColor.secondaryLabel)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(CenitShrink.tight)
            .frame(height: Self.initialRow)
            // El peso no cambia al elegir: solo hoy va en negrita.
            Text(verbatim: day.number)
                .cenitFont(.bodyText, weight: day.isToday ? .bold : .semibold, rounded: true)
                .foregroundStyle(numberColor(day))
            pill(day)
        }
        .frame(maxWidth: .infinity, minHeight: Self.height)
        .background {
            RoundedRectangle(cornerRadius: CenitRadius.row, style: .continuous)
                .fill(target ? CenitColor.label.opacity(CenitAlpha.trace) : Color.clear)
        }
        .contentShape(RoundedRectangle(cornerRadius: CenitRadius.row, style: .continuous))
    }

    private func numberColor(_ day: CenitWeekDay) -> Color {
        switch day.state {
        case .today, .planned: CenitColor.label
        case .missed: CenitColor.secondaryLabel
        // Hoy, ya hecho: la pista se llena pero el número sigue siendo el de hoy.
        case .done: day.isToday ? CenitColor.label : CenitColor.secondaryLabel
        case .rest: CenitColor.tertiaryLabel
        }
    }

    @ViewBuilder
    private func pill(_ day: CenitWeekDay) -> some View {
        let lifted = moving == day.id
        // Cada día en el color de su tipo (empuje, tirón, pierna, full body, rápido); el ámbar del avance queda para la meta
        // (Semana cumplida).
        let advance = day.type?.color ?? Color(dynamic: CenitColor.Progress.advance)
        ZStack {
            switch day.state {
            case .done:
                Circle().fill(advance)
                Image(systemName: "checkmark")
                    .font(.system(size: Self.check, weight: .heavy)) // diseño: libre — la palomita a la medida de su círculo
                    .foregroundStyle(Color(dynamic: CenitColor.Progress.onAdvance))
            case .today:
                Circle().fill(lifted ? advance.opacity(Self.liftedFill) : Color.clear)
                Circle().strokeBorder(advance, lineWidth: Self.todayRing)
            case .planned, .missed:
                Circle().fill(lifted ? advance.opacity(Self.liftedFill) : Color.clear)
                if lifted {
                    Circle().strokeBorder(advance, lineWidth: Self.todayRing)
                } else if day.state == .planned, day.type != nil {
                    // Lo que viene: un aro de su color, para ver de un vistazo qué te toca.
                    Circle().strokeBorder(advance, lineWidth: CenitStroke.todayPill)
                } else {
                    Circle().strokeBorder(day.state == .missed ? CenitColor.tertiaryLabel : CenitColor.secondaryLabel,
                                          style: StrokeStyle(lineWidth: CenitStroke.todayPill, dash: Self.plannedDash))
                }
            case .rest:
                Circle().fill(CenitColor.tertiaryLabel).frame(width: Self.restDot, height: Self.restDot)
            }
        }
        .frame(width: Self.mark, height: Self.mark)
        .shadow(color: .black.opacity(lifted ? CenitAlpha.lift : 0), radius: CenitDrag.liftShadow, y: CenitDrag.liftShadow)
        .scaleEffect(lifted ? CenitDrag.liftScale : 1)
        .offset(y: lifted ? -CenitDrag.liftOffset : 0)
    }
}

/// Deslizar de lado para cambiar de semana, solo si alguien lo escucha.
private struct WeekSwipe: ViewModifier {
    let onSwipe: ((Int) -> Void)?

    func body(content: Content) -> some View {
        if let onSwipe {
            content.simultaneousGesture(
                DragGesture(minimumDistance: CenitDrag.pageSwipeStart).onEnded { value in
                    let dx = value.translation.width
                    guard abs(dx) > CenitDrag.pageSwipeCommit, abs(dx) > abs(value.translation.height) else { return }
                    onSwipe(dx < 0 ? 1 : -1)
                }
            )
        } else {
            content
        }
    }
}

extension CenitWeekStrip {
    /// Una semana de ejemplo (la del diseño: lunes a miércoles hechos, hoy jueves, el sábado planeado), para la galería.
    public static func sample(selected: Int? = 3) -> CenitWeekStrip {
        let types: [TrainingType?] = [.pierna, .tiron, .full, .empuje, nil, .tiron, nil]
        let states: [CenitWeekDay.State] = [.done, .done, .done, .today, .rest, .planned, .rest]
        let initials = ["L", "M", "X", "J", "V", "S", "D"]
        let days = (0..<7).map { i in
            CenitWeekDay(id: i, initial: initials[i], number: "\(26 + i > 31 ? 26 + i - 31 : 26 + i)", weekday: i + 1,
                         state: states[i], type: types[i], isToday: i == 3, accessibilityLabel: initials[i])
        }
        return CenitWeekStrip(days: days, selected: selected)
    }
}

#Preview("Semana en pistas") {
    @Previewable @State var selected = 3
    CenitWeekStrip.sample(selected: selected)
        .padding()
        .cenitScreenBackground()
        .onTapGesture { selected = (selected + 1) % 7 }
}

// MARK: - El carrete

private let reelSpace = "cenit.week.reel"

extension EnvironmentValues {
    @Entry fileprivate var weekReelWidth: CGFloat?
}

public extension View {
    /// El carrete de semanas que se ve. Los días que quedan fuera de su ancho ni se tocan ni se leen.
    func cenitWeekReel(width: CGFloat) -> some View {
        environment(\.weekReelWidth, width).coordinateSpace(.named(reelSpace))
    }
}

private struct InsideReel: ViewModifier {
    @Environment(\.weekReelWidth) private var width
    @State private var isOutside = false

    func body(content: Content) -> some View {
        content
            .allowsHitTesting(!isOutside)
            .accessibilityHidden(isOutside)
            .onGeometryChange(for: Bool.self) { [width] geometry in
                guard let width else { return false }
                let middle = geometry.frame(in: .named(reelSpace)).midX
                return middle < 0 || middle > width
            } action: { isOutside = $0 }
    }
}
