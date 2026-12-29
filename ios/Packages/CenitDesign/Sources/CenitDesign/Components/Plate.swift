import SwiftUI

/// La placa: lo de ahora (el ejercicio en curso). Tinte del tipo arriba, sombra suave, radio 28.
///
/// Durante un descanso, `progress` llena la placa de izquierda a derecha con el color del tipo.
public struct Plate<Content: View>: View {
    @Environment(\.plateWash) private var wash
    @Environment(\.trainingType) private var type
    private let progress: Double?
    private let padding: EdgeInsets
    private let spacing: CGFloat
    private let content: Content

    /// - Parameters:
    ///   - progress: avance del descanso, de 0 a 1; nil sin descanso.
    ///   - padding: relleno interior (por defecto 16 de todos lados).
    ///   - spacing: separación entre las piezas (por defecto 16).
    public init(progress: Double? = nil, padding: EdgeInsets = EdgeInsets(CenitSpacing.m), spacing: CGFloat = CenitSpacing.m,
                @ViewBuilder content: () -> Content) {
        self.progress = progress
        self.padding = padding
        self.spacing = spacing
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: spacing) { content }
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                if let wash { washLayer(wash) }
                if let progress {
                    GeometryReader { proxy in
                        Rectangle()
                            .fill(TypeColor(tint: .progress))
                            .frame(width: proxy.size.width * min(max(progress, 0), 1))
                    }
                    .clipShape(RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
                    .accessibilityHidden(true)
                }
            }
            .cenitSurface(.plate)
            .overlay {
                if wash == .edge {
                    RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous)
                        .strokeBorder(type.color, lineWidth: CenitStroke.hairline)
                        .allowsHitTesting(false)
                }
            }
            .background {
                if wash == .edge {
                    RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous)
                        .fill(CenitColor.card)
                        .shadow(color: type.color.opacity(Self.glowOpacity), radius: Self.glow)
                }
            }
    }

    static var glow: CGFloat { 18 }
    /// El brillo del color del tipo bajo la placa, y su tinte de arriba (fuerte, medio) y la franja del descanso.
    static var glowOpacity: Double { 0.45 }
    static var washTop: Double { 0.55 }
    static var washMid: Double { 0.22 }
    static var bandOpacity: Double { 0.24 }

    /// Las tres formas de dar color a la placa con el de su rutina.
    @ViewBuilder
    private func washLayer(_ wash: PlateWash) -> some View {
        let shape = RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous)
        switch wash {
        case .veil:
            shape.fill(LinearGradient(stops: [.init(color: type.color.opacity(Self.washTop), location: 0),
                                              .init(color: type.color.opacity(Self.washMid), location: 0.45),
                                              .init(color: type.color.opacity(0), location: 0.9)],
                                      startPoint: .top, endPoint: .bottom))
        case .band:
            GeometryReader { proxy in
                Rectangle().fill(type.color.opacity(Self.bandOpacity)).frame(height: proxy.size.height * 0.36)
            }
            .clipShape(shape)
        case .edge:
            EmptyView()
        }
    }
}

/// Cómo se tiñe la placa con el color de su rutina: velo de arriba hacia abajo, franja arriba o filo y brillo.
public enum PlateWash: String, Sendable, Hashable { case veil = "p1", band = "p2", edge = "p3" }

extension EnvironmentValues {
    @Entry public var plateWash: PlateWash? = nil
}

extension EdgeInsets {
    /// El mismo relleno de los cuatro lados.
    public init(_ all: CGFloat) {
        self.init(top: all, leading: all, bottom: all, trailing: all)
    }
}

/// La franja suave de lo elegido: el día en la semana, el tipo en el selector. Radio 18.
public struct Band<Content: View>: View {
    private let isOn: Bool
    private let content: Content

    public init(isOn: Bool = true, @ViewBuilder content: () -> Content) {
        self.isOn = isOn
        self.content = content()
    }

    public var body: some View {
        content.cenitBand(isOn)
    }
}

extension View {
    /// Pone la franja suave del color del tipo detrás de la vista cuando está elegida.
    public func cenitBand(_ isOn: Bool = true) -> some View {
        background {
            if isOn {
                RoundedRectangle(cornerRadius: CenitRadius.row, style: .continuous).fill(TypeColor(tint: .band))
            }
        }
    }
}

/// Una hoja: blanco o negro profundo, esquinas de arriba con radio 38 y la manija.
///
/// Para presentarla como hoja del sistema usa `.cenitSheet(isPresented:content:)`;
/// este contenedor sirve para dibujarla dentro de otra vista (galería, capturas).
public struct Sheet<Content: View>: View {
    /// La manija.
    private static var grabber: CGSize { CGSize(width: 40, height: 5) }
    private let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.m) {
            Capsule()
                .fill(CenitColor.fill)
                .frame(width: Self.grabber.width, height: Self.grabber.height)
                .frame(maxWidth: .infinity)
            content
        }
        .padding(.top, CenitSpacing.xs)
        .padding(.horizontal, CenitSpacing.sheetMargin)
        .padding(.bottom, CenitSpacing.xl)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            UnevenRoundedRectangle(topLeadingRadius: CenitRadius.sheet, topTrailingRadius: CenitRadius.sheet, style: .continuous)
                .fill(CenitColor.sheet)
                .cenitShadow(.sheet)
        }
    }
}

extension View {
    /// Presenta una hoja del sistema con el fondo y el radio de Cénit.
    public func cenitSheet<SheetContent: View>(isPresented: Binding<Bool>,
                                               @ViewBuilder content: @escaping () -> SheetContent) -> some View {
        sheet(isPresented: isPresented) {
            content()
                .presentationCornerRadius(CenitRadius.sheet)
                .presentationBackground(CenitColor.sheet)
                .presentationDragIndicator(.visible)
        }
    }
}

#Preview("Placa · claro") {
    Plate {
        HStack(spacing: CenitSpacing.s) {
            ExerciseImage(size: .list, isElevated: true)
            VStack(alignment: .leading) {
                Text(verbatim: "Press inclinado").cenitFont(.displayTitle, weight: .semibold)
                Text(verbatim: "Mancuernas · banco a 30°").cenitText(.meta)
            }
        }
        SetNumber(weight: 34, reps: 10, underlineWeight: true)
    }
    .padding()
    .cenitScreenBackground()
}

#Preview("Placa · oscuro") {
    Plate {
        SetNumber(weight: 34, reps: 10, underlineWeight: true)
    }
    .padding()
    .cenitScreenBackground()
    .preferredColorScheme(.dark)
}

#Preview("Hoja y franja · claro") {
    VStack {
        Band { Text(verbatim: "22").padding() }
        Spacer()
        Sheet { Text(verbatim: "Descanso").cenitFont(.sectionTitle) }
    }
    .cenitScreenBackground()
}

#Preview("Hoja y franja · oscuro") {
    VStack {
        Band { Text(verbatim: "22").padding() }
        Spacer()
        Sheet { Text(verbatim: "Descanso").cenitFont(.sectionTitle) }
    }
    .cenitScreenBackground()
    .preferredColorScheme(.dark)
}
