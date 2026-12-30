import SwiftUI

/// La barra dibujada con los discos de un lado (lienzo «Descanso y calculadora de discos»): en el gimnasio se mira la barra,
/// no se leen sumas. Del centro hacia la punta: la barra, el tope y los discos del más pesado al más ligero, cada uno con el
/// color de competencia de su peso y, si cabe, su número. Sin discos, la barra sola.
public struct BarbellPlates: View {
    public var perSide: [Double]
    /// Los discos están en libras: el color sale de su equivalente en kilos.
    public var pounds: Bool
    /// El número de cada disco, como lo escribe la app («1.25», «2,5»).
    public var label: (Double) -> String
    /// Con letra de accesibilidad el número no cabe en el disco: el dibujo va sin números (la línea de abajo los dice).
    @Environment(\.dynamicTypeSize) private var typeSize

    /// Las medidas del dibujo (no son de la escala de espacio: dibujan una barra).
    enum Drawing {
        /// El alto de un disco grande (10 kg o más).
        static let plateHeight: CGFloat = 52
        static let shaftLength: CGFloat = 40
        /// El centro de la barra entera (los dos lados): donde van las manos.
        static let middleLength: CGFloat = 72
        static let shaftThickness: CGFloat = 6
        static let collarWidth: CGFloat = 5
        static let collarHeight: CGFloat = 20
        static let sleeveLength: CGFloat = 24
        static let sleeveThickness: CGFloat = 10
        /// El hueco entre disco y disco.
        static let gap: CGFloat = 1
        /// Desde este ancho el disco lleva su número.
        static let labelWidth: CGFloat = 10
        static let poundsToKilos = 0.45359237
    }

    public init(perSide: [Double], pounds: Bool = false,
                label: @escaping (Double) -> String = { $0.formatted(.number.precision(.fractionLength(0...2))) }) {
        self.perSide = perSide
        self.pounds = pounds
        self.label = label
    }

    /// La barra entera, con los discos de los dos lados, para que se vea que van en cada lado.
    public var bothSides = false

    public var body: some View {
        HStack(spacing: Drawing.gap) {
            if bothSides {
                Rectangle().fill(Color(darkPlate: CenitColor.Plate.bar))
                    .frame(width: Drawing.sleeveLength, height: Drawing.sleeveThickness)
                ForEach(Array(perSide.reversed().enumerated()), id: \.offset) { _, weight in
                    plate(weight)
                }
                Rectangle().fill(Color(darkPlate: CenitColor.Plate.bar))
                    .frame(width: Drawing.collarWidth, height: Drawing.collarHeight)
            }
            Rectangle().fill(Color(darkPlate: CenitColor.Plate.bar))
                .frame(width: bothSides ? Drawing.middleLength : Drawing.shaftLength, height: Drawing.shaftThickness)
            Rectangle().fill(Color(darkPlate: CenitColor.Plate.bar))
                .frame(width: Drawing.collarWidth, height: Drawing.collarHeight)
            ForEach(Array(perSide.enumerated()), id: \.offset) { _, weight in
                plate(weight)
            }
            Rectangle().fill(Color(darkPlate: CenitColor.Plate.bar))
                .frame(width: Drawing.sleeveLength, height: Drawing.sleeveThickness)
        }
        .frame(height: Drawing.plateHeight)
        .accessibilityHidden(true)
    }

    private func plate(_ weight: Double) -> some View {
        let kilos = pounds ? weight * Drawing.poundsToKilos : weight
        let look = Self.look(kilos: kilos)
        return RoundedRectangle(cornerRadius: CenitRadius.tick)
            .fill(Color(darkPlate: look.color))
            .frame(width: look.width, height: Drawing.plateHeight * look.scale)
            .overlay {
                if look.width >= Drawing.labelWidth, !typeSize.isAccessibilitySize {
                    ViewThatFits(in: .horizontal) {
                        Text(label(weight))
                            .cenitFont(.legend, weight: .bold, numeric: true)
                            .dynamicTypeSize(.small)
                            .fixedSize()
                        Color.clear
                    }
                    .frame(width: Drawing.plateHeight * look.scale, height: look.width)
                    .foregroundStyle(Color(darkPlate: look.onLight ? CenitColor.Plate.onLight : CenitColor.Plate.onDark))
                    .rotationEffect(.degrees(-90))
                }
            }
    }

    /// Color, ancho y alto (en fracción del grande) de un disco según sus kilos.
    static func look(kilos: Double) -> (color: HexColor, width: CGFloat, scale: CGFloat, onLight: Bool) {
        switch kilos {
        case 22.5...: (CenitColor.Plate.red, 14, 1, false)
        case 17.5..<22.5: (CenitColor.Plate.blue, 13, 1, false)
        case 12.5..<17.5: (CenitColor.Plate.yellow, 12, 1, true)
        case 7.5..<12.5: (CenitColor.Plate.green, 11, 1, false)
        case 3.75..<7.5: (CenitColor.Plate.white, 8, 0.6, true)
        case 1.9..<3.75: (CenitColor.Plate.red, 7, 0.48, false)
        default: (CenitColor.Plate.steel, 7, 0.46, true)
        }
    }
}

public extension BarbellPlates {
    /// Los dos lados de la barra.
    func drawingBothSides() -> BarbellPlates {
        var copy = self
        copy.bothSides = true
        return copy
    }
}

#Preview("Barra") {
    VStack(alignment: .leading, spacing: CenitSpacing.group) {
        BarbellPlates(perSide: [25, 25, 1.25])
        BarbellPlates(perSide: [20, 15, 10, 5, 2.5, 1.25])
        BarbellPlates(perSide: [])
        BarbellPlates(perSide: [45, 25, 10, 5, 2.5], pounds: true)
    }
    .padding(CenitSpacing.screenMargin)
}
