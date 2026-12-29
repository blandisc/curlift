import SwiftUI
import CenitCore
import CenitDesign

/// Un ejercicio en la lista de la Biblioteca: la imagen de 48 (con halo si el peso máximo es de la última vez), nombre y
/// equipo, el mejor y cuándo, y la flecha. Lo que nunca has hecho va al 60 %.
///
/// Deslizar a la izquierda descubre "Agregar" (a una rutina) y "Más" (el menú de la ficha); mantener presionado da lo
/// mismo. Con VoiceOver son acciones de la fila.
struct LibraryRow: View {
    let entry: LibraryEntry
    let now: Date
    @Binding var swiped: String?
    var onOpen: () -> Void
    var onAdd: () -> Void
    var onMore: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @GestureState private var drag: CGFloat = 0

    /// Lo que se descubre: dos botones de 44 con su etiqueta.
    static let reveal: CGFloat = 128
    /// Hasta dónde se deja jalar de más al deslizar (24 después de los botones).
    private static let maxPull: CGFloat = reveal + 24

    private var isOpen: Bool { swiped == entry.key }
    private var offset: CGFloat { min(0, max(-Self.maxPull, (isOpen ? -Self.reveal : 0) + drag)) }

    var body: some View {
        ZStack(alignment: .trailing) {
            if isOpen || drag != 0 { actions }
            // El fondo negro solo mientras se desliza (tapa los botones de abajo). Quieta, la fila deja ver el fondo de la
            // pantalla: con negro fijo, la lista de un músculo se veía con un velo encima.
            content
                .background(isOpen || drag != 0 ? CenitColor.background : Color.clear)
                .offset(x: offset)
        }
        .clipped()
        .contentShape(Rectangle())
        .simultaneousGesture(swipe)
        .contextMenu {
            Button { onAdd() } label: { Label { Text("Agregar a una rutina") } icon: { Image(systemName: "text.badge.plus") } }
            Button { onMore() } label: { Label { Text("Más") } icon: { Image(systemName: "ellipsis") } }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(accessibilityText))
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(Text("Abre su ficha"))
        .accessibilityAction { onOpen() }
        .accessibilityAction(named: Text("Agregar a una rutina")) { onAdd() }
        .accessibilityAction(named: Text("Más")) { onMore() }
    }

    private var content: some View {
        Button(action: onOpen) {
            HStack(spacing: CenitSpacing.group) {
                if !typeSize.isAccessibilitySize {
                    ExerciseImage(size: .library, isRecord: entry.isRecent, pose: entry.pose, artwork: entry.artwork,
                                  exerciseName: entry.name)
                }
                let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: CenitSpacing.inline))
                    : AnyLayout(HStackLayout(spacing: CenitSpacing.group))
                layout {
                    VStack(alignment: .leading, spacing: CenitSpacing.line) {
                        Text(entry.name)
                            .cenitFont(.bodyText)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(entry.equipment).cenitFont(.supporting, weight: .medium).foregroundStyle(CenitColor.secondaryLabel)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    VStack(alignment: typeSize.isAccessibilitySize ? .leading : .trailing, spacing: CenitSpacing.line) {
                        if let best = LibraryText.best(entry) {
                            Text(best).cenitFont(.supporting, weight: .semibold, numeric: true)
                        }
                        Text(LibraryText.when(entry, now: now))
                            .cenitFont(.chartLabel)
                            .foregroundStyle(entry.isRecent ? AnyShapeStyle(TypeColor()) : AnyShapeStyle(CenitColor.secondaryLabel))
                    }
                    .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: true)
                }
                Image(systemName: "chevron.right")
                    .cenitIcon(.chevron)
                    .foregroundStyle(CenitColor.tertiaryLabel)
            }
            .cenitListRow()
            .padding(.horizontal, CenitSpacing.inline)
            .opacity(entry.isMine ? 1 : CenitOpacity.upcoming.rawValue)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .trainingType(entry.type)
    }

    private var actions: some View {
        HStack(spacing: CenitSpacing.group) {
            action(Text("Agregar"), systemImage: "text.badge.plus", primary: true, perform: onAdd)
            action(Text("Más"), systemImage: "ellipsis", primary: false, perform: onMore)
        }
        .padding(.trailing, CenitSpacing.inline)
    }

    private func action(_ title: Text, systemImage: String, primary: Bool, perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            VStack(spacing: CenitSpacing.inline) {
                Image(systemName: systemImage)
                    .cenitFont(.bodyText, weight: .semibold)
                    .foregroundStyle(primary ? CenitColor.background : CenitColor.label)
                    .frame(width: CenitButtonHeight.compact, height: CenitButtonHeight.compact)
                    .background(primary ? CenitColor.label : CenitColor.fill, in: Circle())
                title.cenitFont(.legend).foregroundStyle(CenitColor.secondaryLabel)
                    .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            }
        }
        .buttonStyle(.plain)
    }

    private var swipe: some Gesture {
        DragGesture(minimumDistance: CenitDrag.rowSwipeStart)
            .updating($drag) { value, state, _ in
                guard abs(value.translation.width) > abs(value.translation.height) else { return }
                state = value.translation.width
            }
            .onEnded { value in
                guard abs(value.translation.width) > abs(value.translation.height) else { return }
                let end = (isOpen ? -Self.reveal : 0) + value.predictedEndTranslation.width
                withAnimation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)) {
                    swiped = end < -Self.reveal / 2 ? entry.key : (isOpen ? nil : swiped)
                }
            }
    }

    private var accessibilityText: String {
        [entry.name, entry.equipment, LibraryText.best(entry), LibraryText.when(entry, now: now)]
            .compactMap { $0 }.joined(separator: ", ")
    }
}
