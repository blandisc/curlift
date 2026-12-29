import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// Compartir como imagen: la tarjeta 4:5 de una sesión terminada, siempre sobre la placa oscura (fuera de la app, como la
// mini barra y la Live Activity). Se dibuja a 300 × 375 y se exporta a 1080 × 1350 con `ImageRenderer`.

/// La tarjeta de una sesión para compartir: la fecha y "Cénit", la rutina, "Hecho · 2 récords", cuatro cifras y los
/// récords. El texto llega ya localizado (en el idioma de la app). El color del tipo sale del entorno, en su valor oscuro.
public struct WorkoutShareCard: View {
    /// Una cifra: "56" + "min" + "duración".
    public struct Figure: Hashable, Sendable {
        public var value: String
        public var unit: String?
        public var label: String

        public init(value: String, unit: String? = nil, label: String) {
            self.value = value
            self.unit = unit
            self.label = label
        }
    }

    /// Un récord: "Press banca" y "100 × 6".
    public struct Record: Hashable, Sendable {
        public var name: String
        public var value: String

        public init(name: String, value: String) {
            self.name = name
            self.value = value
        }
    }

    /// Lo que dice la tarjeta.
    public struct Content: Hashable, Sendable {
        public var date: String
        public var brand: String
        public var title: String
        public var headline: String
        public var figures: [Figure]
        public var records: [Record]
        /// VoiceOver de la vista previa.
        public var accessibilityLabel: String

        public init(date: String, brand: String, title: String, headline: String, figures: [Figure], records: [Record],
                    accessibilityLabel: String) {
            self.date = date
            self.brand = brand
            self.title = title
            self.headline = headline
            self.figures = figures
            self.records = records
            self.accessibilityLabel = accessibilityLabel
        }
    }

    /// La medida de diseño.
    public static let size = CGSize(width: 300, height: 375)
    /// La medida de la imagen que se manda.
    public static let exportSize = CGSize(width: 1080, height: 1350)
    /// Cuántos récords caben abajo.
    public nonisolated static let maxRecords = 3

    private let content: Content
    private let rounded: Bool
    private let artwork: Image?

    @Environment(\.trainingType) private var type

    /// - Parameter rounded: con las esquinas de la placa (la vista previa); la imagen que se manda va completa.
    public init(_ content: Content, rounded: Bool = true, artwork: Image? = nil) {
        self.artwork = artwork
        self.content = content
        self.rounded = rounded
    }

    private var accent: Color { Color(darkPlate: type.hex.dark) }
    private var secondary: Color { Color(darkPlate: CenitColor.DarkPlate.secondary) }

    public var body: some View {
        ViewThatFits(in: .vertical) {
            layout(compact: false)
            layout(compact: true)
        }
        .frame(width: Self.size.width, height: Self.size.height, alignment: .topLeading)
        .foregroundStyle(Color(darkPlate: CenitColor.DarkPlate.label))
        .background { background }
        .clipShape(RoundedRectangle(cornerRadius: rounded ? CenitRadius.card : 0, style: .continuous))
        // Siempre la placa oscura y la letra de diseño: la imagen no cambia con la apariencia ni con Dynamic Type.
        .environment(\.colorScheme, .dark)
        .dynamicTypeSize(.large)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: content.accessibilityLabel))
        .accessibilityAddTraits(.isImage)
    }

    /// La exportación tiene altura fija. Si el contenido no cabe, se compacta la tarjeta completa.
    private func layout(compact: Bool) -> some View {
        let inset = compact ? CenitSpacing.m : CenitSpacing.l
        let gap = compact ? CenitSpacing.xs : CenitSpacing.m
        return VStack(alignment: .leading, spacing: gap) {
            HStack(alignment: .firstTextBaseline) {
                CenitLogo.wordmark(size: CenitTextStyle.legend.size, ink: Color(darkPlate: CenitColor.DarkPlate.label))
                Spacer(minLength: CenitSpacing.xs)
                Text(verbatim: content.date).cenitFont(.legend, weight: .medium)
                    .lineLimit(1).minimumScaleFactor(CenitShrink.slight)
            }
            Spacer(minLength: 0)
            Text(verbatim: content.title)
                .cenitFont(compact ? .sectionTitle : .screenTitle)
                .lineLimit(2)
                .minimumScaleFactor(CenitShrink.number)
                .fixedSize(horizontal: false, vertical: true)
            figures(compact: compact)
                .padding(.vertical, compact ? CenitSpacing.xxs : CenitSpacing.xs)
                .overlay(alignment: .top) { separator }
                .overlay(alignment: .bottom) { separator }
            VStack(alignment: .leading, spacing: CenitSpacing.xs) {
                HStack(spacing: CenitSpacing.xxs) {
                    Image(systemName: "checkmark.circle.fill").cenitIcon(.inRow)
                    Text(verbatim: content.headline)
                        .cenitFont(.meta, weight: .semibold)
                }
                .foregroundStyle(accent)
                if !content.records.isEmpty { records(compact: compact) }
            }
        }
        .padding(inset)
    }

    private var separator: some View {
        Rectangle().fill(Color(darkPlate: CenitColor.DarkPlate.track)).frame(height: CenitStroke.separator)
    }

    /// El tinte del tipo arriba a la izquierda que se apaga en la base oscura.
    private var background: some View {
        let base = Color(darkPlate: CenitColor.DarkPlate.base)
        return ZStack(alignment: .topLeading) {
            base
            if let artwork {
                GeometryReader { proxy in
                    artwork.resizable().scaledToFill()
                        .frame(width: proxy.size.width, height: proxy.size.height * coverFraction)
                        .cenitClipped()
                        .overlay {
                            LinearGradient(stops: [
                                .init(color: base.opacity(CenitAlpha.guide), location: 0),
                                .init(color: base.opacity(CenitAlpha.lift), location: 0.34),
                                .init(color: base, location: 1)
                            ], startPoint: .top, endPoint: .bottom)
                        }
                }
            } else {
                GeometryReader { proxy in
                    let rx = proxy.size.width * Self.glowWidth, ry = proxy.size.height * Self.glowHeight
                    RadialGradient(stops: [
                        .init(color: Color(type.hex.dark.opacity(CenitOpacity.shareGlow.rawValue)), location: 0),
                        .init(color: Color(type.hex.dark.opacity(CenitOpacity.darkPlateFade.rawValue)), location: 0.42),
                        .init(color: base, location: 0.72),
                    ], center: .topLeading, startRadius: 0, endRadius: rx)
                    .scaleEffect(x: 1, y: rx > 0 ? ry / rx : 1, anchor: .topLeading)
                }
            }
        }
    }

    /// La portada aprovecha el espacio libre de la placa cuando hay menos datos.
    private var coverFraction: CGFloat {
        if content.records.isEmpty { return content.figures.count == 3 ? 0.82 : 0.68 }
        if content.records.count == 1 { return 0.58 }
        return 0.48
    }

    /// El tamaño del brillo respecto a la tarjeta (diseño: `radial-gradient(130% 80% at 0% 0%, …)`).
    static let glowWidth: CGFloat = 1.3
    static let glowHeight: CGFloat = 0.8

    private func figures(compact: Bool) -> some View {
        let columns = content.figures.count == 3 ? 3 : 2
        return Grid(alignment: .leading, horizontalSpacing: CenitSpacing.xxs, verticalSpacing: compact ? CenitSpacing.xxs : CenitSpacing.xs) {
            ForEach(Array(stride(from: 0, to: content.figures.count, by: columns)), id: \.self) { row in
                GridRow {
                    ForEach(content.figures[row..<min(row + columns, content.figures.count)], id: \.self) { figure in
                        VStack(alignment: .leading, spacing: 0) {
                            HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.xxxs) {
                                Text(verbatim: figure.value).cenitFont(compact || columns == 3 ? .sectionTitle : .displayTitle, weight: .semibold, numeric: true)
                                if let unit = figure.unit {
                                    Text(verbatim: unit).cenitFont(.supporting).foregroundStyle(secondary)
                                }
                            }
                            Text(verbatim: figure.label).cenitFont(.chartLabel).foregroundStyle(secondary)
                        }
                        .lineLimit(1)
                        .minimumScaleFactor(CenitShrink.tight)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        }
    }

    private func records(compact: Bool) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.xs) {
            ForEach(Array(content.records.prefix(Self.maxRecords).enumerated()), id: \.offset) { index, record in
                HStack(spacing: CenitSpacing.xxs) {
                    if compact {
                        Text(verbatim: record.name)
                            .lineLimit(2)
                            .minimumScaleFactor(CenitTextStyle.legend.size / CenitTextStyle.meta.size)
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        Text(verbatim: record.name).cenitExerciseName()
                    }
                    Spacer(minLength: CenitSpacing.xs)
                    Text(verbatim: record.value)
                        .fontWeight(.semibold)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(CenitShrink.standard)
                        .layoutPriority(1)
                        .foregroundStyle(accent)
                }
                .cenitFont(compact ? .meta : .supporting)
                .padding(.top, index > 0 ? (compact ? CenitSpacing.xxs : CenitSpacing.xs) : 0)
                .overlay(alignment: .top) {
                    if index > 0 { Rectangle().fill(Color(darkPlate: CenitColor.DarkPlate.hairline)).frame(height: CenitStroke.separator) }
                }
            }
        }
    }
}

#if canImport(UIKit)
extension WorkoutShareCard {
    /// La imagen que se manda: la tarjeta sin esquinas, a 1080 × 1350, en PNG.
    @MainActor
    public static func renderImage(_ content: Content, type: TrainingType, artwork: Image? = nil) -> UIImage? {
        let renderer = ImageRenderer(content: WorkoutShareCard(content, rounded: false, artwork: artwork).trainingType(type))
        renderer.scale = exportSize.width / size.width
        renderer.isOpaque = true
        return renderer.uiImage
    }
}
#endif

/// El ejemplo del diseño (Empuje B del jueves 22), para la galería, los snapshots y las vistas previas.
public enum WorkoutShareCardSample {
    public static let content = WorkoutShareCard.Content(
        date: "Jueves 22 de octubre", brand: "Curlift", title: "Empuje B", headline: "Hecho · 2 récords",
        figures: [.init(value: "56", unit: "min", label: "duración"), .init(value: "6.2", unit: "t", label: "levantadas"),
                  .init(value: "19", label: "series"), .init(value: "124", unit: "lpm", label: "pulso promedio")],
        records: [.init(name: "Press banca", value: "100 × 6"), .init(name: "Press inclinado", value: "34 × 10")],
        accessibilityLabel: "Empuje B, jueves 22 de octubre: 56 minutos, 19 series, 2 récords")
}

#Preview("Compartir como imagen") {
    WorkoutShareCard(WorkoutShareCardSample.content).padding().cenitScreenBackground()
}
