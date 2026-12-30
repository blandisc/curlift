import SwiftUI
import CenitDesign

/// Las rutinas de los ejemplos.
enum GuideRoutine: String, CaseIterable, Sendable {
    case push, pull, legs, full

    var type: TrainingType {
        switch self {
        case .push: .empuje
        case .pull: .tiron
        case .legs: .pierna
        case .full: .full
        }
    }

    var name: Text {
        switch self {
        case .push: Text("Empuje B")
        case .pull: Text("Tirón B")
        case .legs: Text("Pierna")
        case .full: Text("Cuerpo completo")
        }
    }

    var muscles: String {
        switch self {
        case .push: String(localized: "pecho, hombro y tríceps")
        case .pull: String(localized: "espalda y bíceps")
        case .legs: String(localized: "pierna y glúteo")
        case .full: String(localized: "todo el cuerpo")
        }
    }

    var figure: GuideExercise {
        switch self {
        case .push: .dumbbellPress
        case .pull: .pulldown
        case .legs: .squat
        case .full: .romanian
        }
    }
}

/// Un día de la semana de los ejemplos: su inicial y su nombre salen del calendario, en tu idioma.
enum GuideWeek {
    /// De lunes a domingo.
    static let initials: [String] = days(\.veryShortStandaloneWeekdaySymbols)
    static let names: [String] = days(\.standaloneWeekdaySymbols)
    static let short: [String] = days(\.shortStandaloneWeekdaySymbols)

    private static func days(_ symbols: KeyPath<Calendar, [String]>) -> [String] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = AppLanguage.locale
        let all = calendar[keyPath: symbols]
        return Array(all[1...] + all[..<1])
    }
}

/// Entrenar: lo de hoy, tu semana y lo que cambias.
struct GuideToday: GuidePiece {
    enum Sheet: String { case change, short, mobility, free, set }

    var week: [GuideRoutine?] = [.legs, .pull, .push, nil, .full, nil, nil]
    var isDone = [true, true, false, false, false, false, false]
    var minutes = 55
    var sheet: Sheet?
    /// El día que se está moviendo.
    var moving: Int?
    var picked: [GuideExercise] = []
    var seconds: Double = 120

    private static let today = 2
    private static let shortest = 20, longest = 55
    private static let mobility: Double = 120

    mutating func tap(_ key: GuideKey, _ run: inout GuideRun) -> Bool {
        switch key.name {
        case "empezar": sheet = .set
        case "hoja": sheet = Sheet(rawValue: key.arg); return sheet != nil
        case "cierra": sheet = nil; run.clock = false
        case "mover": sheet = nil; moving = Self.today
        case "alza": moving = key.number
        case "dia":
            guard week.indices.contains(key.number) else { return false }
            if let from = moving, from != key.number { week.swapAt(from, key.number) }
            moving = nil
        case "descansa": sheet = nil; week[Self.today] = nil
        case "otra": sheet = nil; week[Self.today] = GuideRoutine(rawValue: key.arg)
        case "mov": sheet = .mobility; seconds = Self.mobility; run.clock = true
        case "libre": sheet = .free; picked = []
        case "agrega":
            guard let exercise = GuideExercise(rawValue: key.arg) else { return false }
            if !picked.contains(exercise) { picked.append(exercise) }
        default: return false
        }
        return true
    }

    mutating func tick(_ elapsed: Double, _ run: inout GuideRun) {
        seconds = max(0, seconds - elapsed)
        if seconds == 0 { run.clock = false }
    }

    func dragged(_ key: GuideKey, by distance: CGSize, width: CGFloat) -> GuideToday? {
        guard key.name == "min", width > 0 else { return nil }
        var next = self
        let moved = Double(distance.width / width) * Double(Self.longest - Self.shortest)
        next.minutes = min(Self.longest, max(Self.shortest, Int(((Double(minutes) + moved) / 5).rounded()) * 5))
        return next
    }

    func main(_ stage: GuideStage) -> some View {
        let routine = week[Self.today]
        return VStack(alignment: .leading, spacing: CenitSpacing.stack) {
            VStack(alignment: .leading, spacing: CenitSpacing.group) {
                (moving != nil ? Text("Toca el día al que la mueves") : Text(verbatim: GuideWeek.names[Self.today].capitalized(with: AppLanguage.locale)))
                    .cenitFont(.rowTitle)
                days(stage)
            }
            Group {
                if let routine {
                    let change = GuideButton(Text("Cambiar"), "hoja:change", stage, role: .secondary).fixedSize()
                    let today = Text("Hoy toca").cenitText(.meta)
                    let name = routine.name.cenitFont(.displayTitle)
                    let detail = TrainingSummaryText(String(localized: "\(minutes) min · \(routine.muscles)")).cenitText(.supporting)
                        .fixedSize(horizontal: false, vertical: true)
                    let figure = Maniqui(key: routine.figure.rawValue, moves: !stage.isStill)
                        .frame(width: Self.figure, height: Self.figure)
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: CenitSpacing.group) {
                            VStack(alignment: .leading, spacing: CenitSpacing.inline) {
                                today
                                name.fixedSize()
                                detail
                            }
                            figure
                            Spacer(minLength: 0)
                            change
                        }
                        VStack(alignment: .leading, spacing: CenitSpacing.inline) {
                            HStack(spacing: CenitSpacing.group) {
                                today
                                Spacer(minLength: 0)
                                change
                            }
                            HStack(spacing: CenitSpacing.group) {
                                VStack(alignment: .leading, spacing: CenitSpacing.inline) {
                                    name.fixedSize(horizontal: false, vertical: true)
                                    detail
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                figure
                            }
                        }
                    }
                } else {
                    VStack(alignment: .leading, spacing: CenitSpacing.inline) {
                        Text("Hoy").cenitText(.meta)
                        Text("Descanso").cenitFont(.displayTitle).lineLimit(2).minimumScaleFactor(CenitShrink.tight)
                        Text("Recupera hoy. Si quieres moverte, diez minutos de movilidad.")
                            .cenitText(.supporting).fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .guideScene(routine)
            VStack(spacing: CenitSpacing.item) {
                if routine != nil {
                    GuideButton(Text("Empezar"), "empezar", stage)
                } else {
                    GuideButton(Text("Movilidad 10 min"), "mov", stage)
                }
                Text("Empezar sin rutina").cenitFont(.supporting, weight: .semibold).foregroundStyle(CenitColor.secondaryLabel)
                    .frame(maxWidth: .infinity, minHeight: CenitButtonHeight.minTapTarget)
                    .guideTap("libre", stage)
            }
            .guideScene(routine == nil)
        }
        .trainingType(routine?.type ?? .rapido)
    }

    private static let figure: CGFloat = 104

    private func days(_ stage: GuideStage) -> some View {
        HStack(spacing: 0) {
            ForEach(week.indices, id: \.self) { index in
                GuideDay(initial: GuideWeek.initials[index], type: week[index]?.type, isDone: isDone[index], isToday: index == Self.today,
                         isLifted: moving == index)
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                    .onTapGesture { stage.tap("dia:\(index)") }
                    .onLongPressGesture { if week[index] != nil { stage.tap("alza:\(index)") } }
                    .guideSpot("dia:\(index)", "alza:\(index)")
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(verbatim: GuideWeek.names[index]))
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { stage.tap("dia:\(index)") }
            }
        }
    }

    var showsSheet: Bool { sheet != nil }
    var sheetScene: String { "\(sheet?.rawValue ?? "")\(picked.count)" }

    @ViewBuilder
    func sheet(_ stage: GuideStage) -> some View {
        switch sheet {
        case .change:
            GuideTitle(title: Text("Empuje B, pero…"))
            GuideRow(Text("Con menos tiempo o equipo"), detail: Text("Desde \(Self.shortest) min"), icon: "clock").guideTap("hoja:short", stage)
            GuideRow(Text("Pasarla a otro día"), detail: Text("Hoy queda en descanso"), icon: "calendar").guideTap("mover", stage)
            GuideRow(Text("Mejor descanso"), detail: Text("Hoy queda en descanso"), icon: "moon").guideTap("descansa", stage)
            Text("Hoy mejor hago").cenitText(.meta)
            HStack(spacing: CenitSpacing.item) {
                ForEach([GuideRoutine.pull, .legs], id: \.self) { routine in
                    CapsuleButton(.secondary, size: .compact, fullWidth: true) { stage.tap("otra:\(routine.rawValue)") } label: {
                        routine.name.lineLimit(1).minimumScaleFactor(CenitShrink.tight)
                    }
                    .guideSpot("otra:\(routine.rawValue)")
                }
            }
        case .short: short(stage)
        case .mobility:
            GuideTitle(title: Text("Movilidad"), detail: Text("Cinco movimientos de dos minutos. Sin equipo; no cuenta como entrenamiento."))
            HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.group) {
                Text(verbatim: GuideText.clock(seconds)).cenitFont(.stageNumber).contentTransition(.numericText())
                VStack(alignment: .leading, spacing: CenitSpacing.line) {
                    Text("Gato y vaca").cenitFont(.rowTitle)
                    Text("Paso \(1) de \(5)").cenitText(.meta)
                }
            }
            GuideBar(share: seconds / Self.mobility)
            GuideButton(Text("Cerrar"), "cierra", stage, role: .secondary)
        case .free: free(stage)
        case .set:
            HStack(spacing: CenitSpacing.group) {
                GuideFigure(exercise: .dumbbellPress, size: GuideFigure.card)
                GuideTitle(title: Text(GuideExercise.dumbbellPress.name), detail: Text("Serie \(1) de \(3)"))
            }
            SetNumber(weightText: GuideText.number(34), unitText: GuideText.symbol, repsText: "10", accessibilityLabel: Text("\(GuideText.mass(34)) por \(10) repeticiones"))
                .environment(\.setNumberProminence, .compact)
            GuideButton(Text("Hecha"), "cierra", stage)
        case nil: EmptyView()
        }
    }

    private func short(_ stage: GuideStage) -> some View {
        let share = CGFloat(minutes - Self.shortest) / CGFloat(Self.longest - Self.shortest)
        let kept = min(Self.lineup.count, max(2, Int((Double(minutes) / Double(Self.longest) * Double(Self.lineup.count)).rounded())))
        return VStack(alignment: .leading, spacing: CenitSpacing.stack) {
            GuideTitle(title: Text("\(minutes) min"), detail: Text("Quita lo menos importante y deja lo principal."))
            GeometryReader { proxy in
                Capsule().fill(CenitFill()).frame(height: Self.track)
                    .overlay(alignment: .leading) { Capsule().fill(CenitColor.label).frame(width: proxy.size.width * share) }
                    .frame(maxHeight: .infinity)
                Circle().fill(CenitColor.label).frame(width: Self.knob, height: Self.knob)
                    .guideDrag("min", stage)
                    .position(x: Self.knob / 2 + (proxy.size.width - Self.knob) * share, y: proxy.size.height / 2)
            }
            .frame(height: CenitButtonHeight.minTapTarget)
            HStack(spacing: CenitSpacing.item) {
                ForEach(Self.lineup.indices, id: \.self) { index in
                    GuideFigure(exercise: Self.lineup[index]).opacity(index < kept ? 1 : CenitAlpha.trace * 2).frame(maxWidth: .infinity)
                }
            }
            GuideButton(Text("Empezar"), "cierra", stage)
        }
    }

    private static let lineup: [GuideExercise] = [.dumbbellPress, .bench, .shoulder, .pushUp, .machinePress]
    private static let track: CGFloat = 8
    private static let knob: CGFloat = 32

    @ViewBuilder
    private func free(_ stage: GuideStage) -> some View {
        GuideTitle(title: Text("Empezar sin rutina"), detail: Text("Eliges cada ejercicio al ir"))
        ForEach(picked, id: \.self) { exercise in
            GuideRow(Text(exercise.name), detail: Text("\(3) series"), figure: exercise) { GuideCheck() }
        }
        if picked.count < 2 {
            Text("Los que más haces").cenitText(.meta)
            ForEach([GuideExercise.bench, .pulldown, .squat].filter { !picked.contains($0) }.prefix(2), id: \.self) { exercise in
                GuideRow(Text(exercise.name), figure: exercise) { Image(systemName: "plus").cenitIcon(.inRow) }
                    .guideTap("agrega:\(exercise.rawValue)", stage)
            }
        } else {
            GuideButton(Text("Hecha"), "cierra", stage)
        }
    }
}

/// Un día: lleno si ya entrenaste, con borde si toca.
struct GuideDay: View {
    let initial: String
    let type: TrainingType?
    var isDone = false
    var isToday = false
    var isLifted = false

    private static let size: CGFloat = 36
    private static let lift: CGFloat = 1.18

    var body: some View {
        ZStack {
            if let type {
                Circle().fill(isDone ? type.color : type.tint(.selected))
                if isToday { Circle().strokeBorder(type.color, lineWidth: CenitStroke.now) }
            } else {
                Circle().fill(CenitFill())
            }
            Text(verbatim: initial).cenitFont(.meta, weight: .bold)
                .foregroundStyle(isDone ? CenitColor.background : type == nil ? CenitColor.tertiaryLabel : CenitColor.label)
        }
        .frame(width: Self.size, height: Self.size)
        .scaleEffect(isLifted ? Self.lift : 1)
        .background { if isLifted { Circle().fill(CenitColor.card).cenitShadow(.elevated) } }
    }
}

// MARK: - El Inicio, abierto y cerrado

/// Las tres fichas son las mismas en los dos: solo cambian de lugar.
struct GuideHome: GuidePiece {
    var isOpen = false

    mutating func tap(_ key: GuideKey, _ run: inout GuideRun) -> Bool {
        guard key.name == "ab" else { return false }
        isOpen.toggle()
        return true
    }

    private static let gap = CenitSpacing.item
    private static let low: CGFloat = 112
    private static let high: CGFloat = 244
    private static let row: CGFloat = 52

    func main(_ stage: GuideStage) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.item) {
            if !isOpen {
                HStack {
                    VStack(alignment: .leading, spacing: CenitSpacing.line) {
                        Text("Hoy toca").cenitText(.meta)
                        GuideRoutine.push.name.cenitFont(.sectionTitle)
                        Text("\(55) min · \(GuideRoutine.push.muscles)").cenitText(.meta).lineLimit(1)
                    }
                    Spacer(minLength: CenitSpacing.item)
                    Maniqui(key: GuideExercise.dumbbellPress.rawValue, moves: false).frame(width: Self.figure, height: Self.figure)
                }
                .transition(GuideRelay.arrival)
            }
            HStack(spacing: CenitSpacing.item) {
                HStack(spacing: CenitSpacing.group) {
                    Image(systemName: "rectangle.stack").cenitIcon(.inRow)
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Rutinas").cenitFont(.rowTitle)
                        Text("Semana \(3) de \(12)").cenitText(.meta)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, CenitSpacing.group)
                .frame(height: Self.row)
                .background(CenitFill(), in: RoundedRectangle(cornerRadius: CenitRadius.tight, style: .continuous))
                RoundIconButton(isOpen ? Text("Contraer") : Text("Extender"),
                                systemImage: isOpen ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right", size: .large) {
                    stage.tap("ab")
                }
                .guideSpot("ab")
            }
            GeometryReader { proxy in
                let third = (proxy.size.width - 2 * Self.gap) / 3, half = (proxy.size.width - Self.gap) / 2
                let lower = (Self.high - Self.gap) / 2
                tile(CGRect(x: 0, y: 0, width: isOpen ? half : third, height: isOpen ? Self.high : Self.low)) { lifts }
                tile(CGRect(x: isOpen ? half + Self.gap : third + Self.gap, y: 0, width: isOpen ? half : third, height: isOpen ? lower : Self.low)) { week }
                tile(CGRect(x: isOpen ? half + Self.gap : 2 * (third + Self.gap), y: isOpen ? lower + Self.gap : 0, width: isOpen ? half : third,
                            height: isOpen ? lower : Self.low)) { bodyWeight }
            }
            .frame(height: isOpen ? Self.high : Self.low)
        }
        .guideWaits(isOpen)
    }

    private static let figure: CGFloat = 72

    private func tile(_ place: CGRect, @ViewBuilder _ content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.item) { content() }
            .padding(CenitSpacing.group)
            .frame(width: max(0, place.width), height: place.height, alignment: .topLeading)
            .background(CenitFill(), in: RoundedRectangle(cornerRadius: CenitRadius.tight, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: CenitRadius.tight, style: .continuous))
            .offset(x: place.minX, y: place.minY)
    }

    private func figure(_ title: Text, _ value: String, _ unit: Text) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            title.cenitText(.meta).lineLimit(1).minimumScaleFactor(CenitShrink.tight)
            HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.line) {
                Text(verbatim: value).cenitFont(.rowNumber)
                unit.cenitText(.chartLabel)
            }
            .lineLimit(1).minimumScaleFactor(CenitShrink.tight)
        }
    }

    @ViewBuilder private var lifts: some View {
        figure(Text(GuideExercise.bench.name), GuideText.number(92.5), Text(verbatim: GuideText.symbol))
        GuideLine(values: GuideSeries.bench, color: TrainingType.empuje.color)
        if isOpen {
            figure(Text(GuideExercise.squat.name), GuideText.number(112.5), Text(verbatim: GuideText.symbol)).transition(GuideRelay.arrival)
            GuideLine(values: GuideSeries.squat, color: TrainingType.pierna.color).transition(GuideRelay.arrival)
        }
    }

    @ViewBuilder private var week: some View {
        figure(Text("Tu semana"), "2", Text("de \(4)"))
        Spacer(minLength: 0)
        HStack(spacing: CenitSpacing.line) {
            ForEach(Array([TrainingType.pierna, .tiron, .empuje, nil, .full, nil, nil].enumerated()), id: \.offset) { index, type in
                Circle().fill(type.map { index < 2 ? $0.color : $0.tint(.selected) } ?? CenitColor.separator)
                    .frame(maxWidth: Self.dot, maxHeight: Self.dot)
            }
        }
    }

    private static let dot: CGFloat = 14

    @ViewBuilder private var bodyWeight: some View {
        figure(Text("Tu peso"), GuideText.body(78.5), Text(verbatim: GuideText.symbol))
        GuideLine(values: GuideSeries.body, color: TrainingType.full.color)
    }
}

/// Los números de las gráficas de ejemplo.
enum GuideSeries {
    static let bench = [98.0, 98, 101, 101, 104, 105, 108, 111]
    static let squat = [117.0, 117, 122, 122, 125, 128, 128, 131]
    static let body = [79.6, 79.3, 79.7, 79.2, 79, 78.8, 78.9, 78.5]
    static let stuck = [22.0, 24, 26, 26, 26, 26, 26, 26]
}

/// Una línea, con el punto de la fecha que ves.
struct GuideLine: View {
    let values: [Double]
    let color: Color
    var selected: Int?
    var markColor: Color?

    private static let inset: CGFloat = 6
    private static let dot: CGFloat = 12

    static func points(_ values: [Double], in size: CGSize) -> [CGPoint] {
        guard values.count > 1, let low = values.min(), let high = values.max() else { return [] }
        let span = max(high - low, 1), wide = size.width - 2 * inset, tall = size.height - 2 * inset
        return values.enumerated().map { index, value in
            CGPoint(x: inset + wide * CGFloat(index) / CGFloat(values.count - 1), y: inset + tall * (1 - CGFloat((value - low) / span)))
        }
    }

    var body: some View {
        GeometryReader { proxy in
            let points = Self.points(values, in: proxy.size)
            Path { $0.addLines(points) }
                .stroke(color, style: StrokeStyle(lineWidth: CenitStroke.curve, lineCap: .round, lineJoin: .round))
            if let selected, points.indices.contains(selected) {
                let at = points[selected]
                Path { path in
                    path.move(to: at)
                    path.addLine(to: CGPoint(x: at.x, y: proxy.size.height))
                }
                .stroke(CenitColor.separator, lineWidth: CenitStroke.outline)
                Circle().fill(markColor ?? color).frame(width: Self.dot, height: Self.dot).position(at)
            }
        }
        .accessibilityHidden(true)
    }
}
