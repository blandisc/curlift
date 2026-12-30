import SwiftUI
import SwiftData
import CenitCore
import CenitDesign

// La fila bajo la tarjeta del día, que nunca se mueve: lo que hoy tiene algo que decirte, tus rutinas y las dos flechitas. Las tres son
// la misma ficha. En un descanso, los tres inicios rápidos se acomodan arriba o abajo de la zona según el modo.

/// Lo que se avisa y lo que se puede hacer con eso.
@MainActor
struct HoyNoticeDetail {
    enum Kind {
        case missed(HoyData.Day, Routine)
        /// La semana ligera que se ofrece, o la que ya llevas.
        case light(HoyLightPlan, name: String, since: String), running(HoyLightPlan, name: String)
        case week(HoyWeekReview)
    }

    var kind: Kind
    var isLight: Bool { switch kind { case .light, .running: true; default: false } }
    var icon: String
    var title: String
    var detail: String
    /// Lo mismo sin el nombre del ejercicio, para cuando no cabe en un renglón.
    var brief: String?
    var color: Color
    /// Aceptar, y dejarlo pasar. Pasan cuando la hoja ya bajó, para que se vea cambiar la fila.
    var accept: () -> Void = {}
    var dismiss: () -> Void = {}
    var now = Date.now
    var onLight: (String) -> Void = { _ in }
    var onCancelLight: (HoyNudge.LightActive) -> Void = { _ in }
}

extension HoyNotices {
    /// Lo que cabe junto a Rutinas. El programa no se avisa: su semana ya va en Rutinas.
    var short: (icon: String, title: String, detail: String, brief: String?, color: Color)? {
        if let missed {
            return ("calendar", missed.routine.localizedName, String(localized: "del \(missed.day.date.formatted(.dateTime.weekday(.wide)))", comment: "Inicio, muy corto bajo una rutina pendiente: del sábado"), nil, missed.routine.trainingType.color)
        }
        switch nudge {
        case .light(let suggestion):
            return ("arrow.down.right", String(localized: "Semana ligera"), String(localized: "\(suggestion.name): mismo peso \(suggestion.sessions) sesiones", comment: "Inicio, muy corto: Fondos: mismo peso 3 sesiones"), String(localized: "Mismo peso \(suggestion.sessions) sesiones", comment: "Inicio, muy corto, sin el ejercicio: Mismo peso 3 sesiones"), CenitColor.Progress.strong.color)
        case .lightActive(let active):
            return ("arrow.down.right", String(localized: "Semana ligera"), String(localized: "\(active.name), hasta el \(active.lastDay.formatted(.dateTime.weekday(.wide)))", comment: "Inicio, muy corto: Fondos, hasta el miércoles"), String(localized: "Hasta el \(active.lastDay.formatted(.dateTime.weekday(.wide)))", comment: "Inicio, muy corto, sin el ejercicio: Hasta el miércoles"), CenitColor.Progress.strong.color)
        case .week(let review): return ("calendar", String(localized: "Semana pasada"), review.headline, nil, CenitColor.Topic.weekly.color)
        case nil: return nil
        }
    }
}

struct HoyRow: View {
    let notice: HoyNoticeDetail?
    /// Todavía se lee tu historial: guarda el lugar del aviso.
    var isWaiting = false
    let routines: Int
    let program: HoyProgress.ProgramTile?
    let motion: HoyModeMotion
    /// Hay algo que extender: un entrenamiento terminado y ya leído.
    let hasModes: Bool
    let onMode: (Bool) -> Void

    @Environment(\.hoyStage) private var stage
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var board = HoyBoard()

    static let radius: CGFloat = 20
    /// Con un aviso, el ícono va arriba y el texto completo abajo: ninguno se corta.
    static let tall: CGFloat = 88
    static let icon: CGFloat = 28
    static let ring: CGFloat = 24
    static let ringLine: CGFloat = 4

    var body: some View {
        // Con letra grande el aviso no cabe junto a lo demás: va arriba, en su propio renglón.
        let apart = typeSize >= .xxLarge, beside = !apart && (notice != nil || isWaiting)
        VStack(spacing: HoyRhythm.together) {
            if apart { warning(stacked: false) }
            HStack(spacing: HoyRhythm.together) {
                if beside { warning(stacked: true) }
                routinesPiece(stacked: beside).fixedSize(horizontal: beside, vertical: false)
                if hasModes { HoyModeButton(motion: motion, onMode: onMode) }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .hoyBoard(board)
    }

    @ViewBuilder
    private func warning(stacked: Bool) -> some View {
        if let notice {
            piece("notice", notice.title, notice.detail, brief: notice.brief, color: notice.color, stacked: stacked) {
                if notice.isLight { HoyLightIcon(color: notice.color) } else { Image(systemName: notice.icon).cenitIcon(.inRow).foregroundStyle(notice.color) }
            } action: { stage?.open(.notice, from: board, tile: "notice") }
                .accessibilityIdentifier("inicio.aviso")
                .transition(.opacity)
        } else if isWaiting {
            HoyWaitingCard(height: stacked ? Self.tall : CenitButtonHeight.row).transition(.opacity)
        }
    }

    private func routinesPiece(stacked: Bool) -> some View {
        let color = TrainingType.full.color
        let detail = program.map { String(localized: "Semana \($0.week) de \($0.weeks)", comment: "Inicio, muy corto bajo tu programa: Semana 6 de 12") }
            ?? (routines == 0 ? String(localized: "Crea la primera", comment: "Inicio, junto a Rutinas cuando no hay ninguna") : String(localized: "Tienes \(routines)", comment: "Inicio, junto a Rutinas: Tienes 5"))
        return piece("routines", String(localized: "Rutinas"), detail, color: color, stacked: stacked) {
            if let program {
                ZStack {
                    Circle().stroke(color.opacity(CenitAlpha.lift), lineWidth: Self.ringLine)
                    Circle().trim(from: 0, to: min(1, CGFloat(program.week) / CGFloat(max(1, program.weeks)))).stroke(color, style: StrokeStyle(lineWidth: Self.ringLine, lineCap: .round)).rotationEffect(.degrees(-90))
                }
                .padding(Self.ringLine / 2)
                .frame(width: Self.ring, height: Self.ring)
            } else { Image(systemName: "list.bullet").cenitIcon(.inRow).foregroundStyle(color) }
        } action: { stage?.open(.routines, from: board, tile: "routines") }
            .accessibilityIdentifier("inicio.rutinas")
    }

    /// La misma ficha para todas: su dibujo, su nombre y un dato.
    private func piece<Icon: View>(_ id: String, _ title: String, _ detail: String, brief: String? = nil, color: Color, stacked: Bool, @ViewBuilder icon: () -> Icon, action: @escaping () -> Void) -> some View {
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: CenitSpacing.inline)) : AnyLayout(HStackLayout(spacing: CenitSpacing.group))
        return Button(action: action) {
            layout {
                icon().frame(width: Self.icon, height: Self.icon)
                    .background(color.opacity(id == "routines" && program != nil ? 0 : CenitAlpha.tintSelected), in: Circle())
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    HoyShared("t:\(id)", HoyWords(text: title, style: .supporting)).minimumScaleFactor(CenitShrink.standard)
                    let whole = Text(verbatim: detail).cenitText(.meta)
                    if let brief {
                        ViewThatFits(in: .horizontal) {
                            whole.lineLimit(1)
                            Text(verbatim: brief).cenitText(.meta).lineLimit(1)
                            whole.multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                        }
                    } else { whole.multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, CenitSpacing.group)
            .padding(.vertical, CenitSpacing.item)
            .frame(maxWidth: .infinity, minHeight: stacked ? Self.tall : CenitButtonHeight.row, maxHeight: .infinity, alignment: .leading)
            .cenitRaisedCard(cornerRadius: Self.radius)
            .contentShape(Rectangle())
        }
        .buttonStyle(.cenitPress)
        .hoyTile(id, radius: Self.radius)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(title). \(detail)"))
        .accessibilityAddTraits(.isButton)
    }
}

/// Una serie menos: dos barras y el lugar de la tercera.
private struct HoyLightIcon: View {
    let color: Color
    static let bar = CGSize(width: 4, height: 13)

    var body: some View {
        HStack(spacing: CenitSpacing.line) {
            ForEach(0..<2, id: \.self) { _ in Capsule().fill(color).frame(width: Self.bar.width, height: Self.bar.height) }
            Capsule().strokeBorder(color.opacity(CenitAlpha.guide), style: StrokeStyle(lineWidth: CenitStroke.outline, dash: [2, 1.5])).frame(width: Self.bar.width, height: Self.bar.height)
        }
    }
}

// MARK: - Los inicios rápidos de un descanso

/// Su lugar arriba de la zona (extendida) o abajo (contraída). Uno se abre mientras el otro se cierra, con el mismo número que mueve la
/// zona: nunca se leen los dos.
struct HoyQuickSlot<Content: View>: View, Animatable {
    var p: CGFloat
    let isAbove: Bool
    @ViewBuilder let content: Content
    @State private var height: CGFloat = 0

    nonisolated var animatableData: CGFloat { get { p } set { p = newValue } }

    /// Cuánto de su alto ocupa y qué tanto se ve.
    nonisolated static func share(_ p: CGFloat, isAbove: Bool) -> (height: CGFloat, opacity: CGFloat) {
        isAbove ? (HoyEase.soft(HoyEase.span(p, 0.3, 0.86)), HoyEase.span(p, 0.84, 1))
            : (1 - HoyEase.soft(HoyEase.span(p, 0.14, 0.7)), 1 - HoyEase.span(p, 0, 0.15))
    }

    var body: some View {
        let share = Self.share(p, isAbove: isAbove)
        content
            .padding(isAbove ? .bottom : .top, HoyRhythm.neighbor)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
            .fixedSize(horizontal: false, vertical: true)
            .frame(height: height > 0 ? height * share.height : nil, alignment: .top)
            .cenitClipped()
            .opacity(Double(share.opacity))
            .allowsHitTesting(share.opacity > 0.9)
            .accessibilityHidden(share.opacity < 0.5)
    }
}

/// Rápido, Full body y Libre en el Duo cerrado: tres botones de 56, con todo adentro.
struct HoyQuickKeys: View {
    let items: [HoyQuickStart.Item]
    let onTap: (HoyActions.QuickStart) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: HoyRhythm.together)) : AnyLayout(HStackLayout(spacing: HoyRhythm.neighbor))
        layout { ForEach(items) { item in key(item) } }
    }

    private func key(_ item: HoyQuickStart.Item) -> some View {
        let color = item.type?.color ?? CenitColor.secondaryLabel
        return Button { onTap(item.id) } label: {
            VStack(spacing: 0) {
                HStack(spacing: CenitSpacing.inline) {
                    Group { if item.type == nil { Circle().strokeBorder(color, lineWidth: CenitStroke.hairline) } else { Circle().fill(color) } }
                        .frame(width: Self.dot, height: Self.dot)
                    Text(verbatim: item.name).cenitFont(.supporting, weight: .semibold)
                }
                Text(verbatim: item.detail).cenitText(.meta)
            }
            .lineLimit(1).minimumScaleFactor(CenitShrink.tight)
            .frame(maxWidth: .infinity, minHeight: CenitButtonHeight.row)
            .cenitRaisedCard(cornerRadius: HoyRow.radius)
            .contentShape(Rectangle())
        }
        .buttonStyle(.cenitPress)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(item.name), \(item.detail)"))
        .accessibilityAddTraits(.isButton)
    }

    private static let dot: CGFloat = 7
}

// MARK: - La hoja del aviso

struct HoyNoticeSheet: View {
    let notice: HoyNoticeDetail
    let stage: HoyStage
    let pane: HoyPane
    let tallest: CGFloat

    var body: some View {
        switch notice.kind {
        case .missed(let day, let routine):
            HoySheet(pane: pane, tallest: tallest, title: notice.title, titleKey: "t:notice",
                     subtitle: String(localized: "Quedó pendiente el \(day.date.formatted(.dateTime.weekday(.wide))). Hacerla hoy no cambia lo que sigue.")) {} list: {
                TrainingSummaryText(String(localized: "\(routine.sortedItems.count) ejercicios · \(routine.estimatedMinutes) min")).cenitText(.supporting, numeric: true)
            } foot: {
                CapsuleButton(.primary, fullWidth: true) { stage.finish(notice.accept) } label: { Text("Empezar \(routine.localizedName)") }
                quiet(Text("Dejarla pasar"))
            }
        case .light(let plan, let name, let since):
            HoySheet(pane: pane, tallest: tallest, title: notice.title, titleKey: "t:notice", subtitle: "\(name). \(since) \(plan.offer)") {} list: { HoyLightCard(plan: plan).hoyClears() } foot: {
                CapsuleButton(.primary, fullWidth: true) { stage.finish(notice.accept) } label: { Text("Empezar semana ligera") }
                quiet(Text("Quitar este aviso", comment: "La hoja de un aviso del Inicio: deja de ofrecerlo"))
            }
        case .running(let plan, let name):
            HoySheet(pane: pane, tallest: tallest, title: notice.title, titleKey: "t:notice", subtitle: "\(name). \(plan.progress)") {} list: { HoyLightCard(plan: plan).hoyClears() } foot: {
                CapsuleButton(.secondary, fullWidth: true) { stage.finish(notice.dismiss) } label: { Text("Quitar semana ligera") }
            }
        case .week(let review):
            HoySheet(pane: pane, tallest: tallest, title: notice.title, titleKey: "t:notice", hasFoot: false) {} list: {
                HoyNudgeCard(nudge: .week(review), now: notice.now, onLight: { key in stage.finish { notice.onLight(key) } },
                             onCancelLight: { active in stage.finish { notice.onCancelLight(active) } }, onDismiss: { _ in stage.finish(notice.dismiss) })
            } foot: {}
        }
    }

    private func quiet(_ title: Text) -> some View {
        Button { stage.finish(notice.dismiss) } label: { title.cenitFont(.supporting, weight: .semibold).frame(maxWidth: .infinity, minHeight: CenitButtonHeight.minTapTarget).contentShape(Rectangle()) }
            .buttonStyle(.cenitPress)
    }
}
