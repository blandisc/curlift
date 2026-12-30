import SwiftUI

// Piezas de las hojas de la sesión.

/// Solo se presenta un selector horizontal cuando caben todas sus etiquetas en celdas iguales.
public struct ReadableOptions<Value: Hashable>: View {
    @Binding private var selection: Value
    private let options: [SegmentedCapsule<Value>.Option]
    private let isTight: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    /// - Parameter isTight: para cuatro opciones cortas: menos aire a los lados y todo el ancho.
    public init(selection: Binding<Value>, options: [SegmentedCapsule<Value>.Option], isTight: Bool = false) {
        _selection = selection
        self.options = options
        self.isTight = isTight
    }

    public var body: some View {
        ViewThatFits(in: .horizontal) {
            if !typeSize.isAccessibilitySize {
                HStack(spacing: 0) {
                    ForEach(options, id: \.value) { _ in
                        ZStack {
                            ForEach(options, id: \.value) { option in
                                option.title.cenitFont(.chip, weight: .semibold).fixedSize()
                            }
                        }
                        .padding(.horizontal, isTight ? CenitSpacing.xxs : CenitSpacing.group)
                        .frame(maxWidth: isTight ? .infinity : nil)
                    }
                }
                .hidden()
                .frame(minHeight: CenitButtonHeight.compact)
                .overlay { SegmentedCapsule(selection: $selection, options: options) }
                .frame(maxWidth: .infinity)
            }
            fallback
        }
    }

    @ViewBuilder
    private var fallback: some View {
        if typeSize.isAccessibilitySize {
            SeparatedRows {
                ForEach(options, id: \.value) { option in
                    RadioRow(option.title, isOn: selection == option.value) { selection = option.value }
                }
            }
        } else {
            let columns = Array(repeating: GridItem(.flexible(), spacing: CenitSpacing.screenMargin), count: 2)
            LazyVGrid(columns: columns, alignment: .leading, spacing: CenitSpacing.line) {
                ForEach(options, id: \.value) { option in
                    RadioRow(option.title, isOn: selection == option.value, markFirst: true) { selection = option.value }
                }
            }
        }
    }
}

// MARK: - Cabecera de hoja

/// El título de una hoja: "Descanso" (22 negrita, `.sectionTitle`) y, a 4, "Press inclinado" (`.supporting`).
/// `CenitSheetScreen` ya lo pone.
public struct SheetHeader: View {
    private let title: Text
    private let subtitle: Text?

    public init(_ title: Text, subtitle: Text? = nil) {
        self.title = title
        self.subtitle = subtitle
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.xxs) {
            title
                .cenitText(.sectionTitle)
                .accessibilityAddTraits(.isHeader)
            subtitle?
                .cenitText(.supporting)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - Cabecera de tarjeta y de hoja

/// La cabecera de toda tarjeta y toda hoja: el título, con su línea de apoyo debajo, a la izquierda; a la derecha, centrado
/// con el título, lo que lo acompaña (un selector de periodo, "Ver todo ›", "hoy", el ›). Lo que viene después (el dato
/// grande, la gráfica) va debajo, nunca en el mismo renglón.
///
/// ```swift
/// CenitCardHeader(Text("Tu fuerza")) { SegmentedPicker… }                 // hoja: título de 22
/// CenitCardHeader(Text("Historial"), size: .tile) { Text("Ver todo ›") }  // ficha: título de 13 en gris
/// ```
public struct CenitCardHeader<Trailing: View>: View {
    public enum Size: Sendable {
        /// Una hoja: título de sección (22) y apoyo de 15.
        case sheet
        /// Una ficha de Cómo vas: el nombre en `meta` gris, un renglón.
        case tile
    }

    private let title: Text
    private let subtitle: Text?
    private let size: Size
    private let trailing: Trailing

    public init(_ title: Text, subtitle: Text? = nil, size: Size = .sheet, @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.subtitle = subtitle
        self.size = size
        self.trailing = trailing()
    }

    public var body: some View {
        HStack(alignment: .cenitTitleCenter, spacing: CenitSpacing.group) {
            VStack(alignment: .leading, spacing: CenitSpacing.xxs) {
                title
                    .cenitText(size == .sheet ? .sectionTitle : .meta)
                    .lineLimit(size == .tile ? 1 : nil)
                    .alignmentGuide(.cenitTitleCenter) { $0[VerticalAlignment.center] }
                    .accessibilityAddTraits(.isHeader)
                subtitle?
                    .cenitText(size == .sheet ? .supporting : .meta)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            trailing
                .fixedSize()
                .alignmentGuide(.cenitTitleCenter) { $0[VerticalAlignment.center] }
        }
    }
}

extension CenitCardHeader where Trailing == EmptyView {
    public init(_ title: Text, subtitle: Text? = nil, size: Size = .sheet) {
        self.init(title, subtitle: subtitle, size: size) { EmptyView() }
    }
}

/// "Ver todo ›" o solo "›": el destino a la derecha de una cabecera de ficha.
public struct CenitHeaderLink: View {
    private let label: Text?

    public init(_ label: Text? = nil) { self.label = label }

    public var body: some View {
        HStack(spacing: CenitSpacing.inline) {
            label?.cenitText(.meta)
            Image(systemName: "chevron.right").cenitIcon(.chevron).foregroundStyle(CenitColor.secondaryLabel)
        }
    }
}

extension VerticalAlignment {
    private enum TitleCenter: AlignmentID {
        static func defaultValue(in context: ViewDimensions) -> CGFloat { context[VerticalAlignment.center] }
    }

    /// El centro del título de una cabecera: lo de la derecha se alinea con él, no con el bloque título + apoyo.
    static let cenitTitleCenter = VerticalAlignment(TitleCenter.self)
}

// MARK: - Fila de acción

/// Una acción de una hoja: icono en un círculo gris, título y una línea de apoyo. "Quitar" y "Descartar" van en rojo.
public struct ActionRow: View {
    public enum Role: Sendable { case normal, destructive }

    private let systemImage: String
    private let title: Text
    private let subtitle: Text?
    private let role: Role
    private let action: () -> Void

    public init(systemImage: String, title: Text, subtitle: Text? = nil, role: Role = .normal, action: @escaping () -> Void) {
        self.systemImage = systemImage
        self.title = title
        self.subtitle = subtitle
        self.role = role
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            ActionRowLabel(systemImage: systemImage, title: title, subtitle: subtitle, role: role)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

/// Lo que se ve de una `ActionRow`, para usarlo dentro de otro control (por ejemplo, `ShareLink`).
public struct ActionRowLabel: View {
    private let systemImage: String
    private let title: Text
    private let subtitle: Text?
    private let role: ActionRow.Role

    public init(systemImage: String, title: Text, subtitle: Text? = nil, role: ActionRow.Role = .normal) {
        self.systemImage = systemImage
        self.title = title
        self.subtitle = subtitle
        self.role = role
    }

    private var tint: Color { role == .destructive ? CenitColor.destructive : CenitColor.label }

    public var body: some View {
        HStack(spacing: CenitSpacing.m) {
            Image(systemName: systemImage)
                .cenitIcon(.inRow)
                .foregroundStyle(tint)
                .frame(width: CenitButtonHeight.filter, height: CenitButtonHeight.filter)
                .background(CenitColor.fill, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CenitSpacing.xxxs) {
                title.cenitFont(.bodyText).foregroundStyle(tint)
                subtitle?.cenitText(.supporting)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, CenitSpacing.s)
        .contentShape(Rectangle())
    }
}

/// Una lista de filas separadas por líneas finas (el divisor no va antes de la primera).
public struct SeparatedRows<Content: View>: View {
    private let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Group(subviews: content) { subviews in
                ForEach(Array(subviews.enumerated()), id: \.offset) { index, subview in
                    if index > 0 {
                        CenitSeparator()
                    }
                    subview
                }
            }
        }
    }
}

// MARK: - Tarjeta para elegir

/// Una de varias maneras (Tiempo, Pulso, Manual): dibujo, nombre y una línea. La elegida lleva el tinte y el borde del tipo.
public struct ChoiceCard<Glyph: View>: View {
    private let title: Text
    private let subtitle: Text
    private let isSelected: Bool
    private let inline: Bool
    private let showsGlyph: Bool
    private let glyph: Glyph
    private let action: () -> Void

    @Environment(\.trainingType) private var type

    /// - Parameters:
    ///   - inline: el dibujo a un lado del texto y no arriba, donde sobra ancho y falta alto (el Duo acostado).
    ///   - showsGlyph: sin dibujo, solo las palabras, donde faltan los dos (el Duo cerrado).
    public init(_ title: Text, subtitle: Text, isSelected: Bool, inline: Bool = false, showsGlyph: Bool = true,
                action: @escaping () -> Void, @ViewBuilder glyph: () -> Glyph) {
        self.title = title
        self.subtitle = subtitle
        self.isSelected = isSelected
        self.inline = inline
        self.showsGlyph = showsGlyph
        self.glyph = glyph()
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            let layout = inline ? AnyLayout(HStackLayout(spacing: CenitSpacing.item)) : AnyLayout(VStackLayout(spacing: CenitSpacing.xs))
            layout {
                if showsGlyph {
                    glyph
                        .frame(height: CenitButtonHeight.compact)
                        .foregroundStyle(CenitColor.label)
                        .accessibilityHidden(true)
                }
                VStack(alignment: inline ? .leading : .center, spacing: CenitSpacing.xxxs) {
                    title.cenitFont(.rowTitle).foregroundStyle(CenitColor.label)
                    subtitle.cenitText(.meta)
                }
                .multilineTextAlignment(inline ? .leading : .center)
                .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, inline || !showsGlyph ? CenitSpacing.item : CenitSpacing.m)
            .padding(.horizontal, CenitSpacing.xs)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: inline ? .center : .top)
            .background(isSelected ? AnyShapeStyle(type.tint(.selected)) : AnyShapeStyle(CenitColor.card),
                        in: RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous)
                    .strokeBorder(isSelected ? AnyShapeStyle(type.color) : AnyShapeStyle(CenitColor.separator),
                                  lineWidth: isSelected ? CenitStroke.now : CenitStroke.separator)
            }
            .contentShape(RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}

// MARK: - Opción con marca

/// La marca de una opción: aro vacío o lleno con un punto al centro.
public struct RadioMark: View {
    private static var diameter: CGFloat { 22 }
    private static var dot: CGFloat { 8 }
    private let isOn: Bool

    public init(isOn: Bool) { self.isOn = isOn }

    public var body: some View {
        ZStack {
            if isOn {
                Circle().fill(CenitColor.label)
                Circle().fill(CenitColor.background).frame(width: Self.dot, height: Self.dot)
            } else {
                Circle().strokeBorder(CenitColor.tertiaryLabel, lineWidth: CenitStroke.hairline)
            }
        }
        .frame(width: Self.diameter, height: Self.diameter)
        .accessibilityHidden(true)
    }
}

/// Una opción de una lista: dibujo opcional, nombre, línea de apoyo y la marca a la derecha.
public struct RadioRow<Leading: View>: View {
    private let title: Text
    private let subtitle: Text?
    private let isOn: Bool
    private var markFirst = false
    private let leading: Leading
    private let action: () -> Void

    public init(_ title: Text, subtitle: Text? = nil, isOn: Bool, action: @escaping () -> Void,
                @ViewBuilder leading: () -> Leading) {
        self.title = title
        self.subtitle = subtitle
        self.isOn = isOn
        self.leading = leading()
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: markFirst ? CenitSpacing.item : CenitSpacing.m) {
                if markFirst { RadioMark(isOn: isOn) }
                leading.accessibilityHidden(true)
                VStack(alignment: .leading, spacing: CenitSpacing.xxxs) {
                    title.cenitFont(.bodyText).foregroundStyle(CenitColor.label)
                    subtitle?.cenitText(.supporting)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                if !markFirst { RadioMark(isOn: isOn) }
            }
            .padding(.vertical, CenitSpacing.s)
            .frame(minHeight: markFirst ? CenitButtonHeight.minTapTarget : nil)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
    }
}

extension RadioRow where Leading == EmptyView {
    fileprivate init(_ title: Text, isOn: Bool, markFirst: Bool, action: @escaping () -> Void) {
        self.init(title, isOn: isOn, action: action)
        self.markFirst = markFirst
    }

    public init(_ title: Text, subtitle: Text? = nil, isOn: Bool, action: @escaping () -> Void) {
        self.init(title, subtitle: subtitle, isOn: isOn, action: action) { EmptyView() }
    }
}

// MARK: - Casilla

/// La marca de una casilla (se eligen varias): círculo negro o blanco del sistema con palomita, o aro vacío.
public struct CheckMark: View {
    private static var diameter: CGFloat { 24 }
    private static var tick: CGFloat { 12 }
    private let isOn: Bool

    public init(isOn: Bool) { self.isOn = isOn }

    public var body: some View {
        ZStack {
            if isOn {
                Circle().fill(CenitColor.primaryAction)
                Tick()
                    .stroke(CenitColor.onPrimaryAction, style: StrokeStyle(lineWidth: CenitStroke.now, lineCap: .round, lineJoin: .round))
                    .frame(width: Self.tick, height: Self.tick)
            } else {
                Circle().strokeBorder(CenitColor.tertiaryLabel, lineWidth: CenitStroke.hairline)
            }
        }
        .frame(width: Self.diameter, height: Self.diameter)
        .accessibilityHidden(true)
    }

    /// La palomita del diseño (`M2.5 6.2 l2.4 2.4 4.6-5` en una caja de 12).
    private struct Tick: Shape {
        func path(in r: CGRect) -> Path {
            let unit = r.width / 12
            var p = Path()
            p.move(to: CGPoint(x: r.minX + 2.5 * unit, y: r.minY + 6.2 * unit))
            p.addLine(to: CGPoint(x: r.minX + 4.9 * unit, y: r.minY + 8.6 * unit))
            p.addLine(to: CGPoint(x: r.minX + 9.5 * unit, y: r.minY + 3.6 * unit))
            return p
        }
    }
}

// MARK: - Punto de dueño

/// De quién es algo (un día de la semana): punto lleno de 8 pt con el color de su rutina, o el puntito de descanso
/// (4 pt, terciario) si está libre.
public struct OwnerDot: View {
    private static var diameter: CGFloat { 8 }
    private static var restDiameter: CGFloat { 4 }
    private let color: Color?

    /// - Parameter color: el color de la rutina; nil es libre.
    public init(_ color: Color?) { self.color = color }

    public var body: some View {
        Circle()
            .fill(color ?? CenitColor.tertiaryLabel)
            .frame(width: color == nil ? Self.restDiameter : Self.diameter, height: color == nil ? Self.restDiameter : Self.diameter)
            .frame(width: Self.diameter, height: Self.diameter)
            .accessibilityHidden(true)
    }
}

// MARK: - Dibujos del descanso

/// Los dibujos de la hoja de descanso. Gramática de gráfica: lleno es hecho, la punteada es la meta.
public struct RestGlyph: View {
    public enum Kind: Sendable, CaseIterable {
        /// Tiempo: un anillo que se cierra.
        case countdown
        /// Pulso: la curva que baja hacia la meta punteada.
        case pulse
        /// Manual: puntos que avanzan y se desvanecen.
        case manual
        /// Bajar a un número: la curva y la raya del número.
        case below
        /// Recuperación: la curva y, punteada, la caída desde el pico.
        case recovery
        /// Zona de Salud: cinco barras.
        case zone
    }

    // Las medidas del dibujo: una caja de 62 × 34 (o 30) para las curvas y un anillo de 38.
    private static let ring: CGFloat = 38
    private static let width: CGFloat = 62
    private static let tall: CGFloat = 34
    private static let short: CGFloat = 30
    private static let manualDot: CGFloat = 7
    private static let manualGap: CGFloat = 6
    private static let peakInset: CGFloat = 6
    private static let zoneBar: CGFloat = 8

    private let kind: Kind
    private let isAccent: Bool

    @Environment(\.trainingType) private var type

    /// - Parameter isAccent: en el color del tipo (la opción elegida); si no, en gris.
    public init(_ kind: Kind, isAccent: Bool = false) {
        self.kind = kind
        self.isAccent = isAccent
    }

    private var ink: Color { isAccent ? type.color : CenitColor.secondaryLabel }

    public var body: some View {
        switch kind {
        case .countdown:
            ZStack {
                Circle().stroke(CenitColor.fill, lineWidth: CenitStroke.curve + 1)
                Circle().trim(from: 0, to: 0.72)
                    .stroke(CenitColor.label, style: StrokeStyle(lineWidth: CenitStroke.curve + 1, lineCap: .round))
                    .rotationEffect(.degrees(-30))
            }
            .frame(width: Self.ring, height: Self.ring)
        case .pulse:
            ZStack(alignment: .bottom) {
                GoalLine().stroke(CenitColor.tertiaryLabel, style: StrokeStyle(lineWidth: CenitStroke.hairline, dash: [1.5, 4]))
                DescentCurve().stroke(CenitColor.label, style: StrokeStyle(lineWidth: CenitStroke.curve, lineCap: .round))
            }
            .frame(width: Self.width, height: Self.tall)
        case .manual:
            HStack(spacing: Self.manualGap) {
                ForEach(0..<5, id: \.self) { i in
                    Circle()
                        .fill(i < 3 ? CenitColor.label : i == 3 ? CenitColor.secondaryLabel : CenitColor.tertiaryLabel)
                        .frame(width: Self.manualDot, height: Self.manualDot)
                }
            }
            .frame(height: Self.tall)
        case .below:
            ZStack(alignment: .bottom) {
                GoalLine().stroke(CenitColor.tertiaryLabel, lineWidth: CenitStroke.hairline)
                DescentCurve().stroke(ink, style: StrokeStyle(lineWidth: CenitStroke.curve - 1, lineCap: .round))
            }
            .frame(width: Self.width, height: Self.short)
        case .recovery:
            ZStack(alignment: .leading) {
                Rectangle().fill(.clear).frame(width: CenitStroke.hairline)
                    .overlay { PeakLine().stroke(CenitColor.tertiaryLabel, style: StrokeStyle(lineWidth: CenitStroke.hairline, dash: [2, 3])) }
                    .padding(.leading, Self.peakInset)
                DescentCurve().stroke(ink, style: StrokeStyle(lineWidth: CenitStroke.curve - 1, lineCap: .round))
            }
            .frame(width: Self.width, height: Self.short)
        case .zone:
            HStack(alignment: .bottom, spacing: CenitSpacing.xxs) {
                ForEach(0..<5, id: \.self) { i in
                    RoundedRectangle(cornerRadius: CenitRadius.tick, style: .continuous)
                        .strokeBorder(ink, lineWidth: CenitStroke.hairline)
                        .background(ink.opacity(CenitAlpha.soft), in: RoundedRectangle(cornerRadius: CenitRadius.tick, style: .continuous))
                        .frame(width: Self.zoneBar, height: CGFloat(6 + i * 6))
                }
            }
            .frame(width: Self.width, height: Self.short, alignment: .bottom)
        }
    }

    private struct DescentCurve: Shape {
        func path(in r: CGRect) -> Path {
            var p = Path()
            p.move(to: CGPoint(x: r.minX + 1, y: r.minY + r.height * 0.1))
            p.addCurve(to: CGPoint(x: r.minX + r.width * 0.55, y: r.minY + r.height * 0.82),
                       control1: CGPoint(x: r.minX + r.width * 0.22, y: r.minY + r.height * 0.16),
                       control2: CGPoint(x: r.minX + r.width * 0.36, y: r.minY + r.height * 0.62))
            p.addCurve(to: CGPoint(x: r.maxX - 1, y: r.minY + r.height * 0.9),
                       control1: CGPoint(x: r.minX + r.width * 0.72, y: r.minY + r.height * 0.95),
                       control2: CGPoint(x: r.minX + r.width * 0.86, y: r.minY + r.height * 0.9))
            return p
        }
    }

    private struct GoalLine: Shape {
        func path(in r: CGRect) -> Path {
            var p = Path()
            p.move(to: CGPoint(x: r.minX, y: r.maxY - r.height * 0.1))
            p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - r.height * 0.1))
            return p
        }
    }

    private struct PeakLine: Shape {
        func path(in r: CGRect) -> Path {
            var p = Path()
            p.move(to: CGPoint(x: r.midX, y: r.minY + r.height * 0.1))
            p.addLine(to: CGPoint(x: r.midX, y: r.maxY - r.height * 0.15))
            return p
        }
    }
}

// MARK: - Anillo de avance

/// "7 de 21" dentro de un anillo que se llena en el color del tipo (Plan de hoy).
public struct CountRing: View {
    private static var diameter: CGFloat { 80 }
    private let done: Int
    private let total: Int

    @Environment(\.trainingType) private var type

    public init(done: Int, total: Int) {
        self.done = done
        self.total = total
    }

    public var body: some View {
        let fraction = total == 0 ? 0 : Double(done) / Double(total)
        ZStack {
            Circle().stroke(CenitColor.fill, lineWidth: CenitStroke.curve * 2)
            Circle().trim(from: 0, to: fraction)
                .stroke(type.color, style: StrokeStyle(lineWidth: CenitStroke.curve * 2, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Text(done.formatted()).cenitFont(.sectionTitle, numeric: true)
                Text("de \(total)", bundle: .module).cenitText(.chartLabel, numeric: true)
            }
            .foregroundStyle(CenitColor.label)
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        }
        .frame(width: Self.diameter, height: Self.diameter)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(done) de \(total) series hechas", bundle: .module))
    }
}

// MARK: - Barra del plan

/// Un tramo por ejercicio, ancho según sus series, lleno según lo hecho (Plan de hoy).
public struct PlanBar: View {
    private static var height: CGFloat { 10 }
    private let exercises: [ActivityExerciseProgress]

    @Environment(\.trainingType) private var type

    public init(_ exercises: [ActivityExerciseProgress]) {
        self.exercises = exercises
    }

    public var body: some View {
        ProportionalHStack(spacing: CenitSpacing.xxs) {
            ForEach(Array(exercises.enumerated()), id: \.offset) { _, item in
                let fraction = item.sets == 0 ? 0 : Double(item.done) / Double(item.sets)
                Capsule()
                    .fill(CenitColor.fill)
                    .overlay(alignment: .leading) {
                        GeometryReader { proxy in
                            Capsule().fill(type.color).frame(width: proxy.size.width * fraction)
                        }
                    }
                    .clipShape(Capsule())
                    .layoutWeight(Double(max(item.sets, 1)))
            }
        }
        .frame(height: Self.height)
        .accessibilityElement()
        .accessibilityLabel(Text("Avance por ejercicio", bundle: .module))
    }
}

// MARK: - Buscar

/// El campo de buscar: lupa y texto en una cápsula gris de 44.
public struct SearchField: View {
    @Binding private var text: String
    private let prompt: Text

    public init(text: Binding<String>, prompt: Text) {
        _text = text
        self.prompt = prompt
    }

    public var body: some View {
        HStack(spacing: CenitSpacing.xs) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(CenitColor.secondaryLabel)
                .accessibilityHidden(true)
            TextField(text: $text, prompt: prompt.foregroundStyle(CenitColor.secondaryLabel)) { prompt }
                .cenitFont(.bodyText)
                .foregroundStyle(CenitColor.label)
                .submitLabel(.search)
                .autocorrectionDisabled()
        }
        .padding(.horizontal, CenitSpacing.m)
        .frame(minHeight: CenitButtonHeight.compact)
        .background(CenitColor.fill, in: Capsule())
    }
}

// MARK: - Vistas previas

#Preview("Piezas de hoja · claro") {
    VStack(alignment: .leading, spacing: CenitSpacing.m) {
        SheetHeader(Text(verbatim: "Descanso"), subtitle: Text(verbatim: "Press inclinado"))
        HStack(spacing: CenitSpacing.s) {
            ChoiceCard(Text(verbatim: "Tiempo"), subtitle: Text(verbatim: "cuenta atrás"), isSelected: false, action: {}) { RestGlyph(.countdown) }
            ChoiceCard(Text(verbatim: "Pulso"), subtitle: Text(verbatim: "con tu reloj"), isSelected: true, action: {}) { RestGlyph(.pulse) }
            ChoiceCard(Text(verbatim: "Manual"), subtitle: Text(verbatim: "tú decides"), isSelected: false, action: {}) { RestGlyph(.manual) }
        }
        .fixedSize(horizontal: false, vertical: true)
        SeparatedRows {
            RadioRow(Text(verbatim: "Recuperación"), subtitle: Text(verbatim: "Listo al bajar 30 %"), isOn: true, action: {}) {
                RestGlyph(.recovery, isAccent: true)
            }
            ActionRow(systemImage: "trash", title: Text(verbatim: "Quitar de esta sesión"), role: .destructive) {}
        }
        HStack { CountRing(done: 7, total: 21); PlanBar([.init(sets: 6, done: 6), .init(sets: 3, done: 1), .init(sets: 3, done: 0)]) }
        SearchField(text: .constant(""), prompt: Text(verbatim: "Buscar"))
    }
    .padding()
    .cenitScreenBackground()
}

/// Las piezas de las hojas de la sesión juntas (snapshot `sheetPieces` y la galería).
struct SheetPiecesPreview: View {
    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.m) {
            SheetHeader(Text(verbatim: "Descanso"), subtitle: Text(verbatim: "Press inclinado"))
            // Con letra grande las tres tarjetas no caben a lo ancho: van una debajo de otra.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: CenitSpacing.s) { cards }
                    .fixedSize(horizontal: false, vertical: true)
                VStack(spacing: CenitSpacing.s) { cards }
            }
            SeparatedRows {
                RadioRow(Text(verbatim: "Bajar a un número"), subtitle: Text(verbatim: "Listo bajo 110 lpm"), isOn: false, action: {}) { RestGlyph(.below) }
                RadioRow(Text(verbatim: "Recuperación"), subtitle: Text(verbatim: "Listo al bajar 30 % desde tu pico"), isOn: true, action: {}) {
                    RestGlyph(.recovery, isAccent: true)
                }
                RadioRow(Text(verbatim: "Zona de Salud"), subtitle: Text(verbatim: "Listo al volver a la zona 1"), isOn: false, action: {}) { RestGlyph(.zone) }
            }
            SeparatedRows {
                ActionRow(systemImage: CenitSymbol.replace, title: Text(verbatim: "Reemplazar"),
                          subtitle: Text(verbatim: "Ocupada, me aburre, me molesta o no hay equipo")) {}
                ActionRow(systemImage: "trash", title: Text(verbatim: "Quitar de esta sesión"),
                          subtitle: Text(verbatim: "No cambia la rutina"), role: .destructive) {}
            }
            HStack(spacing: CenitSpacing.m) {
                CountRing(done: 7, total: 21)
                PlanBar([.init(sets: 6, done: 6), .init(sets: 3, done: 1), .init(sets: 3, done: 0), .init(sets: 3, done: 0)])
            }
            SearchField(text: .constant(""), prompt: Text(verbatim: "Buscar"))
            WeightRuler(values: stride(from: 30.0, through: 210, by: 15).map { $0 }, selected: 120, style: .session, format: .duration)
            ViewThatFits(in: .horizontal) {
                SetNumber(weight: 34, reps: 10, underlineWeight: true).environment(\.setNumberProminence, .bench)
                SetNumber(weight: 34, reps: 10, underlineWeight: true)
            }
        }
        .trainingType(.empuje)
    }

    @ViewBuilder private var cards: some View {
        ChoiceCard(Text(verbatim: "Tiempo"), subtitle: Text(verbatim: "cuenta atrás"), isSelected: false, action: {}) { RestGlyph(.countdown) }
        ChoiceCard(Text(verbatim: "Pulso"), subtitle: Text(verbatim: "con tu reloj"), isSelected: true, action: {}) { RestGlyph(.pulse) }
        ChoiceCard(Text(verbatim: "Manual"), subtitle: Text(verbatim: "tú decides"), isSelected: false, action: {}) { RestGlyph(.manual) }
    }
}
