import SwiftUI
import SwiftData
import HealthKit
import HealthKitUI
import Charts
import CenitCore
import CenitDesign

// MARK: - Cuerpo, en hoja

/// Cuerpo desde Cómo vas: una hoja a la medida de lo que trae, sin hueco abajo.
///
/// Sin lecturas, conectar Apple Salud de verdad: iOS muestra su hoja de permiso una sola vez; si ya se contestó, pedir otra
/// vez no hace nada, así que la hoja lo dice y lleva a Salud, donde se enciende Cénit. El permiso se pide desde esta hoja
/// (`healthDataAccessRequest`): pedido con `HKHealthStore.requestAuthorization`, iOS lo presenta desde la pantalla de abajo,
/// que ya tiene esta hoja encima, y no se ve nada (la prueba `testBodyConnectsToHealth`).
struct HoyBodySheet: View {
    /// Lo que contestó Salud: tus lecturas o que no hay, y entonces si pedir el permiso abriría la hoja del sistema.
    struct Answer {
        /// Las medidas que ya contestaron: cada una llega cuando puede.
        var histories: [BodyMetric: [BodyMassReading]] = [:]
        var canAsk: Bool?
        /// Ya contestaron las cuatro.
        var isComplete = false

        /// Ya se puede enseñar: llegó tu peso o ya se sabe todo.
        var isReady: Bool { isComplete || !(histories[.bodyMass] ?? []).isEmpty }

        /// Lo que va llegando encima de lo que ya se veía: mientras se vuelve a leer, nada se borra.
        func over(_ older: Answer?) -> Answer {
            guard let older, !isComplete else { return self }
            return Answer(histories: older.histories.merging(histories) { $1 }, canAsk: canAsk ?? older.canAsk, isComplete: older.isComplete)
        }
    }

    let now: Date
    /// Lo que Salud ya le contestó a Cómo vas (nil: todavía nada). Con eso la hoja abre completa; sin eso, abría chica con
    /// una ruedita y luego brincaba a su alto.
    var first: Answer?
    /// Cuánto cambió tu fuerza en los mismos 3 meses (0.11 es +11 %).
    let strengthChange: Double?
    /// La curva de tu fuerza en esos meses (para su línea chica).
    let strengthCurve: [Double]
    /// Tu fuerza con sus fechas: la opción "Fuerza" del selector.
    var strengthPoints: [BodyMassReading] = []
    /// Tus básicos bajo la curva de Fuerza (la hoja conserva su alto y quedaba un hueco blanco debajo).
    var strengthLifts: HoyStrengthLifts? = nil

    /// Lo que enseña la hoja: una medida de Salud o tu fuerza.
    enum Choice: Hashable { case body(BodyMetric), strength }

    @Environment(\.healthAuthorizer) private var authorizer
    @Environment(\.modelContext) private var context
    @Query private var goals: [WeeklyGoals]
    /// Tu peso anotado en Cénit.
    @Query(sort: \BodyWeightEntry.date) private var ownWeights: [BodyWeightEntry]
    /// Anotar tu peso de hoy o corregir una anotación tuya.
    @State private var weighing: Weighing?
    /// Poner o cambiar tu peso meta.
    @State private var editingGoal = false
    /// Lo último que contestó Salud (nil: todavía nada; vale `first`).
    @State private var fresh: Answer?
    private var answer: Answer? { fresh ?? first }
    private var histories: [BodyMetric: [BodyMassReading]] { answer?.histories ?? [:] }
    /// Pedir el permiso abriría la hoja del sistema (nil: todavía no se sabe).
    private var canAsk: Bool? { answer?.canAsk }
    /// Salud ya contestó, aunque sea que no hay nada. Lo anotado en Cénit también la espera: abrir solo con eso cambiaba el alto
    /// y dejaba un periodo elegido sin las lecturas de Salud.
    private var loaded: Bool { answer?.isReady ?? false }
    /// Sin lecturas y con Salud en el equipo, lo principal es traerlas: su botón va al pie, siempre a la vista.
    private var connects: Bool { loaded && available.isEmpty && hasHealth }
    private var hasHealth: Bool { HealthServices.connection != .unavailable && authorizer.isAvailable }
    @State private var metric: BodyMetric = .bodyMass
    /// "Fuerza" elegida en el selector.
    @State private var showsStrength = false
    @State private var period: ProgressPeriod = .threeMonths
    /// La lectura que tocas en la curva (nil: la última).
    @State private var scrub: Int?
    /// Lo que crece la curva de Fuerza para llenar la hoja (que conserva el alto de Peso).
    @State private var strengthExtra: CGFloat = 0
    @State private var asking = false
    /// Ya se intentó traer el peso de Salud y no llegó nada: dice cómo encender el permiso.
    @State private var triedFetch = false
    /// Pide el permiso de Salud desde esta hoja.
    @State private var healthRequest = false
    private static let store = HKHealthStore()

    /// Las medidas con lecturas, en su orden.
    private var available: [BodyMetric] { BodyMetric.allCases.filter { !readings($0).isEmpty } }

    /// Todavía no contesta, y la vez pasada sí traía lecturas: su lugar se aparta para que lo demás no se mueva al llegar.
    private func isExpected(_ metric: BodyMetric) -> Bool { answer?.histories[metric] == nil && answer?.isComplete != true && Self.remembered.contains(metric) }

    private static let rememberedKey = "cenit.cuerpo.medidas"
    /// Las medidas que Salud trajo la última vez.
    static var remembered: Set<BodyMetric> {
        get {
            #if DEBUG
            // Como instalación nueva: lo que dejó otra corrida en el simulador no cuenta.
            if FirstRunLaunch.isFresh() { return [] }
            #endif
            let kept = Set(UserDefaults.standard.stringArray(forKey: rememberedKey) ?? [])
            return Set(BodyMetric.allCases.filter { kept.contains($0.identifier.rawValue) })
        }
        set { UserDefaults.standard.set(newValue.map(\.identifier.rawValue).sorted(), forKey: rememberedKey) }
    }

    /// Las lecturas de una medida: las de Salud y, en el peso, las que anotaste en Cénit.
    private func readings(_ metric: BodyMetric) -> [BodyMassReading] {
        let health = histories[metric] ?? []
        return metric == .bodyMass ? BodyWeightLog.merged(health, own: ownWeights.map(\.reading)) : health
    }

    /// De dónde salen las lecturas: "De Apple Salud", "Anotado en Cénit" o los dos.
    private var source: Text {
        // La muestra que Cénit guardó con tu anotación no es "de Salud".
        let health = histories.values.contains { $0.contains { !$0.fromCenit } }
        switch (health, !ownWeights.isEmpty) {
        case (true, true): return Text("De Apple Salud y Curlift")
        case (false, true): return Text("Anotado en Curlift")
        default: return Text("De Apple Salud")
        }
    }

    var body: some View {
        // La frase junto a tu fuerza, solo cuando hablan del mismo tiempo (3 meses) y de tu peso.
        let strength = metric == .bodyMass && period == .threeMonths ? strengthChange : nil
        let data = BodyWeightData(readings: readings(metric), period: period, now: now, strengthChange: strength,
                                  metric: metric)
        // Al cambiar de medida o pasar a Fuerza la hoja conserva su alto.
        HoySheetScreen(title: Text("Cuerpo"), subtitle: source, keepsHeight: true, clearsCamera: true, showsFooter: connects, trailing: { EmptyView() }) {
            if !loaded {
                // Mientras Salud contesta, la hoja ya abre del alto que tuvo la última vez.
                VStack(alignment: .leading, spacing: CenitSpacing.sheetGap) {
                    BodyCurveToFill().frame(height: BodyTile.ghostHeight)
                    HStack(spacing: CenitSpacing.item) {
                        ProgressView()
                        Text("Buscando tu peso…").cenitText(.supporting)
                    }
                    .accessibilityElement(children: .combine)
                }
                .frame(maxWidth: .infinity, minHeight: max(HoySpace.body.remembered, Self.waitingHeight), alignment: .topLeading)
            } else if let latest = data.latest {
                if choices.count > 1 {
                    SegmentedCapsule(selection: choice, options: choices)
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                        .accessibilityLabel(Text("Medida"))
                }
                // Fuerza mide lo mismo que Peso: su curva crece lo que falte, así la hoja no se achica ni deja blanco abajo.
                if showsStrength {
                    VStack(alignment: .leading, spacing: CenitSpacing.sheetGap) { strengthView }
                        .onGeometryChange(for: CGFloat.self) { proxy in
                            // Lo que queda libre de la hoja debajo de Fuerza (lo visible menos lo que ya ocupa).
                            (proxy.bounds(of: .scrollView)?.maxY ?? proxy.size.height) - proxy.size.height
                        } action: { slack in
                            strengthExtra = Self.extra(current: strengthExtra, slack: slack)
                        }
                } else {
                    VStack(alignment: .leading, spacing: CenitSpacing.sheetGap) { bodyView(data, latest: latest) }
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { if metric == .bodyMass { HoySpace.body.remember($0) } }
                }
            } else {
                VStack(alignment: .leading, spacing: CenitSpacing.sheetGap) { connect }
            }
        } footer: { connectButton }
        .healthDataAccessRequest(store: Self.store, shareTypes: HealthKitAuthorizer.shareTypes,
                                 readTypes: HealthKitAuthorizer.readTypes, trigger: healthRequest) { _ in
            Task { @MainActor in
                await load()
                triedFetch = true
                asking = false
            }
        }
        // Los selectores en el color del tema (rosa Cuerpo; lila si ves tu fuerza).
        .onChange(of: metric) { scrub = nil }
        .onChange(of: period) { scrub = nil }
        .task { await load() }
        .sheet(item: $weighing) { target in weighSheet(target) }
    }

    /// Lo que crece la curva de Fuerza: lo que ya creció más lo que sobra abajo, dejando el aire de la orilla de la hoja (el
    /// área segura y su margen). Nunca encoge la curva por debajo de su alto.
    static func extra(current: CGFloat, slack: CGFloat) -> CGFloat {
        max(0, (current + slack - bottomAir).rounded())
    }

    /// El alto de lo de adentro mientras Salud no contesta y nunca se han visto lecturas: el de tu peso completo. Con menos,
    /// la hoja crecía al llegar.
    static let waitingHeight: CGFloat = 680

    /// El aire que se deja abajo al estirar Fuerza: el margen de la hoja (el área segura ya queda fuera).
    static let bottomAir: CGFloat = CenitSpacing.sheetGap

    /// Las opciones del selector: las medidas con lecturas y, si hay curva, tu fuerza.
    private var choices: [SegmentedCapsule<Choice>.Option] {
        BodyMetric.allCases.filter { available.contains($0) || isExpected($0) }.map { .init(Choice.body($0), title: $0.title) }
            + (strengthPoints.count >= 2 ? [.init(Choice.strength, title: Text("Fuerza"))] : [])
    }

    private var choice: Binding<Choice> {
        Binding {
            showsStrength ? .strength : .body(metric)
        } set: { picked in
            // Una medida que todavía no llega no se puede ver.
            if case .body(let picked) = picked, readings(picked).isEmpty { return }
            scrub = nil
            if case .body(let picked) = picked { metric = picked; showsStrength = false } else { showsStrength = true }
        }
    }

    /// Tu fuerza en la hoja de Cuerpo: cuánto subió, en lila, y su curva que se toca.
    @ViewBuilder
    private var strengthView: some View {
        if let first = strengthPoints.first, let last = strengthPoints.last, first.kilograms > 0 {
            let shown = scrub.flatMap { strengthPoints.indices.contains($0) ? strengthPoints[$0] : nil } ?? last
            let change = shown.kilograms / first.kilograms - 1
            VStack(alignment: .leading, spacing: CenitSpacing.line) {
                Text(verbatim: HoyStrengthCard.percent(change, zero: true)).cenitFont(.heroNumber, numeric: true)
                    .foregroundStyle(CenitColor.Progress.strong.color)
                    .contentTransition(.numericText(value: change))
                Text(verbatim: HoyStrengthCard.caption(change: change, start: first.date, scrubbed: scrub == nil ? nil : shown.date))
                    .cenitText(.supporting)
            }
            .animation(CenitMotion.tick, value: shown.date)
            .accessibilityElement(children: .combine)
            BodyScrubChart(readings: strengthPoints, labels: [HoyStrengthCard.day(first.date), String(localized: "hoy")],
                           selection: $scrub, accessibilityLabel: Text("Tu fuerza"), color: CenitColor.Progress.strong.color,
                           height: BodyScrubChart.height + strengthExtra)
            if let strengthLifts { strengthLifts.padding(.top, CenitSpacing.item) }
        }
    }

    @ViewBuilder
    private func curve(_ data: BodyWeightData) -> some View {
        if WeightChart.useCharts {
            WeightChartCharts(readings: data.inPeriod, labels: data.curveLabels(), selection: $scrub,
                              accessibilityLabel: Text(data.curveAccessibility), valueText: { metric.text($0) }, now: data.now)
        } else {
            BodyScrubChart(readings: data.inPeriod, labels: data.curveLabels(), selection: $scrub,
                           accessibilityLabel: Text(data.curveAccessibility))
        }
    }

    @ViewBuilder
    private func bodyView(_ data: BodyWeightData, latest: BodyMassReading) -> some View {
                headline(data, latest: latest)
                SegmentedCapsule(selection: $period.animation(nil), options: ProgressPeriod.allCases.map { .init($0, title: $0.title) })
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .accessibilityLabel(Text("Periodo"))
                // Con menos de dos lecturas en el periodo, si hay más atrás se dibuja todo tu historial; con una sola
                // lectura, la curva punteada que espera la siguiente. La gráfica nunca queda vacía.
                if data.inPeriod.count >= 2 {
                    curve(data)
                } else if data.readings.count >= 2 {
                    // (crítica UX): dibujar todo el historial bajo «3 meses» contradecía el selector. Al abrir ya se elige
                    // el periodo que tiene datos (`load`); si tú escoges uno corto sin lecturas, se dice.
                    BodyCurveToFill().frame(height: BodyTile.ghostHeight)
                    Text("Muy pocas lecturas en este periodo: toca «Año» o «Todo» para ver tu curva").cenitText(.meta)
                } else {
                    BodyCurveToFill().frame(height: BodyTile.ghostHeight)
                    Text("Con tu siguiente lectura aquí verás cómo cambia").cenitText(.meta)
                }
                if metric == .bodyMass {
                    weighRow
                    goalRow(latest: latest.kilograms)
                }
                if metric == .bodyMass {
                    tiles(BodyWeightData(readings: histories[.bodyFat] ?? [], period: .threeMonths, now: now, strengthChange: nil,
                                         metric: .bodyFat))
                }
                recent(data)
    }

    /// Todo lo de Cuerpo que hay en Salud y, si no hay nada, si todavía se puede pedir el permiso. Las cuatro medidas se leen a la vez;
    /// `arrived` recibe lo que hay cada vez que llega una.
    static func read(now: Date, authorizer: any HealthAuthorizing, source: (@Sendable (BodyMetric) async -> [BodyMassReading])? = nil,
                     arrived: (Answer) -> Void = { _ in }) async -> Answer {
        var result = Answer()
        let health = HealthServices.health
        let history = source ?? { await health.bodyHistory($0, from: .distantPast, to: now) }
        await withTaskGroup(of: (BodyMetric, [BodyMassReading]).self) { group in
            for metric in BodyMetric.allCases {
                group.addTask { (metric, await history(metric)) }
            }
            for await (metric, readings) in group {
                result.histories[metric] = readings
                arrived(result)
            }
        }
        if result.histories.values.allSatisfy(\.isEmpty) { result.canAsk = await authorizer.needsRequest() }
        result.isComplete = true
        remembered = Set(result.histories.filter { !$0.value.isEmpty }.keys)
        return result
    }

    /// (crítica UX): con pocas lecturas, abre en el periodo más corto que sí tiene curva, para que el selector, la frase y
    /// la gráfica digan lo mismo.
    private func choosePeriod() {
        if let shortest = ProgressPeriod.allCases.first(where: { candidate in
            BodyWeightData(readings: readings(metric), period: candidate, now: now, strengthChange: nil, metric: metric).inPeriod.count >= 2
        }), ProgressPeriod.allCases.firstIndex(of: shortest) ?? 0 > ProgressPeriod.allCases.firstIndex(of: period) ?? 0 {
            period = shortest
        }
    }

    /// Si no hay peso, la primera medida que tenga algo.
    private func chooseMetric() {
        if readings(metric).isEmpty, let first = BodyMetric.allCases.first(where: { !readings($0).isEmpty }) {
            metric = first
        }
    }

    private func load() async {
        let opened = loaded
        if opened {
            choosePeriod()
            chooseMetric()
        }
        var isFirst = !opened
        let loading = await Self.read(now: now, authorizer: authorizer, arrived: { part in
            fresh = part.over(answer)
            guard isFirst, loaded else { return }
            isFirst = false
            choosePeriod()
        })
        fresh = loading
        if isFirst { choosePeriod() }
        chooseMetric()
        // Tu peso de Salud llega también a Tú y a la pantalla principal, no solo a esta hoja. Va al final: la hoja no lo espera.
        if !(loading.histories[.bodyMass] ?? []).isEmpty { await HealthProfileSync.refresh(context: context) }
        #if DEBUG
        // `-cenitCuerpoPunto <n>` (capturas): la curva ya tocada en esa lectura.
        if let point = LaunchFlags.integer("cenitCuerpoPunto") { scrub = point }
        // `-cenitCuerpoAnotar YES` (capturas): la hoja de anotar tu peso de hoy, abierta.
        if LaunchFlags.bool("cenitCuerpoAnotar") { weighing = .today }
        // `-cenitCuerpoFuerza YES` (capturas): abre en Peso y al segundo pasa a Fuerza, como un toque en el selector.
        if LaunchFlags.bool("cenitCuerpoFuerza") {
            try? await Task.sleep(for: .seconds(1))
            showsStrength = true
        }
        #endif
    }

    // MARK: Tu peso de hoy

    /// A qué va la hoja de anotar: tu peso de hoy o una anotación tuya.
    enum Weighing: Identifiable, Hashable {
        case today
        case entry(PersistentIdentifier)
        var id: Self { self }
    }

    /// "Anotar tu peso de hoy ›" o, si ya lo anotaste, "Hoy: 78.4 kg · Corregir ›".
    private var weighRow: some View {
        let today = ownWeights.last { WeekPlan.calendar.isDate($0.date, inSameDayAs: now) }
        return Button { weighing = .today } label: {
            HStack(spacing: CenitSpacing.item) {
                Image(systemName: "scalemass").cenitIcon(.inRow).foregroundStyle(CenitColor.Topic.body.color)
                Group {
                    if let today {
                        TrainingSummaryText(String(localized: "Hoy: \(MassText.string(today.kilograms)) · Corregir", comment: "Cuerpo: Hoy: 78.4 kg · Corregir"))
                    } else {
                        Text("Anotar tu peso de hoy")
                    }
                }
                .cenitFont(.supporting, weight: .semibold)
                Spacer(minLength: CenitSpacing.item)
                Image(systemName: "chevron.right").cenitIcon(.chevron).foregroundStyle(CenitColor.secondaryLabel)
            }
            .padding(.horizontal, CenitSpacing.group)
            .frame(minHeight: CenitButtonHeight.minTapTarget)
            .background(CenitFill(), in: RoundedRectangle(cornerRadius: CenitRadius.row, style: .continuous))
        }
        .buttonStyle(.cenitPress)
    }

    @ViewBuilder
    private func weighSheet(_ target: Weighing) -> some View {
        let latest = readings(.bodyMass).last?.kilograms
        switch target {
        case .today:
            let today = ownWeights.last { WeekPlan.calendar.isDate($0.date, inSameDayAs: now) }
            BodyWeightEditor(title: Text("Tu peso de hoy"), subtitle: Text(Self.day(now, now: now)),
                             kilograms: BodyWeightEditor.initial(today: today, latest: latest, in: context), save: { BodyWeightLog.record($0, now: now, in: context) != nil },
                             delete: today.map { entry in { BodyWeightLog.delete(entry, in: context) } })
        case .entry(let id):
            if let entry = ownWeights.first(where: { $0.persistentModelID == id }) {
                BodyWeightEditor(title: Text("Tu peso"), subtitle: Text(Self.day(entry.date, now: now)), kilograms: entry.kilograms,
                                 save: { BodyWeightLog.correct(entry, to: $0, in: context) },
                                 delete: { BodyWeightLog.delete(entry, in: context) })
            }
        }
    }

    // MARK: Tu peso meta

    /// "Meta 76 kg · faltan 2.4 kg ›" o "Pon tu peso meta ›": abre el editor.
    private func goalRow(latest: Double) -> some View {
        let goal = goals.first?.bodyWeightGoal
        return Button { editingGoal = true } label: {
            HStack(spacing: CenitSpacing.item) {
                Image(systemName: "flag.checkered").cenitIcon(.inRow).foregroundStyle(CenitColor.Topic.body.color)
                Group {
                    if let goal {
                        TrainingSummaryText(String(localized: "Meta \(MassText.string(goal)) · faltan \(MassText.string(abs(latest - goal)))",
                             comment: "Cuerpo: Meta 76 kg · faltan 2.4 kg"))
                    } else {
                        Text("Pon tu peso meta")
                    }
                }
                .cenitFont(.supporting, weight: .semibold)
                Spacer(minLength: CenitSpacing.item)
                Image(systemName: "chevron.right").cenitIcon(.chevron).foregroundStyle(CenitColor.secondaryLabel)
            }
            .padding(.horizontal, CenitSpacing.group)
            .frame(minHeight: CenitButtonHeight.minTapTarget)
            .background(CenitFill(), in: RoundedRectangle(cornerRadius: CenitRadius.row, style: .continuous))
        }
        .buttonStyle(.cenitPress)
        .sheet(isPresented: $editingGoal) {
            BodyGoalEditor(current: latest, goal: goal) { value in
                WeeklyGoals.setBodyWeight(value, now: .now, in: context)
                context.saveOrReport()
            }
        }
    }

    // MARK: El número

    /// El valor en grande y, debajo, la frase del periodo; al arrastrar, el de ese punto y su día. Siempre dos renglones:
    /// nada brinca.
    private func headline(_ data: BodyWeightData, latest: BodyMassReading) -> some View {
        let shown = scrub.flatMap { data.inPeriod.indices.contains($0) ? data.inPeriod[$0] : nil } ?? latest
        return VStack(alignment: .leading, spacing: CenitSpacing.line) {
            HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.inline) {
                Text(metric.number(shown.kilograms)).cenitFont(.heroNumber, numeric: true)
                    .contentTransition(.numericText(value: shown.kilograms))
                if let symbol = metric.symbol { Text(verbatim: symbol).cenitText(.supporting) }
            }
            Group {
                let when = shown.date.formatted(.dateTime.day().month(.abbreviated).hour().minute())
                if shown.isOwn || shown.fromCenit {
                    Text("\(when) · Curlift")
                } else {
                    Text("\(when) · Apple Salud")
                }
                if scrub == nil {
                    if data.inPeriod.count > 1 { Text(data.sentence) }
                    else if data.inPeriod.isEmpty { Text("Última lectura fuera del periodo") }
                    else { Text("Una sola lectura en este periodo") }
                }
            }
            .cenitText(.supporting)
            .fixedSize(horizontal: false, vertical: true)
            .contentTransition(.opacity)
        }
        .animation(CenitMotion.tick, value: shown.date)
        .accessibilityElement(children: .combine)
    }

    /// "Hoy", "Ayer" o "martes 13 de octubre".
    static func day(_ date: Date, now: Date) -> String {
        let calendar = WeekPlan.calendar
        if calendar.isDate(date, inSameDayAs: now) { return String(localized: "Hoy") }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now), calendar.isDate(date, inSameDayAs: yesterday) {
            return String(localized: "Ayer")
        }
        return date.formatted(.dateTime.weekday(.wide).day().month(.wide)).sentenceCased
    }

    // MARK: Las últimas lecturas

    /// Las últimas lecturas de la medida elegida, con la receta de filas.
    private func recent(_ data: BodyWeightData) -> some View {
        CenitSection(Text("Últimas lecturas"), icon: "clock.arrow.circlepath") {
            CenitRowGroup {
                ForEach(Array(data.recent.enumerated()), id: \.offset) { _, reading in
                    if reading.isOwn, let entry = ownWeights.first(where: { $0.date == reading.date }) {
                        // La tuya se corrige o se quita al tocarla.
                        CenitListRow(Text(data.dayLabel(reading.date)), detail: Text("Anotado en Curlift"),
                                     value: Text(metric.text(reading.kilograms))) {
                            weighing = .entry(entry.persistentModelID)
                        }
                    } else {
                        CenitListRow(Text(data.dayLabel(reading.date)), value: Text(metric.text(reading.kilograms)))
                    }
                }
            }
        }
    }

    // MARK: Conectar Apple Salud

    /// Sin lecturas: qué se lee y cómo conectarlo. Si iOS ya no va a mostrar su hoja, lleva a Salud y dice dónde tocar.
    @ViewBuilder
    private var connect: some View {
        // Arriba, la forma que tendrá tu curva.
        BodyCurveToFill().frame(height: BodyTile.ghostHeight)
        VStack(alignment: .leading, spacing: CenitSpacing.item) {
            Text("Todavía sin lecturas").cenitText(.cardTitle)
            Group {
                if !hasHealth {
                    Text("Apple Salud no está en este equipo")
                } else if canAsk == false {
                    Text(HealthWeightFetch.notArrivedLine(tried: triedFetch))
                } else {
                    Text("Conecta Apple Salud para ver tu peso y tu composición junto a tu fuerza.")
                }
            }
            .cenitText(.supporting)
            .fixedSize(horizontal: false, vertical: true)
        }
        // Sin Salud también se puede: tu peso anotado en Cénit.
        ActionRow(systemImage: "plus", title: Text("Anotar mi peso"), subtitle: Text("Lo escribes tú; se guarda en Curlift y en Salud")) {
            weighing = .today
        }
        if hasHealth {
            PermissionRow(systemImage: "scalemass", title: Text("Peso"), detail: Text("Lee tus lecturas y guarda lo que anotas en Curlift"),
                          access: Text("Lee y guarda"))
            PermissionRow(systemImage: "drop", title: Text("Grasa, masa magra e IMC"), detail: Text("Curlift solo lo lee; nunca lo cambia"),
                          access: Text("Lee"))
            if canAsk == false, triedFetch { steps }
        }
    }

    /// Lo principal de la hoja sin lecturas.
    @ViewBuilder
    private var connectButton: some View {
        if canAsk == false {
            // Pide el permiso (si iOS aún puede) y vuelve a leer tu peso; ya no abre Salud. iOS ya contestó el permiso, así
            // que pedirlo otra vez no hace nada y la hoja del sistema no regresa. Se lee directo y, si no llega, se enseñan
            // los pasos para encenderlo (`steps`), bien a la vista.
            CapsuleButton(asking ? "Buscando tu peso…" : "Traer de Salud", role: .primary, fullWidth: true) {
                asking = true
                Task { await load(); triedFetch = true; asking = false }
            }
            .disabled(asking)
        } else {
            Button {
                asking = true
                if HealthServices.mode == .healthKit {
                    healthRequest.toggle()
                } else {
                    // Demos y pruebas: el autorizador de mentira, sin la hoja del sistema.
                    Task {
                        _ = await authorizer.requestAuthorization()
                        await load()
                        asking = false
                    }
                }
            } label: {
                Text("Conectar Apple Salud")
            }
            .buttonStyle(.cenitCapsule(.primary, size: .primary, fullWidth: true))
            .disabled(asking)
        }
    }

    /// Los pasos para encender el permiso, cuando «Traer de Salud» no trajo nada. Una ficha con su ícono, los pasos
    /// numerados en círculos como una guía, y abajo el atajo a Ajustes. El caso que lo provocó: el acceso a Salud estaba en
    /// «limitado» y en esos días no había lecturas.
    private var steps: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.item) {
            HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.inline) {
                Image(systemName: "heart.text.square").foregroundStyle(CenitColor.Topic.body.color)
                Text("Tu peso no llegó de Salud").cenitText(.cardTitle)
            }
            Text("Así se enciende, una sola vez:").cenitText(.supporting)
            VStack(alignment: .leading, spacing: CenitSpacing.inline) {
                step(1, Text("Abre **Ajustes › Salud › Acceso a datos y dispositivos**"))
                step(2, Text("Toca **Curlift**"))
                step(3, Text("En «Permitir que Curlift lea datos», enciende **Peso** y deja el acceso **completo**"))
                step(4, Text("Regresa y toca **Traer de Salud**"))
            }
            Text("Si tu báscula no guarda en Salud, no hay peso que leer: anótalo tú.")
                .cenitText(.meta)
            CapsuleButton("Abrir Ajustes", role: .secondary, fullWidth: true) {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CenitSpacing.item)
        .background(CenitFill(), in: RoundedRectangle(cornerRadius: CenitRadius.row, style: .continuous))
    }

    private func step(_ number: Int, _ text: Text) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.inline) {
            Text(number, format: .number)
                .cenitText(.chip)
                .monospacedDigit()
                .padding(.horizontal, CenitSpacing.inline)
                .background(Capsule().fill(.quaternary))
                .accessibilityLabel(Text("Paso \(number)"))
            text.cenitText(.bodyText)
        }
    }

    // MARK: Las dos fichas

    /// La grasa (rosa de Cuerpo) y tu fuerza (lila): el valor, qué es y cómo cambió, con su línea chica arriba a la
    /// derecha. Mismo alto, mismas orillas.
    @ViewBuilder
    private func tiles(_ fatData: BodyWeightData) -> some View {
        let fatTile = fatData.latest.map { latest in
            BodyStatTile(icon: "drop.fill", tint: CenitColor.Topic.body.color,
                         value: BodyMetric.bodyFat.text(latest.kilograms), label: Text("grasa"),
                         detail: fatData.change.map { Text("\(BodyMetric.bodyFat.text($0, sign: true)) en 3 meses") },
                         curve: fatData.curveValues)
        }
        let strengthTile = strengthChange.map { change in
            BodyStatTile(icon: "chart.line.uptrend.xyaxis", tint: CenitColor.Progress.strong.color,
                         value: HoyStrengthCard.percent(change), label: Text("tu fuerza"),
                         detail: Text("en el mismo tiempo"), curve: strengthCurve)
        }
        if fatTile != nil || strengthTile != nil || isExpected(.bodyFat) {
            HStack(alignment: .top, spacing: CenitSpacing.item) {
                if fatTile == nil, isExpected(.bodyFat) {
                    BodyStatTile(icon: "drop.fill", tint: CenitColor.Topic.body.color, value: BodyMetric.bodyFat.text(20), label: Text("grasa"),
                                 detail: Text("\(BodyMetric.bodyFat.text(1, sign: true)) en 3 meses"), curve: [])
                        .redacted(reason: .placeholder)
                        .accessibilityHidden(true)
                }
                fatTile
                strengthTile
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Una ficha de Cuerpo: el ícono en su círculo de color y la línea chica arriba; el valor y, debajo, qué es y su cambio.
struct BodyStatTile: View {
    let icon: String
    let tint: Color
    let value: String
    let label: Text
    let detail: Text?
    let curve: [Double]

    static let iconSize: CGFloat = 28
    static let tintFill: Double = 0.16
    /// La línea chica: llena lo que queda junto al ícono, de 36 de alto.
    static let sparkHeight: CGFloat = 36

    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.item) {
            HStack(alignment: .center) {
                Image(systemName: icon)
                    .cenitIcon(.chevron)
                    .foregroundStyle(tint)
                    .frame(width: Self.iconSize, height: Self.iconSize)
                    .background(tint.opacity(Self.tintFill), in: Circle())
                Spacer(minLength: CenitSpacing.item)
                if curve.count >= 2 {
                    Sparkline(values: curve, color: tint).frame(maxWidth: .infinity).frame(height: Self.sparkHeight)
                }
            }
            VStack(alignment: .leading, spacing: CenitSpacing.line) {
                // El dato en el color de su tema, como afuera (rosa el cuerpo, lila la fuerza).
                Text(verbatim: value).cenitFont(.rowTitle, weight: .semibold, numeric: true, rounded: true)
                    .foregroundStyle(tint)
                label.cenitFont(.meta, weight: .semibold).foregroundStyle(CenitColor.label)
                if let detail { detail.cenitText(.meta).lineLimit(2).fixedSize(horizontal: false, vertical: true) }
            }
            Spacer(minLength: 0)
        }
        .padding(CenitSpacing.group)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(CenitFill(), in: RoundedRectangle(cornerRadius: CenitRadius.row, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// Una línea chica sin ejes: la receta `CenitCurve` en chico, con la raya del valor de partida, un punto por lectura y el
/// final con su halo, que cabe entero (medio halo de aire en las orillas).
struct Sparkline: View {
    let values: [Double]
    let color: Color

    static let line: CGFloat = 2

    var body: some View {
        Canvas { context, size in
            let points = Self.points(values, in: size)
            guard let last = points.last else { return }
            CenitCurve.start(points, width: size.width, in: &context)
            CenitCurve.dots(points, color: color, in: &context)
            var path = Path()
            path.addLines(points)
            context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: Self.line, lineCap: .round, lineJoin: .round))
            CenitCurve.end(last, color: color, in: &context)
        }
        .accessibilityHidden(true)
    }

    static func points(_ values: [Double], in size: CGSize) -> [CGPoint] {
        guard let low = values.min(), let high = values.max() else { return [] }
        let span = max(high - low, 1e-9)
        let inset = CenitCurve.halo / 2
        return values.enumerated().map { index, value in
            CGPoint(x: inset + (size.width - 2 * inset) * CGFloat(index) / CGFloat(max(1, values.count - 1)),
                    y: inset + (size.height - 2 * inset) * (1 - CGFloat((value - low) / span)))
        }
    }
}

/// La curva del peso que se arrastra: la línea de 2.5 con un velo debajo y el punto de hoy. Al tocarla o arrastrar, una
/// raya vertical y el punto marcan la lectura más cercana (y vibra al pasar de una a otra); al soltar vuelve a hoy.
struct BodyScrubChart: View {
    let readings: [BodyMassReading]
    let labels: [String]
    @Binding var selection: Int?
    let accessibilityLabel: Text
    /// El color del dato: rosa en Cuerpo, lila en Tu fuerza (FS).
    var color: Color = CenitColor.Topic.body.color
    /// El alto de la curva (Fuerza en la hoja de Cuerpo crece para medir lo que Peso).
    var height: CGFloat = Self.height

    static let height: CGFloat = 140
    /// El punto de cada lectura.
    static let dataDot: CGFloat = 5
    static let dataDotOpacity = 0.7
    static let line: CGFloat = 2.5
    static let dot: CGFloat = 10
    static let dotRing: CGFloat = 2
    static let veil: Double = 0.14
    /// El aire en las orillas: medio halo del punto final, para que nunca se corte.
    static let pad: CGFloat = CenitCurve.halo / 2

    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.item) {
            GeometryReader { proxy in
                let points = Self.points(readings, in: proxy.size)
                Canvas { context, size in draw(points, in: &context, size: size) }
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                let nearest = points.indices.min { abs(points[$0].x - value.location.x) < abs(points[$1].x - value.location.x) }
                                if nearest != selection { selection = nearest }
                            }
                            .onEnded { _ in selection = nil }
                    )
            }
            .frame(height: height)
            HStack(spacing: 0) {
                ForEach(Array(labels.enumerated()), id: \.offset) { index, label in
                    if index > 0 { Spacer(minLength: CenitSpacing.item) }
                    Text(verbatim: label).lineLimit(1)
                }
            }
            .cenitText(.meta)
            .accessibilityHidden(true)
        }
        .sensoryFeedback(.selection, trigger: selection) { _, new in new != nil }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityAddTraits(.isImage)
    }

    /// x por fecha, y entre lo más bajo y lo más alto, con aire para el punto.
    static func points(_ readings: [BodyMassReading], in size: CGSize) -> [CGPoint] {
        guard let start = readings.first?.date, let end = readings.last?.date, end > start,
              let low = readings.map(\.kilograms).min(), let high = readings.map(\.kilograms).max() else { return [] }
        let span = max(high - low, 0.5)
        let inset = pad
        return readings.map { reading in
            CGPoint(x: inset + (size.width - 2 * inset) * CGFloat(reading.date.timeIntervalSince(start) / end.timeIntervalSince(start)),
                    y: pad + (size.height - 2 * pad) * (1 - CGFloat((reading.kilograms - low) / span)))
        }
    }

    /// La receta de las curvas (`CenitCurve`, CH): relleno, raya de partida, un punto por lectura y el final con su halo.
    private func draw(_ points: [CGPoint], in context: inout GraphicsContext, size: CGSize) {
        guard let last = points.last else { return }
        CenitCurve.fill(points, color: color, height: size.height, in: &context)
        CenitCurve.start(points, width: size.width, in: &context)
        CenitCurve.dots(points, color: color, in: &context)
        let picked = selection.flatMap { points.indices.contains($0) ? points[$0] : nil }
        var line = Path()
        line.addLines(points)
        context.stroke(line, with: .color(color.opacity(picked == nil ? 1 : CenitAlpha.half)),
                       style: StrokeStyle(lineWidth: Self.line, lineCap: .round, lineJoin: .round))
        if let picked {
            var rule = Path()
            rule.move(to: CGPoint(x: picked.x, y: 0))
            rule.addLine(to: CGPoint(x: picked.x, y: size.height))
            context.stroke(rule, with: .color(CenitColor.secondaryLabel), style: CenitCurve.scrubRule)
        }
        CenitCurve.end(picked ?? last, color: color, in: &context)
    }
}
