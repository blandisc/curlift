import SwiftUI
import CenitDesign

/// La hoja "Días de <rutina>": los siete días, de quién es cada uno y una casilla para elegir varios. Un día es de una sola
/// rutina: tomar uno ajeno dice "Era de Pierna · pasa a esta" y, si esa rutina se queda sin días, la nota de abajo lo avisa.
/// «Listo» actualiza el borrador. Cerrar descarta la selección.
struct RoutineDaysSheet: View {
    let routineName: String
    var onDone: (Set<Int>) -> Void

    @State private var days: RoutineDays
    @Environment(\.dismiss) private var dismiss
    @Environment(\.trainingType) private var type
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Media altura de la x del texto de 13 (crece con Dynamic Type).
    @ScaledMetric(relativeTo: .footnote) private var halfXHeight: CGFloat = 3.2

    init(routineName: String, days: RoutineDays, onDone: @escaping (Set<Int>) -> Void) {
        self.routineName = routineName
        self.onDone = onDone
        _days = State(initialValue: days)
    }

    private var title: Text {
        routineName.isEmpty ? Text("Días de la rutina") : Text("Días de \(routineName)")
    }

    /// Donde falta alto (el Duo acostado o cerrado) la nota va con el título: al final quedaba a medias bajo el botón.
    private var isLow: Bool { landscape || short }
    private var eachDay: String { String(localized: "Cada día lleva una rutina") }
    private var onSave: String { String(localized: "Los cambios se aplican al guardar la rutina.") }
    @Environment(\.cenitLandscape) private var landscape
    @Environment(\.cenitShort) private var short

    var body: some View {
        CenitSheetScreen(background: CenitColor.sheet) {
            VStack(alignment: .leading, spacing: CenitSpacing.group) {
                SheetHeader(title, subtitle: isLow ? Text(verbatim: "\(eachDay). \(onSave)") : Text(verbatim: eachDay))
                SeparatedRows {
                    ForEach(RoutineDays.week, id: \.self) { weekday in row(weekday) }
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel(Text("Días de la semana"))
                if !isLow { Text(verbatim: onSave).cenitText(.meta) }
                if let note = days.note() {
                    Text(note)
                        .cenitText(.meta)
                        .fixedSize(horizontal: false, vertical: true)
                        .transition(.opacity)
                }
            }
            .animation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion), value: days)
        } footer: {
            Button { onDone(days.selected); dismiss() } label: { Text("Listo") }
                .buttonStyle(.cenitCapsule(.primary, size: .primary, fullWidth: true))
        }
    }

    // MARK: Un día

    private func row(_ weekday: Int) -> some View {
        let owner = days.owner(of: weekday)
        let isMine = days.selected.contains(weekday)
        let name = RoutineDays.dayName(weekday)
        let transfer: String?
        if case .this(let other?) = owner, !routineName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            transfer = String(localized: "De \(other.name) a \(routineName) al guardar")
        } else {
            transfer = nil
        }
        return Button {
            days.toggle(weekday)
        } label: {
            HStack(spacing: CenitSpacing.group) {
                VStack(alignment: .leading, spacing: CenitSpacing.line) {
                    // Elegido se ve por la casilla: el nombre y la línea de abajo no cambian (una cosa se marca una vez).
                    Text(name).cenitFont(.bodyText)
                    HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.inline) {
                        // El punto va centrado en la altura de la x de la primera línea (también si el texto se parte).
                        OwnerDot(dotColor(owner))
                            .alignmentGuide(.firstTextBaseline) { [halfXHeight] in $0[VerticalAlignment.center] + halfXHeight }
                        Text(transfer ?? RoutineDays.ownerText(owner)).cenitText(.meta)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                CheckMark(isOn: isMine)
            }
            .cenitListRow()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // Una casilla: "Lunes, de Pierna" y su estado, "no elegido".
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(name), \(transfer ?? RoutineDays.ownerAccessibility(owner))"))
        .accessibilityValue(isMine ? Text("elegido") : Text("no elegido"))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { days.toggle(weekday) }
    }

    /// El punto: el color de esta rutina si es suya, el de la otra si es ajeno, o el puntito de descanso si está libre.
    private func dotColor(_ owner: RoutineDays.Owner) -> Color? {
        switch owner {
        case .this: type.color
        case .other(let other): other.type.color
        case .free: nil
        }
    }
}
