import SwiftUI

/// Peso × reps como en la placa: número de 64, unidad en gris y el × delgado.
///
/// - El peso y las reps pueden tocarse por separado (regla de peso, fila de reps).
/// - La raya del color del tipo va pegada bajo el número que se está cambiando, con el ancho de su bloque (número y unidad),
/// como en el diseño.
/// - En una línea si cabe; con letra muy grande (Dynamic Type), las reps pasan a la línea de abajo. Nunca se encoge.
public struct SetNumber: View {
    public enum Field: String, Sendable, Hashable {
        case weight, reps
    }

    /// Distancia de la línea base del número a la raya.
    nonisolated private static let underlineGap: CGFloat = 6

    public var weightText: String
    /// Antes del peso, chico y en gris como la unidad: «2 ×» de dos mancuernas. Dentro del número de 64 lo partía en dos
    /// renglones y se confundía con el × de las reps.
    public var weightPrefix: String?
    /// Nil: el símbolo de la unidad del entorno (`\.weightUnit`).
    public var unitText: String?
    /// Nil: no hay segundo número (por ejemplo, una serie por tiempo).
    public var repsText: String?
    public var repsUnit: Text
    /// El número que se está cambiando lleva la raya.
    public var underline: Field?
    private let accessibilityText: Text?
    private let onTapWeight: (() -> Void)?
    private let onTapReps: (() -> Void)?
    /// Deslizar el dedo arriba o abajo sobre las reps las cambia de una en una (+1 / −1).
    private let onStepReps: ((Int) -> Void)?
    /// Mantener presionado el peso abre el teclado directo.
    private let onHoldWeight: (() -> Void)?
    /// Con `init(weight:reps:)`: el peso en kilos (lo guardado), las reps y la unidad (nil: la del entorno).
    private let load: (kilograms: Double, reps: Int, unit: UnitMass?)?

    @Environment(\.trainingType) private var type
    @Environment(\.setNumberProminence) private var prominence
    @Environment(\.weightUnit) private var environmentUnit
    @Environment(\.setNumberTint) private var tint
    @Environment(\.dynamicTypeSize) private var typeSize
    /// Lo que ya se movió el dedo sobre las reps, en pasos.
    @State private var stepped = 0
    /// El peso se mantuvo presionado: el toque que llega al soltar no vuelve a cambiar el editor.
    @State private var heldWeight = false

    /// Lo que hay que deslizar para cambiar una rep.
    static let stepDistance: CGFloat = 24

    /// Peso y reps con formato del sistema. `weight` en kilos (lo guardado); se muestra en `unit` o, sin ella, en la
    /// unidad del entorno.
    public init(weight: Double, reps: Int, unit: UnitMass? = nil, underlineWeight: Bool = false) {
        self.weightText = ""
        self.weightPrefix = nil
        self.unitText = nil
        self.repsText = reps.formatted()
        self.repsUnit = Text("reps", bundle: .module)
        self.underline = underlineWeight ? .weight : nil
        self.accessibilityText = nil
        self.onTapWeight = nil
        self.onTapReps = nil
        self.onStepReps = nil
        self.onHoldWeight = nil
        self.load = (weight, reps, unit)
    }

    /// Con el texto ya escrito (por ejemplo "+10" para lastre, "25→15" para un drop o "60" segundos).
    /// - Parameters:
    ///   - repsText: nil si no hay segundo número.
    ///   - repsUnit: "reps", "por lado", "al fallo"…
    ///   - accessibilityLabel: lo que lee VoiceOver de todo el número.
    ///   - onTapWeight: si se da, el peso es un botón ("Cambiar peso").
    ///   - onTapReps: si se da, las reps son un botón ("Cambiar repeticiones").
    ///   - unitText: nil, el símbolo de la unidad del entorno ("kg" o "lb"); "s" para segundos.
    public init(weightText: String, weightPrefix: String? = nil, unitText: String? = nil, repsText: String?,
                repsUnit: Text? = nil, underline: Field? = nil, accessibilityLabel: Text,
                onTapWeight: (() -> Void)? = nil, onTapReps: (() -> Void)? = nil,
                onStepReps: ((Int) -> Void)? = nil, onHoldWeight: (() -> Void)? = nil) {
        self.weightText = weightText
        self.weightPrefix = weightPrefix
        self.unitText = unitText
        self.repsText = repsText
        self.repsUnit = repsUnit ?? Text("reps", bundle: .module)
        self.underline = underline
        self.accessibilityText = accessibilityLabel
        self.onTapWeight = onTapWeight
        self.onTapReps = onTapReps
        self.onStepReps = onStepReps
        self.onHoldWeight = onHoldWeight
        self.load = nil
    }

    /// Compatibilidad: con el peso ya escrito y la raya bajo el peso.
    public init(weightText: String, unitText: String? = nil, repsText: String, underlineWeight: Bool = false) {
        self.weightText = weightText
        self.weightPrefix = nil
        self.unitText = unitText
        self.repsText = repsText
        self.repsUnit = Text("reps", bundle: .module)
        self.underline = underlineWeight ? .weight : nil
        self.accessibilityText = nil
        self.onTapWeight = nil
        self.onTapReps = nil
        self.onStepReps = nil
        self.onHoldWeight = nil
        self.load = nil
    }

    private var shownUnit: UnitMass { load?.unit ?? environmentUnit }
    private var shownWeight: String { load.map { CenitFormat.weight($0.kilograms, unit: shownUnit) } ?? weightText }
    private var shownUnitText: String { unitText ?? CenitFormat.symbol(shownUnit) }

    private var accessibility: Text {
        if let accessibilityText { return accessibilityText }
        if let load {
            return Text(String(localized: "\(CenitFormat.mass(load.kilograms, unit: shownUnit)) por \(load.reps) repeticiones", bundle: .module))
        }
        return Text(String(localized: "\(weightText) \(shownUnitText) por \(repsText ?? "") repeticiones", bundle: .module))
    }

    private var isInteractive: Bool { onTapWeight != nil || onTapReps != nil }

    public var body: some View {
        Group {
            // Con letra de accesibilidad dos mitades no alcanzan: el número conserva su tamaño y baja de renglón.
            if halves, repsText != nil, !typeSize.isAccessibilitySize { split } else { inline }
        }
        .foregroundStyle(CenitColor.label)
        .lineLimit(1)
        .modifier(NumberAccessibility(isInteractive: isInteractive, label: accessibility))
        // Un clic en la mano por cada rep al deslizar.
        .sensoryFeedback(.selection, trigger: stepped)
    }

    /// Peso y reps en dos mitades iguales, cada una con su − y +, para llenar el ancho de la tarjeta.
    private var halves = false

    public func inHalves(_ on: Bool = true) -> SetNumber {
        var copy = self
        copy.halves = on
        return copy
    }

    private var split: some View {
        HStack(spacing: CenitSpacing.item) {
            half(weightBlock(compact: true), .weight)
            Rectangle().fill(CenitColor.separator).frame(width: CenitStroke.separator).accessibilityHidden(true)
            half(repsBlock(compact: true), .reps)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func half(_ block: some View, _ field: Field) -> some View {
        VStack(spacing: CenitSpacing.group) {
            block.minimumScaleFactor(CenitShrink.number)
            if let steppers { steppers(field) }
        }
        .frame(maxWidth: .infinity)
    }

    private var inline: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.xxs) {
                weight
                if repsText != nil { times; reps }
            }
            // Con letra de accesibilidad el número nunca baja al tamaño chico (quedaba más chico que el texto de abajo,
            // de la corrida de entrenar): primero se parte en dos renglones a su tamaño.
            if typeSize.isAccessibilitySize { twoLines }
            // Un renglón con el número más chico antes de partirlo en dos (la serie descendente, "25→15 kg × 12 reps").
            HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.xxs) {
                weightCompact
                if repsText != nil { times; repsCompact }
            }
            if !typeSize.isAccessibilitySize { twoLines }
        }
    }

    private var twoLines: some View {
        VStack(alignment: .leading, spacing: 0) {
            weight
            if repsText != nil {
                HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.xxs) { times; reps }
            }
        }
    }

    private var weight: some View { stepped(weightBlock(compact: false), .weight) }
    private var weightCompact: some View { stepped(weightBlock(compact: true), .weight) }
    private var reps: some View { stepped(repsBlock(compact: false), .reps) }
    private var repsCompact: some View { stepped(repsBlock(compact: true), .reps) }

    /// Los − y + de cada número van justo debajo de él, centrados, sin repetir la unidad.
    public var steppers: ((Field) -> AnyView)?

    /// La misma placa con los − y + debajo de cada número.
    public func withSteppers(_ make: ((Field) -> AnyView)?) -> SetNumber {
        var copy = self
        copy.steppers = make
        return copy
    }

    @ViewBuilder
    private func stepped(_ block: some View, _ field: Field) -> some View {
        if let steppers {
            // El número y sus − + a la misma orilla izquierda (centrados, «+5» quedaba metido y los bordes no coincidían con
            // la figura de arriba).
            VStack(alignment: .leading, spacing: CenitSpacing.item) {
                block
                steppers(field)
            }
            .fixedSize()
        } else {
            block
        }
    }

    private func weightBlock(compact: Bool) -> some View {
        block(Text(shownWeight), prefix: weightPrefix, unit: Text(verbatim: shownUnitText), field: .weight, action: onTapWeight,
              label: Text("Cambiar peso", bundle: .module), compact: compact)
    }

    private func repsBlock(compact: Bool) -> some View {
        block(Text(repsText ?? ""), unit: repsUnit, field: .reps, action: onTapReps,
              label: Text("Cambiar repeticiones", bundle: .module), compact: compact)
    }

    @ViewBuilder
    private func block(_ number: Text, prefix: String? = nil, unit: Text, field: Field, action: (() -> Void)?, label: Text,
                       compact: Bool = false) -> some View {
        let content = HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.xxs) {
            if let prefix {
                // Del tamaño de «kg» y «reps» (antes un paso más chico: tres tamaños en un renglón).
                Text(verbatim: prefix.replacingOccurrences(of: " ×", with: "×"))
                    .cenitFont(prominence == .bench ? .cardTitle : .bodyText, numeric: true)
                    .foregroundStyle(prominence == .bench ? CenitColor.label : CenitColor.secondaryLabel)
            }
            number.cenitFont(prominence == .bench ? .benchNumber : compact || prominence == .compact ? .stageNumber : .sessionNumber).contentTransition(.numericText())
                // Con lo que hay en la placa se rompe el récord: el número en dorado.
                .foregroundStyle(tint ?? CenitColor.label)
            unit.cenitFont(prominence == .bench ? .cardTitle : .bodyText)
                .foregroundStyle(prominence == .bench ? CenitColor.label : CenitColor.secondaryLabel)
        }
        // En mitades, un número largo se encoge antes que salirse de la suya.
        .fixedSize(horizontal: !(halves && !typeSize.isAccessibilitySize), vertical: true)
        .overlay(alignment: Alignment(horizontal: .leading, vertical: .lastTextBaseline)) {
            if underline == field {
                Rectangle()
                    .fill(type.color)
                    .frame(height: CenitStroke.now)
                    // La parte de arriba de la raya queda `underlineGap` debajo de la línea base.
                    .alignmentGuide(.lastTextBaseline) { d in d[.top] - Self.underlineGap }
            }
        }
        if let action {
            Button {
                if field == .weight, heldWeight { heldWeight = false; return }
                action()
            } label: { content.contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .accessibilityLabel(label)
                .accessibilityAddTraits(underline == field ? .isSelected : [])
                .modifier(NumberGestures(field: field, onStepReps: onStepReps, onHoldWeight: onHoldWeight, stepped: $stepped,
                                         held: $heldWeight))
        } else {
            content
        }
    }

    private var times: some View {
        Text(verbatim: "×")
            .cenitFont(.displayTitle, weight: .light)
            .foregroundStyle(CenitColor.tertiaryLabel)
            .padding(.horizontal, CenitSpacing.xs)
            .fixedSize()
            .accessibilityHidden(true)
    }
}

/// Deslizar sobre las reps (de una en una) y mantener presionado el peso (abre el teclado). El toque sigue igual.
private struct NumberGestures: ViewModifier {
    let field: SetNumber.Field
    let onStepReps: ((Int) -> Void)?
    let onHoldWeight: (() -> Void)?
    @Binding var stepped: Int
    @Binding var held: Bool
    /// Los pasos de este deslizamiento que ya se avisaron.
    @State private var applied = 0

    func body(content: Content) -> some View {
        switch field {
        case .reps:
            if let onStepReps {
                content
                    .highPriorityGesture(
                        DragGesture(minimumDistance: CenitSpacing.s)
                            .onChanged { value in
                                // Hacia arriba sube; cada `stepDistance` es una rep.
                                let steps = Int((-value.translation.height / SetNumber.stepDistance).rounded(.towardZero))
                                guard steps != applied else { return }
                                onStepReps(steps - applied)
                                stepped += abs(steps - applied)
                                applied = steps
                            }
                            .onEnded { _ in applied = 0 }
                    )
                    .accessibilityAdjustableAction { direction in
                        switch direction {
                        case .increment: onStepReps(1)
                        case .decrement: onStepReps(-1)
                        @unknown default: break
                        }
                    }
            } else {
                content
            }
        case .weight:
            if let onHoldWeight {
                content.simultaneousGesture(LongPressGesture(minimumDuration: SetNumber.holdSeconds).onEnded { _ in
                    held = true
                    onHoldWeight()
                })
            } else {
                content
            }
        }
    }
}

extension SetNumber {
    /// Lo que se mantiene presionado el peso para abrir el teclado.
    static let holdSeconds: Double = 0.4
}

extension EnvironmentValues {
    /// El color del número de la serie (dorado cuando lo que hay en la placa rompe el récord). Nil: el de la etiqueta.
    @Entry public var setNumberTint: Color? = nil
}

/// Qué tan grande va el número: normal (64) o modo banca (96, con la unidad en el color de la etiqueta).
public enum SetNumberProminence: Sendable, Hashable {
    /// `compact`: la sesión en una pantalla baja (Duo cerrado): el número un tamaño menor.
    case regular, bench, compact
}

extension EnvironmentValues {
    /// El modo banca agranda el número de la serie (`SetNumber`).
    @Entry public var setNumberProminence: SetNumberProminence = .regular
}

/// Sin botones, el número es un solo elemento para VoiceOver; con botones, cada uno se lee por separado.
private struct NumberAccessibility: ViewModifier {
    let isInteractive: Bool
    let label: Text

    func body(content: Content) -> some View {
        if isInteractive {
            content
                .accessibilityElement(children: .contain)
                .accessibilityLabel(label)
        } else {
            content
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(label)
        }
    }
}

#Preview("Número · claro") {
    VStack(alignment: .leading, spacing: CenitSpacing.l) {
        SetNumber(weight: 34, reps: 10, underlineWeight: true)
        SetNumber(weightText: "25→15", repsText: "12", underline: .reps, accessibilityLabel: Text(verbatim: "25 a 15 kg por 12"))
        SetNumber(weightText: "60", unitText: "s", repsText: nil, accessibilityLabel: Text(verbatim: "60 s"))
        SetNumber(weightText: "22.5", weightPrefix: "2 ×", repsText: "12", underline: .weight,
                  accessibilityLabel: Text(verbatim: "2 mancuernas de 22.5 kg por 12"))
    }
    .padding()
    .cenitScreenBackground()
}
