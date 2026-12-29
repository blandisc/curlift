import SwiftUI

/// Fila de puntos: un punto por serie. La raya es el mínimo útil.
///
/// Regla del fundador: la cuadrícula de puntos es solo para lo que ya pasó (y lo que toca esta semana);
/// para describir algo que no ha pasado se usa otra gráfica.
public struct DotRow: View {
    public struct Dot: Hashable, Sendable {
        public var type: TrainingType
        /// Lleno es hecho; contorno es lo que toca.
        public var filled: Bool

        public init(_ type: TrainingType, filled: Bool) {
            self.type = type
            self.filled = filled
        }
    }

    /// Diámetro del punto y separación.
    private static let dotSize: CGFloat = 8
    private static let gap: CGFloat = 4

    public var title: String
    public var dots: [Dot]
    /// Después de cuántos puntos va la raya del mínimo.
    public var goal: Int?
    public var titleWidth: CGFloat?

    /// - Parameter titleWidth: ancho fijo para la etiqueta, para alinear varias filas.
    public init(_ title: String, dots: [Dot], goal: Int? = nil, titleWidth: CGFloat? = nil) {
        self.title = title
        self.dots = dots
        self.goal = goal
        self.titleWidth = titleWidth
    }

    /// Atajo: `done` puntos llenos y `planned` de contorno, todos del mismo tipo.
    public init(_ title: String, type: TrainingType, done: Int, planned: Int, goal: Int? = nil, titleWidth: CGFloat? = nil) {
        self.init(title,
                  dots: Array(repeating: Dot(type, filled: true), count: done) + Array(repeating: Dot(type, filled: false), count: planned),
                  goal: goal, titleWidth: titleWidth)
    }

    public var body: some View {
        HStack(spacing: CenitSpacing.xs) {
            Text(title)
                .cenitFont(.supporting)
                .foregroundStyle(CenitColor.label)
                .lineLimit(1)
                .frame(width: titleWidth, alignment: .leading)
            HStack(spacing: Self.gap) {
                ForEach(Array(dots.enumerated()), id: \.offset) { _, dot in
                    Group {
                        if dot.filled {
                            Circle().fill(dot.type.color)
                        } else {
                            Circle().strokeBorder(dot.type.color, lineWidth: CenitStroke.hairline)
                        }
                    }
                    .frame(width: Self.dotSize, height: Self.dotSize)
                }
            }
            .overlay(alignment: .leading) {
                if let goal {
                    // La raya va entre el punto `goal` y el siguiente, aunque todavía no existan.
                    Capsule()
                        .fill(CenitColor.tertiaryLabel)
                        .frame(width: CenitStroke.goal, height: Self.dotSize + Self.gap * 2)
                        .offset(x: CGFloat(goal) * (Self.dotSize + Self.gap) - Self.gap / 2 - CenitStroke.goal / 2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement()
        .accessibilityLabel(Text(accessibilityText))
    }

    private var accessibilityText: String {
        let done = dots.filter(\.filled).count
        if let goal {
            return String(localized: "\(title): hechas \(done) de \(dots.count); mínimo \(goal)", bundle: .module)
        }
        return String(localized: "\(title): hechas \(done) de \(dots.count)", bundle: .module)
    }
}

extension DotRow {
    /// Las dos filas del tablero `Sistema3` (Espalda y Hombros).
    public static func samples(titleWidth: CGFloat? = 70) -> [DotRow] {
        [
            DotRow(String(localized: "Espalda", bundle: .module), type: .tiron, done: 11, planned: 8, goal: 10, titleWidth: titleWidth),
            DotRow(String(localized: "Hombros", bundle: .module),
                   dots: Array(repeating: Dot(.tiron, filled: true), count: 2) + Array(repeating: Dot(.empuje, filled: false), count: 4),
                   goal: 10, titleWidth: titleWidth),
        ]
    }
}

#Preview("Filas de puntos · claro") {
    VStack(alignment: .leading, spacing: CenitSpacing.s) {
        ForEach(Array(DotRow.samples().enumerated()), id: \.offset) { $0.element }
    }
    .padding()
    .cenitScreenBackground()
}

#Preview("Filas de puntos · oscuro") {
    VStack(alignment: .leading, spacing: CenitSpacing.s) {
        ForEach(Array(DotRow.samples().enumerated()), id: \.offset) { $0.element }
    }
    .padding()
    .cenitScreenBackground()
    .preferredColorScheme(.dark)
}
