import SwiftUI
import SwiftData
import CenitCore
import CenitDesign
import CenitFigures

// MARK: - Cómo vas

/// Lo de abajo de la fila del Inicio: junta los datos de la zona, sus hojas y lo que ya tenía hoja propia (Tu fuerza, la
/// racha con su pausa, Tu cuerpo y las series de cada semana), a donde se llega desde las hojas nuevas.
struct HoyHowYouDo: View {
    let now: Date
    let routines: [Routine]
    let workouts: [Workout]
    let goal: Int?
    /// La semana (Esta semana y Por músculo).
    let week: TrainingWeekData
    /// El programa activo (la fila Tu programa).
    var program: EnrolledProgram?
    /// Los días de esta semana, con lo que toca.
    let days: [HoyData.Day]
    /// El récord a tu alcance hoy.
    var nextRecord: HoyReachableRecord? = nil
    var todayKey: String?
    var next: (key: String, label: String)?
    let motion: HoyModeMotion
    let onMode: (Bool) -> Void
    /// Lo calculado de Cómo vas y de los cuatro básicos lo guarda Entrenar: con años de historial lo hace por tramos antes
    /// de mostrar esto (`prepareHistory`). Solo se rehace cuando cambian tus entrenamientos, tu meta o el día.
    let strandsMemo: StrandsMemo
    let memo: HowYouDoMemo
    /// Empuja una pantalla en la pila de Entrenar.
    var onRoute: (EntrenarRoute) -> Void
    /// Para medir los huecos con el Duo acostado (`hoyPiece`).
    var column = 0

    @Environment(AppModel.self) private var app
    @Environment(\.hoyStage) private var stage
    @State private var panoramaMemo = RenderMemo<HoyPanoramaKey, HoyPanorama>()
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.modelContext) private var context
    @Query var goalsList: [WeeklyGoals]
    /// Tu peso anotado en Cénit: al anotar o corregir, la ficha Cuerpo se vuelve a leer.
    @Query(sort: \BodyWeightEntry.date) private var ownWeights: [BodyWeightEntry]
    @State var bodyWeight: BodyWeightSummary?
    /// Ya se leyó tu peso: hasta entonces Cuerpo no dice "sin datos".
    @State var bodyWeightLoaded = false
    /// Salud ya se tardó: la ficha dice lo que sabe sin seguir esperándola.
    @State private var bodyWeightLate = false
    /// Lo que Salud contestó para la hoja de Cuerpo, leído antes de abrirla: así se abre ya con lo suyo, como las otras.
    @State private var bodyAnswer: HoyBodySheet.Answer?
    @Environment(\.healthAuthorizer) private var authorizer
    /// El periodo de Tu fuerza.
    @State private var strengthPeriod: ProgressPeriod = .threeMonths
    /// La hoja de una ficha del bento.
    @State var bentoSheet: BentoSheet?
    /// El día del historial abierto en su hoja.
    @State private var openDay: OpenDay?
    @State private var selectedWeek: Int?
    /// Series por semana con el periodo anterior a la vista. `-cenitComparar YES` (capturas): ya encendido.
    @State private var comparing = LaunchFlags.bool("cenitComparar")

    static let radius: CGFloat = CenitRadius.card
    static let padding: CGFloat = CenitSpacing.cardPadding
    /// Constancia cuenta sus semanas cumplidas en medio año.
    static let consistencyWeeks = 26
    var body: some View {
        let progress = memo.progress(now: now, routines: routines, workouts: workouts, goal: goal,
                                     pauses: goalsList.first?.pauses ?? [])
        VStack(alignment: .leading, spacing: 0) {
            // También sin entrenamientos: cada ficha dice qué va a aparecer ahí.
            let facts = facts(progress)
            HoyZone(facts: facts, motion: motion, onMode: onMode)
                .onChange(of: FactsKey(facts), initial: true) { stage?.facts = facts }
        }
        .onAppear {
            stage?.actions.body = { bentoSheet = .body }
            stage?.actions.strength = { bentoSheet = .strength }
            stage?.actions.streak = { bentoSheet = .streak }
            stage?.actions.weekly = { bentoSheet = .muscles }
        }
        // Tu fuerza vuelve a abrir en 3 meses, aunque la vez pasada vieras otro periodo.
        .sheet(item: $bentoSheet, onDismiss: { strengthPeriod = .threeMonths }) { sheet in bentoDetail(sheet, progress: progress) }
        .cenitChartEmphasis(.progress)
        .task {
            Self.preferSessions(goalsList.first, context: context)
            #if DEBUG
            // `-cenitPausa YES` (capturas): la racha en pausa, de viaje, esta semana.
            if LaunchFlags.bool("cenitPausa"), activePause == nil { pause(.travel) }
            // `-cenitCuerpoHoja YES` (capturas): Cuerpo ya abierto en su hoja; `-cenitFicha <ficha>`, la hoja de esa ficha.
            if LaunchFlags.bool("cenitCuerpoHoja") { bentoSheet = .body }
            if let raw = LaunchFlags.string("cenitFicha") { bentoSheet = BentoSheet(rawValue: raw) }
            // `-cenitDia 2026-10-20` (capturas): la hoja de ese día de Tu mes.
            if let raw = LaunchFlags.string("cenitDia"),
               let day = try? Date(raw, strategy: Date.ISO8601FormatStyle(timeZone: WeekPlan.calendar.timeZone).year().month().day()) {
                bentoSheet = .streak
                openDay = OpenDay(date: WeekPlan.calendar.startOfDay(for: day))
            }
            // `-cenitMetaPeso 76` (capturas): tu peso meta.
            let demoGoal = LaunchFlags.double("cenitMetaPeso")
            if demoGoal > 0 { WeeklyGoals.current(in: context).bodyWeightGoal = demoGoal }
            // `-cenitPesoAnotado 78.6` (capturas): tu peso de hoy anotado en Cénit.
            let demoWeight = LaunchFlags.double("cenitPesoAnotado")
            if demoWeight > 0, BodyWeightLog.entry(on: now, in: context) == nil { BodyWeightLog.record(demoWeight, now: now, in: context) }
            // `-cenitAbre semana` (capturas): esa hoja del Inicio, ya abierta.
            if let raw = LaunchFlags.string("cenitAbre") {
                try? await Task.sleep(for: .seconds(2))
                if let route = HoyRoute(demo: raw, facts: stage?.facts) { stage?.open(route, from: nil, tile: raw) }
            }
            #endif
        }
        // Aparte de la lectura: con un aviso del sistema encima la lectura ni empieza, y la ficha tampoco se queda vacía.
        .task {
            try? await Task.sleep(for: BodyWeightWait.patience(known: HoyBodySheet.remembered.contains(.bodyMass)))
            bodyWeightLate = true
        }
        .task(id: BodyWeightReload(active: scenePhase == .active, own: ownWeights.map(\.reading))) {
            guard scenePhase == .active else { return }
            bodyWeight = await BodyWeightSummary.load(now: now, own: ownWeights.map(\.reading))
            bodyWeightLoaded = true
            bodyAnswer = await HoyBodySheet.read(now: now, authorizer: authorizer)
        }
    }

    // MARK: Lo que enseña la zona

    private func facts(_ progress: HoyProgress) -> HoyFacts {
        let session = app.session.flatMap { $0.isFinished || $0.isDiscarded ? nil : $0 }
        let key = HoyPanoramaKey(day: WeekPlan.calendar.startOfDay(for: now), workouts: workouts.count, routines: routines.count, goal: goal, days: days, reachable: nextRecord?.exerciseID)
        let panorama = panoramaMemo.value(for: key) {
            HoyPanorama(now: now, routines: routines, workouts: workouts, progress: progress, week: week, days: days, reachable: nextRecord)
        }
        return HoyFacts(now: now, panorama: panorama, series: weekSeries, week: panorama.thisWeek(session: session, routines: routines),
                        weight: HoyWeeklyWeight(bodyWeight?.readings ?? (bodyWeightLate ? ownWeights.map(\.reading) : []), now: now), weightLoaded: bodyWeightLoaded || bodyWeightLate, inSession: session != nil,
                        routines: routines, workouts: workouts, program: HoyProgress.programTile(program, workouts: workouts, now: now),
                        programID: program?.programID, todayKey: todayKey, next: next)
    }

    /// Lo que cambia lo que se ve en las hojas.
    private struct FactsKey: Equatable {
        var saves = ModelSaves.revision
        var now: Date
        var week: [HoyPatchDay]
        var weight: HoyWeeklyWeight?
        var loaded: Bool
        var inSession: Bool
        var today: String?
        var next: String?
        var program: String?
        var counts: [Int]

        @MainActor
        init(_ facts: HoyFacts) {
            now = WeekPlan.calendar.startOfDay(for: facts.now)
            week = facts.week
            weight = facts.weight
            loaded = facts.weightLoaded
            inSession = facts.inSession
            today = facts.todayKey
            next = facts.next.map { "\($0.key)|\($0.label)" }
            program = facts.program?.detail
            counts = [facts.series.done, facts.series.ahead, facts.routines.count, facts.workouts.count, facts.panorama.streak]
        }
    }

    /// Lo que cuenta Series por músculo y su hoja.
    var weekSeries: HoySeries {
        week.series(light: Set(LightWeek.stored().filter { $0.contains(now) }.map(\.exerciseKey)))
    }

    /// La meta por omisión cuenta entrenamientos, no minutos (los minutos premian estar mucho, no entrenar bien). Una sola
    /// vez: si nunca pusiste tu meta y seguía en minutos, pasa a entrenamientos; después manda lo que elijas.
    static func preferSessions(_ goals: WeeklyGoals?, context: ModelContext, defaults: UserDefaults = .standard) {
        let key = "cenit.metaEnEntrenamientos"
        guard !defaults.bool(forKey: key) else { return }
        defaults.set(true, forKey: key)
        guard let goals, goals.setByYouAt == nil, goals.metric == .minutes else { return }
        goals.metric = .workouts
        context.saveOrReport()
    }

    // MARK: Tu fuerza y Constancia, chicas

    /// Tu fuerza en una sola tarjeta: el índice, los cuatro hilos con su promedio y cuánto subió cada básico
    /// (`HoyStrengthCard`).
    static func strengthEvidence(_ workouts: [Workout], data: ProgresoData, now: Date) -> [LoggedWorkout<PersistentIdentifier, TrainingType>] {
        let logged = ProgresoData.logged(workouts.filter { $0.endedAt != nil && $0.startedAt <= now })
        return logged.filter { workout in
            workout.sets.contains { set in
                data.strength.lifts.contains(set.exerciseID) && set.kind.countsForRecords &&
                (1...StrengthTrend.maxReps).contains(set.performance.reps)
            }
        }.sorted { $0.startedAt < $1.startedAt }
    }

    private func smallStrength(_ progress: HoyProgress) -> some View {
        let data = strengthPeriod == .threeMonths ? progress.progreso : strengthData(strengthPeriod)
        return card {
            HoyStrengthCard(data: data, workouts: workouts, now: now, period: $strengthPeriod)
            let evidence = Self.strengthEvidence(workouts, data: data, now: now)
            if let latest = evidence.last {
                CapsuleButton(.secondary, size: .filter) {
                    bentoSheet = nil
                    onRoute(.session(latest.id))
                } label: {
                    Text("Última sesión con datos · \(HoyStrengthCard.day(latest.startedAt))")
                }
            }
        }
    }

    /// Tu fuerza relativa a tu peso: cuántas veces tu peso podrías levantar una vez en cada básico ("1.5×"), con tu peso de
    /// Salud. Sin peso, no sale.
    @ViewBuilder
    private func relativeStrength(_ data: ProgresoData) -> some View {
        if let kg = bodyWeight?.latest, kg > 0 {
            let calendar = WeekPlan.calendar
            let from = calendar.date(byAdding: StrengthTrend.window, to: now) ?? now
            let recent = ProgresoData.logged(workouts.filter { $0.endedAt != nil && $0.startedAt >= from && $0.startedAt <= now })
            let ratios = StrengthTrend.relative(workouts: recent, lifts: ProgresoData.strengthLifts,
                                                bodyweightLifts: Set(ProgresoData.strengthBodyLoad.keys), bodyMass: kg, end: now,
                                                calendar: calendar)
            if !ratios.isEmpty {
                // Un renglón por básico, alineados: la figura del ejercicio, el nombre corto con una barra fina (hasta 2.5×
                // tu peso) y el número a la derecha.
                VStack(alignment: .leading, spacing: CenitSpacing.item) {
                    Text("Por kilo de tu cuerpo · \(MassText.string(kg))").cenitText(.meta)
                    VStack(spacing: 0) {
                        ForEach(Array(ratios.enumerated()), id: \.element.lift) { index, item in
                            if index > 0 { Rectangle().fill(CenitColor.separator).frame(height: CenitStroke.hairline) }
                            HStack(spacing: CenitSpacing.group) {
                                ZStack {
                                    Circle().fill(CenitColor.fill)
                                    if let artwork = ExerciseArtwork.figure(for: item.lift) {
                                        ExerciseArtworkSilhouette(artwork, framing: ExerciseArtwork.framing(for: Self.liftIcon),
                                                                  color: CenitColor.secondaryLabel)
                                            .padding(Self.liftIcon * 0.14)
                                    } else {
                                        OwnExercisePictogram(key: item.lift).padding(CenitSpacing.inline)
                                    }
                                }
                                .frame(width: Self.liftIcon, height: Self.liftIcon)
                                .clipShape(Circle())
                                VStack(alignment: .leading, spacing: CenitSpacing.inline) {
                                    Text(Self.shortName(item.lift) ?? data.name(of: item.lift))
                                        .cenitFont(.supporting, weight: .semibold).cenitExerciseName()
                                    GeometryReader { proxy in
                                        ZStack(alignment: .leading) {
                                            Capsule().fill(CenitColor.Chart.track.color)
                                            Capsule().fill(CenitColor.Progress.strong.color)
                                                .frame(width: proxy.size.width * min(1, item.ratio / Self.ratioScale))
                                        }
                                    }
                                    .frame(height: Self.liftBar)
                                }
                                Text(verbatim: item.ratio.formatted(.number.precision(.fractionLength(1))) + "×")
                                    .cenitFont(.rowTitle, rounded: true)
                                    .foregroundStyle(CenitColor.label)
                                    .frame(minWidth: Self.ratioColumn, alignment: .trailing)
                            }
                            .padding(.vertical, CenitSpacing.item)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(Text(verbatim: "\(Self.shortName(item.lift) ?? data.name(of: item.lift)), \(item.ratio.formatted(.number.precision(.fractionLength(1)))) ×"))
                        }
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    /// La figura de cada básico, la barra (llena a 2.5× tu peso) y la columna del número.
    static let liftIcon: CGFloat = 34
    static let liftBar: CGFloat = 4
    static let ratioScale: Double = 2.5
    static let ratioColumn: CGFloat = 44

    /// Los nombres cortos de los básicos, para que quepan en un renglón.
    static func shortName(_ lift: String) -> String? {
        switch lift {
        case "bench-press": String(localized: "Banca", comment: "Por kilo de tu cuerpo: press banca")
        case "squat": String(localized: "Sentadilla")
        case "deadlift": String(localized: "Peso muerto")
        case "pull-up": String(localized: "Dominadas")
        default: nil
        }
    }

    /// Tu fuerza en otro periodo (1M o 1A); se calcula al elegirlo.
    private func strengthData(_ period: ProgressPeriod) -> ProgresoData {
        let finished = workouts.filter { $0.endedAt != nil && $0.startedAt <= now }.sorted { $0.startedAt < $1.startedAt }
        return ProgresoData(now: now, period: period, workouts: finished, goal: 10)
    }

    /// Tu primera semana con Cénit (sin entrenamientos de antes): "Pon tu meta" se ofrece solo entonces.
    private var isFirstWeek: Bool {
        guard let first = workouts.map(\.startedAt).min() else { return true }
        return now.timeIntervalSince(first) < 7 * 24 * 3600
    }

    // MARK: Todo tu progreso

    // MARK: Tu fuerza

    /// La entrada de las gráficas, una tras otra.
    static let revealDelay: Double = 0.2

    // MARK: Constancia

    // MARK: Pausar la racha

    var activePause: StreakPause? { goalsList.first?.activePause(now: now) }

    /// Pausa la racha de hoy al domingo (como Apple y Gentler Streak: enfermo, de viaje o lesión).
    private func pause(_ reason: StreakPause.Reason) {
        let calendar = WeekPlan.calendar
        guard let week = calendar.dateInterval(of: .weekOfYear, for: now) else { return }
        let goals = WeeklyGoals.current(in: context)
        goals.pauses.append(StreakPause(start: calendar.startOfDay(for: now), end: week.end.addingTimeInterval(-1), reason: reason))
        context.saveOrReport()
    }

    // MARK: ¿Qué es esto?

    // MARK: Lo que se despliega

    // MARK: Tarjeta

    /// Radio 24 y relleno 16, de fondo neutro (el color va en el número y la gráfica, no en el fondo). Dentro de la hoja de
    /// una ficha va sin su fondo: la hoja ya es la tarjeta.
    private func card<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content().modifier(HowYouDoCardFrame())
    }
}

/// Una tarjeta que todavía no tiene sus datos: la silueta tenue de un título, su detalle y su dibujo, para que no parezca
/// una tarjeta vacía.
struct HoyWaitingCard: View {
    var height: CGFloat? = nil

    private static let titleWidth: CGFloat = 132
    private static let detailWidth: CGFloat = 84

    private func bar(_ width: CGFloat) -> some View {
        Capsule().fill(CenitColor.fill).frame(maxWidth: width).frame(height: CenitSpacing.item)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.item) {
            bar(Self.titleWidth)
            bar(Self.detailWidth)
            RoundedRectangle(cornerRadius: CenitRadius.row, style: .continuous).fill(CenitColor.fill)
                .frame(maxHeight: .infinity).padding(.top, CenitSpacing.inline)
        }
        .padding(CenitSpacing.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: height)
        .cenitRaisedCard()
        .accessibilityHidden(true)
    }
}

/// Cuánto medía la última vez lo que en Entrenar espera a que se lea un historial largo. Con eso se le guarda su lugar al
/// abrir y nada brinca al llenarse.
enum HoySpace: String {
    case nudge = "cenit.hoy.alto.consejo"
    /// Lo de adentro de la hoja de Peso, que espera a Salud.
    case body = "cenit.hoy.alto.peso"

    var remembered: CGFloat { UserDefaults.standard.double(forKey: rawValue) }
    func remember(_ height: CGFloat) {
        guard abs(remembered - height) > 0.5 else { return }
        UserDefaults.standard.set(Double(height), forKey: rawValue)
    }
}

/// Lo de Cómo vas que cuesta (Tu fuerza, los récords, la racha de medio año), guardado mientras no cambie lo que lo mueve:
/// cuántos entrenamientos hay y el último, tu meta, tus rutinas y el día. Se escribe dentro de `body` sin avisar a SwiftUI
/// (es una caja, no estado observado), así no provoca otra vuelta.
@MainActor
final class HowYouDoMemo {
    private struct Key: Equatable {
        var saves: Int = ModelSaves.revision
        var day: Date
        var workouts: Int
        var last: Date?
        var goal: Int?
        var routines: Int
        var pauses: [StreakPause]
    }

    private var key: Key?
    private var cached: HoyProgress?
    private(set) var longer = HoyProgress.Streaks(current: 0, best: 0, goal: 1, counts: [])

    func progress(now: Date, routines: [Routine], workouts: [Workout], goal: Int?, pauses: [StreakPause] = []) -> HoyProgress {
        let key = Key(day: WeekPlan.calendar.startOfDay(for: now), workouts: workouts.count,
                      last: workouts.lazy.compactMap(\.endedAt).max(), goal: goal, routines: routines.count, pauses: pauses)
        if key == self.key, let cached { return cached }
        let progress = HoyProgress(now: now, routines: routines, workouts: workouts, goal: goal, pauses: pauses)
        longer = HoyProgress.streaks(now: now, routines: routines, workouts: workouts, goal: goal,
                                     weeks: HoyHowYouDo.consistencyWeeks, pauses: pauses)
        self.key = key
        cached = progress
        return progress
    }
}

// MARK: - Sesiones de la semana

/// El fondo de una tarjeta de Cómo vas: radio 24 y relleno 16, de fondo neutro (el color va en el número y la gráfica, no en
/// el fondo). Dentro de la hoja de una ficha (`howYouDoInSheet`), sin fondo ni relleno.
struct HowYouDoCardFrame: ViewModifier {
    @Environment(\.howYouDoInSheet) private var inSheet

    func body(content: Content) -> some View {
        if inSheet {
            content.frame(maxWidth: .infinity, alignment: .topLeading)
        } else {
            content
                .padding(HoyHowYouDo.padding)
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .cenitRaisedCard(cornerRadius: HoyHowYouDo.radius)
                .foregroundStyle(CenitColor.label)
        }
    }
}

extension EnvironmentValues {
    @Entry var howYouDoInSheet = false
}

// MARK: - Las hojas de antes

/// El día de Tu mes abierto en su hoja.
struct OpenDay: Identifiable, Hashable {
    var date: Date
    var id: Date { date }
}

/// Lo que ya tenía su hoja antes del Inicio nuevo.
enum BentoSheet: String, Identifiable, Hashable {
    case strength, streak, body, muscles
    var id: String { rawValue }
}

extension HoyHowYouDo {
    /// Las series de trabajo de una sesión, de lo ya leído: contarlas de la base de datos con años de historial detenía la
    /// pantalla más de un segundo.
    private static func workingSets(_ workout: Workout) -> Int {
        WorkoutDigest.value(of: workout).sets.count { $0.kind.isWorking }
    }
    /// El alto de las gráficas chicas de las fichas.
    static let bentoChart: CGFloat = 36

    /// Los nombres de los básicos en la ficha, completos: "Banca", "Sentadilla", "Peso muerto", "Dominadas".
    static func tileName(_ lift: String) -> String? {
        switch lift {
        case "bench-press": String(localized: "Banca", comment: "Por kilo de tu cuerpo: press banca")
        case "squat": String(localized: "Sentadilla")
        case "deadlift": String(localized: "Peso muerto")
        case "pull-up": String(localized: "Dominadas")
        default: nil
        }
    }

    // MARK: Racha

    /// La hoja de Racha: cuántas semanas llevas y el mapa que lo prueba: 17 semanas, un cuadrito por día, más intenso con
    /// más series, y en ámbar las que cumplieron tu meta. Tocar un día abre su sesión.
    private func streakDetail(_ progress: HoyProgress) -> some View {
        let calendar = WeekPlan.calendar
        let finished = workouts.filter { $0.endedAt != nil && $0.startedAt <= now }
        let sessions = progress.towardGoal(week)
        let excused = WeekStreak.excusedWeeks((goalsList.first?.pauses ?? []).map(\.range), calendar: calendar)
        let model = MonthCalendar(weeks: Self.historyWeeks, today: now, workouts: finished.map(\.startedAt),
                                  goal: progress.streaks.goal, plannedWeekdays: Set(sessions.pendingWeekdays), excused: excused,
                                  calendar: calendar)
        let byDay = Dictionary(grouping: finished) { calendar.startOfDay(for: $0.startedAt) }
        let sets = byDay.mapValues { day in day.reduce(0) { $0 + Self.workingSets($1) } }
        let top = Double(max(sets.values.max() ?? 1, 1))
        let columns = model.weeks.map { week in
            StreakHeatmap.Column(days: week.days.map { day in
                // Todo día que ya pasó se toca (abre su semana), entrenado o no.
                MonthStreakGrid.Day(mark: Self.mark(day.state),
                                    label: day.date > now ? nil : Self.dayLabel(day.date, workouts: byDay[day.date] ?? [], routines: routines))
            }, levels: week.days.map { Double(sets[$0.date] ?? 0) / top }, lit: week.lit, paused: week.state == .excused)
        }
        return VStack(alignment: .leading, spacing: CenitSpacing.group) {
            VStack(alignment: .leading, spacing: CenitSpacing.item) {
                HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.inline) {
                    Text(verbatim: "\(progress.streaks.current)").cenitFont(.heroNumber, numeric: true)
                        .foregroundStyle(progress.streaks.current > 0 ? CenitColor.Progress.advance.color : CenitColor.tertiaryLabel)
                    Text(progress.streaks.current == 1 ? "semana seguida" : "semanas seguidas").cenitText(.supporting)
                }
                Text(verbatim: HoyProgress.goalLine(sessions)).cenitText(.supporting, numeric: true)
            }
            .accessibilityElement(children: .combine)
            // La primera vez que ves la semana cumplida, se celebra (una vez por semana).
            StreakHeatmap(columns: columns, weekdays: Self.weekdayInitials, metLabel: Text("Semana cumplida"),
                          weekLabel: Text("Días de esta semana"),
                          // La hoja sube ya dibujada, como las otras cuatro.
                          animates: false,
                          celebrationPeriod: CenitOnce.week(now, calendar: WeekPlan.calendar),
                          legend: .init(trained: Text("entrenaste"), met: Text("semana cumplida"), streak: Text("racha")),
                          showsWeek: false) { column, row in
                openDay = OpenDay(date: model.weeks[column].days[row].date)
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text(verbatim: Self.historyAccessibility(model, progress: progress, week: week, sessions: sessions)))
            // U3d: la racha en pausa lo dice con palabras, no solo con la columna atenuada.
            if let pause = activePause {
                HStack(spacing: CenitSpacing.item) {
                    Image(systemName: "pause.circle").cenitIcon(.inRow).foregroundStyle(CenitColor.secondaryLabel)
                        .accessibilityHidden(true)
                    Text("Racha en pausa hasta el domingo · \(pause.reasonText.lowercased(with: .autoupdatingCurrent))",
                         comment: "Historial de Cómo vas: la racha pausada esta semana (de viaje, enfermo, lesión)")
                        .cenitText(.meta)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }
            if goalsList.first?.setByYouAt == nil, isFirstWeek {
                Button { bentoSheet = nil; onRoute(.goals) } label: {
                    HStack(spacing: CenitSpacing.item) {
                        Image(systemName: "target").cenitIcon(.inRow).foregroundStyle(CenitColor.Progress.strong.color)
                        Text("Pon tu meta").cenitFont(.supporting, weight: .semibold)
                        Text(verbatim: "·").cenitText(.meta)
                        Text("La de ahora es la de Curlift").cenitText(.meta).lineLimit(2)
                        Spacer(minLength: CenitSpacing.item)
                        Image(systemName: "chevron.right").cenitIcon(.chevron).foregroundStyle(CenitColor.secondaryLabel)
                    }
                    .frame(minHeight: CenitButtonHeight.minTapTarget)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.cenitPress)
                .accessibilityHint(Text("Abre Metas de la semana"))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .sheet(item: $openDay) { open in
            HoyDaySheet(day: open.date, now: now, workouts: finished, routines: routines, program: program) { id in
                openDay = nil
                bentoSheet = nil
                onRoute(.session(id))
            }
        }
    }

    /// Tu fuerza con sus fechas, para la opción "Fuerza" de la hoja de Cuerpo.
    static func strengthPoints(_ data: ProgresoData) -> [BodyMassReading] {
        data.strength.points.map { BodyMassReading(date: $0.date, kilograms: $0.value) }
    }

    /// Las semanas del historial (las mismas 17 del mapa de Constancia).
    static let historyWeeks = 17

    static func mark(_ state: MonthCalendar.DayState) -> MonthStreakGrid.Mark {
        switch state {
        case .trained: .trained
        case .today: .today
        case .planned: .planned
        case .missed: .missed
        case .future: .future
        }
    }

    /// Las iniciales de lunes a domingo. L M X J V S D: las mismas iniciales que la semana de arriba (la X evita las dos M).
    static var weekdayInitials: [String] { (1...7).map { WeekPlan.initial($0) } }

    /// "Martes 20 de octubre, Tirón A".
    static func dayLabel(_ date: Date, workouts: [Workout], routines: [Routine]) -> String {
        let day = date.formatted(.dateTime.weekday(.wide).day().month(.wide)).replacingOccurrences(of: ",", with: "").sentenceCased
        let names = workouts.map { PastSession.displayName(of: $0, routines: routines) }.joined(separator: ", ")
        return names.isEmpty ? String(localized: "\(day), descanso", comment: "Historial en VoiceOver: un día sin entrenar") : "\(day), \(names)"
    }

    /// "Últimas 17 semanas: entrenaste 52 días y cumpliste 12 semanas. Llevas 5 semanas seguidas. Esta semana: 3 de 5…".
    static func historyAccessibility(_ model: MonthCalendar, progress: HoyProgress, week: TrainingWeekData,
                                     sessions: WeekProgress<TrainingType>) -> String {
        let days = model.trainedDays
        let weeks = model.metWeeks
        let dayWord = days == 1 ? String(localized: "día") : String(localized: "días")
        let weekWord = weeks == 1 ? String(localized: "semana") : String(localized: "semanas")
        var parts = [String(localized: "Últimas \(historyWeeks) semanas: entrenaste \(days) \(dayWord) y cumpliste \(weeks) \(weekWord).",
                            comment: "Historial en VoiceOver: Últimas 17 semanas: entrenaste 52 días y cumpliste 12 semanas.")]
        let streak = progress.streaks.current
        if streak > 0 {
            parts.append(streak == 1 ? String(localized: "1 semana seguida") : String(localized: "\(streak) semanas seguidas"))
        }
        parts.append(String(localized: "Esta semana: \(week.barAccessibility(sessions))", comment: "Tu mes: Esta semana: 3 de 5…"))
        return parts.joined(separator: " ")
    }

    // MARK: Las hojas

    /// Tus básicos para la hoja de Cuerpo, si hay.
    private func strengthLifts(_ data: ProgresoData) -> HoyStrengthLifts? {
        let strands = strandsMemo.strands(data: data, workouts: workouts, now: now)
        return strands.isEmpty ? nil : HoyStrengthLifts(data: data, strands: strands)
    }

    @ViewBuilder
    private func bentoDetail(_ sheet: BentoSheet, progress: HoyProgress) -> some View {
        let data = progress.progreso
        switch sheet {
        case .body:
            HoyBodySheet(now: now, first: bodyAnswer, strengthChange: data.strength.change, strengthCurve: data.strengthIndex,
                         strengthPoints: Self.strengthPoints(data),
                         strengthLifts: strengthLifts(data))
        case .strength:
            bentoSheetScreen(Text("Tu fuerza")) {
                Picker(selection: $strengthPeriod) {
                    Text("1M").tag(ProgressPeriod.month)
                    Text("3M").tag(ProgressPeriod.threeMonths)
                    Text("1A").tag(ProgressPeriod.year)
                } label: { Text("Periodo") }
                .pickerStyle(.segmented)
            } content: {
                smallStrength(progress)
                if bodyWeight?.latest != nil { relativeStrength(data) }
            }
        case .streak:
            bentoSheetScreen(Text("Racha")) { streakDetail(progress) }
        case .muscles:
            let series = weekSeries
            bentoSheetScreen(Text("Series esta semana"), subtitle: weekSpan(series)) {
                HoySeriesPanel(series: series, now: now)
                CenitCardHeader(Text("Series por semana"), subtitle: data.weeklyAverageText.map { Text($0) }) { EmptyView() }
                setsDetail(data)
            }
        }
    }

    /// «Del lunes 19 al domingo 25».
    private func weekSpan(_ series: HoySeries) -> Text? {
        guard let first = series.first, let last = series.last else { return nil }
        let format = Date.FormatStyle.dateTime.weekday(.wide).day()
        if series.ahead > 0 { return Text("Hecho y por hacer, al \(last.formatted(format))") }
        return Text("Del \(first.formatted(format)) al \(last.formatted(format))")
    }

    @ViewBuilder
    private func setsDetail(_ data: ProgresoData) -> some View {
        // Adentro, el mismo estilo que afuera: rayitas apiladas.
        WeekColumns(weeks: data.weeklyColumns, average: data.weeklyTotals.average,
                    axis: data.weeklyAxis.map { Text($0) },
                    previous: comparing && data.weeklyPrevious.contains { $0 > 0 } ? data.weeklyPrevious : nil,
                    ticks: true, selection: $selectedWeek)
        Text("Últimas 12 semanas. Cada pila cuenta series de trabajo sin calentamientos. La raya marca tu promedio.")
            .cenitText(.meta).fixedSize(horizontal: false, vertical: true)
        if data.weeklyPrevious.contains(where: { $0 > 0 }) {
            // Al centro, bajo la gráfica.
            CapsuleButton(.secondary, size: .filter) { comparing.toggle() } label: {
                Text(comparing ? "Punteado: las 12 semanas de antes" : "Comparar con las 12 semanas de antes")
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func bentoSheetScreen<Content: View>(_ title: Text, subtitle: Text? = nil,
                                                 @ViewBuilder content: () -> Content) -> some View {
        bentoSheetScreen(title, subtitle: subtitle, trailing: { EmptyView() }, content: content)
    }

    private func bentoSheetScreen<Trailing: View, Content: View>(_ title: Text, subtitle: Text? = nil,
                                                                 @ViewBuilder trailing: () -> Trailing,
                                                                 @ViewBuilder content: () -> Content) -> some View {
        HoySheetScreen(title: title, subtitle: subtitle, clearsCamera: true, trailing: trailing, content: content) { EmptyView() }
        .environment(\.howYouDoInSheet, true)
        .cenitChartEmphasis(.progress)
    }
}


/// Cuándo se vuelve a leer la ficha Cuerpo: al volver a la app y al cambiar tu peso anotado. Cuánto se espera a Salud antes
/// de que «Tu peso» diga «Anota tu peso o conecta Salud».
enum BodyWeightWait {
    /// Si la vez pasada Salud sí tenía tu peso, se le espera más: la nota no aparece para irse enseguida.
    static func patience(known: Bool) -> Duration { known ? .seconds(2) : .milliseconds(250) }
}

private struct BodyWeightReload: Equatable {
    let active: Bool
    let own: [BodyMassReading]
}
