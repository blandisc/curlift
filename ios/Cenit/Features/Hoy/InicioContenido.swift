import SwiftUI
import SwiftData
import CenitCore
import CenitDesign

// Lo que hay adentro de cada hoja del Inicio. El movimiento está en `InicioCrece`; aquí solo se dice qué lleva y qué comparte con su
// ficha (`HoyShared`). Solo hechos: nada juzga cómo vas.

struct HoyContent: View {
    let stage: HoyStage
    let pane: HoyPane
    let tallest: CGFloat

    var body: some View {
        if case .detail(let detail) = pane.route {
            stage.detailView?(detail)
        } else if let notice = stage.notice, pane.route == .notice {
            HoyNoticeSheet(notice: notice, stage: stage, pane: pane, tallest: tallest)
        } else if let facts = stage.facts {
            switch pane.route {
            case .notice, .detail: EmptyView()
            case .routines: HoyRoutinesSheet(facts: facts, stage: stage, pane: pane, tallest: tallest)
            case .programs: HoyProgramsSheet(stage: stage, pane: pane, tallest: tallest)
            case .program(let id): if let program = ProgramCatalog.program(id) { HoyProgramSheet(program: program, isYours: facts.programID == id, stage: stage, pane: pane, tallest: tallest) }
            case .routine(let key): if let routine = facts.routine(key) { HoyRoutineSheet(routine: routine, facts: facts, stage: stage, pane: pane, tallest: tallest) }
            case .mark(let id): if let mark = facts.mark(id) { HoyLiftSheet(mark: mark, facts: facts, stage: stage, pane: pane, tallest: tallest) }
            case .marks: HoyLiftsSheet(facts: facts, stage: stage, pane: pane, tallest: tallest)
            case .weight: HoyWeightSheet(weight: facts.weight, facts: facts, stage: stage, pane: pane, tallest: tallest)
            case .week: HoyWeekSheet(facts: facts, stage: stage, pane: pane, tallest: tallest)
            case .series: HoySeriesSheet(facts: facts, stage: stage, pane: pane, tallest: tallest)
            case .history: HoyMonthsSheet(facts: facts, stage: stage, pane: pane, tallest: tallest)
            case .day(let date): HoyDoneSheet(date: date, facts: facts, stage: stage, pane: pane, tallest: tallest)
            }
        }
    }
}

extension HoyPane {
    /// Solo corta cuando el tramo ya llena la hoja incluso con la letra más
    /// chica. Así el resto aumenta el recorrido de la lista, nunca la hoja.
    func firstRows<Row>(_ rows: [Row], tallest: CGFloat, above: CGFloat = 0,
                        minimum: (Row) -> CGFloat = { _ in CenitButtonHeight.minTapTarget }) -> ArraySlice<Row> {
        guard !showsTail else { return rows[...] }
        let title = CenitButtonHeight.roundInRow
        var room = tallest - HoyStageLayer.handleRoom - title - above
        for index in rows.indices {
            room -= minimum(rows[index])
            if room <= 0 { return rows[...index] }
        }
        return rows[...]
    }
}

private extension View {
    func hoyOrigin(_ kind: BentoSheet, in pane: HoyPane) -> some View {
        onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { pane.buttons[kind] = $0 }
    }
}

extension HoyStage {
    func show(_ kind: BentoSheet, from pane: HoyPane) {
        replace(.panel(kind), from: pane, rect: pane.buttons[kind] ?? .zero)
    }

    /// Cierra todo y, ya abajo, hace lo suyo: empezar, ir a otra pantalla, crear.
    func finish(_ then: @escaping () -> Void) { closeAll(then: then) }
}

// MARK: - Las piezas de adentro

/// El título de una parte de la hoja.
private struct HoySheetHeading: View {
    let title: String
    var detail: String?
    var isFirst = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.inline) {
            Text(verbatim: title).cenitText(.rowTitle)
            if let detail { Text(verbatim: detail).cenitText(.supporting) }
        }
        .padding(.top, isFirst ? CenitSpacing.inline : CenitSpacing.stack).padding(.bottom, CenitSpacing.inline)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .hoyClears()
    }
}

/// Un renglón de dos lados; con letra enorme, uno abajo del otro.
private struct HoySheetRow<Left: View, Right: View>: View {
    var isFirst = false
    var height: CGFloat = CenitButtonHeight.minTapTarget
    @ViewBuilder let left: Left
    @ViewBuilder let right: Right
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: CenitSpacing.inline)) : AnyLayout(HStackLayout(spacing: CenitSpacing.group))
        VStack(spacing: 0) {
            if !isFirst { CenitSeparator() }
            layout {
                left.frame(maxWidth: .infinity, alignment: .leading)
                right
            }
            .padding(.vertical, CenitSpacing.item)
            .frame(minHeight: height)
        }
        .contentShape(Rectangle())
    }
}

/// El número grande y, a la derecha, lo que cambió.
private struct HoyFigureHead<Side: View>: View {
    let key: String
    let number: String
    let unit: String
    let spoken: String
    let note: Text
    /// La pieza que comparte el renglón de abajo.
    var noteKey: String?
    var noteWords = ""
    @ViewBuilder let side: Side

    var body: some View {
        HStack(alignment: .bottom, spacing: CenitSpacing.group) {
            VStack(alignment: .leading, spacing: 0) {
                HoyShared(key, .number(number, unit, style: .stageNumber)).minimumScaleFactor(CenitShrink.number)
                if let noteKey {
                    HoyShared(noteKey, HoyWords(text: noteWords, style: .supporting, weight: .regular, ink: CenitColor.secondaryLabel))
                } else { note.cenitText(.supporting, numeric: true).hoyClears() }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: spoken))
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 0) { side }.accessibilityElement(children: .combine)
        }
        .lineLimit(1)
        .padding(.top, CenitSpacing.item)
    }
}

private struct HoyCup: View {
    var body: some View { Image(systemName: "trophy.fill").cenitIcon(.chevron).accessibilityHidden(true) }
}

private struct HoyChevron: View {
    var body: some View { Image(systemName: "chevron.right").cenitIcon(.chevron).foregroundStyle(CenitColor.secondaryLabel).accessibilityHidden(true) }
}

/// La raya del color de la rutina: viene de su círculo o de su día.
private struct HoyTintBar: View {
    let key: String
    let color: Color
    static let height: CGFloat = 6

    var body: some View {
        HoyShared(key, .figure(HoyFigure(fill: color, radius: Self.height / 2))).frame(height: Self.height).padding(.bottom, CenitSpacing.item)
    }
}

// MARK: - Rutinas y programas

private struct HoyRoutinesSheet: View {
    let facts: HoyFacts
    let stage: HoyStage
    let pane: HoyPane
    let tallest: CGFloat

    @Environment(\.dynamicTypeSize) private var typeSize
    static let circle: CGFloat = 32
    static let bar: CGFloat = 8
    /// El botón de los 35 es una cápsula: la hoja sale con esa esquina.
    private static let pill: CGFloat = 22
    /// Las rayas empiezan donde empiezan los nombres.
    private static let inset: CGFloat = 44
    private static let rowHeight: CGFloat = 62

    var body: some View {
        HoySheet(pane: pane, tallest: tallest, title: String(localized: "Rutinas y programas"), titleKey: "t:routines", isTall: true, hasFoot: false) {} list: {
            if let program = facts.program { yours(program) }
            HStack(alignment: .firstTextBaseline) {
                HoySheetHeading(title: String(localized: "Tus rutinas"), isFirst: facts.program == nil)
                Spacer(minLength: CenitSpacing.item)
                Button { stage.finish { stage.actions.push(.routines) } } label: { Text("Ver todas").cenitText(.supporting, weight: .medium).cenitTouchTarget(text: .supporting) }
                    .buttonStyle(.cenitPress).hoyClears()
            }
            let routines = Self.ordered(facts)
            let first = pane.firstRows(routines, tallest: tallest, minimum: { _ in Self.rowHeight })
            ForEach(Array(first.enumerated()), id: \.element.key) { index, routine in row(routine, isFirst: index == 0) }
            if first.count == routines.count {
                // Rápido y Full body, si no los tienes entre tus rutinas.
                HoyQuickStart(routines: facts.routines, workouts: facts.workouts, onlyMissing: true) { start in stage.finish(start) }
                HStack(spacing: CenitSpacing.item) {
                    CapsuleButton(.secondary, size: .compact, fullWidth: true) { stage.finish(stage.actions.create) } label: { Label("Crear rutina", systemImage: "plus") }
                    CapsuleButton(.secondary, size: .compact, fullWidth: true) { stage.finish(stage.actions.bringPlan) } label: { Label("Importar plan", systemImage: "arrow.down.to.line") }
                }
                .padding(.top, CenitSpacing.group)
                HoySheetHeading(title: String(localized: "Programas"), detail: String(localized: "según lo que necesitas", comment: "Junto al título Programas"))
                HoyCoverRail(stage: stage, board: pane.list)
                CapsuleButton(.secondary, size: .compact, fullWidth: true) { stage.open(.programs, from: pane.list, tile: "programs") } label: { Text("Ver los \(ProgramCatalog.all.count) programas") }
                    .hoyTile("programs", radius: Self.pill)
                    .accessibilityIdentifier("inicio.hoja.programas")
                    .padding(.top, CenitSpacing.rowInset)
            }
        } foot: {}
    }

    private func yours(_ tile: HoyProgress.ProgramTile) -> some View {
        let id = facts.programID ?? "", isListed = ProgramCatalog.program(id) != nil, name = "program:\(id)"
        return Button {
            if isListed { stage.open(.program(id), from: pane.list, tile: name) } else { stage.finish { stage.actions.push(.program(nil)) } }
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: CenitSpacing.group) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Tu programa").cenitText(.meta)
                        HoyShared("pn:\(id)", HoyWords(text: tile.name, style: .cardTitle)).minimumScaleFactor(CenitShrink.tight)
                    }
                    Spacer(minLength: 0)
                    HoyChevron()
                }
                HStack(spacing: CenitSpacing.inline) {
                    ForEach(0..<max(1, tile.weeks), id: \.self) { index in
                        let color = TrainingType.full.color
                        Capsule().fill(color.opacity(CenitAlpha.lift)).overlay(alignment: .leading) {
                            GeometryReader { proxy in Rectangle().fill(color).frame(width: proxy.size.width * (index < tile.week - 1 ? 1 : index == tile.week - 1 ? CenitAlpha.half : 0)) }
                        }
                        .clipShape(Capsule())
                    }
                }
                .frame(height: Self.bar).padding(.top, CenitSpacing.rowInset).padding(.bottom, CenitSpacing.item)
                Text("\(Text("Semana \(tile.week) de \(tile.weeks)").fontWeight(.semibold).foregroundStyle(CenitColor.label)) · \(turn)").cenitText(.supporting, numeric: true)
                    .multilineTextAlignment(.leading)
            }
            .padding(CenitSpacing.cardPadding)
            .background(CenitColor.fill, in: RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.cenitPress)
        .hoyTile(name)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Tu programa: \(tile.name). \(tile.detail)"))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("inicio.hoja.tu-programa")
    }

    /// Qué toca, sin juzgar.
    private var turn: String {
        if facts.inSession, let open = facts.week.first(where: \.isToday), !open.name.isEmpty { return String(localized: "Vas en \(open.name)", comment: "Tu programa: el entrenamiento abierto") }
        if let key = facts.todayKey, let routine = facts.routine(key) { return String(localized: "Hoy toca \(routine.localizedName)", comment: "Tu programa: la rutina de hoy") }
        if let next = facts.next, let routine = facts.routine(next.key) {
            return String(localized: "Sigue \("\(routine.localizedName), \(next.label.lowercased(with: .autoupdatingCurrent))")", comment: "Tu programa: Sigue Pierna, mañana")
        }
        return String(localized: "Semana completa", comment: "Tu programa: ya no queda nada esta semana")
    }

    private func row(_ routine: Routine, isFirst: Bool) -> some View {
        let tile = "routine:\(routine.key)", isToday = facts.todayKey == routine.key
        return Button { stage.open(.routine(routine.key), from: pane.list, tile: tile) } label: {
            VStack(spacing: 0) {
                if !isFirst { CenitSeparator().padding(.leading, Self.inset) }
                HStack(spacing: CenitSpacing.group) {
                    HoyShared("rc:\(routine.key)", .figure(HoyFigure(fill: routine.trainingType.color))).frame(width: Self.circle, height: Self.circle)
                    let stacked = typeSize > .large
                    let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: CenitSpacing.inline)) : AnyLayout(HStackLayout(spacing: CenitSpacing.group))
                    layout {
                        VStack(alignment: .leading, spacing: CenitSpacing.line) {
                            HoyShared("rn:\(routine.key)", HoyWords(text: routine.localizedName, lines: stacked ? nil : 2))
                            TrainingSummaryText(String(localized: "\(routine.sortedItems.count) ejercicios · \(routine.estimatedMinutes) min")).cenitText(.meta, numeric: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        let date = when(routine)
                        if !date.isEmpty {
                            Text(verbatim: date).cenitFont(isToday ? .supporting : .meta, weight: isToday ? .semibold : .regular)
                                .foregroundStyle(isToday ? CenitColor.label : CenitColor.secondaryLabel)
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, CenitSpacing.item)
                    HoyChevron()
                }
                .frame(minHeight: Self.rowHeight)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.cenitPress)
        .hoyTile(tile, radius: CenitRadius.row)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("inicio.hoja.rutina")
    }

    // MARK: Cuándo toca cada una

    private func when(_ routine: Routine) -> String {
        switch Self.turn(routine, facts) {
        case (0, let day?): return day.isToday ? String(localized: "Hoy") : day.date.formatted(.dateTime.weekday(.wide)).sentenceCased
        case (1, let day?):
            return day.isToday ? String(localized: "Hecha hoy", comment: "Una rutina que ya hiciste hoy")
                : String(localized: "Hecha el \(day.date.formatted(.dateTime.weekday(.wide)))", comment: "Una rutina que ya hiciste esta semana: Hecha el lunes")
        default: return ""
        }
    }

    /// 0: toca esta semana; 1: ya la hiciste; 2: sin día.
    @MainActor
    private static func turn(_ routine: Routine, _ facts: HoyFacts) -> (Int, HoyPatchDay?) {
        let mine = facts.week.filter { $0.name == routine.localizedName && !$0.isEmpty }
        if let ahead = mine.first(where: \.isAhead) { return (0, ahead) }
        if let done = mine.last { return (1, done) }
        return (2, nil)
    }

    /// Primero lo de hoy, luego lo que viene, luego lo ya hecho y al final lo que no tiene día.
    @MainActor
    static func ordered(_ facts: HoyFacts) -> [Routine] {
        Routine.ordered(facts.routines).enumerated().map { index, routine -> (key: (Int, Date, Int), routine: Routine) in
            let (rank, day) = turn(routine, facts)
            return ((rank, day?.date ?? .distantFuture, index), routine)
        }
        .sorted { $0.key < $1.key }.map(\.routine)
    }
}

/// Una portada por cada cosa que se puede necesitar.
struct HoyCoverRail: View {
    let stage: HoyStage
    let board: HoyBoard

    static let size = CGSize(width: 148, height: 188)
    static let radius: CGFloat = 20

    var body: some View {
        ScrollView(.horizontal) { // diseño: libre — el carrusel va de orilla a orilla de la hoja, con su propio margen
            HStack(spacing: CenitSpacing.group) {
                ForEach(ProgramNeed.picks, id: \.self) { id in
                    if let program = ProgramCatalog.program(id), let need = ProgramNeed.of(id) { card(program, need) }
                }
            }
            .scrollTargetLayout()
        }
        .scrollIndicators(.hidden)
        .scrollTargetBehavior(.viewAligned)
        .contentMargins(.horizontal, CenitSpacing.stack, for: .scrollContent)
        .padding(.horizontal, -HoyChart.bleed)
        .padding(.top, CenitSpacing.inline)
    }

    private func card(_ program: Program, _ need: ProgramNeed) -> some View {
        let tile = "program:\(program.id)"
        return Button { stage.open(.program(program.id), from: board, tile: tile) } label: {
            ZStack(alignment: .bottomLeading) {
                HoyShared("pf:\(program.id)", .figure(HoyFigure(radius: Self.radius, cover: need.cover)))
                HoyCoverShade(from: 0.38, to: 0.82).cenitClip(RoundedRectangle(cornerRadius: Self.radius, style: .continuous))
                VStack(alignment: .leading, spacing: CenitSpacing.line) {
                    Text(verbatim: program.name.resolved(english: AppLanguage.isEnglish)).cenitFont(.supporting, weight: .semibold).foregroundStyle(Color(darkPlate: CenitColor.DarkPlate.label))
                        .lineLimit(2).minimumScaleFactor(CenitShrink.standard)
                    Text("\(HoyProgramSheet.days(program)) días", comment: "Una portada de programa: 3 días, 2–3 días").cenitFont(.meta, numeric: true).foregroundStyle(Color(darkPlate: CenitColor.DarkPlate.secondary))
                }
                .multilineTextAlignment(.leading)
                .padding(CenitSpacing.group)
            }
            .frame(width: Self.size.width, height: Self.size.height)
            .contentShape(Rectangle())
        }
        .buttonStyle(.cenitPress)
        .hoyTile(tile, radius: Self.radius)
        .accessibilityElement(children: .combine)
    }
}

/// Lo oscuro de una portada para que se lea su nombre.
struct HoyCoverShade: View {
    var from: CGFloat = 0.3
    var to: CGFloat = 1

    var body: some View {
        LinearGradient(stops: [.init(color: Color(darkPlate: CenitColor.DarkPlate.base).opacity(0), location: from), .init(color: Color(darkPlate: CenitColor.DarkPlate.base).opacity(CenitAlpha.guide + CenitAlpha.trace * 3), location: to)], // diseño: libre — el velo del diseño
                       startPoint: .top, endPoint: .bottom)
            .allowsHitTesting(false)
    }
}

/// La portada de un grupo de programas con su nombre.
struct HoyNeedCover: View {
    let need: ProgramNeed
    static let normalHeight: CGFloat = 112
    var height: CGFloat = Self.normalHeight

    var body: some View {
        HoyCover(name: need.cover, alignment: .init(horizontal: .center, vertical: .center))
            .overlay { HoyCoverShade() }
            .overlay(alignment: .bottomLeading) {
                Text(verbatim: need.title).cenitFont(.cardTitle).foregroundStyle(Color(darkPlate: CenitColor.DarkPlate.label)).padding(.horizontal, CenitSpacing.rowInset).padding(.bottom, CenitSpacing.group)
            }
            .frame(height: height)
            .cenitClip(RoundedRectangle(cornerRadius: HoyCoverRail.radius, style: .continuous))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: need.title))
            .accessibilityAddTraits(.isHeader)
    }
}

/// Los 35, por lo que necesitas.
private struct HoyProgramsSheet: View {
    let stage: HoyStage
    let pane: HoyPane
    let tallest: CGFloat

    var body: some View {
        HoySheet(pane: pane, tallest: tallest, title: String(localized: "\(ProgramCatalog.all.count) programas"), subtitle: String(localized: "Escoge por lo que necesitas.", comment: "La hoja de los 35 programas"), isTall: true, hasFoot: false) {} list: {
            VStack(alignment: .leading, spacing: CenitSpacing.stack) {
                let groups = pane.firstRows(ProgramNeed.allCases, tallest: tallest) { need in
                    let row = CenitButtonHeight.row
                    return HoyNeedCover.normalHeight + CGFloat(need.programs.count) * row
                }
                ForEach(groups) { need in
                    VStack(spacing: CenitSpacing.inline) {
                        HoyNeedCover(need: need)
                        VStack(spacing: 0) { ForEach(Array(need.programs.enumerated()), id: \.element.id) { index, program in row(program, isFirst: index == 0) } }
                    }
                }
            }
        } foot: {}
    }

    private func row(_ program: Program, isFirst: Bool) -> some View {
        let tile = "program:\(program.id)"
        return Button { stage.open(.program(program.id), from: pane.list, tile: tile) } label: {
            HoySheetRow(isFirst: isFirst, height: CenitButtonHeight.row) {
                VStack(alignment: .leading, spacing: CenitSpacing.line) {
                    HoyShared("pn:\(program.id)", HoyWords(text: program.name.resolved(english: AppLanguage.isEnglish))).minimumScaleFactor(CenitShrink.tight)
                    TrainingSummaryText(String(localized: "\(HoyProgramSheet.days(program)) días · \(HoyProgramSheet.minutes(program)) min", comment: "Un programa en la lista: 2–3 días · 45–55 min")).cenitText(.meta, numeric: true)
                }
            } right: { HoyChevron() }
        }
        .buttonStyle(.cenitPress)
        .hoyTile(tile, radius: CenitRadius.row)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("inicio.hoja.programa")
    }
}

/// Un programa por dentro. Seguirlo, cambiarlo o pausarlo se queda en su pantalla, como siempre.
struct HoyProgramSheet: View {
    let program: Program
    let isYours: Bool
    let stage: HoyStage
    let pane: HoyPane
    let tallest: CGFloat

    static let cover: CGFloat = 172
    /// Lo que se asoma del último renglón.
    static let peek: CGFloat = 38
    /// Dónde empiezan los días en la lista, con la portada completa.
    @State private var daysTop: CGFloat = 0

    /// Lo que cede la portada para que el último día a la vista quede a medias, desvanecido arriba del botón: se nota que la lista sigue.
    static func yields(room: CGFloat, top: CGFloat, days: Int) -> CGFloat {
        let row = CenitButtonHeight.minTapTarget
        guard room.isFinite, top > 0, room > top, top + row * CGFloat(days) > room else { return 0 }
        let over = peek - (room - top).truncatingRemainder(dividingBy: row)
        return over < 0 ? over + row : over
    }

    /// «3», «2–3».
    static func days(_ program: Program) -> String { span(ProgramGuide.guide(program.id)?.daysPerWeek ?? [program.daysPerWeek]) }
    static func minutes(_ program: Program) -> String { span(program.days.compactMap(\.estimatedMinutes)) }

    private static func span(_ values: [Int]) -> String {
        guard let low = values.min(), let high = values.max() else { return "—" }
        return low == high ? low.formatted() : "\(low.formatted())–\(high.formatted())"
    }

    var body: some View {
        let english = AppLanguage.isEnglish, cover = Self.cover - Self.yields(room: pane.room, top: daysTop, days: program.days.count)
        HoySheet(pane: pane, tallest: tallest, title: program.name.resolved(english: english), titleKey: "pn:\(program.id)", subtitle: program.summary.resolved(english: english)) {} list: {
            if let need = ProgramNeed.of(program.id) {
                HoyShared("pf:\(program.id)", .figure(HoyFigure(radius: HoyCoverRail.radius, cover: need.cover))).frame(height: cover)
            }
            // Cada dato a su ancho y el mismo aire entre los tres.
            HStack(alignment: .top, spacing: CenitSpacing.group) {
                number(Self.days(program), Text("días por semana", comment: "Bajo un número, en la hoja de un programa"))
                Spacer(minLength: 0)
                number(program.weeksCount.formatted(), Text("semanas"))
                Spacer(minLength: 0)
                number(Self.minutes(program), Text("minutos"))
            }
            .padding(.top, CenitSpacing.rowInset).padding(.bottom, CenitSpacing.item)
            .hoyClears()
            VStack(spacing: 0) {
                ForEach(Array(program.days.enumerated()), id: \.offset) { index, day in
                    HoySheetRow(isFirst: index == 0) {
                        Text(verbatim: day.name.resolved(english: english)).cenitText(.bodyText)
                    } right: {
                        TrainingSummaryText(String(localized: "\(day.exercises.reduce(0) { $0 + $1.sets }) series · \(day.estimatedMinutes ?? 0) min")).cenitText(.supporting, numeric: true)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .onGeometryChange(for: CGFloat.self) { [id = pane.list.id, cover] in $0.frame(in: .named(id)).minY + Self.cover - cover } action: { daysTop = $0 }
            if let guide = ProgramGuide.guide(program.id) {
                Text(verbatim: guide.equipment.resolved(english: english)).cenitText(.meta).fixedSize(horizontal: false, vertical: true).padding(.top, CenitSpacing.group)
            }
        } foot: {
            if isYours {
                CapsuleButton(.secondary, fullWidth: true) { stage.finish { stage.actions.push(.program(nil)) } } label: { Text("Ver tu programa", comment: "La hoja del programa que sigues: abre su pantalla, con pausar y cambiar") }
            } else {
                CapsuleButton(fullWidth: true) { stage.finish { [id = program.id] in stage.actions.push(.program(id)) } } label: { Text("Seguir este programa", comment: "La hoja de un programa: abre su pantalla para empezarlo") }
            }
        }
    }

    private func number(_ value: String, _ unit: Text) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: value).cenitFont(.sectionTitle, weight: .bold, numeric: true, rounded: true)
            unit.cenitText(.meta)
        }
        .lineLimit(1).minimumScaleFactor(CenitShrink.tight)
        .accessibilityElement(children: .combine)
    }
}

private struct HoyRoutineSheet: View {
    let routine: Routine
    let facts: HoyFacts
    let stage: HoyStage
    let pane: HoyPane
    let tallest: CGFloat

    var body: some View {
        let draft = RoutineDraft(routine: routine), open = facts.week.first(where: \.isToday)
        HoySheet(pane: pane, tallest: tallest, title: routine.localizedName, titleKey: "rn:\(routine.key)",
                 subtitle: String(localized: "\(routine.estimatedMinutes) min · \(HoyData.muscleList(of: routine))", comment: "La hoja de una rutina: 55 min · pecho, hombro y tríceps")) {} list: {
            HoyTintBar(key: "rc:\(routine.key)", color: routine.trainingType.color)
            ForEach(Array(pane.firstRows(draft.items, tallest: tallest).enumerated()), id: \.offset) { index, item in
                HoySheetRow(isFirst: index == 0) {
                    Text(verbatim: item.name).cenitText(.bodyText).cenitExerciseName()
                } right: { Text(verbatim: RoutineDraft.planLine(item)).cenitText(.supporting, numeric: true) }
                    .accessibilityElement(children: .combine)
            }
        } foot: {
            if facts.inSession {
                CapsuleButton(fullWidth: true) { stage.finish(stage.actions.resume) } label: {
                    if let name = open?.name, !name.isEmpty, name != routine.localizedName { Text("Seguir \(name)", comment: "Hay otro entrenamiento abierto: Seguir Pierna") } else { Text("Seguir entrenando") }
                }
            } else {
                CapsuleButton(fullWidth: true) { stage.finish { [routine] in if !routine.isDeleted { stage.actions.start(routine) } } } label: { Text("Empezar") }
            }
            Button { stage.finish { [key = routine.key] in stage.actions.push(.routine(key)) } } label: {
                Text("Ver o editar la rutina", comment: "La hoja de una rutina: abre su pantalla completa").cenitFont(.supporting, weight: .semibold).frame(maxWidth: .infinity, minHeight: CenitButtonHeight.minTapTarget).contentShape(Rectangle())
            }
            .buttonStyle(.cenitPress)
        }
    }
}

// MARK: - Un ejercicio

private struct HoyLiftSheet: View {
    let mark: HoyLiftMark
    let facts: HoyFacts
    let stage: HoyStage
    let pane: HoyPane
    let tallest: CGFloat

    @State private var index: Int?
    @State private var asked: Int?

    /// En su hoja, el dorado es su récord más reciente.
    private var gold: Date? { facts.records(mark.id).first?.date }

    var body: some View {
        let shown = index.map { mark.points[min($0, mark.points.count - 1)] }, value = shown?.value ?? mark.last, records = facts.records(mark.id)
        HoySheet(pane: pane, tallest: tallest, title: mark.name, titleKey: "n:\(mark.id)", hasFoot: false) {
            HoyFigureHead(key: "k:\(mark.id)", number: mark.number(value), unit: mark.symbol, spoken: "\(mark.amount(value)). \(spoken(shown))", note: note(shown)) {
                HoyShared("g:\(mark.id)", .change(mark.change(to: mark.last), mark, large: true))
                if !mark.isSingle { Text(verbatim: facts.panorama.sinceTitle).cenitText(.meta).hoyClears() }
            }
        } list: {
            if !mark.isSingle { chart }
            if let possible = mark.possible {
                HStack(spacing: CenitSpacing.item) {
                    Circle().strokeBorder(CenitColor.secondaryLabel, style: StrokeStyle(lineWidth: CenitStroke.hairline, dash: [2.5, 2.5])).frame(width: Self.ring, height: Self.ring)
                    Text("\(Text("Hoy toca \(mark.amount(possible)).", comment: "La hoja de un ejercicio: el peso de hoy").fontWeight(.semibold).foregroundStyle(CenitColor.label)) \(Text("Sería récord.", comment: "La hoja de un ejercicio: lo de hoy pasaría tu marca"))")
                        .cenitText(.supporting, numeric: true)
                }
                .padding(.top, CenitSpacing.group)
                .accessibilityElement(children: .combine)
                .hoyClears()
            }
            if !records.isEmpty {
                HoySheetHeading(title: String(localized: "Récords"))
                ForEach(Array(pane.firstRows(records, tallest: tallest, above: mark.isSingle ? 0 : HoyChart.normalHeight).enumerated()), id: \.element.id) { row, record in self.record(record, isFirst: row == 0) }
            }
        } foot: {}
        // Al recorrer con el dedo, la lista suelta su renglón.
        .onChange(of: index) { _, index in if index == nil { asked = nil } }
    }

    private var chart: some View {
        HoyChart(key: "l:\(mark.id)", points: facts.points(mark), ink: mark.type.color,
                 goal: mark.possible.map { .init(date: facts.now, value: $0) }, now: facts.now, number: mark.number, asked: asked, index: $index)
            .accessibilityLabel(Text(verbatim: "\(mark.name), \(mark.change(to: mark.last)) \(facts.panorama.sinceTitle)"))
    }

    private static let ring: CGFloat = 11
    /// El renglón que se está viendo se marca un poco más ancho que su texto.
    private static let reach: CGFloat = -12

    private func note(_ point: HoyLiftMark.Point?) -> Text {
        if let point {
            let day = Text(verbatim: facts.long(point.date)).fontWeight(.semibold).foregroundStyle(CenitColor.label)
            return point.isRecord ? Text("\(day) · récord", comment: "Al recorrer la gráfica: Lunes 7 dic · récord") : day
        }
        guard let record = facts.records(mark.id).first else { return Text(verbatim: facts.when(mark)) }
        let word = Text("\(Image(systemName: "trophy.fill")) Récord", comment: "La hoja de un ejercicio, con su copa").fontWeight(.semibold).foregroundStyle(CenitColor.Topic.record)
        return Text("\(word) · \(facts.short(record.date))", comment: "La hoja de un ejercicio: Récord · 12 dic")
    }

    private func spoken(_ point: HoyLiftMark.Point?) -> String { point.map { facts.long($0.date) } ?? facts.when(mark) }

    /// Un renglón de la lista enseña su punto en la gráfica.
    private func record(_ record: HoyPanorama.Record, isFirst: Bool) -> some View {
        let place = facts.positions(mark)[record.date], isGold = record.date == gold
        return Button {
            if let place { asked = asked == place ? nil : place }
        } label: {
            HoySheetRow(isFirst: isFirst) { Text(verbatim: facts.long(record.date)).cenitText(.bodyText) } right: {
                HStack(spacing: CenitSpacing.group) {
                    if !record.leap.isEmpty { Text(verbatim: record.leap).cenitText(.supporting, numeric: true).lineLimit(1).fixedSize() }
                    HStack(spacing: CenitSpacing.inline) {
                        if isGold { HoyCup() }
                        Text(verbatim: record.said).cenitFont(.supporting, weight: .semibold, numeric: true).lineLimit(1).fixedSize()
                    }
                    .foregroundStyle(isGold ? CenitColor.Topic.record : CenitColor.label)
                }
            }
            .background {
                RoundedRectangle(cornerRadius: CenitRadius.row, style: .continuous).fill(CenitColor.fill).padding(.horizontal, Self.reach).padding(.vertical, CenitSpacing.line)
                    .opacity(place != nil && index == place ? 1 : 0)
            }
        }
        .buttonStyle(.cenitPress)
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text("Enseña ese día en la gráfica", comment: "VoiceOver, un récord de la lista"))
        .contextMenu { Button { stage.finish { stage.actions.push(.session(record.workoutID)) } } label: { Label("Ver la sesión", systemImage: "list.bullet") } }
    }
}

/// Las cuatro, con todos sus récords.
private struct HoyLiftsSheet: View {
    let facts: HoyFacts
    let stage: HoyStage
    let pane: HoyPane
    let tallest: CGFloat

    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var longest: CGFloat = 0
    @State private var room: CGFloat = 0
    private var column: HoyMarkNames {
        let gap = CenitSpacing.group
        return HoyMarkNames(longest: longest, available: Self.name, limit: room - Self.number - 3 * gap)
    }

    static let name: CGFloat = 90
    static let number: CGFloat = 96
    static let line: CGFloat = 56

    var body: some View {
        let panorama = facts.panorama, top = max(1, panorama.marks.map(\.spread).max() ?? 1)
        HoySheet(pane: pane, tallest: tallest, title: String(localized: "Tus marcas"), titleKey: "t:marks",
                 subtitle: panorama.recordsDetail) {} list: {
            if panorama.marks.isEmpty { CenitEmptyNote(Text(verbatim: HoyEmpty.marksLong)) }

            VStack(spacing: 0) {
                ForEach(Array(pane.firstRows(panorama.marks, tallest: tallest, minimum: { _ in Self.line }).enumerated()), id: \.element.id) { index, mark in row(mark, isFirst: index == 0, top: top) }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { room = $0 }
            .background {
                ZStack {
                    ForEach(panorama.marks) { mark in HoyWordsView(words: HoyWords(text: mark.short, style: .supporting)) }
                }
                .fixedSize().hidden()
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { longest = $0 }
            }
        } foot: {
            let layout = typeSize >= .xxLarge ? AnyLayout(VStackLayout(spacing: CenitSpacing.item)) : AnyLayout(HStackLayout(spacing: CenitSpacing.item))
            layout {
                CapsuleButton(.secondary, size: .compact, fullWidth: true, wraps: true) { stage.finish { stage.actions.push(.records(.threeMonths)) } } label: { Text("Todos tus récords") }
                CapsuleButton(.secondary, size: .compact, fullWidth: true, wraps: true) { stage.show(.strength, from: pane) } label: { Text("Tu fuerza") }
                    .hoyOrigin(.strength, in: pane)
            }
        }
    }

    private func row(_ mark: HoyLiftMark, isFirst: Bool, top: Double) -> some View {
        let tile = "mark:\(mark.id)", records = Array(facts.records(mark.id).reversed())
        let isOnce = mark.isSingle && records.isEmpty
        return Button { stage.open(.mark(mark.id), from: pane.list, tile: tile) } label: {
            VStack(alignment: .leading, spacing: 0) {
                if !isFirst { CenitSeparator() }
                HStack(spacing: CenitSpacing.group) {
                    VStack(alignment: .leading, spacing: CenitSpacing.line) {
                        HoyShared("n:\(mark.id)", HoyWords(text: mark.short, style: .supporting, lines: 2))
                            .frame(width: column.width / column.scale, alignment: .leading)
                            .scaleEffect(column.scale, anchor: .leading)
                        // Con un solo día no hay más que contar: cuándo, junto a su nombre.
                        if isOnce { Text(verbatim: facts.when(mark)).cenitText(.meta).lineLimit(1).minimumScaleFactor(CenitShrink.tight).hoyClears() }
                    }
                    .frame(width: column.width, alignment: .leading)
                    GeometryReader { proxy in
                        let area = CGRect(x: 4, y: 6, width: max(1, proxy.size.width - 10), height: 42)
                        HoySpots { HoyShared("l:\(mark.id)", .trace(HoyTrace(mark.places(), ink: mark.type.color))).hoySpot(mark.lineFrame(in: area, scale: top)) }
                    }
                    .frame(height: Self.line)
                    VStack(alignment: .trailing, spacing: 0) {
                        HoyShared("k:\(mark.id)", .number(mark.number(mark.last), mark.symbol, style: .dataNumber))
                        HoyShared("g:\(mark.id)", .change(mark.change(to: mark.last), mark))
                    }
                    .minimumScaleFactor(CenitShrink.number)
                    .frame(width: Self.number, alignment: .trailing)
                }
                .padding(.top, CenitSpacing.group).padding(.bottom, isOnce ? CenitSpacing.group : 0)
                if !isOnce { golds(mark, records) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.cenitPress)
        .hoyTile(tile, radius: CenitRadius.row)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(mark.name): \(mark.amount(mark.last)), \(mark.change(to: mark.last)). \(facts.when(mark))"))
        .accessibilityAddTraits(.isButton)
    }

    /// Sus récords, con su fecha abajo.
    private func golds(_ mark: HoyLiftMark, _ records: [HoyPanorama.Record]) -> some View {
        HStack(alignment: .top, spacing: CenitSpacing.stack) {
            if records.isEmpty { Text("Sin récords todavía", comment: "Tus marcas: un ejercicio sin récord en tres meses").cenitText(.meta) }
            ForEach(Array(records.suffix(Self.most))) { record in
                let isGold = facts.isLatest(record)
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: CenitSpacing.inline) {
                        if isGold { HoyCup() }
                        Text(verbatim: mark.number(record.value)).cenitFont(.supporting, weight: .semibold, numeric: true)
                            .minimumScaleFactor(CenitShrink.last)
                    }
                    .foregroundStyle(isGold ? CenitColor.Topic.record : CenitColor.label)
                    Text(verbatim: facts.short(record.date)).cenitFont(.meta, numeric: true).foregroundStyle(isGold ? CenitColor.Topic.record : CenitColor.secondaryLabel)
                }
            }
        }
        .lineLimit(1).minimumScaleFactor(CenitShrink.tight)
        .padding(.top, CenitSpacing.item).padding(.bottom, CenitSpacing.rowInset)
        .hoyClears()
    }

    /// Los que caben en un renglón; todos están en la hoja del ejercicio.
    private static let most = 4
}

// MARK: - Tu peso

private struct HoyWeightSheet: View {
    let weight: HoyWeeklyWeight?
    let facts: HoyFacts
    let stage: HoyStage
    let pane: HoyPane
    let tallest: CGFloat

    @Environment(\.modelContext) private var context
    @State private var index: Int?
    @State private var editing: Editing?

    private enum Editing: String, Identifiable { case weight, goal; var id: String { rawValue } }

    var body: some View {
        HoySheet(pane: pane, tallest: tallest, title: String(localized: "Tu peso"), titleKey: "t:peso") {
            if let weight {
                let selected = index.flatMap { weight.weeks.indices.contains($0) ? $0 : nil }
                let value = selected.map { weight.weeks[$0].kilograms } ?? weight.latest
                let note = selected.map(weight.week) ?? weight.changed(since: weight.since, unit: true)
                HoyFigureHead(key: "k:peso", number: MassText.number(value), unit: MassText.symbol(), spoken: "\(MassText.string(value)). \(note)",
                              note: Text(verbatim: ""), noteKey: "g:peso", noteWords: note) {}
            }
        } list: {
            if weight == nil {
                if facts.weightLoaded { CenitEmptyNote(Text(verbatim: HoyEmpty.weight)) }
                else { ProgressView("Buscando tu peso…").frame(maxWidth: .infinity) }
            } else if let weight, weight.weeks.count > 1 {
                HoyChart(key: "l:peso", points: facts.weightPoints, ink: HoyInk.weight, height: Self.chart(tallest),
                         grid: WeightDisplay.unit.kilograms(1), now: facts.now, number: { MassText.number($0) }, index: $index)
                    .accessibilityLabel(Text(verbatim: "\(String(localized: "Tu peso")), \(weight.changed(since: weight.since, unit: true))"))
                Text("Cada punto es el promedio de una semana.", comment: "La hoja de Tu peso").cenitText(.meta).fixedSize(horizontal: false, vertical: true).padding(.top, CenitSpacing.item).hoyClears()
            }
        } foot: {
            CapsuleButton(fullWidth: true) { editing = .weight } label: { Text("Anotar peso") }
                .disabled(!facts.canLogWeight)
            HStack(spacing: CenitSpacing.item) {
                if weight != nil {
                    quiet(goal == nil ? Text("Ponerte una meta", comment: "La hoja de Tu peso: peso meta") : Text("Cambiar tu meta", comment: "La hoja de Tu peso: ya hay un peso meta")) { editing = .goal }
                }
                quiet(Text("Tu cuerpo", comment: "La hoja de Tu peso: abre grasa, IMC y lo de Salud")) { stage.show(.body, from: pane) }
                    .hoyOrigin(.body, in: pane)
            }
        }
        .sheet(item: $editing) { editing in
            switch editing {
            case .weight:
                let own = BodyWeightLog.entry(on: facts.now, in: context)
                BodyWeightEditor(title: Text("Anotar peso"), subtitle: Text("Hoy"), kilograms: BodyWeightEditor.initial(today: own, latest: weight?.lastReading, in: context),
                                 save: { BodyWeightLog.record($0, now: facts.now, in: context) != nil },
                                 delete: own.map { entry in { BodyWeightLog.delete(entry, in: context) } })
            case .goal:
                if let weight {
                    BodyGoalEditor(current: weight.latest, goal: goal) { new in
                        WeeklyGoals.setBodyWeight(new, now: facts.now, in: context)
                        context.saveOrReport()
                    }
                }
            }
        }
    }

    /// La gráfica cede un poco cuando la hoja ya no puede crecer (iPhone Duo cerrado): el renglón de abajo se lee completo.
    static func chart(_ tallest: CGFloat) -> CGFloat { min(160, max(120, tallest - 380)) }
    /// Solo lee: abrir la hoja no crea metas.
    @Query private var goals: [WeeklyGoals]
    private var goal: Double? { goals.first?.bodyWeightGoal }

    private func quiet(_ title: Text, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { title.cenitFont(.supporting, weight: .semibold).frame(maxWidth: .infinity, minHeight: CenitButtonHeight.minTapTarget).contentShape(Rectangle()) }.buttonStyle(.cenitPress)
    }
}

// MARK: - Tu semana

private struct HoyWeekSheet: View {
    let facts: HoyFacts
    let stage: HoyStage
    let pane: HoyPane
    let tallest: CGFloat

    static let circle: CGFloat = 34

    var body: some View {
        let said = facts.said, streak = facts.panorama.streak, series = facts.series
        HoySheet(pane: pane, tallest: tallest, title: String(localized: "Tu semana"), titleKey: "t:sem") {
            HoyFigureHead(key: "k:sem", number: said.number, unit: "", spoken: "\(said.number) \(said.detail)", note: Text(verbatim: ""), noteKey: "s:sem", noteWords: said.detail) {
                if streak > 0 {
                    Text(verbatim: streak.formatted()).cenitFont(.sectionTitle, weight: .bold, numeric: true, rounded: true).hoyClears()
                    (streak == 1 ? Text("semana seguida") : Text("semanas seguidas")).cenitText(.meta).hoyClears()
                }
            }
        } list: {
            let parts = facts.parts
            if parts.isEmpty { CenitEmptyNote(Text(verbatim: HoyEmpty.series)) }
            ForEach(Array(parts.enumerated()), id: \.element.id) { index, part in
                HoySheetHeading(title: part.title, isFirst: index == 0)
                ForEach(Array(part.days.enumerated()), id: \.element.id) { row, day in self.day(day, isFirst: row == 0) }
            }
            if !series.isEmpty {
                HoySheetRow { Text("En la semana", comment: "La hoja de Tu semana: el total de series").cenitText(.bodyText) } right: {
                    Text(verbatim: Self.sets(.init(done: series.done, ahead: series.ahead))).cenitFont(.supporting, weight: .semibold, numeric: true)
                }
                .padding(.top, CenitSpacing.item)
                .accessibilityElement(children: .combine)
            }
        } foot: {
            HStack(spacing: CenitSpacing.item) {
                CapsuleButton(.secondary, size: .compact, fullWidth: true) { stage.show(.streak, from: pane) } label: { Text("Tu racha", comment: "La hoja de Tu semana: abre el mapa de tus semanas y su pausa") }
                    .hoyOrigin(.streak, in: pane)
                CapsuleButton(.secondary, size: .compact, fullWidth: true) { stage.finish { stage.actions.push(.goals) } } label: { Text("Tu meta", comment: "La hoja de Tu semana: abre Metas de la semana") }
            }
        }
    }

    private func day(_ day: HoyPatchDay, isFirst: Bool) -> some View {
        HoySheetRow(isFirst: isFirst) {
            HStack(spacing: CenitSpacing.group) {
                HoyShared(HoyFigure.key(day.date), .figure(.day(day, line: day.isToday ? CenitStroke.today : CenitStroke.now))).frame(width: Self.circle, height: Self.circle)
                VStack(alignment: .leading, spacing: 0) {
                    Text(verbatim: day.name).cenitText(.rowTitle)
                    Text(verbatim: HoyData.dayName(day.date)).cenitText(.meta)
                }
                .hoyClears()
            }
        } right: { Text(verbatim: facts.series.days[day.date].map(Self.sets) ?? "").cenitText(.supporting, numeric: true).hoyClears() }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: "\(day.spoken). \(facts.series.days[day.date].map(Self.sets) ?? "")"))
    }

    /// «12 series», «4 de 12 series».
    static func sets(_ day: HoySeries.Day) -> String {
        day.done > 0 && day.ahead > 0 ? String(localized: "\(day.done) de \(day.done + day.ahead) series") : String(localized: "\(day.done + day.ahead) series")
    }
}

// MARK: - Series por músculo

struct HoyMuscleColumns: View {
    let rows: [HoySeries.Row]
    let showsStatus: Bool
    @Binding var picked: String?
    @State private var longest: CGFloat = 0
    static let column: CGFloat = 168
    private var nameStyle: CenitTextStyle { rows.count > 5 ? .chartLabel : .meta }

    // La caja conserva el alto de la letra sin encoger aunque una cifra o un estado sea largo.
    private func slot<Label: View>(_ style: CenitTextStyle, @ViewBuilder label: () -> Label) -> some View {
        Text(verbatim: "8").cenitFont(style).hidden()
            .frame(maxWidth: .infinity)
            .overlay { label().lineLimit(1).minimumScaleFactor(CenitShrink.number) }
    }

    private func name(_ row: HoySeries.Row) -> some View {
        slot(nameStyle) {
            GeometryReader { box in
                let scale = min(1, box.size.width / max(1, longest))
                HoyColumn.name(row, crowded: rows.count > 5)
                    .fixedSize()
                    .scaleEffect(scale)
                    .frame(width: box.size.width, height: box.size.height)
            }
        }
    }

    var body: some View {
        let most = max(1, rows.map(\.total).max() ?? 1)
        let selected = rows.first { $0.id == picked }?.id ?? rows.first?.id
        HStack(alignment: .bottom, spacing: CenitSpacing.item) {
            ForEach(rows) { row in
                Button { picked = row.id } label: {
                    VStack(spacing: 0) {
                        VStack(spacing: 0) {
                            slot(.cardTitle) { HoyColumn.number(row) }
                            if showsStatus { slot(.chartLabel) { HoyColumn.note(row) } }
                        }
                        .padding(.bottom, CenitSpacing.item)
                        HoyColumn.bar(row, selected: selected == row.id)
                            .frame(width: HoyColumn.width, height: Self.column * CGFloat(row.total / most))
                        name(row).padding(.top, CenitSpacing.item)
                    }
                    .frame(minWidth: 0, maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.cenitPress)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: "\(row.region.localizedName) \(String(localized: "\(HoySeries.exact(row.done)) de \(HoySeries.exact(row.total))", comment: "Series de un músculo: 8½ de 14"))"))
                .accessibilityAddTraits(selected == row.id ? [.isButton, .isSelected] : .isButton)
            }
        }
        .sensoryFeedback(.selection, trigger: picked)
        .background {
            ZStack {
                ForEach(rows) { row in
                    HoyWordsView(words: HoyWords(text: row.region.localizedName, style: nameStyle, weight: .medium))
                }
            }
            .fixedSize().hidden()
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { longest = $0 }
        }
    }
}

private struct HoySeriesSheet: View {
    let facts: HoyFacts
    let stage: HoyStage
    let pane: HoyPane
    let tallest: CGFloat

    @State private var selectedWeek: Int?
    /// Series por semana con el periodo anterior a la vista. `-cenitComparar YES` (capturas): ya encendido.
    @State private var comparing = LaunchFlags.bool("cenitComparar")

    @State private var picked: String?

    static let row: CGFloat = 46
    @Environment(\.dynamicTypeSize) private var typeSize
    static let dayWidth: CGFloat = 144
    static let bar: CGFloat = 10

    var body: some View {
        let rows = facts.muscles, title = HoyZoneTitle.series(facts.series), chosen = rows.first { $0.id == picked } ?? rows.first
        HoySheet(pane: pane, tallest: tallest, title: title.title, titleKey: "t:series", subtitle: title.line, hasFoot: false) {} list: {
            if rows.isEmpty { CenitEmptyNote(Text(verbatim: HoyEmpty.series)) }
            HoyMuscleColumns(rows: rows, showsStatus: facts.series.done > 0, picked: $picked)
            // Junto a las barras: arriba dice cuántas series y las barras suman más.
            Text(verbatim: HoyPanorama.seriesCounted(facts.series.done + facts.series.ahead))
                .cenitText(.meta).fixedSize(horizontal: false, vertical: true).padding(.top, CenitSpacing.group).hoyClears()
            if let chosen { detail(chosen, most: rows.map { days($0).count }.max() ?? 1) }
            if let chosen {
                DisclosureGroup("Ejercicios") {
                    HoySeriesPanel(series: facts.series, now: facts.now, detailOnly: chosen)
                        .padding(.vertical, CenitSpacing.item)
                    Text("Los estudios recomiendan al menos \(facts.series.goal) por músculo a la semana. No hay un máximo probado.")
                        .cenitText(.meta).fixedSize(horizontal: false, vertical: true)
                }
                .tint(HoyInk.done)
                .padding(.top, CenitSpacing.stack)
                .hoyClears()
            }
            let data = facts.panorama.weeklyProgress
            // Con menos de dos semanas anotadas no hay qué comparar.
            if data.comparesWeeklySets {
                CenitCardHeader(Text("Series por semana"), subtitle: data.weeklyAverageText.map { Text($0) }) { EmptyView() }
                    .padding(.top, CenitSpacing.stack).hoyClears()
                setsDetail(data)
            }
        } foot: { EmptyView() }
    }

    @ViewBuilder
    private func setsDetail(_ data: ProgresoData) -> some View {
        // Adentro, el mismo estilo que afuera: rayitas apiladas.
        // Solo se quitan semanas anteriores al primer registro. Al comparar, ambos periodos conservan sus 12 posiciones.
        let previous = comparing && data.weeklyPrevious.contains { $0 > 0 } ? data.weeklyPrevious : nil
        let start = previous == nil ? data.weeklyTotals.weeks.prefix { $0.sets == 0 }.count : 0
        WeekColumns(weeks: Array(data.weeklyColumns.dropFirst(start)), average: data.weeklyTotals.average,
                    axis: data.weeklyAxis(from: start).map { Text($0) }, previous: previous,
                    ticks: true, selection: $selectedWeek)
            .padding(.vertical, CenitSpacing.group).hoyClears()
        Group {
            if start == 0 {
                Text("Últimas 12 semanas. Cada pila cuenta series de trabajo sin calentamientos. La raya marca tu promedio.")
            } else {
                Text("Cada pila cuenta series de trabajo sin calentamientos. La raya marca tu promedio.")
            }
        }
            .cenitText(.meta).fixedSize(horizontal: false, vertical: true).hoyClears()
        if data.weeklyPrevious.contains(where: { $0 > 0 }) {
            // Al centro, bajo la gráfica.
            CapsuleButton(.secondary, size: .filter) { comparing.toggle() } label: {
                Text(comparing ? "Punteado: las 12 semanas de antes" : "Comparar con las 12 semanas de antes")
            }
            .frame(maxWidth: .infinity).padding(.top, CenitSpacing.group).hoyClears()
        }
    }

    private struct Day: Identifiable {
        var date: Date
        var done: Double
        var total: Double
        var id: Date { date }
    }

    /// El nombre del músculo y un renglón por día.
    private static func reserved(_ days: Int) -> CGFloat { 36 + row * CGFloat(days) }

    private func days(_ row: HoySeries.Row) -> [Day] {
        Dictionary(grouping: row.sources, by: \.day).map { date, all in
            Day(date: date, done: all.filter(\.isDone).reduce(0) { $0 + $1.sets }, total: all.reduce(0) { $0 + $1.sets })
        }
        .sorted { $0.date < $1.date }
    }

    /// De qué días salen. Reserva el lugar del músculo con más días: al cambiar, la hoja no brinca.
    private func detail(_ row: HoySeries.Row, most: Int) -> some View {
        let days = days(row), top = max(1, days.map(\.total).max() ?? 1)
        return VStack(alignment: .leading, spacing: 0) {
            CenitSeparator()
            HStack(alignment: .firstTextBaseline) {
                Text(verbatim: row.region.localizedName).cenitText(.rowTitle)
                Spacer(minLength: CenitSpacing.item)
                Text(verbatim: row.done > 0 && row.ahead > 0 ? String(localized: "\(HoySeries.exact(row.done)) de \(HoySeries.exact(row.total))", comment: "Series de un músculo: 8½ de 14") : "\(HoySeries.exact(row.total)) \(HoyColumn.said(row))")
                    .cenitText(.meta, numeric: true)
            }
            .padding(.top, CenitSpacing.group)
            .padding(.bottom, CenitSpacing.item)
            ForEach(days) { day in
                let stacked = typeSize > .large
                let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: CenitSpacing.inline)) : AnyLayout(HStackLayout(spacing: CenitSpacing.group))
                layout {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(verbatim: WeekPlan.calendar.isDate(day.date, inSameDayAs: facts.now) ? String(localized: "Hoy") : day.date.formatted(.dateTime.weekday(.wide)).sentenceCased).cenitFont(.supporting, weight: .semibold)
                        Text(verbatim: facts.week.first { $0.date == day.date }?.name ?? "").cenitText(.meta)
                            .lineLimit(stacked ? nil : 2)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(width: stacked ? nil : Self.dayWidth, alignment: .leading)
                    HStack(spacing: CenitSpacing.group) {
                        GeometryReader { proxy in
                            // Lo hecho va lleno y lo que falta hueco: se distinguen también sin el color.
                            ZStack(alignment: .leading) {
                                Capsule().strokeBorder(HoyInk.done.opacity(CenitAlpha.half), lineWidth: CenitStroke.outline).frame(width: proxy.size.width * CGFloat(day.total / top))
                                Capsule().fill(HoyInk.done).frame(width: proxy.size.width * CGFloat(day.done / top))
                            }
                        }
                        .frame(height: Self.bar)
                        Text(verbatim: HoySeries.exact(day.total)).cenitFont(.supporting, weight: .semibold, numeric: true)
                            .foregroundStyle(day.done > 0 ? CenitColor.label : CenitColor.secondaryLabel)
                            .accessibilityLabel(Text(verbatim: day.done > 0 ? HoySeries.exact(day.total) : "\(HoySeries.exact(day.total)) \(String(localized: "por hacer", comment: "Series por músculo, bajo el número: ninguna hecha todavía"))"))
                            .frame(minWidth: CenitSpacing.stack, alignment: .trailing)
                    }
                }
                .padding(.vertical, CenitSpacing.inline)
                .frame(minHeight: Self.row)
                .accessibilityElement(children: .combine)
            }
        }
        .frame(minHeight: Self.reserved(most), alignment: .top)
        .padding(.top, CenitSpacing.rowInset)
        .hoyClears()
    }
}

// MARK: - Historial

private struct HoyMonthsSheet: View {
    let facts: HoyFacts
    let stage: HoyStage
    let pane: HoyPane
    let tallest: CGFloat

    var body: some View {
        let panorama = facts.panorama, months = facts.months
        let count = String(localized: "\(panorama.workoutCount) entrenamientos"), streak = panorama.streak == 1 ? String(localized: "1 semana seguida") : String(localized: "\(panorama.streak) semanas seguidas")
        HoySheet(pane: pane, tallest: tallest, title: String(localized: "Historial"), titleKey: "t:history", subtitle: panorama.isEmpty ? HoyEmpty.history : panorama.streak > 0 ? "\(count) · \(streak)" : count) {
            // Las iniciales no se desplazan con los meses.
            HStack(spacing: HoyZonePlan.cellGap) {
                ForEach(1...7, id: \.self) { Text(verbatim: WeekPlan.initial($0)).cenitText(.chartLabel).frame(maxWidth: .infinity) }
            }
            .padding(.top, CenitSpacing.group)
            .accessibilityHidden(true)
            .hoyClears()
        } list: {
            VStack(alignment: .leading, spacing: CenitSpacing.stack) {
                let first = pane.firstRows(months, tallest: tallest) { CGFloat($0.rows.count) * HoyZonePlan.cell }
                ForEach(first) { month in
                    VStack(alignment: .leading, spacing: CenitSpacing.item) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(verbatim: month.start.formatted(.dateTime.month(.wide)).sentenceCased).cenitText(.rowTitle).accessibilityAddTraits(.isHeader)
                            Spacer(minLength: CenitSpacing.item)
                            if month.count > 0 { Text("\(month.count) entrenamientos").cenitText(.meta, numeric: true) }
                        }
                        .hoyClears()
                        VStack(spacing: HoyZonePlan.cellGap) {
                            ForEach(Array(month.rows.enumerated()), id: \.offset) { _, row in
                                HStack(spacing: HoyZonePlan.cellGap) { ForEach(Array(row.enumerated()), id: \.offset) { _, day in cell(day) } }
                            }
                        }
                    }
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        } foot: {
            HStack(spacing: CenitSpacing.item) {
                CapsuleButton(.secondary, size: .compact, fullWidth: true, wraps: true) { stage.finish(stage.actions.log) } label: { Label("Registrar otro día", systemImage: "plus") }
                Button { stage.finish { stage.actions.push(.history) } } label: {
                    Image(systemName: "magnifyingglass").cenitIcon(.inButton).foregroundStyle(CenitColor.label)
                        .frame(width: CenitButtonHeight.compact, height: CenitButtonHeight.compact)
                        .background(CenitColor.fill, in: Circle())
                        .contentShape(Circle())
                }
                .buttonStyle(.cenitPress)
                .accessibilityLabel(Text("Buscar"))
            }
        }
    }

    @ViewBuilder
    private func cell(_ day: HoyPatchDay?) -> some View {
        if let day {
            let tile = "day:\(HoyFigure.key(day.date))"
            Button { tap(day, tile) } label: { HoyDayCell(day: day, showsMonth: false, ground: CenitColor.sheet).frame(height: HoyZonePlan.cell).contentShape(Rectangle().inset(by: -HoyZonePlan.cellGap / 2)) }
                .buttonStyle(.cenitPress)
                .disabled(day.isEmpty && day.date > facts.now)
                .hoyTile(tile, radius: HoyDayCell.radius)
                .accessibilityLabel(Text(verbatim: day.spoken))
        } else { Color.clear.frame(height: HoyZonePlan.cell).frame(maxWidth: .infinity).accessibilityHidden(true) }
    }

    private func tap(_ day: HoyPatchDay, _ tile: String) {
        HoyZone.present(.day(day.date), stage: stage, board: pane.list, tile: tile)
    }
}

/// Un mes del historial, por semanas de lunes a domingo.
struct HoyMonth: Identifiable {
    var id: Date { start }
    var start: Date
    var count = 0
    /// Nil: un lugar vacío antes del primer día o después del último.
    var rows: [[HoyPatchDay?]] = []

    /// Del mes de hoy hacia atrás, solo desde donde cuenta el Inicio: así los meses suman lo que dice el título. Este mes se corta al
    /// terminar la semana, y lo que toca se ve igual que en el Inicio.
    @MainActor
    static func all(_ facts: HoyFacts) -> [HoyMonth] {
        let next = batch(facts)
        while true { if let complete = next() { return complete } }
    }

    /// La misma cuenta, hasta catorce días por turno si se adelanta con la portada quieta.
    @MainActor
    static func batch(_ facts: HoyFacts) -> @MainActor () -> [HoyMonth]? {
        let calendar = WeekPlan.calendar, panorama = facts.panorama, byKey = Dictionary(facts.routines.map { ($0.key, $0) }, uniquingKeysWith: { a, _ in a })
        let finished = facts.workouts.filter { $0.endedAt != nil && $0.startedAt <= facts.now && $0.startedAt >= panorama.since }.sorted { $0.startedAt < $1.startedAt }
        let byDay = Dictionary(grouping: finished) { calendar.startOfDay(for: $0.startedAt) }
        let thisWeek = Dictionary(facts.week.map { ($0.date, $0) }, uniquingKeysWith: { a, _ in a })
        guard let last = facts.week.last?.date else { return { [] } }
        var months: [HoyMonth] = [], date = calendar.startOfDay(for: panorama.since)
        // Si antes no hay nada, la primera semana va completa: sin un hueco al principio.
        if !facts.workouts.contains(where: { $0.endedAt != nil && $0.startedAt < date }) { date = calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? date }
        return {
            for _ in 0..<14 {
                guard date <= last else { return months.reversed() }
                let start = calendar.dateInterval(of: .month, for: date)?.start ?? date, column = WeekPlan.mondayBasedWeekday(date) - 1
                if months.last?.start != start { months.append(HoyMonth(start: start, rows: [Array(repeating: nil, count: 7)])) } else if column == 0 { months[months.count - 1].rows.append(Array(repeating: nil, count: 7)) }
                let day = thisWeek[date] ?? HoyPanorama.day(date, workouts: byDay[date] ?? [], routines: byKey, plan: nil, now: facts.now, hasRecord: panorama.recordDays.contains(date))
                let month = months.count - 1
                months[month].rows[months[month].rows.count - 1][column] = day
                months[month].count += byDay[date]?.count ?? 0
                guard let next = calendar.date(byAdding: .day, value: 1, to: date) else { return months.reversed() }
                date = calendar.startOfDay(for: next)
            }
            return nil
        }
    }
}

/// Lo que hiciste un día.
struct HoyDoneSheet: View {
    let date: Date
    let facts: HoyFacts
    let stage: HoyStage
    let pane: HoyPane
    let tallest: CGFloat

    @Environment(AppModel.self) private var app
    @State private var logging = false
    @State private var loggedID: PersistentIdentifier?

    private var sessions: [Workout] {
        facts.workouts.filter { !$0.isDeleted && $0.endedAt != nil && WeekPlan.calendar.isDate($0.startedAt, inSameDayAs: date) }.sorted { $0.startedAt < $1.startedAt }
    }

    struct Line: Identifiable { var id: String, name: String, plan: String, leap: String? }

    var body: some View {
        let sessions = sessions, names = sessions.map { PastSession.displayName(of: $0, routines: facts.routines) }
        let planned = facts.week.first { $0.state == .planned && WeekPlan.calendar.isDate($0.date, inSameDayAs: date) }
        let action = HoyDaySheet.action(date, now: facts.now, empty: sessions.isEmpty, planned: planned != nil)
        HoySheet(pane: pane, tallest: tallest, title: names.last ?? HoyDaySheet.title(date), subtitle: sessions.isEmpty ? nil : facts.long(date),
                 hasFoot: !sessions.isEmpty || action == .start || action == .log) {} list: {
            if sessions.isEmpty {
                if let planned { Text(verbatim: planned.name).cenitText(.rowTitle) }
                else { CenitEmptyNote(Text(verbatim: HoyDaySheet.restLine(date, now: facts.now))) }
            }
            ForEach(Array(sessions.enumerated()), id: \.element.persistentModelID) { index, workout in
                if index > 0 || sessions.count > 1 { HoySheetHeading(title: names[index], isFirst: index == 0) }
                if index == sessions.count - 1 { HoyTintBar(key: HoyFigure.key(date), color: workout.trainingType.color) }
                ForEach(Array(pane.firstRows(lines(workout), tallest: tallest).enumerated()), id: \.element.id) { row, line in
                    HoySheetRow(isFirst: row == 0) {
                        VStack(alignment: .leading, spacing: CenitSpacing.line) {
                            Text(verbatim: line.name).cenitText(.bodyText).cenitExerciseName()
                            if let leap = line.leap {
                                HStack(spacing: CenitSpacing.inline) {
                                    HoyCup()
                                    (leap.isEmpty ? Text("Récord") : Text("Récord, \(leap)", comment: "Un ejercicio de ese día: Récord, +2.5 kg")).cenitFont(.meta, weight: .semibold, numeric: true)
                                }
                                .foregroundStyle(CenitColor.Topic.record)
                            }
                        }
                    } right: { Text(verbatim: line.plan).cenitText(.supporting, numeric: true) }
                        .accessibilityElement(children: .combine)
                }
            }
        } foot: {
            if sessions.isEmpty && action == .log {
                CapsuleButton("Registrar en este día", role: .secondary, fullWidth: true) { logging = true }
            } else if action == .start, let routine = facts.todayKey.flatMap(facts.routine) {
                CapsuleButton(fullWidth: true) { stage.finish { if !routine.isDeleted { stage.actions.start(routine) } } } label: { Text("Empezar") }
            } else if let last = sessions.last?.persistentModelID {
                CapsuleButton(.secondary, size: .compact, fullWidth: true) { stage.finish { stage.actions.push(.session(last)) } } label: { Text("Ver la sesión completa", comment: "La hoja de un día: abre el resumen de ese entrenamiento") }
            }
        }
        .sheet(isPresented: $logging, onDismiss: {
            if let id = loggedID {
                loggedID = nil
                app.editsPastSession = id
                stage.finish { stage.actions.push(.session(id)) }
            }
        }) { LogForgottenSheet(now: facts.now, day: date) { loggedID = $0 } }
    }

    /// Un renglón por ejercicio: cuántas series y la más pesada.
    func lines(_ workout: Workout) -> [Line] {
        var order: [String] = [], sets: [String: [WorkoutSet]] = [:]
        for set in workout.sortedSets where set.kind.isWorking {
            guard let key = set.exercise?.key else { continue }
            if sets[key] == nil { order.append(key) }
            sets[key, default: []].append(set)
        }
        let records = Dictionary(facts.panorama.records.filter { $0.workoutID == workout.persistentModelID }.map { ($0.exercise, $0) }, uniquingKeysWith: { a, _ in a })
        return order.compactMap { key in
            guard let all = sets[key], let exercise = all.first?.exercise, let top = all.max(by: { ($0.weight, $0.reps) < ($1.weight, $1.reps) }) else { return nil }
            let plan = top.reps == 0 ? "\(all.count) × \(SessionText.seconds(top.seconds ?? 0))"
                // Sin peso anotado, solo series y repeticiones.
                : top.weight == 0 && !exercise.isBodyweight ? String(localized: "\(all.count) × \(top.reps)")
                : String(localized: "\(all.count) × \(SessionText.mass(top.weight, bodyweight: exercise.isBodyweight)) · \(top.reps) reps", comment: "Un ejercicio de ese día: 4 × 100 kg · 6 reps")
            let leap = records[key].map { record in record.leap.isEmpty || record.leap.contains(where: \.isLetter) ? record.leap : "\(record.leap) \(MassText.symbol())" }
            return Line(id: key, name: exercise.localizedName, plan: plan, leap: leap)
        }
    }
}
