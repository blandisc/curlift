import SwiftUI
#if os(iOS)
import UIKit
#endif

// Piezas de la placa de la sesión y del Fin.

// MARK: - Punto de serie con su etiqueta

/// Una serie en la placa: el punto grande y, debajo, su valor ("34×10"), "ahora", "sigue" o "cal.".
/// Si se da `action`, se puede tocar (por ejemplo, para editar una serie hecha). Con `countedByWatch`, el relojito va
/// antes del valor (`WatchCountedGlyph`): la contó el reloj y todavía no se revisa (Agregados v1).
public struct SetDotColumn: View {
    /// Ancho máximo de la columna.
    public static let maxWidth: CGFloat = 72
    /// La fila reserva el aro del récord por encima y debajo del punto.
    static var dotRow: CGFloat { SetDot.slot(.large) }
    /// Lo que mide la columna con letra predeterminada. Conserva el área de toque compartida.
    static var visibleHeight: CGFloat { dotRow + CenitSpacing.xs + CenitSpacing.screenMargin } // diseño: libre — suma el aro, la separación y el alto de la etiqueta

    public var dot: SetDot
    public var label: Text
    public var isCurrent: Bool
    public var accessibilityLabel: Text
    public var countedByWatch: Bool
    public var action: (() -> Void)?

    @Environment(\.trainingType) private var type

    public init(_ dot: SetDot, label: Text, isCurrent: Bool = false, accessibilityLabel: Text, countedByWatch: Bool = false,
                action: (() -> Void)? = nil) {
        self.dot = dot
        self.label = label
        self.isCurrent = isCurrent
        self.accessibilityLabel = accessibilityLabel
        self.countedByWatch = countedByWatch
        self.action = action
    }

    private var labelColor: AnyShapeStyle {
        if isCurrent { return AnyShapeStyle(type.color) }
        // La serie que rompió un récord lleva su valor en dorado.
        if dot.isRecord, dot.status == .done { return AnyShapeStyle(CenitColor.Topic.record) }
        return AnyShapeStyle(dot.status == .done ? CenitColor.secondaryLabel : CenitColor.tertiaryLabel)
    }

    public var body: some View {
        let content = VStack(spacing: CenitSpacing.xs) {
            dot.frame(height: Self.dotRow)
            HStack(spacing: WatchCountedGlyph.spacing) {
                if countedByWatch { WatchCountedGlyph() }
                label
            }
            .cenitFont(.legend, weight: isCurrent ? .semibold : .regular, numeric: true)
            .foregroundStyle(labelColor)
            .lineLimit(1)
            .minimumScaleFactor(CenitShrink.standard)
        }
        .frame(maxWidth: Self.maxWidth)
        if let action {
            Button(action: action) { content.cenitTouchTarget(height: Self.visibleHeight) }
                .buttonStyle(.plain)
                .accessibilityLabel(accessibilityLabel)
        } else {
            content
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(accessibilityLabel)
        }
    }
}

/// "+ serie": el punto punteado al final de la fila.
public struct AddSetColumn: View {
    /// Ancho fijo.
    private static let width: CGFloat = SetDotColumn.maxWidth
    private static let dash: [CGFloat] = [2.5, 2.5]
    public var action: () -> Void

    public init(action: @escaping () -> Void) { self.action = action }

    public var body: some View {
        Button(action: action) {
            VStack(spacing: CenitSpacing.xs) {
                Circle()
                    .strokeBorder(CenitColor.tertiaryLabel, style: StrokeStyle(lineWidth: CenitStroke.hairline, dash: Self.dash))
                    .frame(width: SetDot.Size.large.diameter, height: SetDot.Size.large.diameter)
                    .frame(height: SetDotColumn.dotRow)
                Text("+ serie", bundle: .module)
                    .cenitFont(.legend)
                    .foregroundStyle(CenitColor.tertiaryLabel)
                    .lineLimit(1)
                    .fixedSize()
            }
            .frame(minWidth: Self.width)
            // "+ serie" se toca en 44 de alto, como los puntos de al lado.
            .cenitTouchTarget(height: SetDotColumn.visibleHeight)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Agregar una serie", bundle: .module))
    }
}

// MARK: - Cápsula de la placa (descanso, nota)

/// Cápsula de 32 con icono y texto: el modo de descanso o la nota del ejercicio.
public struct PlateChip: View {
    public var systemImage: String
    public var title: Text
    public var isPlaceholder: Bool
    public var action: () -> Void

    public init(systemImage: String, title: Text, isPlaceholder: Bool = false, action: @escaping () -> Void) {
        self.systemImage = systemImage
        self.title = title
        self.isPlaceholder = isPlaceholder
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: CenitSpacing.xs) {
                Image(systemName: systemImage)
                    .cenitFont(.meta, weight: .semibold)
                    .accessibilityHidden(true)
                title
                    .cenitFont(.meta, weight: .semibold, numeric: true)
                    .foregroundStyle(isPlaceholder ? CenitColor.secondaryLabel : CenitColor.label)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .foregroundStyle(CenitColor.label)
            .padding(.horizontal, CenitSpacing.s)
            .frame(minHeight: CenitButtonHeight.roundInRow)
            .background(CenitColor.chip, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Esfuerzo

/// "¿Qué tan dura fue?": cinco barras que crecen. Las de la izquierda de la elegida se llenan, cada una con su color de la
/// escala de intensidad (azul, verde, amarillo, naranja, rojo); las de la derecha quedan grises. Se usa en la placa (por
/// serie) y en el Fin (la sesión).
public struct EffortBars: View {
    /// Alto de cada barra y de la zona de toque.
    private static let heights: [CGFloat] = [28, 46, 64, 82, 100]
    /// En la fila corta del descanso (auditoría): las mismas cinco, más bajas, para que la pregunta no compita con el reloj.
    private static let compactHeights: [CGFloat] = [8, 12, 16, 20, 24]

    public var labels: [Text]
    public var accessibilityLabels: [Text]
    public var selection: Int?
    public var onSelect: (Int) -> Void
    /// La fila corta (en la sesión, debajo del reloj del descanso).
    public var compact: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// - Parameters:
    ///   - labels: los cinco nombres (Fácil, Bien, Duro, Muy duro, Al límite).
    ///   - accessibilityLabels: lo que lee VoiceOver de cada barra.
    public init(labels: [Text], accessibilityLabels: [Text], selection: Int?, compact: Bool = false, onSelect: @escaping (Int) -> Void) {
        self.labels = labels
        self.accessibilityLabels = accessibilityLabels
        self.selection = selection
        self.compact = compact
        self.onSelect = onSelect
    }


    public var body: some View {
        HStack(alignment: .bottom, spacing: CenitSpacing.xs) {
            ForEach(Array(labels.enumerated()), id: \.offset) { i, label in
                let on = selection.map { i <= $0 } ?? false
                let chosen = selection == i
                let intensity = CenitColor.Intensity.color(i)
                let fill = on ? intensity : compact && selection == nil ? intensity.opacity(CenitAlpha.soft) : CenitColor.fill
                Button {
                    withAnimation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)) { onSelect(i) }
                } label: {
                    VStack(spacing: CenitSpacing.xs) {
                        RoundedRectangle(cornerRadius: CenitRadius.tight, style: .continuous)
                            .fill(fill)
                            .frame(height: (compact ? Self.compactHeights : Self.heights)[min(i, Self.heights.count - 1)])
                        // Cada columna mide las mismas cinco etiquetas a su ancho. La más alta
                        // reserva el espacio común sin forzar dos líneas con letra normal.
                        ZStack(alignment: .top) {
                            ForEach(labels.indices, id: \.self) { index in
                                labels[index]
                                    .cenitFont(compact ? .legend : .chartLabel, weight: selection == index ? .bold : .regular)
                                    .foregroundStyle(chosen ? CenitColor.label : CenitColor.secondaryLabel)
                                    .multilineTextAlignment(.center)
                                    .lineLimit(2)
                                    .minimumScaleFactor(CenitShrink.standard)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .opacity(i == index ? 1 : 0)
                                    .accessibilityHidden(i != index)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: compact ? CenitButtonHeight.minTapTarget : nil, alignment: .bottom)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(accessibilityLabels.indices.contains(i) ? accessibilityLabels[i] : label)
                .accessibilityAddTraits(chosen ? .isSelected : [])
            }
        }
    }
}

// MARK: - Reps

/// La fila de números para elegir reps. El elegido va en un círculo negro (blanco en oscuro);
/// los puntos de abajo marcan el rango objetivo.
public struct RepsPicker: View {
    private static let circle: CGFloat = 34
    private static let mark: CGFloat = 4
    private static let rowHeight: CGFloat = 52

    public var values: [Int]
    public var selected: Int
    public var target: ClosedRange<Int>?
    public var onSelect: (Int) -> Void

    public init(values: [Int], selected: Int, target: ClosedRange<Int>? = nil, onSelect: @escaping (Int) -> Void) {
        self.values = values
        self.selected = selected
        self.target = target
        self.onSelect = onSelect
    }

    /// Nueve números alrededor de `selected`, sin bajar de 1.
    public static func values(around selected: Int, count: Int = 9) -> [Int] {
        let start = max(1, selected - count / 2)
        return Array(start..<(start + count))
    }

    public var body: some View {
        HStack(spacing: CenitSpacing.xxs) {
            ForEach(values, id: \.self) { n in
                let on = n == selected
                Button { onSelect(n) } label: {
                    VStack(spacing: CenitSpacing.xxs) {
                        Text(n.formatted())
                            .cenitFont(.bodyText, weight: on ? .bold : .medium, numeric: true)
                            .foregroundStyle(on ? CenitColor.onPrimaryAction : CenitColor.label)
                            // Sin ancho mínimo: nueve números de 34 no caben en el Duo cerrado y ensanchaban la hoja.
                            .frame(maxWidth: .infinity, minHeight: Self.circle)
                            .background { if on { Circle().fill(CenitColor.primaryAction) } }
                            .lineLimit(1)
                            .minimumScaleFactor(CenitShrink.number)
                        Circle()
                            .fill(target?.contains(n) == true ? AnyShapeStyle(TypeColor()) : AnyShapeStyle(Color.clear))
                            .frame(width: Self.mark, height: Self.mark)
                    }
                    .frame(maxWidth: .infinity, minHeight: Self.rowHeight)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("\(n) repeticiones", bundle: .module))
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        // Deslizar mueve los números, como la regla del peso: a la izquierda sube, a la derecha baja, uno por cada número
        // que pasa bajo el dedo.
        .overlay {
            GeometryReader { proxy in
                Color.clear.contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: CenitDrag.rulerStart).onChanged { drag in
                        guard !values.isEmpty, proxy.size.width > 0 else { return }
                        let spacing = proxy.size.width / CGFloat(values.count)
                        let start = dragStart ?? (selected, drag.startLocation.x)
                        if dragStart == nil { dragStart = start }
                        let value = Self.dragged(from: start.value, by: start.x - drag.location.x, spacing: spacing)
                        if value != selected { onSelect(value) }
                    }
                    .onEnded { _ in dragStart = nil })
                    .simultaneousGesture(SpatialTapGesture().onEnded { tap in
                        guard !values.isEmpty, proxy.size.width > 0 else { return }
                        let i = Int(tap.location.x / proxy.size.width * CGFloat(values.count))
                        onSelect(values[min(max(i, 0), values.count - 1)])
                    })
            }
        }
    }

    @State private var dragStart: (value: Int, x: CGFloat)?

    /// Las reps tras deslizar `moved` puntos (positivo: hacia la izquierda, sube), sin bajar de 1.
    public static func dragged(from start: Int, by moved: CGFloat, spacing: CGFloat) -> Int {
        guard spacing > 0 else { return start }
        return max(1, start + Int((moved / spacing).rounded()))
    }
}

// MARK: - Teclado

/// Teclado numérico de la placa: 1–9, el separador decimal del idioma, 0 y borrar.
public struct NumberPad: View {
    public enum Key: Hashable, Sendable {
        case digit(Int)
        case decimal
        case delete
    }

    public var onKey: (Key) -> Void
    @Environment(\.locale) private var locale

    public init(onKey: @escaping (Key) -> Void) { self.onKey = onKey }

    private var keys: [Key] { (1...9).map(Key.digit) + [.decimal, .digit(0), .delete] }

    public var body: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: CenitSpacing.xs), count: 3)
        LazyVGrid(columns: columns, spacing: CenitSpacing.xs) {
            ForEach(keys, id: \.self) { key in
                Button { onKey(key) } label: {
                    label(for: key)
                        .frame(maxWidth: .infinity, minHeight: CenitButtonHeight.compact)
                        .background(CenitColor.fill, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(accessibility(for: key))
            }
        }
    }

    @ViewBuilder
    private func label(for key: Key) -> some View {
        switch key {
        case .digit(let n): Text(n.formatted()).cenitFont(.sectionTitle, weight: .medium, numeric: true)
        case .decimal: Text(verbatim: locale.decimalSeparator ?? ".").cenitFont(.sectionTitle, weight: .medium)
        case .delete: Image(systemName: "delete.left").cenitFont(.rowTitle, weight: .medium)
        }
    }

    private func accessibility(for key: Key) -> Text {
        switch key {
        case .digit(let n): Text(n.formatted())
        case .decimal: Text("Decimal", bundle: .module)
        case .delete: Text("Borrar", bundle: .module)
        }
    }
}

// MARK: - Aviso de deshacer

/// "Serie 2 hecha · Deshacer": cápsula oscura (clara en oscuro) sobre el botón principal.
/// Con `prominentAction`, el botón va en su propia cápsula y el texto en 15: "Tu reloj contó la serie 2 · 34 × 9 ·
/// Corregir" (Agregados v1), porque abre una hoja en lugar de deshacer.
public struct UndoToast: View {
    public var message: Text
    public var actionTitle: Text?
    public var prominentAction: Bool
    public var action: () -> Void

    public init(_ message: Text, actionTitle: Text, prominentAction: Bool = false, action: @escaping () -> Void) {
        self.message = message
        self.actionTitle = actionTitle
        self.prominentAction = prominentAction
        self.action = action
    }

    /// Solo dice lo que pasó: no hay nada que deshacer.
    public init(_ message: Text) {
        self.message = message
        self.actionTitle = nil
        self.prominentAction = false
        self.action = {}
    }

    @Environment(\.dynamicTypeSize) private var typeSize

    /// Con letra de accesibilidad, el aviso con cápsula va en dos pisos (el texto entero y el botón abajo) y deja la
    /// cápsula por una tarjeta redondeada: así no se corta "Tu reloj contó…" ni se parte "Corregir".
    private var stacked: Bool { prominentAction && typeSize.isAccessibilitySize }

    public var body: some View {
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CenitSpacing.xs))
            : AnyLayout(HStackLayout(spacing: CenitSpacing.s))
        layout {
            message
                .cenitFont(prominentAction ? .supporting : .bodyText)
                .lineLimit(stacked ? nil : 2)
                .fixedSize(horizontal: false, vertical: stacked)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let actionTitle { Button(action: action) {
                if prominentAction {
                    actionTitle.cenitFont(.rowTitle)
                        .fixedSize()
                        .padding(.horizontal, CenitSpacing.s)
                        .frame(minHeight: CenitButtonHeight.filter)
                        .background(CenitColor.toastAction, in: Capsule())
                        .frame(minHeight: CenitButtonHeight.compact)
                        .contentShape(Rectangle())
                } else {
                    // «Deshacer» en lila sobre el aviso oscuro.
                    actionTitle.cenitFont(.rowTitle)
                        .foregroundStyle(CenitColor.onToastAction)
                        .frame(minHeight: CenitButtonHeight.compact)
                        .contentShape(Rectangle())
                }
            }
            .buttonStyle(.plain) }
        }
        .foregroundStyle(CenitColor.onToast)
        .padding(.leading, CenitSpacing.l)
        .padding(.trailing, prominentAction && !stacked ? CenitSpacing.xs : CenitSpacing.l)
        .padding(.vertical, stacked ? CenitSpacing.s : 0)
        .frame(minHeight: CenitButtonHeight.primary)
        .background(CenitColor.toast, in: stacked ? AnyShape(RoundedRectangle(cornerRadius: CenitRadius.card)) : AnyShape(Capsule()))
        .fixedSize(horizontal: false, vertical: stacked)
        .cenitShadow(.elevated)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Lo recién hecho, dentro de la tarjeta

/// Lo que se acaba de hacer y cómo regresarlo.
public struct SessionNotice {
    /// Lo que pasó: «Saltaste la serie 2».
    public var message: Text
    /// La acción en un renglón corto: «Deshacer serie 1».
    public var short: Text
    public var actionTitle: Text
    public var systemImage: String
    public var color: Color
    /// Hasta cuándo se puede (nil: sin límite, con VoiceOver) y cuánto dura entero.
    public var until: Date?
    public var duration: TimeInterval
    public var action: () -> Void
    public var dismiss: () -> Void

    public init(message: Text, short: Text, actionTitle: Text, systemImage: String, color: Color = CenitColor.label,
                until: Date? = nil, duration: TimeInterval = 10, action: @escaping () -> Void, dismiss: @escaping () -> Void) {
        self.message = message
        self.short = short
        self.actionTitle = actionTitle
        self.systemImage = systemImage
        self.color = color
        self.until = until
        self.duration = duration
        self.action = action
        self.dismiss = dismiss
    }
}

/// «↩ Deshacer serie 2» en el renglón chico bajo el nombre del ejercicio, con un aro que se vacía mientras se puede: al
/// acabarse vuelve «Serie 3 de 3». No agrega alto ni tapa nada.
public struct SessionUndoLine: View {
    let notice: SessionNotice
    @State private var left: Double = 1
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(_ notice: SessionNotice) { self.notice = notice }

    public var body: some View {
        Button(action: notice.action) {
            HStack(spacing: CenitSpacing.item) {
                (Text(Image(systemName: notice.systemImage)) + Text(verbatim: " ") + notice.short)
                    .cenitFont(.supporting, weight: .semibold)
                    .lineLimit(1)
                    .minimumScaleFactor(CenitShrink.standard)
                // Lo que queda para arrepentirse, sin números.
                ZStack {
                    Circle().stroke(CenitColor.Chart.track.color, lineWidth: CenitStroke.now)
                    Circle().trim(from: 0, to: left)
                        .stroke(notice.color, style: StrokeStyle(lineWidth: CenitStroke.now, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                }
                .frame(width: CenitSpacing.group, height: CenitSpacing.group)
                .opacity(notice.until == nil ? 0 : 1)
            }
            .foregroundStyle(notice.color)
            .cenitTouchTarget(text: .supporting)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(notice.message + Text(verbatim: ". ") + notice.actionTitle)
        .accessibilityAction(named: Text("Quitar aviso", bundle: .module)) { notice.dismiss() }
        .accessibilityIdentifier("session.undo")
        .onAppear(perform: drain)
        .onChange(of: notice.until) { drain() }
    }

    private func drain() {
        guard let until = notice.until, !reduceMotion, notice.duration > 0 else { left = 1; return }
        let remaining = max(0, until.timeIntervalSinceNow)
        left = min(1, remaining / notice.duration)
        withAnimation(.linear(duration: remaining)) { left = 0 }
    }
}

/// Lo que pasó y la acción, en un renglón sobre el botón: «Quitaste press inclinado · ↩ Deshacer». Con letra de
/// accesibilidad la acción baja al siguiente, para que el nombre del ejercicio se lea.
public struct SessionNoticeRow: View {
    let notice: SessionNotice
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(_ notice: SessionNotice) { self.notice = notice }

    public var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(spacing: CenitSpacing.item))
        layout {
            notice.message.cenitText(.supporting)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier("session.undo.message")
            SessionUndoLine(notice).fixedSize()
        }
        .frame(minHeight: CenitButtonHeight.compact)
    }
}

// MARK: - ±30 s del descanso

enum RestStepMetrics {
    static let inset = CenitSpacing.xxs
    static func fitsCircle(labelWidth: CGFloat) -> Bool {
        let diameter = CenitButtonHeight.session
        return ceil(labelWidth) + 2 * inset <= diameter
    }
}

/// El pie del descanso: un solo renglón del alto del botón principal, así al marcar la serie el pie no cambia de alto. «−30»
/// se apaga cuando ya no quita nada. Sin tiempo que mover (descanso manual) o con letra de accesibilidad, el de en medio va
/// a lo ancho (y los otros dos, debajo).
public struct RestStepRow<Skip: View>: View {
    public var canAdd: Bool
    public var canRemove: Bool
    public var onAdd: () -> Void
    public var onRemove: () -> Void
    private let skip: Skip

    public init(canAdd: Bool = true, canRemove: Bool, onAdd: @escaping () -> Void, onRemove: @escaping () -> Void,
                @ViewBuilder skip: () -> Skip) {
        self.canAdd = canAdd
        self.canRemove = canRemove
        self.onAdd = onAdd
        self.onRemove = onRemove
        self.skip = skip()
    }

    @Environment(\.dynamicTypeSize) private var typeSize

    @ScaledMetric(relativeTo: .subheadline) private var stepSize = CenitTextStyle.supporting.size

    private var needsTwoRows: Bool {
        if typeSize.isAccessibilitySize { return true }
        #if os(iOS)
        // Mide ambos signos con la reducción máxima permitida antes de fijar el círculo.
        let font = UIFont.monospacedDigitSystemFont(ofSize: stepSize * CenitShrink.standard, weight: .semibold)
        let unit = (" s" as NSString).size(withAttributes: [.font: UIFont.systemFont(ofSize: font.pointSize)]).width
        return ["−30", "+30"].contains { sign in
            let width = (sign as NSString).size(withAttributes: [.font: font]).width
            return !RestStepMetrics.fitsCircle(labelWidth: width + unit)
        }
        #else
        return false
        #endif
    }

    public var body: some View {
        if !canAdd {
            skip
        } else if needsTwoRows {
            VStack(spacing: CenitSpacing.item) {
                skip
                HStack(spacing: CenitSpacing.item) { remove(fullWidth: true); add(fullWidth: true) }
            }
        } else {
            HStack(spacing: CenitSpacing.item) {
                remove(fullWidth: false)
                skip
                add(fullWidth: false)
            }
        }
    }

    private func add(fullWidth: Bool) -> some View {
        step(Text("+30", bundle: .module, comment: "Botón redondo: agregar 30 segundos al descanso"), fullWidth: fullWidth, action: onAdd)
            .accessibilityLabel(Text("Agregar 30 segundos al descanso", bundle: .module))
    }

    private func remove(fullWidth: Bool) -> some View {
        step(Text("−30", bundle: .module, comment: "Botón redondo: quitar 30 segundos al descanso"), fullWidth: fullWidth, action: onRemove)
            .disabled(!canRemove)
            .opacity(canRemove ? 1 : CenitAlpha.disabled)
            .accessibilityLabel(Text("Quitar 30 segundos al descanso", bundle: .module))
    }

    /// Redondo, del alto del botón de en medio: así «Saltar descanso» cabe a su tamaño.
    private func step(_ title: Text, fullWidth: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            (title + Text(verbatim: " s").foregroundStyle(CenitColor.secondaryLabel).fontWeight(.regular))
                .cenitFont(.supporting, weight: .semibold, numeric: true)
                .lineLimit(1)
                .minimumScaleFactor(CenitShrink.standard)
                .foregroundStyle(CenitColor.label)
                .padding(.horizontal, fullWidth ? CenitSpacing.item : RestStepMetrics.inset)
                .frame(maxWidth: fullWidth ? .infinity : CenitButtonHeight.session)
                .frame(width: fullWidth ? nil : CenitButtonHeight.session, height: CenitButtonHeight.session)
                .background(CenitFill(), in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.cenitPress)
    }
}

// MARK: - Descanso manual

/// Descanso manual: puntos que avanzan uno cada 5 s y se desvanecen hacia la derecha. Sin meta.
public struct RestTrail: View {
    private static let dot: CGFloat = 6
    private static let count = 24
    /// Los puntos que faltan se apagan 0.12 por punto, hasta 0.08.
    private static let fadeStep = 0.12
    private static let fadeFloor = 0.08
    /// El alto de la fila, igual al de las marcas del descanso por tiempo, para que la placa no salte.
    private static let rowHeight: CGFloat = 22
    public var elapsed: Duration

    @Environment(\.trainingType) private var type

    public init(elapsed: Duration) { self.elapsed = elapsed }

    private var lit: Int { min(Self.count, Int(elapsed.components.seconds / 5)) }

    public var body: some View {
        HStack(spacing: CenitSpacing.xxs) {
            ForEach(0..<Self.count, id: \.self) { i in
                Circle()
                    .fill(type.color)
                    .opacity(i < lit ? 1 : max(Self.fadeFloor, 1 - Double(i - lit + 1) * Self.fadeStep))
                    .frame(width: Self.dot, height: Self.dot)
            }
        }
        .frame(height: Self.rowHeight)
        .accessibilityHidden(true)
    }
}

// MARK: - Pulso del Fin

/// El pulso de toda la sesión: un pico por serie. Solo la línea, sin ejes.
public struct PulseTrace: View {
    private static let height: CGFloat = 64
    /// Aire arriba y abajo de la línea para que el trazo de 2 no se corte en el pico ni en el valle.
    private static let inset: CGFloat = 4
    /// Lo que hay que mover el dedo para que cuente como deslizar (menos, es un toque).
    private static let dragStart: CGFloat = 6
    /// El punto tocado.
    private static let dot: CGFloat = 8
    /// La curva atenuada mientras eliges un punto: 0.45.
    private static let dimmedOpacity = 0.45
    public var values: [Double]
    public var accessibilityLabel: Text
    /// El punto que tocas o recorres. Tocar elige el más cercano y tocarlo otra vez lo suelta; deslizar lo recorre. Lo que
    /// dice lo pinta la pantalla.
    private var selection: Binding<Int?>
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(values: [Double], accessibilityLabel: Text, selection: Binding<Int?> = .constant(nil)) {
        self.values = values
        self.accessibilityLabel = accessibilityLabel
        self.selection = selection
    }

    public var body: some View {
        GeometryReader { proxy in
            let points = Self.points(values, in: proxy.size)
            Canvas { context, size in
                guard points.count > 1 else { return }
                var path = Path()
                path.addLines(points)
                // En rojo, el último color de la escala de intensidad.
                let dimmed = selection.wrappedValue != nil
                context.stroke(path, with: .color(CenitColor.Intensity.pulse.opacity(dimmed ? Self.dimmedOpacity : 1)),
                               style: StrokeStyle(lineWidth: CenitStroke.goal, lineCap: .round, lineJoin: .round))
                if let index = selection.wrappedValue, points.indices.contains(index) {
                    let at = points[index]
                    var rule = Path()
                    rule.move(to: CGPoint(x: at.x, y: 0))
                    rule.addLine(to: CGPoint(x: at.x, y: size.height))
                    context.stroke(rule, with: .color(CenitColor.secondaryLabel), style: CenitCurve.scrubRule)
                    context.fill(Path(ellipseIn: CGRect(x: at.x - Self.dot / 2, y: at.y - Self.dot / 2, width: Self.dot, height: Self.dot)),
                                 with: .color(CenitColor.Intensity.pulse))
                }
            }
            .contentShape(Rectangle())
            .gesture(SpatialTapGesture().onEnded { tap in
                let nearest = Self.nearest(points, x: tap.location.x)
                withAnimation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)) { selection.wrappedValue = nearest == selection.wrappedValue ? nil : nearest }
            })
            .simultaneousGesture(DragGesture(minimumDistance: Self.dragStart).onChanged { drag in
                let nearest = Self.nearest(points, x: drag.location.x)
                if nearest != selection.wrappedValue { selection.wrappedValue = nearest }
            })
        }
        .frame(height: Self.height)
        .sensoryFeedback(.selection, trigger: selection.wrappedValue) { _, new in new != nil }
        .accessibilityElement()
        .accessibilityLabel(accessibilityLabel)
    }

    static func points(_ values: [Double], in size: CGSize) -> [CGPoint] {
        guard values.count > 1, let low = values.min(), let high = values.max() else { return [] }
        let span = max(high - low, 1)
        return values.enumerated().map { i, v in
            CGPoint(x: size.width * CGFloat(i) / CGFloat(values.count - 1),
                    y: inset + (size.height - 2 * inset) * CGFloat((high - v) / span))
        }
    }

    static func nearest(_ points: [CGPoint], x: CGFloat) -> Int? {
        points.indices.min { abs(points[$0].x - x) < abs(points[$1].x - x) }
    }
}

/// Tiempo en cada zona de pulso: cinco tramos, cada uno en su color de la escala de intensidad (los mismos del esfuerzo),
/// con "zona 1" y "zona 5" abajo.
public struct ZoneBar: View {
    private static let height: CGFloat = 8
    /// Fracción del tiempo en cada zona (se normaliza).
    public var fractions: [Double]
    public var accessibilityLabel: Text

    public init(fractions: [Double], accessibilityLabel: Text) {
        self.fractions = fractions
        self.accessibilityLabel = accessibilityLabel
    }

    public var body: some View {
        VStack(spacing: CenitSpacing.xs) {
            ProportionalHStack(spacing: CenitSpacing.xxxs) {
                ForEach(Array(fractions.enumerated()), id: \.offset) { i, f in
                    Rectangle()
                        .fill(CenitColor.Intensity.color(i))
                        .layoutWeight(max(f, 0))
                }
            }
            .frame(height: Self.height)
            .clipShape(Capsule())
            HStack {
                Text("zona 1", bundle: .module)
                Spacer(minLength: CenitSpacing.xs)
                Text("zona 5", bundle: .module)
            }
            .cenitText(.chartLabel)
            .padding(.horizontal, CenitSpacing.xxxs)
        }
        .accessibilityElement()
        .accessibilityLabel(accessibilityLabel)
    }
}

#Preview("Piezas de la sesión · claro") {
    SessionControlsPreview().padding().cenitScreenBackground()
}

#Preview("Piezas de la sesión · oscuro") {
    SessionControlsPreview().padding().cenitScreenBackground().preferredColorScheme(.dark)
}

struct SessionControlsPreview: View {
    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.l) {
            HStack(spacing: CenitSpacing.xs) {
                SetDotColumn(SetDot(.done), label: Text(verbatim: "34×10"), accessibilityLabel: Text(verbatim: "Serie 1"))
                SetDotColumn(SetDot(.now), label: Text(verbatim: "ahora"), isCurrent: true, accessibilityLabel: Text(verbatim: "Serie 2"))
                SetDotColumn(SetDot(.pending), label: Text(verbatim: "34×10"), accessibilityLabel: Text(verbatim: "Serie 3"))
                AddSetColumn {}
                Spacer(minLength: 0)
            }
            HStack(spacing: CenitSpacing.xs) {
                PlateChip(systemImage: "timer", title: Text(verbatim: "FC −30 % · mín. 2:00")) {}
                PlateChip(systemImage: "note.text", title: Text(verbatim: "banco en la muesca 3")) {}
            }
            EffortBars(labels: ["Fácil", "Bien", "Duro", "Muy duro", "Al límite"].map { Text(verbatim: $0) },
                       accessibilityLabels: [], selection: 3) { _ in }
            RepsPicker(values: RepsPicker.values(around: 10), selected: 10, target: 8...10) { _ in }
            NumberPad { _ in }
            UndoToast(Text(verbatim: "Serie 1 hecha"), actionTitle: Text(verbatim: "Deshacer")) {}
            RestStepRow(canRemove: false, onAdd: {}, onRemove: {}) {
                Button {} label: { Text(verbatim: "Saltar descanso") }
                    .buttonStyle(.cenitCapsule(.secondary, size: .session, fullWidth: true))
            }
            RestTrail(elapsed: .seconds(72))
            PulseTrace(values: [100, 150, 110, 155, 112, 160, 118, 150, 110], accessibilityLabel: Text(verbatim: "Pulso"))
            ZoneBar(fractions: [8, 22, 38, 24, 8], accessibilityLabel: Text(verbatim: "Zonas"))
        }
        .trainingType(.empuje)
    }
}
