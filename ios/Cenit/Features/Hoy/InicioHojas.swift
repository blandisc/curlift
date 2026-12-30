import SwiftUI
import SwiftData
import CenitCore
import CenitDesign

// Las hojas del Inicio: semana ligera, Cambiar, menos tiempo o equipo y Series.

/// Lo que se puede hacer sin quitarle peso al botón de arriba: solo letra, con su zona de toque completa.
struct HoyQuietButton: View {
    let title: LocalizedStringKey
    let action: () -> Void

    init(_ title: LocalizedStringKey, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title).cenitFont(.supporting, weight: .semibold).foregroundStyle(CenitColor.label)
                .frame(maxWidth: .infinity, minHeight: CenitButtonHeight.compact)
                .contentShape(Rectangle())
        }
        .buttonStyle(.cenitPress)
    }
}

// MARK: - Semana ligera

/// Una serie por barra: lo de siempre, lo de estos siete días y lo de siempre otra vez.
struct HoyLightCard: View {
    let plan: HoyLightPlan
    @State private var dropped = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    static let bar = CGSize(width: 11, height: 52)
    static let wide: CGFloat = 14
    static let radius: CGFloat = 20
    /// La serie que se quita cae cuando la hoja ya llegó.
    static let wait = Duration.milliseconds(450)
    static let fall: CGFloat = 8
    private static let share: CGFloat = 1.5
    private var light: Color { CenitColor.Progress.strong.color }

    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HoyShares(middle: Self.share))
        layout {
            part(String(localized: "Antes"), plan.sets, plan.from)
            part(week, plan.fewer, plan.to, isLight: true).background(light.opacity(CenitAlpha.tint))
            part(String(localized: "Después"), plan.sets, plan.from)
        }
        .cenitClip(RoundedRectangle(cornerRadius: Self.radius, style: .continuous))
        .background(CenitColor.fill, in: RoundedRectangle(cornerRadius: Self.radius, style: .continuous))
        .task {
            if !reduceMotion { try? await Task.sleep(for: Self.wait) }
            withAnimation(CenitMotion.animation(CenitMotion.travel, reduceMotion: reduceMotion)) { dropped = true }
        }
    }

    /// «24 al 30 de dic».
    private var week: String {
        guard let first = plan.days.first?.date, let last = plan.days.last?.date else { return "" }
        return (first..<last).formatted(.interval.day().month(.abbreviated))
    }

    private func part(_ when: String, _ sets: Int, _ weight: String?, isLight: Bool = false) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: isLight ? CenitSpacing.item : CenitSpacing.inline) {
                ForEach(0..<(isLight ? max(plan.sets, sets) : sets), id: \.self) { index in
                    let shape = Capsule()
                    if index < sets { shape.fill(isLight ? light : CenitColor.tertiaryLabel) } else {
                        shape.strokeBorder(light.opacity(CenitAlpha.half), style: StrokeStyle(lineWidth: CenitStroke.hairline, dash: [3, 3]))
                            .overlay { shape.fill(light).opacity(dropped ? 0 : 1).offset(y: dropped ? Self.fall : 0) }
                    }
                }
                .frame(maxWidth: isLight ? Self.wide : Self.bar.width)
            }
            .frame(height: Self.bar.height)
            .padding(.bottom, CenitSpacing.group)
            Text(verbatim: sets == 1 ? String(localized: "1 serie") : String(localized: "\(sets) series")).cenitFont(.rowTitle, numeric: true).foregroundStyle(isLight ? light : CenitColor.label)
            if let weight { Text(verbatim: weight).cenitFont(.supporting, weight: .semibold, numeric: true).foregroundStyle(isLight ? light : CenitColor.label) }
            Text(verbatim: when).cenitText(.meta)
        }
        .lineLimit(1).minimumScaleFactor(CenitShrink.tight)
        .padding(.horizontal, CenitSpacing.inline)
        .padding(.vertical, CenitSpacing.rowInset)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// Tres columnas: la de en medio, más ancha.
private struct HoyShares: Layout {
    let middle: CGFloat

    private func widths(_ width: CGFloat, _ count: Int) -> [CGFloat] {
        let one = width / (CGFloat(count - 1) + middle)
        return (0..<count).map { $0 == count / 2 ? one * middle : one }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 0, all = widths(width, subviews.count)
        return CGSize(width: width, height: zip(subviews, all).map { $0.sizeThatFits(.init(width: $1, height: nil)).height }.max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        for (view, width) in zip(subviews, widths(bounds.width, subviews.count)) {
            view.place(at: CGPoint(x: x, y: bounds.minY), proposal: .init(width: width, height: bounds.height))
            x += width
        }
    }
}

extension HoyLightPlan {
    /// Lo que propone, en una frase.
    var offer: String {
        switch (to, fewer < sets) {
        case (let to?, true): String(localized: "Prueba una semana con \(to) y una serie menos.", comment: "Semana ligera: baja el peso y una serie")
        case (let to?, false): String(localized: "Prueba una semana con \(to).", comment: "Semana ligera: baja solo el peso")
        default: String(localized: "Prueba una serie menos por una semana.", comment: "Semana ligera: baja una serie")
        }
    }

    /// «Vas en el día 1 de 7. Termina el miércoles 30.»
    var progress: String {
        let number = (days.firstIndex { $0.state == .today } ?? 0) + 1, last = (days.last?.date ?? .now).formatted(.dateTime.weekday(.wide).day())
        return String(localized: "Vas en el día \(number) de \(days.count). Termina el \(last).")
    }
}

// MARK: - Cambiar: la lista

/// Cambiar: qué toca, las otras rutinas con su foto, cuánto duran, qué entrenan y cuándo te tocan; abajo, la misma con un
/// ajuste. Al escoger, la fila se ilumina con su palomita y la hoja baja.
struct HoyChangeList: View {
    /// La que tiene ese día. Nil: es descanso y vas a ponerle una.
    let routine: Routine?
    let others: [Routine]
    /// El día que estás cambiando.
    let day: HoyData.Day
    /// Cuándo te toca o la hiciste, por rutina.
    let when: [String: String]
    let canMove: Bool
    let canAdapt: Bool
    let canPhone: Bool
    /// Hoy era descanso y le pusiste rutina.
    var canRest = false
    /// El descanso lo puso tu semana (y no que tus rutinas no tengan día).
    var isRestDay = true
    /// El programa que ya sigues, por su nombre.
    var program: String?
    /// Escoger programa no se ofrece a media sesión.
    var canFollow = false
    let choose: (HoyChange) -> Void

    @State private var picked: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    static let photo: CGFloat = 47
    /// Donde empieza el nombre: ahí empiezan las rayas.
    static let nameEdge = photo + CenitSpacing.rowInset // diseño: libre — la raya empieza donde empieza el nombre
    static let row: CGFloat = 62
    static let check: CGFloat = 26
    /// Lo que se ve la palomita antes de que baje la hoja.
    static let pause = 0.12

    var isToday: Bool

    var body: some View {
        HoySheetScreen(title: title, subtitle: subtitle, clearsCamera: true, trailing: { EmptyView() }) {
            if !others.isEmpty {
                VStack(spacing: 0) {
                    ForEach(others) { other in
                        if other.key != others.first?.key { CenitSeparator().padding(.leading, Self.nameEdge) }
                        row(other)
                    }
                }
            }
            if let routine, canMove || canAdapt || canPhone || canRest {
                VStack(alignment: .leading, spacing: CenitSpacing.item) {
                    if !others.isEmpty { Text("\(routine.localizedName), pero…", comment: "Cambiar: la misma rutina con un cambio").cenitFont(.rowTitle) }
                    adjustments(routine)
                }
            }
            // De aquí se escoge programa, una tarjeta a la vez.
            if canFollow {
                adjustment("chart.bar.xaxis", program == nil ? Text("Seguir un programa") : Text("Cambiar de programa"),
                           program.map { Text("Hoy sigues \($0)", comment: "Cambiar: el programa que ya sigues") }
                               ?? Text("\(ProgramCatalog.all.count) para escoger", comment: "Cambiar: cuántos programas hay")) { choose(.program) }
                    .padding(.horizontal, CenitSpacing.cardPadding)
                    .background(CenitColor.fill, in: RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
                    .accessibilityIdentifier("cambiar.programa")
            }
        } footer: { EmptyView() }
        .task(id: picked) {
            guard let picked, let other = others.first(where: { $0.key == picked }) else { return }
            do { try await Task.sleep(for: .seconds(Self.pause)) } catch { return }
            choose(.routine(other))
        }
        .sensoryFeedback(.selection, trigger: picked) { _, new in new != nil }
    }

    private var title: Text {
        guard let routine else {
            return isToday ? Text("Hoy quiero entrenar") : Text("El \(day.date.formatted(.dateTime.weekday(.wide))) quiero entrenar", comment: "Ponerle rutina a un descanso: El viernes quiero entrenar")
        }
        if others.isEmpty { return Text(verbatim: routine.localizedName) }
        return isToday ? Text("Hoy mejor hago") : Text("Ese día mejor hago")
    }

    private var subtitle: Text? {
        guard let routine else {
            if !isRestDay { return Text("Cambia solo este día.") }
            return isToday ? Text("Tocaba descanso. Cambia solo este día.") : Text("Es descanso. Cambia solo este día.")
        }
        guard !others.isEmpty else { return nil }
        if isToday { return Text("Hoy toca \(routine.localizedName) · \(routine.estimatedMinutes) min", comment: "Cambiar: Hoy toca Empuje B · 55 min") }
        return Text("El \(day.date.formatted(.dateTime.weekday(.wide))) toca \(routine.localizedName) · \(routine.estimatedMinutes) min",
                    comment: "Cambiar: El jueves toca Empuje B · 55 min")
    }

    private func pick(_ other: Routine) {
        guard picked == nil else { return }
        withAnimation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)) { picked = other.key }
    }

    private func row(_ other: Routine) -> some View {
        let isPicked = picked == other.key
        return Button { pick(other) } label: {
            HStack(spacing: CenitSpacing.rowInset) {
                Image(other.coverImage).resizable().scaledToFill()
                    .frame(width: Self.photo, height: Self.photo)
                    .cenitClip(RoundedRectangle(cornerRadius: CenitRadius.row, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: CenitSpacing.line) {
                    let first = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: CenitSpacing.line))
                        : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: CenitSpacing.item))
                    first {
                        Text(verbatim: other.localizedName).cenitFont(.rowTitle).frame(maxWidth: .infinity, alignment: .leading)
                        if !isPicked, let when = when[other.key] { Text(verbatim: when).cenitText(.meta).fixedSize(horizontal: false, vertical: true) }
                    }
                    TrainingSummaryText(String(localized: "\(other.estimatedMinutes) min · \(HoyData.muscleList(of: other))", comment: "Cambiar: 50 min · pecho, hombro y tríceps"))
                        .cenitText(.meta).fixedSize(horizontal: false, vertical: true)
                }
                if isPicked {
                    Image(systemName: "checkmark").cenitFont(.chartLabel, weight: .bold).foregroundStyle(CenitColor.background)
                        .frame(width: Self.check, height: Self.check)
                        .background(other.trainingType.color, in: Circle())
                        .transition(CenitMotion.transition(.scale.combined(with: .opacity), reduceMotion: reduceMotion))
                        .accessibilityHidden(true)
                }
            }
            .padding(.vertical, CenitSpacing.item)
            .frame(minHeight: Self.row)
            .background {
                RoundedRectangle(cornerRadius: HoyShape.inner, style: .continuous).fill(CenitColor.fill)
                    .padding(.horizontal, -CenitSpacing.item).opacity(isPicked ? 1 : 0) // diseño: libre — lo encendido sobresale 8 a cada lado de la fila
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.cenitPress)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isPicked ? .isSelected : [])
    }

    // MARK: La misma, con un ajuste

    private func adjustments(_ routine: Routine) -> some View {
        VStack(spacing: 0) {
            if canAdapt {
                let shortest = HoyShortSheet.shortest
                adjustment("slider.horizontal.3", Text("Con menos tiempo o equipo"),
                           routine.estimatedMinutes > shortest ? Text("Desde \(shortest) min") : Text("Ya es la más corta")) { choose(.adapt) }
            }
            if canMove {
                if canAdapt { divider }
                adjustment("calendar", Text("Pasarla a otro día"),
                           isToday ? Text("Hoy queda en descanso") : Text("Ese día queda en descanso")) { choose(.move) }
            }
            // La salida sin reloj vive aquí.
            if canPhone {
                if canAdapt || canMove { divider }
                adjustment("iphone", Text("Solo en el iPhone"), Text("Sin pulso ni conteo del reloj")) { choose(.phoneOnly) }
            }
            if canRest {
                if canAdapt || canMove || canPhone { divider }
                adjustment("moon.fill", Text("Mejor descanso"), Text("Hoy era descanso")) { choose(.rest) }
            }
        }
        .padding(.horizontal, CenitSpacing.cardPadding)
        .background(CenitColor.fill, in: RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
    }

    static let icon: CGFloat = 24
    /// Donde empieza el nombre: ahí empiezan las rayas.
    static let detailEdge = icon + CenitSpacing.group // diseño: libre — la raya empieza donde empieza el texto

    private var divider: some View { CenitSeparator().padding(.leading, Self.detailEdge) }

    private func adjustment(_ icon: String, _ title: Text, _ detail: Text, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: CenitSpacing.group) {
                Image(systemName: icon).cenitIcon(.inRow).frame(width: Self.icon).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    title.cenitFont(.supporting, weight: .semibold).foregroundStyle(CenitColor.label)
                    detail.cenitText(.meta)
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right").cenitIcon(.chevron).foregroundStyle(CenitColor.secondaryLabel).accessibilityHidden(true)
            }
            .padding(.vertical, CenitSpacing.item)
            .frame(minHeight: Self.row)
            .contentShape(Rectangle())
        }
        .buttonStyle(.cenitPress)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Menos tiempo o equipo

/// Cada paso de la barra es una serie que se va: se siente, se ve y dice por qué.
struct HoyShortSheet: View {
    enum Gear: String, Hashable { case all, noBench, dumbbells }
    /// Una manera de hacer hoy la rutina: lo que queda y cuánto dura.
    struct Option {
        var plan: Planner.Plan
        var sets: Int
        var minutes: Int
    }

    let routine: Routine
    let now: Date
    let start: (Planner.Plan) -> Void
    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var adjustment: HoyAdjustment?
    @State private var options: [Option] = []
    @State private var chosen = 0
    @State private var gear: Gear = .all
    /// El equipo de la última vez que empezaste desde aquí.
    @AppStorage("cenit.hoy.equipo") private var saved = Gear.all.rawValue
    @State private var remembered = false

    static let shortest = 20
    private var full: Int { max(routine.estimatedMinutes, 1) }
    private var option: Option? { options.indices.contains(chosen) ? options[chosen] : nil }
    private var isShort: Bool { chosen < options.count - 1 }
    private var isChanged: Bool { isShort || gear != .all }

    var body: some View {
        HoySheetScreen(title: Text("\(option?.minutes ?? full) min").font(CenitTextStyle.stageNumber.font), subtitle: Text(verbatim: ending), isLarge: true) {
            VStack(spacing: CenitSpacing.item) {
                HoyMinutesBar(chosen: $chosen, minutes: options.map(\.minutes), from: min(Self.shortest, full), to: full, color: routine.trainingType.color)
                HStack {
                    Text("\(min(Self.shortest, full)) min").cenitText(.meta)
                    Spacer(minLength: 0)
                    if isChanged {
                        Button(action: restore) {
                            Text("Volver a la completa").cenitFont(.meta, weight: .semibold).foregroundStyle(CenitColor.label)
                                .cenitTouchTarget(text: .meta)
                        }
                        .buttonStyle(.cenitPress)
                    } else {
                        Text("completa", comment: "La barra de tiempo: la rutina entera").cenitText(.meta)
                    }
                }
            }
            SegmentedCapsule(selection: Binding { gear } set: { use($0) },
                             options: [.init(.all, title: Text("Todo el equipo")), .init(.noBench, title: Text("Sin banco")),
                                       .init(.dumbbells, title: Text("Mancuernas"))])
            if let adjustment, let option { list(option, source: adjustment.source) }
        } footer: {
            CapsuleButton(.primary, fullWidth: true) {
                guard let option, option.sets > 0 else { return }
                saved = gear.rawValue
                start(option.plan)
            } label: {
                if let option { Text("Empezar · \(option.sets) series") } else { Text("Empezar") }
            }
            .disabled(option.map { $0.sets == 0 } ?? true)
        }
        .sensoryFeedback(.impact(weight: .light), trigger: option?.sets)
        .onAppear(perform: load)
    }

    /// «Empuje B, solo hoy · acabas a las 19:12».
    private var ending: String {
        let end = now.addingTimeInterval(Double(option?.minutes ?? full) * 60)
        return String(localized: "\(routine.localizedName), solo hoy · acabas a las \(end.formatted(.dateTime.hour().minute()))")
    }

    // MARK: Lo que cabe

    private func load() {
        guard adjustment == nil else { return }
        let history = TrainingHistory(context: context, before: now)
        let floor = LibraryActions.exercise("db-floor-press", in: context)
        adjustment = HoyAdjustment(source: Planner.plan(for: routine, history: history, now: now),
                                   floorPress: floor.flatMap { $0.isHidden ? nil : Planner.info(for: $0, history: history) },
                                   available: ActiveGym.setup.availableLoads, duration: routine.estimatedMinutes)
        gear = Gear(rawValue: saved) ?? .all
        #if DEBUG
        // `-cenitTiempo 30` y `-cenitEquipo mancuernas | banco` (capturas).
        switch LaunchFlags.string("cenitEquipo") {
        case "mancuernas": gear = .dumbbells
        case "banco": gear = .noBench
        default: break
        }
        #endif
        remembered = gear != .all
        rebuild()
        #if DEBUG
        let wanted = Int(LaunchFlags.double("cenitTiempo"))
        if wanted > 0 { chosen = nearest(wanted) }
        #endif
    }

    private func use(_ new: Gear) {
        remembered = false
        let wanted = isShort ? option?.minutes : nil
        withAnimation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion)) {
            gear = new
            rebuild()
            if let wanted { chosen = nearest(wanted) }
        }
    }

    private func restore() {
        remembered = false
        withAnimation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion)) {
            gear = .all
            rebuild()
        }
    }

    private func nearest(_ minutes: Int) -> Int {
        options.indices.min { abs(options[$0].minutes - minutes) < abs(options[$1].minutes - minutes) } ?? 0
    }

    /// De la más corta a la completa, una opción por cada serie que se va.
    private func rebuild() {
        guard let adjustment else { return }
        func made(_ minutes: Int?) -> Option {
            let plan = adjustment.preview(minutes: minutes, withoutBench: gear != .all, home: gear == .dumbbells)
            return Option(plan: plan, sets: plan.exercises.reduce(0) { $0 + $1.workingSetCount }, minutes: duration(plan, source: adjustment.source))
        }
        let whole = made(nil)
        var found: [Option] = []
        for minutes in stride(from: 1, to: full, by: 1) {
            let next = made(minutes)
            guard next.minutes >= Self.shortest, (found.last?.sets ?? 0) < next.sets, whole.sets > next.sets else { continue }
            found.append(next)
        }
        options = found + [whole]
        chosen = options.count - 1
    }

    /// Lo que dura de verdad: lo que quitas con su descanso y su calentamiento, contra lo que dura la completa.
    private func duration(_ plan: Planner.Plan, source: Planner.Plan) -> Int {
        func seconds(_ plan: Planner.Plan) -> Int {
            plan.exercises.flatMap(\.sets).reduce(0) { $0 + ($1.kind.isWorking ? RoutineDraft.secondsPerWorkingSet : RoutineDraft.secondsPerWarmup) }
        }
        let all = seconds(source)
        return all > 0 ? Int((Double(full) * Double(seconds(plan)) / Double(all)).rounded()) : full
    }

    // MARK: La lista

    private var note: LocalizedStringKey {
        if remembered { return "Con el equipo de la última vez." }
        return isShort ? "Se queda lo primero de tu rutina, hasta 3 series de cada uno." : "Arrastra y mira qué se queda."
    }

    private func list(_ option: Option, source: Planner.Plan) -> some View {
        let whole = options.last?.plan
        let hasNote = remembered || options.count > 1
        func same(_ exercise: SessionExercise, _ original: SessionExercise) -> Bool {
            (exercise.replacedExerciseID ?? exercise.exerciseID) == original.exerciseID
        }
        return VStack(alignment: .leading, spacing: HoyRhythm.neighbor) {
            if hasNote { Text(note).cenitText(.meta).fixedSize(horizontal: false, vertical: true).contentTransition(.opacity) }
            VStack(alignment: .leading, spacing: HoyRhythm.together) {
                ForEach(source.exercises.indices, id: \.self) { index in
                    let original = source.exercises[index]
                    let kept = option.plan.exercises.first { same($0, original) }
                    HoyShortRow(original: original, kept: kept,
                                reason: reason(original, kept: kept, hasGear: whole?.exercises.contains { same($0, original) } != false, minutes: option.minutes),
                                color: routine.trainingType.color)
                }
            }
            if option.sets == 0 {
                Text("Con este equipo no queda nada de \(routine.localizedName).").cenitText(.supporting).fixedSize(horizontal: false, vertical: true)
            }
        }
        .animation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion), value: option.sets)
    }

    private func reason(_ original: SessionExercise, kept: SessionExercise?, hasGear: Bool, minutes: Int) -> String? {
        guard let kept else {
            if hasGear { return String(localized: "no cabe en \(minutes) min") }
            return gear == .noBench ? String(localized: "necesita banco") : String(localized: "necesita más que mancuernas")
        }
        let gone = original.workingSetCount - kept.workingSetCount
        let fewer = gone == 1 ? String(localized: "1 serie menos") : String(localized: "\(gone) series menos")
        if kept.replacedExerciseID != nil {
            let swap = String(localized: "en lugar de \(original.name.inSentence)")
            return gone > 0 ? swap + " · " + fewer : swap
        }
        return gone > 0 ? fewer : nil
    }
}

/// Un ejercicio y sus series. La que se va queda en puntos; debajo del nombre, por qué.
struct HoyShortRow: View {
    let original: SessionExercise
    let kept: SessionExercise?
    let reason: String?
    let color: Color

    var body: some View {
        let shown = kept ?? original
        HStack(spacing: CenitSpacing.group) {
            ExerciseThumb(size: .row, key: shown.exerciseID, name: shown.name).opacity(kept == nil ? CenitAlpha.disabled : 1)
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: shown.name).cenitFont(.bodyText).lineLimit(1).minimumScaleFactor(CenitShrink.standard)
                    .opacity(kept == nil ? CenitAlpha.disabled : 1)
                if let reason { Text(verbatim: reason).cenitText(.meta).lineLimit(1).minimumScaleFactor(CenitShrink.standard) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: CenitSpacing.inline) {
                ForEach(0..<original.workingSetCount, id: \.self) { index in
                    let isOn = index < (kept?.workingSetCount ?? 0)
                    let shape = RoundedRectangle(cornerRadius: HoyShape.block, style: .continuous)
                    shape.fill(isOn ? color : .clear)
                        .overlay {
                            shape.strokeBorder(CenitColor.secondaryLabel, style: StrokeStyle(lineWidth: CenitStroke.outline, dash: HoyTrimRow.dash)).opacity(isOn ? 0 : 1)
                        }
                        .frame(width: HoyTrimRow.block.width, height: HoyTrimRow.block.height)
                        .scaleEffect(isOn ? 1 : CenitShrink.standard)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: shown.name))
        .accessibilityValue(Text(verbatim: [String(localized: "\(kept?.workingSetCount ?? 0) de \(original.workingSetCount) series"), reason]
            .compactMap(\.self).joined(separator: ", ")))
    }
}

/// Los minutos en una barra que se arrastra: hay un tope por cada serie. Con menos equipo no llega hasta el final.
struct HoyMinutesBar: View {
    @Binding var chosen: Int
    /// Lo que dura cada opción, de la más corta a la completa.
    let minutes: [Int]
    let from: Int
    let to: Int
    let color: Color
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private func share(_ value: Int) -> CGFloat { to > from ? min(1, max(0, CGFloat(value - from) / CGFloat(to - from))) : 1 }

    var body: some View {
        GeometryReader { proxy in
            let height = HoyTimeBar.height, reach = proxy.size.width - height
            let now = minutes.indices.contains(chosen) ? minutes[chosen] : to
            ZStack(alignment: .leading) {
                Capsule().fill(CenitColor.fill)
                ForEach(minutes.indices, id: \.self) { index in
                    Circle().fill(CenitColor.tertiaryLabel).frame(width: CenitSpacing.inline, height: CenitSpacing.inline)
                        .position(x: height / 2 + reach * share(minutes[index]), y: height / 2)
                }
                Capsule().fill(color).frame(width: height + reach * share(now))
                    .overlay(alignment: .trailing) {
                        Capsule().fill(CenitColor.background).frame(width: HoyTimeBar.handle.width, height: HoyTimeBar.handle.height)
                            .padding(.trailing, (height - HoyTimeBar.handle.width) / 2)
                    }
            }
            .contentShape(Capsule())
            .gesture(
                DragGesture(minimumDistance: 0).onChanged { value in
                    let wanted = (value.location.x - height / 2) / max(reach, 1)
                    guard let next = minutes.indices.min(by: { abs(share(minutes[$0]) - wanted) < abs(share(minutes[$1]) - wanted) }), next != chosen else { return }
                    withAnimation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)) { chosen = next }
                }
            )
        }
        .frame(height: HoyTimeBar.height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Tiempo disponible"))
        .accessibilityValue(Text("\(minutes.indices.contains(chosen) ? minutes[chosen] : to) min"))
        .accessibilityAdjustableAction { direction in
            chosen = min(minutes.count - 1, max(0, chosen + (direction == .increment ? 1 : -1)))
        }
        .accessibilityIdentifier("inicio.tiempo")
    }
}

// MARK: - Series: de dónde sale cada número

/// Las series de la semana por músculo, con el ejercicio y el día de donde sale cada una.
struct HoySeries {
    struct Source: Identifiable {
        var id: String
        var name: String
        var day: Date
        var sets: Double
        var isDone: Bool
        /// Lo que vale cada serie: 1 si el ejercicio lo trabaja, ½ si solo ayuda.
        var share = 1.0
        /// Cuántas series son, sin partirlas.
        var pieces: Int { Int((sets / share).rounded()) }
    }

    struct Row: Identifiable {
        var region: MuscleRegion
        var sources: [Source] = []
        /// Está en semana ligera: que haga menos es a propósito.
        var rests = false
        var id: String { region.rawValue }
        var done: Double { sources.filter(\.isDone).reduce(0) { $0 + $1.sets } }
        var ahead: Double { sources.filter { !$0.isDone }.reduce(0) { $0 + $1.sets } }
        var total: Double { done + ahead }
    }

    var goal: Int
    var byVolume: [Row] { rows.filter { $0.total > 0 }.reversed() }

    /// Del que menos lleva al que más.
    var rows: [Row]
    /// Series, sin repetir la que ayuda a otro músculo.
    var done: Int
    var ahead: Int
    var first: Date?
    var last: Date?
    /// Las series de cada día, sin repetir: suman lo mismo que `done` y `ahead`.
    var days: [Date: Day] = [:]

    struct Day: Equatable {
        var done = 0
        var ahead = 0
    }

    func isShort(_ row: Row) -> Bool { row.total < Double(goal) && !row.rests }
    var short: [Row] { rows.filter(isShort) }

    /// La raya del mínimo queda a la mitad o antes: la escala llega al músculo más alto, con 20 de mínimo.
    var reach: Double { max(Double(goal) * 2, rows.map(\.total).max() ?? 0) }

    /// El resumen de un músculo: lo hecho, lo que suma tu plan y lo que falta.
    func summary(_ row: Row) -> String {
        var parts = [row.sources.isEmpty ? String(localized: "Nada esta semana.") : String(localized: "Llevas \(Self.exact(row.done)).")]
        if row.ahead > 0 { parts.append(String(localized: "Con tu plan, \(Self.exact(row.total)).")) }
        let missing = Double(goal) - row.total
        if row.rests, missing > 0 {
            parts.append(String(localized: "Está en semana ligera: hacer menos es el plan."))
        } else if missing > 0 {
            let text = Self.exact(missing)
            parts.append(missing > 1 ? String(localized: "Faltan \(text).") : String(localized: "Falta \(text)."))
        } else if row.done >= Double(goal) {
            parts.append(String(localized: "Ya pasaste el mínimo."))
        }
        return parts.joined(separator: " ")
    }
    /// «8½»: en el detalle, lo exacto.
    static func exact(_ value: Double) -> String {
        let whole = Int(value)
        return value > Double(whole) ? (whole > 0 ? whole.formatted() : "") + "½" : whole.formatted()
    }
}

extension Exercise {
    /// **La única cuenta de series de la app**: cada serie suma 1 al músculo principal y ½ a los que ayudan. Un grupo
    /// no se cuenta dos veces; el cardio y los estiramientos no cuentan series.
    var seriesShares: [MuscleRegion: Double] {
        guard let main = muscle.region, !LibraryCatalog.mobilityKeys.contains(key) else { return [:] }
        var shares = [main: 1.0]
        for region in secondaryMuscles.compactMap(\.region) where shares[region] == nil { shares[region] = 0.5 }
        return shares
    }
}

extension TrainingWeekData {
    /// Las series de la semana por músculo, con la cuenta de `Exercise.seriesShares`.
    /// - Parameter light: los ejercicios que hoy están en semana ligera.
    func series(light: Set<String>) -> HoySeries {
        let calendar = WeekPlan.calendar
        var rows = Dictionary(uniqueKeysWithValues: MuscleRegion.allCases.map { ($0, HoySeries.Row(region: $0)) })
        func add(_ exercise: Exercise, day: Date, sets: Int, isDone: Bool) {
            // Un ejercicio de cardio no cuenta series; un grupo no se suma dos veces por la misma serie.
            guard sets > 0 else { return }
            for (region, share) in exercise.seriesShares {
                let id = "\(region.rawValue)|\(exercise.key)|\(day.timeIntervalSince1970)|\(isDone)"
                let amount = Double(sets) * share
                if let index = rows[region]?.sources.firstIndex(where: { $0.id == id }) {
                    rows[region]?.sources[index].sets += amount
                } else {
                    rows[region]?.sources.append(.init(id: id, name: exercise.localizedName, day: day, sets: amount, isDone: isDone, share: share))
                }
            }
        }
        var done = 0, ahead = 0, days: [Date: HoySeries.Day] = [:]
        let start = week.first.map { calendar.startOfDay(for: $0) } ?? now
        for workout in finished where workout.startedAt >= start {
            for set in workout.sortedSets where set.kind.isWorking {
                guard let exercise = set.exercise, !exercise.seriesShares.isEmpty else { continue }
                done += 1
                days[calendar.startOfDay(for: workout.startedAt), default: .init()].done += 1
                add(exercise, day: calendar.startOfDay(for: workout.startedAt), sets: 1, isDone: true)
            }
        }
        for (weekday, routine) in pendingRoutines {
            let day = week.first { WeekPlan.mondayBasedWeekday($0) == weekday }.map { calendar.startOfDay(for: $0) } ?? now
            for item in routine.sortedItems {
                guard let exercise = item.exercise, !exercise.seriesShares.isEmpty else { continue }
                let isLight = light.contains(exercise.key)
                let sets = isLight ? max(1, item.workingSetCount - 1) : item.workingSetCount
                ahead += sets
                days[day, default: .init()].ahead += sets
                add(exercise, day: day, sets: sets, isDone: false)
                if isLight, let region = exercise.muscle.region { rows[region]?.rests = true }
            }
        }
        return HoySeries(goal: goals.setsPerMuscle,
                         rows: rows.values.sorted { ($0.total, $0.region.localizedName) < ($1.total, $1.region.localizedName) },
                         done: done, ahead: ahead, first: week.first, last: week.last, days: days)
    }
}

/// La hoja Series por dentro: tres números, cuánto vale cada serie y los músculos con la raya del mínimo. Al abrir uno, de
/// qué ejercicio y de qué día sale cada serie.
struct HoySeriesPanel: View {
    var ordered: [HoySeries.Row] { series.byVolume }
    let series: HoySeries
    let now: Date
    @State private var open: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    /// El cuadrito de una serie y lo que hay entre uno y otro.
    static let piece = CGSize(width: 10, height: 15)
    static let pieceGap: CGFloat = 3
    /// Con más series que estas en un renglón, basta el número.
    static let maxPieces = 8
    static let key = CGSize(width: 6, height: 6)

    private let detailOnly: HoySeries.Row?

    init(series: HoySeries, now: Date, detailOnly: HoySeries.Row? = nil) {
        self.detailOnly = detailOnly
        self.series = series
        self.now = now
        _open = State(initialValue: series.short.first { $0.ahead > 0 }?.id)
    }

    var body: some View {
        if let detailOnly { detail(detailOnly) } else { panel }
    }

    private var panel: some View {
        VStack(alignment: .leading, spacing: HoyRhythm.neighbor) {
            let numbers = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: CenitSpacing.item))
                : AnyLayout(HStackLayout(alignment: .top, spacing: CenitSpacing.group))
            numbers {
                number(series.done, Text("hechas")) { Capsule().fill(HoyMuscleRow.color).frame(width: Self.key.width, height: Self.key.height) }
                number(series.ahead, Text("por hacer")) { Capsule().fill(HoyMuscleRow.ahead).frame(width: Self.key.width, height: Self.key.height) }
                number(series.goal, Text("mínimo por músculo")) {
                    Rectangle().fill(CenitColor.label).frame(width: BalanceBars.tick, height: Self.key.height * 2)
                }
            }
            let values = typeSize >= .xxLarge ? AnyLayout(VStackLayout(alignment: .leading, spacing: CenitSpacing.inline))
                : AnyLayout(HStackLayout(spacing: CenitSpacing.group))
            values {
                value(1, Text("lo trabaja, cuenta 1"))
                value(0.5, Text("solo ayuda, cuenta ½"))
            }
            VStack(spacing: 0) {
                ForEach(ordered) { row in
                    CenitSeparator()
                    muscle(row)
                }
            }
            Text("Los estudios recomiendan al menos \(series.goal) por músculo a la semana. No hay un máximo probado.")
                .cenitText(.meta).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func number(_ value: Int, _ title: Text, @ViewBuilder mark: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.line) {
            Text(verbatim: value.formatted()).cenitFont(.sectionTitle, numeric: true)
            HStack(spacing: CenitSpacing.inline) {
                mark()
                title.cenitText(.meta).fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func value(_ share: Double, _ title: Text) -> some View {
        HStack(spacing: CenitSpacing.inline) {
            piece(HoyMuscleRow.color, share: share)
            title.cenitText(.meta).fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    /// Una serie: lleno si el ejercicio trabaja el músculo, a la mitad si solo ayuda.
    private func piece(_ color: Color, share: Double) -> some View {
        Rectangle().fill(CenitColor.fill)
            .overlay(alignment: .leading) { color.frame(width: Self.piece.width * share) }
            .frame(width: Self.piece.width, height: Self.piece.height)
            .clipShape(RoundedRectangle(cornerRadius: Self.pieceGap, style: .continuous))
    }

    private func muscle(_ row: HoySeries.Row) -> some View {
        let isOpen = open == row.id
        return VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion)) { open = isOpen ? nil : row.id }
            } label: {
                HStack(spacing: CenitSpacing.item) {
                    HoyMuscleRow(row: row, goal: series.goal, reach: series.reach, isShort: series.isShort(row), isOpen: isOpen)
                    Image(systemName: "chevron.down").cenitIcon(.chevron).foregroundStyle(CenitColor.secondaryLabel)
                        .rotationEffect(.degrees(isOpen ? 180 : 0))
                }
                .frame(minHeight: CenitButtonHeight.minTapTarget)
                .contentShape(Rectangle())
            }
            .buttonStyle(.cenitPress)
            .accessibilityHint(isOpen ? Text("Oculta sus ejercicios") : Text("Muestra sus ejercicios"))
            if isOpen { detail(row).padding(.bottom, CenitSpacing.group).transition(.opacity) }
        }
    }

    private func detail(_ row: HoySeries.Row) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.item) {
            ForEach(row.sources) { source in
                let shows = source.pieces <= Self.maxPieces && !typeSize.isAccessibilitySize
                HStack(alignment: .center, spacing: CenitSpacing.item) {
                    let names = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
                        : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: CenitSpacing.inline))
                    names {
                        Text(verbatim: source.name).cenitFont(.supporting).lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                        Text(verbatim: day(source.day)).cenitText(.meta).fixedSize()
                    }
                    Spacer(minLength: 0)
                    if shows {
                        HStack(spacing: Self.pieceGap) {
                            ForEach(0..<source.pieces, id: \.self) { _ in
                                piece(source.isDone ? HoyMuscleRow.color : HoyMuscleRow.ahead, share: source.share)
                            }
                        }
                        .accessibilityHidden(true)
                    }
                    Text(verbatim: HoySeries.exact(source.sets)).cenitFont(.supporting, weight: .semibold, numeric: true).fixedSize()
                }
                .accessibilityElement(children: .combine)
            }
            if !row.sources.isEmpty { CenitSeparator() }
            Text(verbatim: series.summary(row)).cenitFont(.supporting, weight: .semibold).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func day(_ date: Date) -> String {
        WeekPlan.calendar.isDate(date, inSameDayAs: now) ? String(localized: "hoy", comment: "Con lo que toca hoy…")
            : date.formatted(.dateTime.weekday(.wide))
    }
}
