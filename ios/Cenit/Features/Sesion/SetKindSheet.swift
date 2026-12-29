import SwiftUI
import CenitCore
import CenitDesign

/// Elegir el tipo de una serie viendo qué es cada uno. Un renglón por tipo: su dibujo, su nombre en palabras de todos (con
/// el del gimnasio al lado) y una línea que lo explica. La misma hoja en la sesión, al corregir una serie y en el editor.
struct SetKindSheet: View {
    var title = Text("¿Cómo haces esta serie?")
    var subtitle: Text?
    var kinds: [SetKind] = RoutineDraft.editableKinds
    let selected: SetKind
    var onSkip: (() -> Void)?
    let onChoose: (SetKind) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        CenitSheetScreen(title, subtitle: subtitle, background: CenitColor.background) {
            SeparatedRows {
                ForEach(kinds, id: \.self) { kind in
                    Button {
                        onChoose(kind)
                        dismiss()
                    } label: {
                        SetKindRow(kind: kind, selected: kind == selected)
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(RoutineDraft.kindName(kind)))
                    .accessibilityValue(Text(SetKindGuide.explanation(kind)))
                    .accessibilityAddTraits(kind == selected ? [.isButton, .isSelected] : .isButton)
                }
                if let onSkip {
                    ActionRow(systemImage: "forward.end", title: Text("Saltar esta serie"), subtitle: Text("Puedes deshacerlo")) {
                        dismiss()
                        onSkip()
                    }
                }
            }
        }
    }
}

private struct SetKindRow: View {
    let kind: SetKind
    let selected: Bool

    @Environment(\.trainingType) private var type
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: CenitSpacing.item))
            : AnyLayout(HStackLayout(spacing: CenitSpacing.group))
        HStack(spacing: CenitSpacing.item) {
            layout {
                SetKindDrawing(kind: kind, color: selected ? type.color : CenitColor.label)
                VStack(alignment: .leading, spacing: CenitSpacing.line) {
                    Text(title).cenitText(.rowTitle)
                    Text(SetKindGuide.explanation(kind)).cenitText(.meta)
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            Image(systemName: "checkmark").cenitIcon(.inRow).foregroundStyle(type.color).opacity(selected ? 1 : 0)
        }
        .cenitListRow()
        .contentShape(Rectangle())
    }

    /// «Bajando el peso · Drop»: el nombre del gimnasio va al lado, porque es el que se ve en el resto de la app.
    private var title: String {
        let plain = SetKindGuide.name(kind), gym = RoutineDraft.kindName(kind)
        return plain == gym ? plain : "\(plain) · \(gym)"
    }
}

/// Qué es cada tipo de serie, sin palabras de gimnasio.
enum SetKindGuide {
    static func name(_ kind: SetKind) -> String {
        switch kind {
        case .amrap: String(localized: "Las que puedas", comment: "Tipo de serie AMRAP, dicho para principiantes")
        case .drop: String(localized: "Bajando el peso", comment: "Tipo de serie drop, dicho para principiantes")
        default: RoutineDraft.kindName(kind)
        }
    }

    static func explanation(_ kind: SetKind) -> String {
        switch kind {
        case .warmup: String(localized: "Ligera, para preparar el músculo. No cuenta para récords.")
        case .failure: String(localized: "Sigues hasta que ya no sale otra rep.")
        case .amrap: String(localized: "Llegas a un mínimo y sigues con las que salgan.")
        case .drop: String(localized: "Al cansarte bajas el peso y sigues sin descansar.")
        case .unilateral: String(localized: "Primero un brazo o una pierna, luego el otro.")
        case .timed: String(localized: "Aguantas los segundos que tocan, sin contar reps.")
        default: String(localized: "Haces las reps que tocan y descansas.")
        }
    }
}

/// El dibujo de un tipo de serie: cada raya es una rep y su alto, el peso.
struct SetKindDrawing: View {
    let kind: SetKind
    let color: Color

    private static let size = CGSize(width: 64, height: 32)
    private static let slots = 8

    var body: some View {
        Canvas { context, size in draw(context, size) }
            .frame(width: Self.size.width, height: Self.size.height)
            .accessibilityHidden(true)
    }

    private func draw(_ context: GraphicsContext, _ size: CGSize) {
        let slot = size.width / CGFloat(Self.slots), width = slot * 0.56
        let quiet = CenitColor.tertiaryLabel
        func bar(_ index: Int, _ height: CGFloat, _ color: Color, dashed: Bool = false) {
            let rect = CGRect(x: CGFloat(index) * slot + (slot - width) / 2, y: size.height * (1 - height), width: width, height: size.height * height)
            if dashed {
                context.stroke(Path(roundedRect: rect.insetBy(dx: 0.75, dy: 0.75), cornerRadius: width / 2), with: .color(color),
                               style: StrokeStyle(lineWidth: 1.5, dash: [3, 2.5]))
            } else {
                context.fill(Path(roundedRect: rect, cornerRadius: width / 2), with: .color(color))
            }
        }
        switch kind {
        case .warmup:
            for index in 0..<6 { bar(index, 0.36, color) }
        case .failure:
            for index in 0..<7 { bar(index, 0.85, color) }
            let center = CGPoint(x: (CGFloat(Self.slots) - 0.5) * slot, y: size.height * 0.58), arm = slot * 0.36
            var cross = Path()
            cross.move(to: CGPoint(x: center.x - arm, y: center.y - arm))
            cross.addLine(to: CGPoint(x: center.x + arm, y: center.y + arm))
            cross.move(to: CGPoint(x: center.x + arm, y: center.y - arm))
            cross.addLine(to: CGPoint(x: center.x - arm, y: center.y + arm))
            context.stroke(cross, with: .color(color), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
        case .amrap:
            for index in 0..<Self.slots { bar(index, 0.85, color, dashed: index >= 4) }
        case .drop:
            for index in 0..<Self.slots { bar(index, index < 3 ? 0.95 : index < 6 ? 0.62 : 0.34, color) }
        case .unilateral:
            for index in 0..<3 { bar(index, 0.85, color) }
            for index in 5..<8 { bar(index, 0.85, quiet) }
            context.fill(Path(CGRect(x: size.width / 2 - 0.75, y: 0, width: 1.5, height: size.height)), with: .color(quiet))
        case .timed:
            let track = CGRect(x: 0, y: size.height * 0.36, width: size.width, height: size.height * 0.32)
            context.fill(Path(roundedRect: track, cornerRadius: track.height / 2), with: .color(quiet))
            context.fill(Path(roundedRect: CGRect(x: 0, y: track.minY, width: track.width * 0.65, height: track.height),
                              cornerRadius: track.height / 2), with: .color(color))
        default:
            for index in 0..<6 { bar(index, 0.85, color) }
        }
    }
}
