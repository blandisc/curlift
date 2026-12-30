import SwiftUI

/// El selector de 2 a 5 opciones: el de iOS (`Picker` segmentado). Lo dibuja, lo anima, lo agranda con la letra y lo lee
/// VoiceOver el sistema; aquí solo se le pasan las opciones.
public struct SegmentedCapsule<Value: Hashable>: View {
    public struct Option {
        public var value: Value
        public var title: Text
        public init(_ value: Value, title: Text) {
            self.value = value
            self.title = title
        }
    }

    @Binding private var selection: Value
    private let options: [Option]

    public init(selection: Binding<Value>, options: [Option]) {
        _selection = selection
        self.options = options
    }

    public var body: some View {
        Picker(selection: $selection) {
            ForEach(Array(options.enumerated()), id: \.offset) { _, option in
                option.title.tag(option.value)
            }
        } label: {
            EmptyView()
        }
        #if !os(watchOS)
        .pickerStyle(.segmented)
        .background { reach }
        #endif
        .labelsHidden()
    }

    #if !os(watchOS)
    /// El de iOS responde solo en su dibujo (unos 31 pt). Aquí se toca en 44 sin verse más alto ni mover nada: lo que cae
    /// arriba o abajo elige la opción de esa columna.
    private var reach: some View {
        GeometryReader { proxy in
            let extra = CenitButtonHeight.selectorInset(proxy.size.height)
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture { point in
                    // iOS le presta a un gesto los toques que caen cerca y no son de nadie: aquí solo valen los 46.
                    guard !options.isEmpty, proxy.size.width > 0,
                          (0...(proxy.size.height + 2 * extra)).contains(point.y) else { return }
                    let column = Int(point.x / proxy.size.width * CGFloat(options.count))
                    selection = options[min(max(column, 0), options.count - 1)].value
                }
                .padding(.vertical, -extra) // diseño: libre — agranda el toque a 44 sin mover nada
        }
        .accessibilityHidden(true)
    }
    #endif
}

/// Paso a paso: − valor +, en una cápsula gris de 36 (Metas de la semana). − y + se tocan en 44 × 44.
///
/// Se llama `CenitStepper` para no chocar con `SwiftUI.Stepper`.
public struct CenitStepper<Value: Strideable & Sendable>: View where Value.Stride: Sendable {
    /// Ancho mínimo del valor.
    private static var valueMinWidth: CGFloat { 64 }

    @Binding private var value: Value
    private let range: ClosedRange<Value>
    private let step: Value.Stride
    private let label: Text
    private let format: (Value) -> String

    /// - Parameters:
    ///   - label: para VoiceOver.
    ///   - format: cómo se escribe el valor (usa `FormatStyle`).
    public init(_ label: Text, value: Binding<Value>, in range: ClosedRange<Value>, step: Value.Stride,
                format: @escaping (Value) -> String) {
        self.label = label
        _value = value
        self.range = range
        self.step = step
        self.format = format
    }

    private var canDecrement: Bool { value.advanced(by: -step) >= range.lowerBound }
    private var canIncrement: Bool { value.advanced(by: step) <= range.upperBound }

    public var body: some View {
        HStack(spacing: CenitSpacing.xxs) {
            button(systemImage: "minus", enabled: canDecrement) { value = value.advanced(by: -step) }
            Text(format(value))
                .cenitFont(.rowTitle, numeric: true)
                .foregroundStyle(CenitColor.label)
                .frame(minWidth: Self.valueMinWidth)
                .lineLimit(1)
                .minimumScaleFactor(CenitShrink.number)
            button(systemImage: "plus", enabled: canIncrement) { value = value.advanced(by: step) }
        }
        .padding(CenitSpacing.xxxs)
        .frame(minHeight: CenitButtonHeight.filter)
        .background(CenitFill(), in: Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(Text(format(value)))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: if canIncrement { value = value.advanced(by: step) }
            case .decrement: if canDecrement { value = value.advanced(by: -step) }
            @unknown default: break
            }
        }
    }

    private func button(systemImage: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .cenitFont(.supporting, weight: .semibold)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .foregroundStyle(enabled ? CenitColor.label : CenitColor.secondaryLabel)
                .frame(width: CenitButtonHeight.roundInRow, height: CenitButtonHeight.roundInRow)
                // − y + se ven de 32, pero se tocan en 44 × 44 (crecen hacia el número, que no se toca).
                .cenitTouchTarget(CenitButtonHeight.roundInRow)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

/// Interruptor en blanco y negro, nunca verde: negro encendido en claro, blanco en oscuro.
public struct MonoToggleStyle: ToggleStyle {
    /// La medida del interruptor de iOS (51 × 31), excepción nativa del sistema.
    private static var track: CGSize { CGSize(width: 51, height: 31) }
    private static var thumb: CGFloat { 27 }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        Button {
            withAnimation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)) { configuration.isOn.toggle() }
        } label: {
            HStack(spacing: CenitSpacing.s) {
                configuration.label
                    .frame(maxWidth: .infinity, alignment: .leading)
                Capsule()
                    .fill(configuration.isOn ? CenitColor.primaryAction : CenitColor.fill)
                    .frame(width: Self.track.width, height: Self.track.height)
                    .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                        Circle()
                            .fill(configuration.isOn ? CenitColor.onPrimaryAction : CenitColor.toggleThumb)
                            .frame(width: Self.thumb, height: Self.thumb)
                            .cenitShadow(.segment)
                            .padding(CenitSpacing.xxxs)
                    }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }
        }
    }
}

extension ToggleStyle where Self == MonoToggleStyle {
    /// Interruptor blanco y negro de Cénit.
    public static var mono: MonoToggleStyle { MonoToggleStyle() }
}

/// Un interruptor con título y una línea de apoyo opcional.
public struct MonoToggle: View {
    private let title: Text
    private let subtitle: Text?
    @Binding private var isOn: Bool

    public init(_ title: Text, subtitle: Text? = nil, isOn: Binding<Bool>) {
        self.title = title
        self.subtitle = subtitle
        _isOn = isOn
    }

    public var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: CenitSpacing.xxxs) {
                title.cenitFont(.bodyText).foregroundStyle(CenitColor.label)
                subtitle?.cenitFont(.meta).foregroundStyle(CenitColor.secondaryLabel)
            }
        }
        .toggleStyle(.mono)
    }
}

/// Selector de tipo de entrenamiento: punto y nombre. El elegido lleva la franja y el punto lleno.
public struct TypeSelector: View {
    /// Diámetro del punto.
    private static var dot: CGFloat { 14 }

    @Binding private var selection: TrainingType
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(selection: Binding<TrainingType>) {
        _selection = selection
    }

    public var body: some View {
        HStack(spacing: 0) {
            ForEach(TrainingType.allCases) { type in
                let on = type == selection
                Button {
                    withAnimation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)) { selection = type }
                } label: {
                    VStack(spacing: CenitSpacing.xs) {
                        Group {
                            if on { Circle().fill(type.color) } else { Circle().strokeBorder(type.color, lineWidth: CenitStroke.hairline) }
                        }
                        .frame(width: Self.dot, height: Self.dot)
                        Text(type.shortName)
                            .cenitFont(.meta, weight: on ? .semibold : .regular)
                            .foregroundStyle(on ? CenitColor.label : CenitColor.secondaryLabel)
                            .lineLimit(1)
                            .minimumScaleFactor(CenitShrink.tight)
                    }
                    .padding(.vertical, CenitSpacing.s)
                    .frame(maxWidth: .infinity)
                    .cenitBand(on)
                    .trainingType(type)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(type.name))
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }
}

#Preview("Controles · claro") {
    ControlsPreview().padding().cenitScreenBackground()
}

#Preview("Controles · oscuro") {
    ControlsPreview().padding().cenitScreenBackground().preferredColorScheme(.dark)
}

private struct ControlsPreview: View {
    @State private var scope = 1
    @State private var goal = 4
    @State private var on = true
    @State private var type = TrainingType.empuje
    var body: some View {
        VStack(spacing: CenitSpacing.l) {
            SegmentedCapsule(selection: $scope, options: [
                .init(0, title: Text(verbatim: "Esta serie")), .init(1, title: Text(verbatim: "Este ejercicio")), .init(2, title: Text(verbatim: "Siempre")),
            ])
            CenitStepper(Text(verbatim: "Sesiones"), value: $goal, in: 1...7, step: 1) { $0.formatted() }
            MonoToggle(Text(verbatim: "Modo banca"), subtitle: Text(verbatim: "Números enormes"), isOn: $on)
            TypeSelector(selection: $type)
        }
    }
}
