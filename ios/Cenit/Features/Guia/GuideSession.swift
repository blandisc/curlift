import SwiftUI
import CenitCore
import CenitDesign

/// La sesión: la tarjeta de tu serie, sus puntos, el descanso y sus hojas.
struct GuideSession: GuidePiece {
    enum Phase { case set, rest, stopwatch }
    enum Sheet: String { case kinds, why, rest, menu, swap, other, note, keypad, ruler, reps, edit, leave }
    enum Rest: String { case time, pulse, manual }

    struct Logged: Equatable {
        var weight: Double
        var reps: Int
        var seconds: Int?
    }

    var exercise = GuideExercise.dumbbellPress
    var weight = GuideText.load(34)
    var reps = 10
    var kinds: [SetKindOption] = [.normal, .normal, .normal]
    var phase = Phase.set
    var left: Double = 120
    var total: Double = 120
    var logged: [Logged] = []
    var sheet: Sheet?
    /// «Serie 1 hecha · Deshacer», recién marcada.
    var offersUndo = false
    var asksEffort = false
    var effort: Int?
    var usesPulse = false
    var pulse: Double = 142
    var rest = Rest.time
    var scope = 0
    var isBench = false
    var hasBarbell = false
    var isPaused = false
    var isSuperset = false
    var pinned = 0
    var typed = ""
    var draft = ""
    var note = ""
    var chosenSet = 0
    var edited = Logged(weight: GuideText.load(34), reps: 10)
    var held: Double = 0
    var isHolding = false

    /// Los siete tipos de serie de la app.
    enum SetKindOption: String, CaseIterable {
        case normal, warmup, failure, amrap, drop, side, timed

        var title: Text {
            switch self {
            case .normal: Text("Normal")
            case .warmup: Text("Calentamiento")
            case .failure: Text("Al fallo")
            case .amrap: Text(verbatim: "AMRAP")
            case .drop: Text(verbatim: "Drop")
            case .side: Text("Por lado")
            case .timed: Text("Por tiempo")
            }
        }

        var detail: Text {
            switch self {
            case .normal: Text("Haces las reps que tocan y descansas.")
            case .warmup: Text("Ligera, para preparar el músculo. No cuenta para récords.")
            case .failure: Text("Sigues hasta que ya no sale otra rep.")
            case .amrap: Text("Llegas a un mínimo y sigues con las que salgan.")
            case .drop: Text("Al cansarte bajas el peso y sigues sin descansar.")
            case .side: Text("Primero un brazo o una pierna, luego el otro.")
            case .timed: Text("Aguantas los segundos que tocan, sin contar reps.")
            }
        }

        var dot: SetDot.Kind {
            switch self {
            case .normal: .normal
            case .warmup: .warmup
            case .failure, .amrap: .failure
            case .drop: .drop
            case .side: .perSide
            case .timed: .timed
            }
        }
    }

    private enum Rule {
        static var step: Double { GuideText.pounds ? 5 : 2 }
        static var barStep: Double { GuideText.pounds ? 10 : 5 }
        static var bar: Double { GuideText.pounds ? 45 : 20 }
        static var warmup: Double { GuideText.load(16) }
        static let extra = 30.0, restingPulse = 100.0, pulseDrop = 0.8, hold = 40.0, longest = 60.0
        static let pointsPerRep: CGFloat = 24, pointsPerKilogram: CGFloat = 14
        static var heaviest: Double { GuideText.load(200) }
    }

    var isTimed: Bool { exercise == .superman }
    private var current: Int { logged.count }
    private var isDone: Bool { logged.count >= kinds.count }

    // MARK: Lo que se toca

    mutating func tap(_ key: GuideKey, _ run: inout GuideRun) -> Bool {
        switch key.name {
        case "hecha": finishSet(&run)
        case "kg": weight = max(hasBarbell ? Rule.bar : 0, weight + key.value * (hasBarbell ? Rule.barStep : Rule.step))
        case "rp": reps = max(1, reps + key.number)
        case "peso": sheet = .ruler
        case "teclado": sheet = .keypad; typed = ""
        case "tec": type(key.arg)
        case "tecok": if let value = Double(typed) { weight = min(Rule.heaviest, value) }; sheet = nil
        case "t": left = max(1, left + key.value); total = max(total, left)
        case "saltar": run.clock = false; phase = .set; offersUndo = false
        case "deshacer": run.clock = false; logged = Array(logged.dropLast()); phase = .set; offersUndo = false
        case "esf": effort = key.number
        case "hoja": sheet = Sheet(rawValue: key.arg); return sheet != nil
        case "cierra": sheet = nil
        case "pto": openSet(key.number)
        case "tipo":
            guard let kind = SetKindOption(rawValue: key.arg) else { return false }
            choose(kind, &run)
        case "ek": edited.weight = max(0, edited.weight + key.value * Rule.step)
        case "er": edited.reps = max(1, edited.reps + key.number)
        case "guarda": if logged.indices.contains(chosenSet) { logged[chosenSet] = edited }; sheet = nil
        case "pone":
            guard let other = GuideExercise(rawValue: key.arg) else { return false }
            exercise = other
            weight = GuideText.load(other.kilograms)
            logged = []
            sheet = nil
        case "modo": rest = Rest(rawValue: key.arg) ?? rest
        case "para": scope = key.number
        case "fija": pinned = key.number
        case "escribe": draft = String(localized: "Banco en la muesca 3")
        case "nota": note = draft; sheet = nil
        case "pausa": isPaused.toggle(); sheet = nil
        case "super": isSuperset = true; kinds = Array(repeating: .normal, count: 4); sheet = nil
        case "crono": toggleStopwatch(&run)
        default: return false
        }
        return true
    }

    private mutating func finishSet(_ run: inout GuideRun) {
        guard !isDone else { return }
        if isTimed {
            logged.append(Logged(weight: 0, reps: 0, seconds: Int(held)))
            held = 0
            phase = .stopwatch
            return
        }
        let wasWarmup = kinds[current] == .warmup
        logged.append(Logged(weight: weight, reps: reps))
        offersUndo = true
        effort = nil
        sheet = nil
        if wasWarmup { weight = GuideText.load(exercise.kilograms) }
        guard !isDone else { return }
        if isSuperset {
            exercise = exercise == .dumbbellPress ? .row : .dumbbellPress
            weight = GuideText.load(exercise.kilograms)
            return
        }
        phase = .rest
        total = wasWarmup ? 60 : 120
        left = total
        pulse = 142
        run.clock = true
    }

    private mutating func type(_ key: String) {
        if key == "del" { typed = String(typed.dropLast()) } else if typed.count < 5 { typed += key == "." && typed.contains(".") ? "" : key }
    }

    private mutating func openSet(_ index: Int) {
        chosenSet = index
        if logged.indices.contains(index) {
            edited = logged[index]
            sheet = .edit
        } else {
            sheet = .kinds
        }
    }

    private mutating func choose(_ kind: SetKindOption, _ run: inout GuideRun) {
        guard kinds.indices.contains(chosenSet) else { return }
        kinds[chosenSet] = kind
        if chosenSet == current { weight = kind == .warmup ? Rule.warmup : GuideText.load(exercise.kilograms) }
        run.later.append((420, "cierra"))
    }

    private mutating func toggleStopwatch(_ run: inout GuideRun) {
        isHolding.toggle()
        if isHolding { held = 0; run.clock = true } else { if run.isFast { held = Rule.hold }; run.clock = false }
        if isHolding, run.isFast { held = Rule.hold }
    }

    mutating func tick(_ seconds: Double, _ run: inout GuideRun) {
        if isPaused { return }
        if phase == .stopwatch {
            held = min(Rule.longest, held + seconds)
            if held >= Rule.longest { run.clock = false }
        } else if usesPulse {
            pulse = max(Rule.restingPulse, pulse - seconds * Rule.pulseDrop)
            if pulse <= Rule.restingPulse { run.clock = false }
        } else {
            left = max(0, left - seconds)
            if left == 0 {
                run.clock = false
                phase = .set
                offersUndo = false
            }
        }
    }

    func dragged(_ key: GuideKey, by distance: CGSize, width: CGFloat) -> GuideSession? {
        var next = self
        switch key.name {
        case "reps": next.reps = max(1, reps + Int((-distance.height / Rule.pointsPerRep).rounded(.towardZero)))
        case "regla": next.weight = min(Rule.heaviest, max(0, weight - Double((distance.width / Rule.pointsPerKilogram / 2).rounded()) * Rule.step))
        default: return nil
        }
        return next
    }

    // MARK: La tarjeta

    func main(_ stage: GuideStage) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            header(stage)
            switch phase {
            case .set: number(stage)
            case .rest: resting(stage)
            case .stopwatch: holding(stage)
            }
            if hasBarbell, phase == .set {
                BarbellPlates(perSide: Self.plates(for: weight), pounds: GuideText.pounds).frame(maxWidth: .infinity)
            }
            if !note.isEmpty {
                Label { Text(verbatim: note) } icon: { Image(systemName: "pin") }.cenitText(.supporting)
            }
            if asksEffort, phase == .rest { effortRow(stage) }
            if phase == .set, !isBench, !hasBarbell, note.isEmpty { lastTime(stage) }
            if !isBench { dots(stage) }
            footer(stage)
        }
        .guideScene(scene)
    }

    /// Lo que cambia la tarjeta de cara.
    private var scene: String { "\(phase)\(exercise.rawValue)\(note.isEmpty)\(offersUndo)\(usesPulse && pulse <= Rule.restingPulse)" }

    var sheetScene: String { "\(sheet?.rawValue ?? "")\(sheet == .rest ? rest.rawValue : "")\(sheet == .note && draft.isEmpty)" }

    private func header(_ stage: GuideStage) -> some View {
        HStack(spacing: CenitSpacing.group) {
            if !isBench { GuideFigure(exercise: exercise, size: GuideFigure.card) }
            VStack(alignment: .leading, spacing: CenitSpacing.line) {
                Text(exercise.name).cenitFont(.rowTitle).cenitExerciseName()
                if offersUndo, phase == .rest {
                    HStack(spacing: CenitSpacing.inline) {
                        Text("Serie \(current) hecha").cenitText(.meta)
                        Text(verbatim: "·").cenitText(.meta)
                        Text("Deshacer").cenitFont(.meta, weight: .semibold).foregroundStyle(CenitColor.label)
                            .cenitTouchTarget(text: .meta)
                            .guideTap("deshacer", stage)
                    }
                } else {
                    (isPaused ? Text("En pausa") : Text("Serie \(min(current + 1, kinds.count)) de \(kinds.count)")).cenitText(.meta, numeric: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            RoundIconButton(Text("Más opciones"), systemImage: "ellipsis") { stage.tap("hoja:menu") }.guideSpot("hoja:menu")
        }
    }

    private func number(_ stage: GuideStage) -> some View {
        let kind = kinds.indices.contains(current) ? kinds[current] : .normal
        let unit: Text = switch kind {
        case .failure, .amrap: Text("al fallo")
        case .side: Text("por lado")
        default: Text("reps")
        }
        return SetNumber(weightText: GuideText.digits(weight), unitText: GuideText.symbol, repsText: reps.formatted(), repsUnit: unit,
                         underline: sheet == .ruler || sheet == .keypad ? .weight : nil,
                         accessibilityLabel: Text("\(GuideText.shown(weight)) por \(reps) repeticiones"),
                         onTapWeight: stage.isStill ? nil : { stage.tap("peso") }, onTapReps: stage.isStill ? nil : { stage.tap("hoja:reps") },
                         onStepReps: stage.isStill ? nil : { stage.tap("rp:\($0)") }, onHoldWeight: stage.isStill ? nil : { stage.tap("teclado") })
            .withSteppers(isBench ? nil : { field in AnyView(steppers(field, stage)) })
            .inHalves(!isBench)
            .environment(\.setNumberProminence, isBench ? .bench : .compact)
            .overlay {
                // Dónde cae el dedo: el peso a la izquierda y las reps a la derecha.
                HStack(spacing: 0) {
                    Color.clear.frame(maxHeight: Self.numberHeight).guideSpot("peso", "teclado")
                    Color.clear.frame(maxHeight: Self.numberHeight).guideSpot("reps")
                }
                .frame(maxHeight: .infinity, alignment: .top)
                .allowsHitTesting(false)
            }
    }

    private static let numberHeight: CGFloat = 44

    private func steppers(_ field: SetNumber.Field, _ stage: GuideStage) -> some View {
        let isWeight = field == .weight, key = isWeight ? "kg" : "rp"
        return HStack(spacing: CenitSpacing.item) {
            RoundIconButton(isWeight ? Text("Menos peso") : Text("Menos reps"), systemImage: "minus") { stage.tap("\(key):-1") }
                .guideSpot("\(key):-1")
            RoundIconButton(isWeight ? Text("Más peso") : Text("Más reps"), systemImage: "plus") { stage.tap("\(key):1") }
                .guideSpot("\(key):1")
        }
    }

    private func resting(_ stage: GuideStage) -> some View {
        let isReady = usesPulse && pulse <= Rule.restingPulse
        return VStack(alignment: .leading, spacing: CenitSpacing.item) {
            HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.inline) {
                Text(verbatim: usesPulse ? Int(pulse.rounded()).formatted() : GuideText.clock(rest == .manual ? total - left : left))
                    .cenitFont(.stageNumber).foregroundStyle(stage.tone.color).contentTransition(.numericText())
                if usesPulse { Text("lpm").cenitText(.supporting) }
            }
            GuideBar(share: usesPulse ? (142 - pulse) / (142 - Rule.restingPulse) : left / total)
            (usesPulse ? isReady ? Text("Listo: ya bajó tu pulso") : Text("Baja a \(Int(Rule.restingPulse)) y sigues") : Text("de descanso"))
                .cenitText(.meta, numeric: true)
        }
    }

    private func holding(_ stage: GuideStage) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.item) {
            HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.inline) {
                Text(verbatim: Int(held).formatted()).cenitFont(.stageNumber).contentTransition(.numericText())
                Text("s", comment: "Unidad de segundos").cenitText(.supporting)
            }
            GuideBar(share: held / Rule.hold)
            Text("Objetivo \(SessionText.seconds(Int(Rule.hold)))").cenitText(.meta, numeric: true)
        }
    }

    private func lastTime(_ stage: GuideStage) -> some View {
        let kind = kinds.indices.contains(current) ? kinds[current] : .normal
        return Group {
            if kind == .warmup {
                Text("No cuenta para récords.").cenitText(.supporting)
            } else {
                HStack(spacing: CenitSpacing.inline) {
                    Text("La vez pasada \(Text(verbatim: "\(GuideText.digits(GuideText.load(exercise.kilograms) - Rule.step)) × 10").fontWeight(.semibold))")
                        .foregroundStyle(CenitColor.secondaryLabel)
                    Spacer(minLength: CenitSpacing.item)
                    if weight > GuideText.load(exercise.kilograms) - Rule.step {
                        Text("sube \(GuideText.shown(weight - GuideText.load(exercise.kilograms) + Rule.step))").foregroundStyle(stage.tone.color).fontWeight(.semibold)
                    }
                    Image(systemName: "chevron.right").cenitIcon(.chevron).foregroundStyle(CenitColor.tertiaryLabel)
                }
                .cenitFont(.supporting, numeric: true)
                .lineLimit(1)
                .minimumScaleFactor(CenitShrink.tight)
                .frame(minHeight: CenitButtonHeight.roundInRow)
                .guideTap("hoja:why", stage)
            }
        }
    }

    private func dots(_ stage: GuideStage) -> some View {
        HStack(alignment: .top, spacing: CenitSpacing.item) {
            ForEach(kinds.indices, id: \.self) { index in
                let set = logged.indices.contains(index) ? logged[index] : nil
                let isNow = index == current
                SetDotColumn(SetDot(set != nil ? .done : isNow ? .now : .pending, kind: kinds[index].dot), label: dotLabel(index), isCurrent: isNow,
                             accessibilityLabel: Text("Serie \(index + 1)")) { stage.tap("pto:\(index)") }
                    .frame(maxWidth: .infinity)
                    .guideSpot("pto:\(index)")
            }
        }
    }

    private func dotLabel(_ index: Int) -> Text {
        if logged.indices.contains(index) {
            let set = logged[index]
            return set.seconds.map { Text(SessionText.seconds($0)) } ?? Text(verbatim: "\(GuideText.digits(set.weight))×\(set.reps)")
        }
        if index == current { return phase == .rest ? Text("sigue") : Text("ahora") }
        return isTimed ? Text(SessionText.seconds(Int(Rule.hold))) : Text(verbatim: "\(GuideText.number(exercise.kilograms))×10")
    }

    private func effortRow(_ stage: GuideStage) -> some View {
        let levels = EffortLevel.allCases
        return VStack(alignment: .leading, spacing: CenitSpacing.inline) {
            HStack {
                Text("¿Qué tan dura estuvo?").cenitText(.supporting)
                Spacer(minLength: CenitSpacing.item)
                if let effort { Text(SessionText.effortName(levels[effort])).cenitFont(.meta, weight: .bold) }
            }
            EffortBars(labels: levels.map { Text(SessionText.effortName($0)) }, accessibilityLabels: levels.map { Text(SessionText.effortName($0)) },
                       selection: effort, compact: true) { stage.tap("esf:\($0)") }
                .overlay {
                    HStack(spacing: 0) { ForEach(levels.indices, id: \.self) { Color.clear.guideSpot("esf:\($0)") } }.allowsHitTesting(false)
                }
        }
    }

    @ViewBuilder
    private func footer(_ stage: GuideStage) -> some View {
        switch phase {
        case .stopwatch:
            HStack(spacing: CenitSpacing.item) {
                RoundIconButton(isHolding ? Text("Parar") : Text("Empezar"), systemImage: isHolding ? "stop.fill" : CenitSymbol.play, size: .large) { stage.tap("crono") }
                    .guideSpot("crono")
                GuideButton(Text("Hecha"), "hecha", stage)
            }
        case .rest where usesPulse && pulse <= Rule.restingPulse:
            GuideButton(Text("Listo"), "saltar", stage)
        case .rest:
            HStack(spacing: CenitSpacing.item) {
                small(Text(verbatim: "−30 s"), "t:-30", stage)
                GuideButton(Text("Saltar descanso"), "saltar", stage, role: .secondary)
                small(Text(verbatim: "+30 s"), "t:30", stage)
            }
        case .set:
            GuideButton(isDone ? Text("Terminar") : Text("Hecha"), "hecha", stage)
        }
    }

    private func small(_ title: Text, _ key: String, _ stage: GuideStage) -> some View {
        CapsuleButton(.secondary, size: .compact) { stage.tap(key) } label: { title.lineLimit(1) }
            .fixedSize()
            .guideSpot(key)
    }

    static func plates(for weight: Double) -> [Double] {
        var side = max(0, (weight - Rule.bar) / 2), result: [Double] = []
        for plate in GuideText.pounds ? [45.0, 35, 25, 10, 5, 2.5] : [20.0, 15, 10, 5, 2.5, 1.25] {
            while side >= plate { result.append(plate); side -= plate }
        }
        return result
    }

    // MARK: Las hojas

    var showsSheet: Bool { sheet != nil }

    @ViewBuilder
    func sheet(_ stage: GuideStage) -> some View {
        switch sheet {
        case .kinds: kindsSheet(stage)
        case .why: whySheet
        case .rest: restSheet(stage)
        case .menu: menuSheet(stage)
        case .swap: swapSheet(stage)
        case .other: otherSheet(stage)
        case .note: noteSheet(stage)
        case .keypad: keypadSheet(stage)
        case .ruler: rulerSheet(stage)
        case .reps:
            GuideStepperRow(title: Text("Reps"), value: reps.formatted(), key: "rp", stage: stage)
            GuideButton(Text("Listo"), "cierra", stage)
        case .edit: editSheet(stage)
        case .leave: leaveSheet(stage)
        case nil: EmptyView()
        }
    }

    /// Los puntos miden distinto; sus textos empiezan en la misma línea.
    private static let kindDot: CGFloat = 24

    private func kindsSheet(_ stage: GuideStage) -> some View {
        let chosen = kinds.indices.contains(chosenSet) ? kinds[chosenSet] : .normal
        return VStack(alignment: .leading, spacing: CenitSpacing.inline) {
            GuideTitle(title: Text("¿Cómo haces esta serie?"))
            ForEach(SetKindOption.allCases, id: \.self) { kind in
                HStack(spacing: CenitSpacing.group) {
                    SetDot(.pending, kind: kind.dot).frame(width: Self.kindDot)
                    VStack(alignment: .leading, spacing: 0) {
                        kind.title.cenitFont(.rowTitle)
                        kind.detail.cenitText(.meta).lineLimit(1).minimumScaleFactor(CenitShrink.tight)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    CheckMark(isOn: kind == chosen)
                }
                .frame(minHeight: CenitButtonHeight.minTapTarget)
                .guideTap("tipo:\(kind.rawValue)", stage)
            }
        }
    }

    private var whySheet: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            GuideTitle(title: Text("Por qué este peso"), detail: Text("Llegaste a 10 reps en todas tus series. Hoy subes \(GuideText.mass(2))."))
            HStack(spacing: CenitSpacing.item) {
                column(Text("La vez pasada"), "\(GuideText.number(32)) × 10", isNow: false)
                column(Text("Hoy"), "\(GuideText.number(34)) × 10", isNow: true)
            }
        }
    }

    private func column(_ title: Text, _ value: String, isNow: Bool) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.item) {
            title.cenitText(.meta)
            ForEach(0..<3, id: \.self) { _ in
                Text(verbatim: value).cenitFont(.rowNumber).foregroundStyle(isNow ? CenitColor.label : CenitColor.secondaryLabel)
            }
        }
        .padding(CenitSpacing.group)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CenitFill(), in: RoundedRectangle(cornerRadius: CenitRadius.tight, style: .continuous))
    }

    private func restSheet(_ stage: GuideStage) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            GuideTitle(title: Text("Descanso"))
            GuideOptions(key: "modo", options: [("time", Text("Tiempo")), ("pulse", Text("Pulso")), ("manual", Text("Manual"))],
                         selected: rest.rawValue, stage: stage)
            switch rest {
            case .time:
                HStack(spacing: CenitSpacing.item) {
                    restTime("1:00", Text("Calentamiento"))
                    restTime("2:00", Text("Trabajo"))
                    restTime("3:00", Text("Pesadas"))
                }
            case .pulse: Text("Sigues cuando baja tu pulso. Necesita tu Apple Watch.").cenitText(.supporting)
            case .manual: Text("El reloj cuenta hacia arriba y no te avisa.").cenitText(.supporting)
            }
            Text("Aplicar a").cenitText(.meta)
            GuideOptions(key: "para", options: [("0", Text("Esta serie")), ("1", Text("Este ejercicio")), ("2", Text("Todos"))],
                         selected: "\(scope)", stage: stage)
        }
    }

    private func restTime(_ value: String, _ title: Text) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.line) {
            Text(verbatim: value).cenitFont(.dataNumber)
            title.cenitText(.meta).lineLimit(1).minimumScaleFactor(CenitShrink.tight)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func menuSheet(_ stage: GuideStage) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.inline) {
            GuideTitle(title: Text(exercise.name))
            GuideRow(Text("Cambiar por otro"), detail: Text("El que quieras, solo hoy o siempre"), icon: CenitSymbol.replace).guideTap("hoja:swap", stage)
            GuideRow(Text("Hacer otro ahora"), detail: Text("Vuelves a este después"), icon: CenitSymbol.doNow).guideTap("hoja:other", stage)
            GuideRow(Text("Superserie con el siguiente"), detail: Text("\(String(localized: GuideExercise.row.name)) · solo hoy"), icon: CenitSymbol.superset)
                .guideTap("super", stage)
            GuideRow(Text("Nota"), detail: Text("Solo de hoy o fijada al ejercicio"), icon: "note.text").guideTap("hoja:note", stage)
        }
    }

    private func swapSheet(_ stage: GuideStage) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.inline) {
            GuideTitle(title: Text("Cambiar por otro"), detail: Text("Del mismo músculo, con el peso que te tocaría."))
            ForEach([GuideExercise.machinePress, .bench, .pushUp], id: \.self) { option in
                GuideRow(Text(option.name), detail: option.kilograms > 0 ? Text(verbatim: GuideText.mass(option.kilograms)) : Text("Con tu peso"),
                         figure: option) { Image(systemName: "chevron.right").cenitIcon(.chevron).foregroundStyle(CenitColor.tertiaryLabel) }
                    .guideTap("pone:\(option.rawValue)", stage)
            }
        }
    }

    private func otherSheet(_ stage: GuideStage) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.inline) {
            GuideTitle(title: Text("Hacer otro ahora"), detail: Text("Vuelves a este después"))
            ForEach([GuideExercise.shoulder, .row, .pushUp], id: \.self) { option in
                GuideRow(Text(option.name), detail: Text("\(3) series"), figure: option).guideTap("pone:\(option.rawValue)", stage)
            }
        }
    }

    private func noteSheet(_ stage: GuideStage) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            GuideTitle(title: Text("Nota"))
            RadioRow(Text("Solo de hoy"), isOn: pinned == 0) { stage.tap("fija:0") }.guideSpot("fija:0")
            RadioRow(Text("Fijada a este ejercicio, la ves cada vez"), isOn: pinned == 1) { stage.tap("fija:1") }.guideSpot("fija:1")
            GuideField(text: draft, prompt: Text("Escribe algo para la próxima vez"))
            if draft.isEmpty {
                GuideButton(Text("Escribir un ejemplo"), "escribe", stage, role: .secondary)
            } else {
                GuideButton(Text("Guardar"), "nota", stage)
            }
        }
    }

    private func keypadSheet(_ stage: GuideStage) -> some View {
        VStack(spacing: CenitSpacing.group) {
            GuideTitle(title: Text(verbatim: "\(typed.isEmpty ? GuideText.digits(weight) : typed) \(GuideText.symbol)"))
            NumberPad { key in
                switch key {
                case .digit(let digit): stage.tap("tec:\(digit)")
                case .decimal: stage.tap("tec:.")
                case .delete: stage.tap("tec:del")
                }
            }
            .overlay {
                Grid(horizontalSpacing: 0, verticalSpacing: 0) {
                    ForEach([["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"], [".", "0", "del"]], id: \.self) { row in
                        GridRow { ForEach(row, id: \.self) { Color.clear.guideSpot("tec:\($0)") } }
                    }
                }
                .allowsHitTesting(false)
            }
            GuideButton(Text("Listo"), "tecok", stage)
        }
    }

    private func rulerSheet(_ stage: GuideStage) -> some View {
        VStack(spacing: CenitSpacing.group) {
            GuideTitle(title: Text(verbatim: GuideText.shown(weight)), detail: Text("Desliza la regla"))
            WeightRuler(values: (-6...6).map { weight + Double($0) * Rule.step }.filter { $0 >= 0 }.map { MassText.kilograms($0) },
                        selected: MassText.kilograms(weight), style: .session)
                .allowsHitTesting(false)
                .guideDrag("regla", stage)
            GuideButton(Text("Listo"), "cierra", stage)
        }
    }

    private func editSheet(_ stage: GuideStage) -> some View {
        VStack(spacing: CenitSpacing.group) {
            GuideTitle(title: Text("Editar serie \(chosenSet + 1)"), detail: Text("Cambia tu historial y tu siguiente peso."))
            GuideStepperRow(title: Text("Peso"), value: GuideText.shown(edited.weight), key: "ek", stage: stage)
            GuideStepperRow(title: Text("Reps"), value: edited.reps.formatted(), key: "er", stage: stage)
            GuideButton(Text("Guardar"), "guarda", stage)
        }
    }

    private func leaveSheet(_ stage: GuideStage) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            GuideTitle(title: Text("Pausar o terminar"), detail: Text("12:40 · 5 de 18 series"))
            GuideRow(isPaused ? Text("Reanudar") : Text("Pausar"), detail: Text("El tiempo y el descanso se detienen"),
                     icon: isPaused ? CenitSymbol.play : CenitSymbol.pause).guideTap("pausa", stage)
            GuideButton(Text("Terminar sesión"), "cierra", stage)
        }
    }
}

/// Un valor con su − y su +.
struct GuideStepperRow: View {
    let title: Text
    let value: String
    let key: String
    let stage: GuideStage

    var body: some View {
        HStack(spacing: CenitSpacing.group) {
            title.cenitFont(.bodyText).frame(maxWidth: .infinity, alignment: .leading)
            RoundIconButton(Text("Menos"), systemImage: "minus") { stage.tap("\(key):-1") }.guideSpot("\(key):-1")
            Text(verbatim: value).cenitFont(.rowNumber).contentTransition(.numericText()).lineLimit(1)
            RoundIconButton(Text("Más"), systemImage: "plus") { stage.tap("\(key):1") }.guideSpot("\(key):1")
        }
    }
}

/// Un campo de texto dibujado.
struct GuideField: View {
    let text: String
    let prompt: Text
    var icon: String?

    var body: some View {
        HStack(spacing: CenitSpacing.item) {
            if let icon { Image(systemName: icon).cenitIcon(.inRow).foregroundStyle(CenitColor.secondaryLabel) }
            (text.isEmpty ? prompt : Text(verbatim: text))
                .cenitFont(.bodyText)
                .foregroundStyle(text.isEmpty ? CenitColor.secondaryLabel : CenitColor.label)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, CenitSpacing.controlPadding)
        .frame(minHeight: CenitButtonHeight.primary)
        .background(CenitFill(), in: RoundedRectangle(cornerRadius: CenitRadius.tight, style: .continuous))
    }
}
