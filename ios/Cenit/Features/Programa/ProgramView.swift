import SwiftUI
import SwiftData
import CenitCore
import CenitDesign

/// Tu programa: el escenario con la luz del día ("Tu programa · nivel", el nombre, "5 de 12 semanas" y la escalera de 12
/// semanas con su número), la semana con sus días y su estado, cómo sube cada levantamiento principal, los ajustes (días,
/// gimnasio, descarga) y Pausar y Terminar. El menú ··· de la barra del sistema pausa, cambia o deja el programa. Con
/// `programID`, la vista previa de un programa que todavía no empieza (desde Explorar), con "Empezar este programa".
struct ProgramView: View {
    /// Nil: el programa activo. Si no, un programa del catálogo.
    var programID: String?
    var onRoutine: ((String) -> Void)? = nil
    var onExplore: () -> Void = {}
    /// Después de empezar un programa desde la vista previa.
    var onStarted: () -> Void = {}
    /// "Gimnasio y discos": abre Gimnasios y discos (Tú).
    var onGyms: () -> Void = {}

    /// La columna del día de la semana en "Semana N".
    static let weekdayColumn: CGFloat = 36
    /// La pastilla de cada sesión de la semana del programa (la de la semana de Entrenar hasta el 3 nov 2026).
    static let pill = CGSize(width: 16, height: 28)
    /// El punto que marca dónde vas en el camino de un levantamiento.
    static let pathKnob: CGFloat = 14
    /// El tramo mínimo del camino, para que se vea aunque vayas al inicio.
    static let pathMinimum: CGFloat = 6
    /// El alto de la escalera de 12 semanas del escenario.
    static let ladderHeight: CGFloat = 120

    @Environment(AppModel.self) private var app
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize
    @Query(sort: \Routine.createdAt) private var routines: [Routine]
    @Query(sort: \Workout.startedAt) private var workouts: [Workout]
    @Query(sort: \DaySwap.createdAt) private var swaps: [DaySwap]
    @Query private var exercises: [Exercise]
    @Query(sort: \Gym.createdAt) private var gyms: [Gym]
    @Query(filter: #Predicate<EnrolledProgram> { $0.endedAt == nil }, sort: \EnrolledProgram.startedAt, order: .reverse)
    private var activePrograms: [EnrolledProgram]

    @State private var confirmsEnd = false
    @State private var restoreFailed = false
    /// Empezar este programa, o cambiar el tuyo por este: se pregunta antes.
    @State private var asksStart = false
    /// «Por qué funciona» de tu programa: su ficha.
    @State private var science: ProgramTarget?
    @State private var sheet: ProgramSheet?
    /// El levantamiento cuyo peso de arranque se cambia.
    @State private var startWeight: ProgramData.RuleRow?

    private var active: EnrolledProgram? { activePrograms.first }

    private var data: ProgramData? {
        if let programID {
            if let active, active.programID == programID, let program = active.program {
                return ProgramData(program: program, mode: .active(active), now: app.now, routines: routines, workouts: workouts,
                                   exercises: exercises, swaps: swaps.map(\.value))
            }
            guard let program = ProgramCatalog.program(programID) else { return nil }
            return ProgramData(program: program, mode: .preview, now: app.now, routines: routines, workouts: workouts,
                               exercises: exercises, swaps: swaps.map(\.value))
        }
        guard let active, let program = active.program else { return nil }
        return ProgramData(program: program, mode: .active(active), now: app.now, routines: routines, workouts: workouts,
                           exercises: exercises, swaps: swaps.map(\.value))
    }

    var body: some View {
        Group {
            if let data {
                content(data)
            } else {
                // La receta de estado vacío: lo que pasa y qué hacer, sin la vista del sistema.
                VStack(spacing: 0) {
                    CenitPushedHeader(Text("Tu programa"), backLabel: Text("Atrás"), onBack: { dismiss() })
                    CenitEmptyState(systemImage: "chart.bar.xaxis", title: Text("Sin programa activo"),
                                    message: Text("Elige uno y Curlift te sube el peso semana a semana"),
                                    action: Text("Explorar programas"), onAction: onExplore)
                        .frame(maxHeight: .infinity)
                }
                .padding(.horizontal, CenitSpacing.screenMargin)
            }
        }
        .cenitBalancedEdges()
        .cenitStagePage()
        .foregroundStyle(CenitColor.label)
        .ownHeader()
        .alert("No se pudo guardar tu último cambio.", isPresented: $restoreFailed) {
            Button("Listo") { restoreFailed = false }
        }
        .sheet(item: $sheet) { sheet in
            if let data { ProgramSettingsSheet(sheet: sheet, data: data) }
        }
        // Dejar el programa se pregunta en una hoja de Cénit (sistema §5, Confirmación); el que cancela se dice como acción.
        .cenitConfirm(isPresented: $confirmsEnd, title: Text("¿Dejar el programa?"),
                      message: Text("Tus rutinas y tu historial se quedan"), confirm: Text("Dejar el programa"),
                      cancel: Text("Seguir con el programa")) { endProgram() }
        .sheet(item: $startWeight) { row in
            if let enrolled = data?.enrolled { StartWeightSheet(row: row, enrolled: enrolled) }
        }
        .navigationDestination(item: $science) { target in
            ProgramFichaView(program: target.program, atScience: true, onActive: { science = nil }, onStarted: {})
        }
    }

    private var width: CGFloat { sizeClass == .regular ? RoutinesView.regularWidth : .infinity }

    /// Pausar, cambiar o dejar el programa.
    private func menu(_ enrolled: EnrolledProgram) -> some View {
        Menu {
            if enrolled.pausedAt == nil {
                Button { ProgramStore.setPaused(true, enrolled, context: context, now: app.now) } label: {
                    Label("Pausar el programa", systemImage: "pause")
                }
            } else {
                Button { ProgramStore.setPaused(false, enrolled, context: context, now: app.now) } label: {
                    Label("Reanudar el programa", systemImage: "play")
                }
            }
            Button { onExplore() } label: { Label("Cambiar de programa", systemImage: CenitSymbol.replace) }
            Button(role: .destructive) { confirmsEnd = true } label: { Label("Dejar el programa", systemImage: CenitSymbol.leave) }
        } label: {
            Label { Text("Más opciones del programa") } icon: { Image(systemName: "ellipsis") }
        }
        .buttonStyle(.cenitRound())
    }

    private func content(_ data: ProgramData) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: CenitStage<EmptyView>.blockGap - CenitStage<EmptyView>.bottomPadding) {
                    CenitStage(weekday: WeekPlan.mondayBasedWeekday(app.now)) {
                        VStack(alignment: .leading, spacing: CenitSpacing.headerGap) {
                            // El encabezado de toda pantalla empujada (sistema §5); lo de "···", en su botón redondo.
                            CenitPushedHeader(Text(data.name), subtitle: Text(data.stageKicker), backLabel: Text("Atrás"),
                                              onBack: { dismiss() }) {
                                if let enrolled = data.enrolled { menu(enrolled) }
                            }
                            stage(data)
                        }
                            .padding(.horizontal, CenitSpacing.screenMargin)
                            .frame(maxWidth: width)
                            .frame(maxWidth: .infinity)
                    }
                    VStack(alignment: .leading, spacing: CenitStage<EmptyView>.blockGap) {
                        week(data)
                        rules(data)
                        // Los programas que ya no se ofrecen no tienen ficha.
                        if data.isActive, ProgramGuide.guide(data.program.id) != nil {
                            Button { science = ProgramCatalog.program(data.program.id).map { ProgramTarget(program: $0, atScience: true) } } label: {
                                RecorridoScience(type: data.program.recorridoType)
                                    .padding(.vertical, CenitSpacing.item)
                                    .cenitRaisedCard()
                            }
                            .buttonStyle(.cenitPress)
                            .accessibilityIdentifier("programa.ciencia")
                        }
                        if data.isActive {
                            settings(data)
                            actions(data)
                        }
                        Color.clear.frame(height: CenitStroke.outline).id("fondo")
                    }
                    .padding(.horizontal, CenitSpacing.screenMargin)
                    .frame(maxWidth: width)
                    .frame(maxWidth: .infinity)
                }
                .padding(.bottom, CenitSpacing.screenBottom)
            }
            .scrollIndicators(.hidden)
            .defaultScrollAnchor(DemoClock.scrollTarget == "fondo" ? .bottom : .top)
            .task { if DemoClock.scrollTarget == "fondo" { proxy.scrollTo("fondo", anchor: .bottom) } }
        }
    }

    // MARK: El escenario

    private func stage(_ data: ProgramData) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.stack) {
            // El nombre y el tipo van en el encabezado de la pantalla.
            VStack(alignment: .leading, spacing: CenitSpacing.item) {
                HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.inline) {
                    Text(verbatim: "\(data.isActive ? data.status.currentWeek : data.program.weeksCount)")
                        .cenitFont(.stageNumber)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    Text(data.isActive ? String(localized: "de \(data.program.weeksCount) semanas") : String(localized: "semanas"))
                        .cenitFont(.bodyText, numeric: true)
                        .foregroundStyle(CenitColor.secondaryLabel)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(data.pathAccessibility))
                CenitLadder(steps: data.ladder, height: Self.ladderHeight, gap: CenitSpacing.inline, radius: CenitRadius.tight,
                            currentStroke: CenitStroke.now, numbers: true)
                    .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                TrainingSummaryText(data.isActive ? data.ladderSentence(long: true) : data.summary)
                    .cenitText(.supporting)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !data.isActive, let projection = ProgramPreview.make(data.program, history: data.history, exercises: data.exercises) {
                DisclosureGroup("Cómo se estima") {
                    Text(projection.accessibility).cenitText(.supporting)
                    Text("La proyección usa las cargas del programa. El resultado depende de las series que completes.")
                        .cenitText(.meta)
                }
                .cenitFont(.supporting)
            } else if let next = data.today, !next.isScheduledToday, data.isActive {
                Text("Sigue · \(data.dayName(next.day))").cenitText(.supporting)
            }
            primaryButton(data)
        }
        .padding(.top, CenitSpacing.item)
    }

    @ViewBuilder
    private func primaryButton(_ data: ProgramData) -> some View {
        if !data.isActive {
            Text("No es para embarazo o posparto, lesión o dolor, enfermedad o cirugía reciente, menores de 18 años ni personas de 65 o más. Si es tu caso, pide tu plan a un profesional de la salud.")
                .cenitText(.meta)
                .fixedSize(horizontal: false, vertical: true)
            Button { asksStart = true } label: {
                Text(activePrograms.isEmpty ? "Empezar este programa" : "Cambiar a este programa")
            }
            .buttonStyle(.cenitCapsule(.primary, size: .primary, fullWidth: true, wraps: true))
            // En el botón: en iOS 26 la pregunta sale como globo y apunta a lo que la abrió.
            .modifier(ProgramStartQuestion(program: data.program, isPresented: $asksStart, onStarted: onStarted))
        } else if let enrolled = data.enrolled, enrolled.pausedAt != nil {
            Button("Reanudar el programa") { ProgramStore.setPaused(false, enrolled, context: context, now: app.now) }
                .buttonStyle(.cenitCapsule(.primary, size: .primary, fullWidth: true, wraps: true))
        } else if data.status.isFinished {
            Button("Explorar programas") { onExplore() }
                .buttonStyle(.cenitCapsule(.primary, size: .primary, fullWidth: true, wraps: true))
        } else if let routine = data.nextRoutine, data.today?.isScheduledToday == true {
            Button {
                app.start(routine, context: context)
            } label: {
                Label { Text("Empezar \(routine.localizedName)") } icon: { Image(systemName: "play.fill").cenitFont(.chartLabel) }
            }
            .buttonStyle(.cenitCapsule(.primary, size: .primary, fullWidth: true, wraps: true))
        }
    }

    // MARK: La semana

    private func week(_ data: ProgramData) -> some View {
        let rows = data.weekRows
        return CenitSection(Text(data.isActive ? String(localized: "Semana \(data.status.currentWeek)") : String(localized: "Cada semana")), icon: "calendar") {
            VStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                    if index > 0 { RowSeparator() }
                    if let enrolled = data.enrolled, row.routineKey == nil {
                        Button {
                            restoreFailed = !ProgramStore.restoreRoutine(dayID: row.id, enrolled, context: context, now: app.now)
                        } label: { weekRow(row) }
                        .buttonStyle(.cenitPress)
                    } else if let onRoutine, let key = row.routineKey, routines.contains(where: { $0.key == key }) {
                        Button { onRoutine(key) } label: { weekRow(row) }
                            .buttonStyle(.cenitPress)
                    } else {
                        weekRow(row)
                    }
                }
            }
            .padding(.vertical, CenitSpacing.inline)
            .cenitRaisedCard()
        } trailing: {
            if data.isActive {
                // Un número dice de qué es: "2 de 3 sesiones", en femenino como "Hecha" de cada fila.
                Text("\(rows.filter { $0.state == .done }.count) de \(rows.count) sesiones")
                    .cenitText(.supporting, numeric: true)
            }
        }
    }

    private func weekRow(_ row: ProgramData.WeekRow) -> some View {
        let pill = RoundedRectangle(cornerRadius: CenitRadius.tight, style: .continuous)
        // Con letra muy grande el día no cabe en su columna fija: va arriba, con su pastilla.
        let large = typeSize.isAccessibilitySize
        return CenitAdaptiveRow {
            HStack(spacing: CenitSpacing.group) {
                // Hoy se marca una vez: el contorno entero de su pastilla. El día solo sube a la etiqueta, sin negrita.
                Text(row.weekday.map(ProgramData.shortWeekday) ?? "–")
                    .cenitFont(.supporting, weight: .medium)
                    .foregroundStyle(row.state == .today ? CenitColor.label : CenitColor.secondaryLabel)
                    .fixedSize()
                    .frame(minWidth: large ? nil : Self.weekdayColumn, alignment: .leading)
                ZStack {
                    switch row.state {
                    case .done: pill.fill(row.type.color)
                    case .today, .next: pill.strokeBorder(row.type.color, lineWidth: CenitStroke.todayPill)
                    case .pending, .missing: pill.fill(row.type.planned)
                    }
                }
                .frame(width: Self.pill.width, height: Self.pill.height)
            }
            VStack(alignment: .leading, spacing: CenitSpacing.line) {
                Text(row.name).cenitFont(.rowTitle)
                TrainingSummaryText(row.detail).cenitText(.meta, numeric: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            // Lo pendiente dice su día, que ya está en la columna de la izquierda: no se repite. "Hoy" va en la etiqueta,
            // no en el color de la rutina (el ámbar es del sol; el color nombra, no marca).
            if row.state != .pending {
                Text(row.stateText)
                    .cenitFont(.meta, weight: .semibold)
                    .foregroundStyle(row.state == .today ? CenitColor.label : CenitColor.secondaryLabel)
            }
        }
        .padding(.horizontal, CenitSpacing.rowInset)
        .padding(.vertical, large ? CenitSpacing.item : 0)
        .frame(minHeight: CenitButtonHeight.row)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    // MARK: Cómo sube

    @ViewBuilder
    private func rules(_ data: ProgramData) -> some View {
        let rows = data.ruleRows
        if !rows.isEmpty {
            CenitSection(Text("Cómo sube"), subtitle: Text(rulesCaption(rows, data: data)), icon: "arrow.up.right") {
                VStack(spacing: 0) {
                    ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                        if index > 0 { CenitSeparator() }
                        if data.isActive, row.isStart {
                            Button { startWeight = row } label: { liftRow(row) }
                                .buttonStyle(.cenitPress)
                                .accessibilityHint(Text("Cambiar el peso para empezar"))
                        } else {
                            liftRow(row)
                        }
                    }
                }
                .padding(.horizontal, CenitSpacing.rowInset)
                .padding(.vertical, CenitSpacing.inline)
                .cenitRaisedCard()
            }
        }
    }

    /// Lo de arriba de "Cómo sube". Con pesos sugeridos (nunca los has hecho), que se pueden cambiar y que después de la
    /// primera sesión los sube Cénit.
    private func rulesCaption(_ rows: [ProgramData.RuleRow], data: ProgramData) -> String {
        if rows.contains(where: \.suggestsStart) {
            return data.isActive
                ? String(localized: "Pesos para empezar: toca uno para cambiarlo si no te queda. Después de tu primera sesión, Curlift los sube por ti.")
                : String(localized: "Pesos para empezar, solo una sugerencia: los cambias al empezar. Después de tu primera sesión, Curlift los sube por ti.")
        }
        return rows.contains { $0.path != nil }
            ? String(localized: "De donde empezaste a donde terminas en la semana \(data.program.weeksCount).")
            : String(localized: "Lo que sigue en cada levantamiento y su regla.")
    }

    /// "Entrenas L · X · V. Tus otras rutinas siguen en sus días. Los pesos de inicio son una sugerencia: cámbialos en Cómo sube."
    static func startMessage(_ data: ProgramData) -> String {
        var parts = [String(localized: "Entrenas \(data.trainingDays). Tus otras rutinas siguen en sus días.",
                            comment: "Confirmación de empezar un programa: sus días")]
        if data.hasStartWeights {
            parts.append(String(localized: "Los pesos de inicio son una sugerencia: cámbialos en Cómo sube."))
        }
        return parts.joined(separator: " ")
    }

    private func liftRow(_ row: ProgramData.RuleRow) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.item) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) {
                    Text(row.name).cenitFont(.rowTitle)
                    Spacer(minLength: CenitSpacing.item)
                    liftValue(row)
                }
                VStack(alignment: .leading, spacing: CenitSpacing.line) {
                    Text(row.name).cenitFont(.rowTitle)
                    liftValue(row)
                }
            }
            if let path = row.path {
                // El camino es un dato: lleno en la etiqueta, como la escalera; el color de la rutina no codifica datos.
                GeometryReader { proxy in
                    let x = proxy.size.width * path.fraction
                    ZStack(alignment: .leading) {
                        Capsule().fill(CenitColor.Ladder.track.color)
                        Capsule().fill(CenitColor.label).frame(width: max(Self.pathMinimum, x))
                        Circle()
                            .fill(CenitColor.Stage.page.color)
                            .overlay { Circle().strokeBorder(CenitColor.label, lineWidth: CenitStroke.curve) }
                            .frame(width: Self.pathKnob, height: Self.pathKnob)
                            .offset(x: min(max(0, x - Self.pathKnob / 2), proxy.size.width - Self.pathKnob))
                    }
                }
                .frame(height: Self.pathKnob)
                .accessibilityHidden(true)
            }
            // Lo marcado de la regla en la etiqueta (las líneas de apoyo no llevan el color de la rutina).
            Text(row.ruleStyled.map { SessionText.tinted($0, CenitColor.label) } ?? AttributedString(row.rule))
                .cenitText(.meta)
                .fixedSize(horizontal: false, vertical: true)
        }
        .cenitListRow()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(row.path.map { path in
            String(localized: "\(row.accessibility) De \(MassText.number(path.start)) a \(MassText.number(path.end)).")
        } ?? row.accessibility))
    }

    @ViewBuilder
    private func liftValue(_ row: ProgramData.RuleRow) -> some View {
        if let path = row.path {
            Text("\(MassText.number(path.start)) → \(Text(MassText.string(path.end)).foregroundStyle(CenitColor.label).fontWeight(.bold))")
                .cenitText(.supporting, numeric: true)
        } else {
            HStack(spacing: CenitSpacing.inline) {
                if row.isStart, !row.suggestsStart {
                    Text("Elige el peso").cenitText(.supporting)
                } else {
                    Text("\(Text(MassText.number(row.next)).foregroundStyle(CenitColor.label).fontWeight(.bold)) \(row.unit)")
                        .cenitText(.supporting, numeric: true)
                }
                if row.isStart, data?.isActive == true {
                    Image(systemName: "pencil").cenitIcon(.chevron).foregroundStyle(CenitColor.tertiaryLabel)
                        .accessibilityHidden(true)
                }
            }
        }
    }

    // MARK: Ajustes

    private func settings(_ data: ProgramData) -> some View {
        CenitSection(Text("Ajustes"), icon: "slider.horizontal.3") {
            CenitRowGroup {
                CenitListRow(Text("Días de entrenamiento"),
                             value: Text(data.trainingDays).accessibilityLabel(Text(data.spokenTrainingDays))) { sheet = .days }
                CenitListRow(Text("Gimnasio y discos"),
                             value: Text((gyms.first(where: \.isActive) ?? gyms.first)?.name ?? String(localized: "Discos estándar")),
                             action: onGyms)
                CenitListRow(Text("Descarga"), value: Text(data.deloadValue)) { sheet = .deload }
            }
        }
    }

    // MARK: Pausar y Terminar

    /// Pausar y Dejar el programa, lado a lado; si no caben (letra grande), uno sobre otro. "Dejar el programa" se llama
    /// igual que en el menú ··· y en la pregunta (antes "Terminar").
    private func actions(_ data: ProgramData) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: CenitSpacing.item) { actionButtons(data) }
            VStack(spacing: CenitSpacing.item) { actionButtons(data) }
        }
    }

    @ViewBuilder
    private func actionButtons(_ data: ProgramData) -> some View {
        if let enrolled = data.enrolled {
            actionButton(enrolled.pausedAt == nil ? Text("Pausar") : Text("Reanudar"), destructive: false) {
                ProgramStore.setPaused(enrolled.pausedAt == nil, enrolled, context: context, now: app.now)
            }
        }
        actionButton(Text("Dejar el programa"), destructive: true) { confirmsEnd = true }
    }

    private func actionButton(_ title: Text, destructive: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            title.cenitFont(.button)
                .foregroundStyle(destructive ? CenitColor.destructive : CenitColor.label)
                .lineLimit(2).multilineTextAlignment(.center)
                .padding(.horizontal, CenitSpacing.controlPadding)
                .frame(maxWidth: .infinity, minHeight: CenitButtonHeight.primary)
                .cenitRaisedCapsule()
                .contentShape(Capsule())
        }
        .buttonStyle(.cenitPress)
    }

    // MARK: Acciones

    private func endProgram() {
        guard let enrolled = data?.enrolled else { return }
        ProgramStore.end(enrolled, context: context, now: app.now)
        dismiss()
    }
}

/// Las hojas de Ajustes del programa.
enum ProgramSheet: String, Identifiable {
    case days, deload
    var id: String { rawValue }
}

/// Días de entrenamiento (un día de la semana por día del programa) y Descarga (la fija y la detectada).
struct ProgramSettingsSheet: View {
    let sheet: ProgramSheet
    let data: ProgramData

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var removedDay: Text?

    /// El punto del tipo junto a cada día.
    static let dotDiameter: CGFloat = 10

    var body: some View {
        let title = sheet == .days ? Text("Días de entrenamiento") : Text("Descarga")
        CenitSheetScreen(title, background: CenitColor.background, pinned: true) {
            HoySheetClose { dismiss() }
        } content: {
            switch sheet {
            case .days: days
            case .deload: deload
            }
        } footer: { EmptyView() }
        .alert("Días de entrenamiento", isPresented: Binding(get: { removedDay != nil }, set: { if !$0 { removedDay = nil } })) {
            Button("Listo") { removedDay = nil }
        } message: { removedDay }
    }

    private var days: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            Text(data.trainingDays).cenitText(.supporting).accessibilityLabel(Text(data.spokenTrainingDays))
            ForEach(data.program.days) { day in
                CenitAdaptiveRow {
                    HStack(spacing: CenitSpacing.group) {
                        TypeDot(ProgramData.type(of: day), filled: true, diameter: Self.dotDiameter)
                        Text(data.dayName(day)).cenitFont(.bodyText).frame(maxWidth: .infinity, alignment: .leading)
                    }
                    let saved = data.enrolled?.sortedDays.first { $0.dayID == day.id }
                    Picker(selection: Binding(get: { saved?.preferredWeekday ?? 0 }, set: { weekday in
                        if weekday > 0, let enrolled = data.enrolled {
                            let lost = ProgramStore.setWeekday(weekday, dayID: day.id, enrolled, context: context)
                            if !lost.isEmpty {
                                let names = lost.formatted(.list(type: .and))
                                removedDay = Text("El \(RoutineDays.spoken([weekday])) ya no está en el calendario de \(names).")
                            }
                        }
                    })) {
                        if saved?.preferredWeekday == nil { Text("Sin día").tag(0).disabled(true) }
                        ForEach(1...7, id: \.self) { weekday in Text(ProgramData.weekdayName(weekday)).tag(weekday) }
                    } label: {
                        Text(data.dayName(day))
                    }
                    .pickerStyle(.menu)
                    .disabled(data.routine(of: day) == nil || !data.routines.contains { $0.key == saved?.routineKey })
                    .tint(CenitColor.label)
                }
            }
        }
    }

    @ViewBuilder
    private var deload: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            Text(data.deloadValue).cenitText(.supporting)
            Text("Esa semana haces el 60 % de las series con un 10 % menos de peso.")
                .cenitText(.supporting)
                .fixedSize(horizontal: false, vertical: true)
            if let suggestion = data.deloadSuggestion, let enrolled = data.enrolled {
                VStack(alignment: .leading, spacing: CenitSpacing.item) {
                    Text("Te proponemos descargar esta semana").cenitFont(.rowTitle)
                    Text(data.deloadReason(suggestion))
                        .cenitText(.supporting)
                        .fixedSize(horizontal: false, vertical: true)
                    Button("Descargar esta semana") {
                        ProgramStore.acceptDeload(week: data.status.currentWeek, enrolled, context: context)
                        dismiss()
                    }
                    .buttonStyle(.cenitCapsule(.primary, size: .primary, fullWidth: true, wraps: true))
                }
            } else {
                Text("Por ahora no hace falta otra: tu fuerza sigue subiendo.")
                    .cenitText(.supporting)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// Cambiar el peso de arranque de un levantamiento que nunca has hecho: el sugerido, con − y + del paso del equipo.
struct StartWeightSheet: View {
    let row: ProgramData.RuleRow
    let enrolled: EnrolledProgram

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var weight: Double

    init(row: ProgramData.RuleRow, enrolled: EnrolledProgram) {
        self.row = row
        self.enrolled = enrolled
        // Por porcentaje (5/3/1) se cambia el Training Max, no la serie de hoy.
        _weight = State(initialValue: enrolled.trainingMaxes[row.id] ?? row.next)
    }

    var body: some View {
        CenitSheetScreen(Text(row.name), background: CenitColor.background, pinned: true) {
            HoySheetClose { dismiss() }
        } content: {
            Text("Elige un peso con el que hagas todas las reps con buena técnica. Mejor de menos que de más: Curlift sube desde ahí.")
                .cenitText(.supporting)
            HStack(spacing: CenitSpacing.group) {
                RoundIconButton(Text("Menos"), systemImage: "minus") { weight = max(0, weight - row.step) }
                Text(verbatim: MassText.string(weight))
                    .cenitFont(.dataNumber)
                    .contentTransition(.numericText())
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel(Text(MassText.string(weight)))
                RoundIconButton(Text("Más"), systemImage: "plus") { weight += row.step }
            }
            .accessibilityElement(children: .contain)
        } footer: {
            Button("Guardar") {
                ProgramStore.setStartWeight(weight, exerciseKey: row.id, enrolled, context: context)
                dismiss()
            }
            .buttonStyle(.cenitCapsule(.primary, size: .primary, fullWidth: true, wraps: true))
        }
    }
}
