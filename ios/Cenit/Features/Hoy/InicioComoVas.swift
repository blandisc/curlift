import SwiftUI
import SwiftData
import CenitCore
import CenitDesign

/// Un músculo: lo hecho lleno, lo que tu plan todavía trae en claro y la rayita del mínimo.
struct HoyMuscleRow: View {
    let row: HoySeries.Row
    let goal: Int
    /// Hasta dónde llega la barra: la misma para todos.
    let reach: Double
    let isShort: Bool
    var isOpen = false
    @ScaledMetric(relativeTo: .footnote) private var nameWidth: CGFloat = 68
    @ScaledMetric(relativeTo: .footnote) private var countWidth: CGFloat = 60

    static let height: CGFloat = 8
    /// Con la rayita del mínimo, que sobresale de la barra.
    static let rowHeight: CGFloat = 16
    static let color = CenitColor.Progress.week.color
    /// Lo que todavía viene en tu plan.
    static let ahead = color.opacity(CenitAlpha.half)

    var body: some View {
        HStack(spacing: CenitSpacing.item) {
            Text(verbatim: row.region.localizedName).cenitFont(.meta, weight: isShort || isOpen ? .semibold : .regular)
                .foregroundStyle(isShort || isOpen ? CenitColor.label : CenitColor.secondaryLabel)
                .lineLimit(1).minimumScaleFactor(CenitShrink.tight)
                .fixedSize(horizontal: false, vertical: true)
                .frame(width: nameWidth, alignment: .leading)
            GeometryReader { proxy in
                let unit = proxy.size.width / reach
                ZStack(alignment: .leading) {
                    Capsule().fill(CenitColor.fill).frame(height: Self.height)
                    Capsule().fill(Self.ahead).frame(width: unit * row.total, height: Self.height)
                    Capsule().fill(Self.color).frame(width: unit * row.done, height: Self.height)
                    Rectangle().fill(CenitColor.label).frame(width: BalanceBars.tick, height: Self.rowHeight)
                        .offset(x: unit * Double(goal) - BalanceBars.tick / 2)
                }
            }
            .frame(height: Self.rowHeight)
            // Lo hecho, como en la ficha: lo que suma tu plan se ve en la barra y se dice al abrir el músculo. El que se queda
            // corto dice de cuántas.
            count.cenitFont(.meta, numeric: true).lineLimit(1).minimumScaleFactor(CenitShrink.tight)
                .foregroundStyle(CenitColor.secondaryLabel)
                .frame(width: countWidth, alignment: .trailing)
        }
    }

    private var count: Text {
        if row.rests, row.total < Double(goal) { return Text("descansa", comment: "Series: el músculo está en semana ligera") }
        guard isShort else { return Text(verbatim: row.count) }
        return Text("\(Text(verbatim: row.count).fontWeight(.semibold).foregroundStyle(CenitColor.label)) de \(goal)",
                    comment: "Series: 3 de 10")
    }
}

/// Un inicio que no está en Tus rutinas, en un renglón.
struct HoyStartRow: View {
    let glyph: QuickStartGlyph.Kind
    let title: String
    let detail: String?

    var body: some View {
        HStack(spacing: CenitSpacing.group) {
            CenitIconTile("play.fill")
            Text(verbatim: title).cenitFont(.supporting, weight: .semibold)
            Spacer(minLength: CenitSpacing.item)
            if let detail { Text(verbatim: detail).cenitText(.meta) }
            Image(systemName: "chevron.right").cenitIcon(.chevron).foregroundStyle(CenitColor.secondaryLabel)
        }
        .foregroundStyle(CenitColor.label)
        .padding(.horizontal, CenitSpacing.cardPadding)
        .padding(.vertical, CenitSpacing.group)
        .cenitRaisedCard()
        .contentShape(Rectangle())
    }
}
