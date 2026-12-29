import SwiftUI

// MARK: - Rayitas apiladas

/// Las series como rayitas apiladas, del piso hacia arriba, como discos en un soporte. Una rayita es `unit` series: 1 en la
/// ficha de la semana, más en las gráficas de muchas semanas para que nunca pasen de unas 24. Sin series, una raya tenue en
/// el piso. La pila más alta (`top` rayitas) llena el alto.
public struct TickStack: View {
    private let count: Int
    private let top: Int
    private let height: CGFloat
    private let color: Color
    private let width: CGFloat?

    public static let gap: CGFloat = 1.5
    public static let minBar: CGFloat = 1.5
    public static let empty: CGFloat = 3
    /// Lo más que se apilan en una columna: arriba de eso, cada rayita vale más series.
    public static let maxTicks = 24

    /// - Parameters:
    ///   - count: las rayitas de esta pila (ya divididas entre su unidad).
    ///   - top: las rayitas de la pila más alta (o un mínimo, para que pocas series no se vean enormes).
    ///   - width: el ancho de cada rayita; nil, todo el ancho que le den.
    public init(count: Int, top: Int, height: CGFloat, color: Color = CenitColor.Topic.weekly.color, width: CGFloat? = nil) {
        self.count = count
        self.top = top
        self.height = height
        self.color = color
        self.width = width
    }

    /// Cuántas series vale cada rayita para que la pila más alta no pase de `maxTicks`.
    public static func unit(for largest: Double) -> Int { max(1, Int((largest / Double(maxTicks)).rounded(.up))) }

    public var body: some View {
        let slot = height / CGFloat(max(top, 1))
        let bar = max(Self.minBar, slot - Self.gap)
        VStack(spacing: Self.gap) {
            Spacer(minLength: 0)
            if count == 0 {
                Capsule().fill(CenitColor.Chart.track.color).frame(width: width, height: Self.empty)
                    .frame(maxWidth: width == nil ? .infinity : nil)
            } else {
                ForEach(0..<count, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: bar / 2, style: .continuous)
                        .fill(color)
                        .frame(width: width, height: bar)
                        .frame(maxWidth: width == nil ? .infinity : nil)
                }
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}
