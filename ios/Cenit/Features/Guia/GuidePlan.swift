import SwiftUI
import CenitCore
import CenitDesign

/// Tus rutinas: armar, ordenar, días y cómo sube.
struct GuideRoutineEditor: GuidePiece {
    enum Face { case list, days, rule, send }

    enum Rule: String, CaseIterable {
        case double, linear, reserve, wendler, you

        var title: Text {
            switch self {
            case .double: Text("Doble progresión")
            case .linear: Text("Lineal")
            case .reserve: Text("Por reserva")
            case .wendler: Text("Porcentajes por semana")
            case .you: Text("Tú decides")
            }
        }

        var detail: Text {
            switch self {
            case .double: Text("Sube cuando llegas al tope del rango")
            case .linear: Text("Sube un poco cada vez que completas todo")
            case .reserve: Text("Según cuántas reps te sobraron")
            case .wendler: Text("Ciclos de cuatro semanas con tu máximo")
            case .you: Text("Curlift solo te recuerda la vez pasada")
            }
        }

        /// Peso y reps de cuatro sesiones seguidas.
        var path: [(Double, Int)] {
            switch self {
            case .double: [(32, 8), (32, 9), (32, 10), (34, 8)]
            case .linear: [(30, 8), (32, 8), (34, 8), (36, 8)]
            case .reserve: [(32, 8), (32, 8), (34, 8), (34, 8)]
            case .wendler: [(30, 5), (32, 3), (36, 1), (28, 5)]
            case .you: [(32, 8), (32, 8), (32, 8), (32, 8)]
            }
        }
    }

    var face = Face.list
    var exercises: [GuideExercise] = [.dumbbellPress, .bench, .shoulder, .row]
    var sets = 3
    var name: Bool = true
    var isNew = false
    var days: Set<Int> = [2]
    var rule = Rule.double
    var opened: GuideExercise?
    var lifted: GuideExercise?
    var liftedFrom = 0
    var offset: CGFloat = 0
    /// 0, por mandar; 1, va en camino; 2, ya la abrió.
    var sent = 0

    static let rowHeight: CGFloat = 56
    private static let pool: [GuideExercise] = [.dumbbellPress, .bench, .shoulder, .row, .machinePress]
    private static let others: [Int: GuideRoutine] = [0: .legs, 1: .pull]
    private static let mostSets = 6

    mutating func tap(_ key: GuideKey, _ run: inout GuideRun) -> Bool {
        switch key.name {
        case "regla": rule = Rule(rawValue: key.arg) ?? rule
        case "dia": days.formSymmetricDifference([key.number])
        case "pasa": sent = 1; run.later.append((1300, "abierta"))
        case "abierta": sent = 2
        case "nombre": name = true
        case "mas": if let next = Self.pool.first(where: { !exercises.contains($0) }) { exercises.append(next) }
        case "abre": opened = GuideExercise(rawValue: key.arg)
        case "cierra": opened = nil
        case "ser": sets = min(Self.mostSets, max(1, sets + key.number))
        default: return false
        }
        return true
    }

    func dragged(_ key: GuideKey, by distance: CGSize, width: CGFloat) -> GuideRoutineEditor? {
        guard key.name == "ord", let exercise = GuideExercise(rawValue: key.arg), let from = exercises.firstIndex(of: exercise) else { return nil }
        var next = self
        next.lifted = exercise
        next.liftedFrom = from
        next.offset = min(CGFloat(exercises.count - 1 - from) * Self.rowHeight, max(-CGFloat(from) * Self.rowHeight, distance.height))
        next.exercises.remove(at: from)
        next.exercises.insert(exercise, at: Int((CGFloat(from) + next.offset / Self.rowHeight).rounded()))
        return next
    }

    mutating func drop(_ key: GuideKey) {
        lifted = nil
        offset = 0
    }

    @ViewBuilder
    func main(_ stage: GuideStage) -> some View {
        switch face {
        case .list: list(stage)
        case .days: week(stage)
        case .rule: rules(stage)
        case .send: sending(stage)
        }
    }

    private func list(_ stage: GuideStage) -> some View {
        let total = exercises.count * sets
        return VStack(alignment: .leading, spacing: CenitSpacing.group) {
            GuideTitle(title: name ? GuideRoutine.push.name : Text("Nombre de la rutina").foregroundStyle(CenitColor.tertiaryLabel),
                       detail: exercises.isEmpty ? Text("Todavía no hay ejercicios") : Text("\(total) series · \(total * 4 + 5) min"))
            ZStack(alignment: .top) {
                ForEach(exercises, id: \.self) { exercise in
                    let isLifted = lifted == exercise, index = exercises.firstIndex(of: exercise) ?? 0
                    row(exercise, stage)
                        .frame(height: Self.rowHeight)
                        .background {
                            if isLifted { RoundedRectangle(cornerRadius: CenitRadius.row, style: .continuous).fill(CenitColor.card).cenitShadow(.elevated) }
                        }
                        .offset(y: isLifted ? CGFloat(liftedFrom) * Self.rowHeight + offset : CGFloat(index) * Self.rowHeight)
                        .zIndex(isLifted ? 1 : 0)
                        .transition(GuideRelay.arrival)
                }
            }
            .frame(height: CGFloat(exercises.count) * Self.rowHeight, alignment: .top)
            if !name { GuideButton(Text("Ponerle nombre"), "nombre", stage, role: .secondary).transition(GuideRelay.arrival) }
            if exercises.count < Self.pool.count {
                GuideButton(Text("Agregar ejercicio"), "mas", stage, role: .secondary, systemImage: "plus").transition(GuideRelay.arrival)
            }
        }
        .guideWaits("\(name)\(exercises.count)")
    }

    private func row(_ exercise: GuideExercise, _ stage: GuideStage) -> some View {
        HStack(spacing: CenitSpacing.item) {
            GuideRow(Text(exercise.name), detail: Text(verbatim: "\(sets) × 8 · \(GuideText.mass(exercise.kilograms))"), figure: exercise)
                .guideTap("abre:\(exercise.rawValue)", stage)
            Image(systemName: "line.3.horizontal").cenitIcon(.inRow).foregroundStyle(CenitColor.tertiaryLabel)
                .frame(width: CenitButtonHeight.minTapTarget, height: CenitButtonHeight.minTapTarget)
                .guideDrag("ord:\(exercise.rawValue)", stage)
        }
    }

    private func week(_ stage: GuideStage) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            GuideTitle(title: GuideRoutine.push.name, detail: Text("Cada día lleva una rutina"))
            VStack(spacing: 0) {
                ForEach(0..<7, id: \.self) { day in
                    let isOn = days.contains(day), routine = isOn ? GuideRoutine.push : Self.others[day]
                    HStack(spacing: CenitSpacing.group) {
                        Text(verbatim: GuideWeek.names[day].capitalized(with: AppLanguage.locale)).cenitFont(.bodyText)
                        Spacer(minLength: CenitSpacing.item)
                        (routine?.name ?? Text("Libre")).cenitText(.supporting)
                        Circle().fill(routine?.type.color ?? CenitColor.separator).frame(width: Self.dot, height: Self.dot)
                        CheckMark(isOn: isOn)
                    }
                    .frame(minHeight: Self.dayHeight)
                    .guideTap("dia:\(day)", stage)
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                }
            }
        }
    }

    private static let dot: CGFloat = 10
    private static let dayHeight: CGFloat = 38

    private func rules(_ stage: GuideStage) -> some View {
        let path = rule.path, low = 26.0, high = 38.0
        return VStack(alignment: .leading, spacing: CenitSpacing.group) {
            GuideTitle(title: Text("Cómo sube"), detail: Text(GuideExercise.dumbbellPress.name))
            HStack(alignment: .bottom, spacing: CenitSpacing.item) {
                ForEach(path.indices, id: \.self) { index in
                    VStack(spacing: CenitSpacing.inline) {
                        RoundedRectangle(cornerRadius: CenitRadius.tight, style: .continuous)
                            .fill(index == path.count - 1 ? stage.tone.color : stage.tone.type.tint(.selected))
                            .frame(height: Self.bars * (path[index].0 - low + Double(path[index].1) / 4) / (high - low + 2))
                        Text(verbatim: "\(GuideText.number(path[index].0)) × \(path[index].1)").cenitText(.chartLabel, numeric: true)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: Self.chart, alignment: .bottom)
            VStack(spacing: 0) {
                ForEach(Rule.allCases, id: \.self) { option in
                    HStack(spacing: CenitSpacing.group) {
                        VStack(alignment: .leading, spacing: 0) {
                            option.title.cenitFont(.rowTitle)
                            option.detail.cenitText(.meta).lineLimit(1).minimumScaleFactor(CenitShrink.tight)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        CheckMark(isOn: option == rule)
                    }
                    .frame(minHeight: CenitButtonHeight.minTapTarget)
                    .guideTap("regla:\(option.rawValue)", stage)
                }
            }
        }
    }

    private static let bars: CGFloat = 48
    /// Las barras con su texto debajo.
    private static let chart: CGFloat = 72

    private func sending(_ stage: GuideStage) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.stack) {
            HStack(spacing: CenitSpacing.group) {
                GuideTitle(title: GuideRoutine.push.name, detail: Text("\(4) ejercicios · \(55) min"))
                Maniqui(key: GuideExercise.dumbbellPress.rawValue, moves: !stage.isStill).frame(width: Self.figure, height: Self.figure)
            }
            GuideButton(Text("Pasar la rutina"), "pasa", stage, systemImage: "square.and.arrow.up")
            GuideRow(Text(verbatim: "Ana"), detail: sent == 2 ? Text("La abrió en su Curlift") : Text("Le llega como archivo"), icon: "person") {
                if sent == 2 { GuideCheck() } else { Image(systemName: "doc").cenitIcon(.inRow).foregroundStyle(CenitColor.secondaryLabel) }
            }
            .opacity(sent == 0 ? CenitAlpha.disabled : 1)
            .offset(y: sent == 0 ? CenitSpacing.group : 0)
        }
    }

    private static let figure: CGFloat = 112

    var showsSheet: Bool { opened != nil }

    @ViewBuilder
    func sheet(_ stage: GuideStage) -> some View {
        if let opened {
            GuideTitle(title: Text(opened.name), detail: Text("Se guarda en tu rutina."))
            ForEach(0..<sets, id: \.self) { index in
                HStack {
                    Text(verbatim: "\(index + 1)").cenitText(.supporting, numeric: true)
                    Spacer()
                    Text(verbatim: "\(GuideText.mass(opened.kilograms)) × 8").cenitFont(.rowNumber)
                }
                .frame(minHeight: CenitButtonHeight.roundInRow)
            }
            HStack(spacing: CenitSpacing.item) {
                GuideButton(Text("Quitar serie"), "ser:-1", stage, role: .secondary)
                GuideButton(Text("Agregar serie"), "ser:1", stage, role: .secondary)
            }
            GuideButton(Text("Guardar"), "cierra", stage)
        }
    }
}

// MARK: - La nota de una rutina

struct GuideRoutineNote: GuidePiece {
    var draft = ""
    var isWriting = false
    var isSaved = false

    private static var example: String { String(localized: "El asiento en el 4, sin rebotar abajo") }

    mutating func tap(_ key: GuideKey, _ run: inout GuideRun) -> Bool {
        switch key.name {
        case "abre": isWriting = true
        case "cierra": isWriting = false
        case "escribe":
            let text = Self.example
            if run.isFast { draft = text; return true }
            draft = ""
            for index in text.indices { run.later.append((GuideTyping.pace * (text.distance(from: text.startIndex, to: index) + 1), "letra")) }
        case "letra":
            let text = Self.example
            draft = String(text.prefix(draft.count + 1))
        case "guarda": isSaved = true; isWriting = false; draft = Self.example
        default: return false
        }
        return true
    }

    func main(_ stage: GuideStage) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.stack) {
            GuideTitle(title: GuideRoutine.push.name, detail: Text("\(6) ejercicios · \(55) min"))
            VStack(spacing: 0) {
                note(Text("Por qué está hecha así"), Text(verbatim: "Curlift · \(String(localized: "pecho, hombro y tríceps"))"), icon: "chevron.down")
                CenitSeparator()
                note(isSaved ? Text("Tu nota") : Text("Agregar una nota tuya"), isSaved ? Text(verbatim: draft) : nil, icon: isSaved ? "pencil" : "plus")
                    .guideScene(isSaved)
                    .guideTap("abre", stage)
            }
            .background(CenitFill(), in: RoundedRectangle(cornerRadius: CenitRadius.tight, style: .continuous))
        }
    }

    private func note(_ title: Text, _ text: Text?, icon: String) -> some View {
        HStack(spacing: CenitSpacing.group) {
            VStack(alignment: .leading, spacing: CenitSpacing.line) {
                title.cenitFont(.bodyText, weight: .semibold).foregroundStyle(CenitColor.label)
                text?.cenitText(.meta)
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: icon).cenitIcon(.inRow).foregroundStyle(CenitColor.secondaryLabel).accessibilityHidden(true)
        }
        .padding(.horizontal, CenitSpacing.cardPadding)
        .padding(.vertical, CenitSpacing.group)
        .frame(minHeight: CenitButtonHeight.row)
    }

    var showsSheet: Bool { isWriting }

    @ViewBuilder
    func sheet(_ stage: GuideStage) -> some View {
        GuideTitle(title: Text("Tu nota"), detail: Text("Se queda con \(String(localized: "Empuje B")). Solo tú la ves."))
        GuideField(text: draft, prompt: Text("El asiento en el 4, sin rebotar abajo")).guideTap("escribe", stage)
        GuideButton(Text("Guardar mi nota"), "guarda", stage)
    }
}

enum GuideTyping {
    /// Lo que tarda cada letra.
    static let pace = 42
}

// MARK: - Los programas

struct GuidePrograms: GuidePiece {
    /// Biblioteca › Programas, o las tarjetas que se deslizan desde «Cambiar».
    enum Face { case library, deck }

    var face = Face.library
    var need: ProgramNeed?
    /// La tarjeta de enfrente y cuánto la llevas jalada.
    var front = 0
    var offset: CGFloat = 0
    var opened: String?
    /// Ya sigues otro: se cambia en lugar de empezar.
    var hasOther = false
    var isStarted = false
    var isPaused = false

    /// Uno por necesidad, los mismos que la app pone de muestra.
    private static let deck = ProgramNeed.picks.compactMap(ProgramCatalog.program)
    private static let needs: [ProgramNeed] = [.time, .strength, .home]

    mutating func tap(_ key: GuideKey, _ run: inout GuideRun) -> Bool {
        switch key.name {
        case "f": need = ProgramNeed(rawValue: key.arg)
        case "abre": opened = key.arg
        case "frente": opened = Self.deck[front].id
        case "cierra": opened = nil
        case "empieza": isStarted = true
        case "pausa": isPaused.toggle()
        default: return false
        }
        return true
    }

    func dragged(_ key: GuideKey, by distance: CGSize, width: CGFloat) -> GuidePrograms? {
        guard key.name == "tarjeta" else { return nil }
        var next = self
        next.offset = distance.width
        return next
    }

    mutating func drop(_ key: GuideKey) {
        if offset < -Self.turns { front = min(front + 1, Self.deck.count - 1) } else if offset > Self.turns { front = max(front - 1, 0) }
        offset = 0
    }

    /// Lo que hay que jalar una tarjeta para pasar a la que sigue.
    private static let turns: CGFloat = 60

    @ViewBuilder
    func main(_ stage: GuideStage) -> some View {
        switch face {
        case .library: library(stage)
        case .deck: cards(stage)
        }
    }

    // MARK: Biblioteca

    private func library(_ stage: GuideStage) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            GuideTitle(title: Text("Biblioteca"), detail: Text("\(ProgramCatalog.all.count) programas"))
            CenitCarousel {
                FilterChip(title: Text("Todos"), type: nil, isOn: need == nil) { stage.tap("f:") }.guideSpot("f:")
                ForEach(Self.needs) { option in
                    FilterChip(title: Text(verbatim: option.title), type: nil, isOn: need == option) { stage.tap("f:\(option.rawValue)") }
                        .guideSpot("f:\(option.rawValue)")
                }
            }
            VStack(spacing: CenitSpacing.item) {
                ForEach((need?.programs ?? Self.deck).prefix(Self.most)) { program in
                    RecorridoProgramRow(programID: program.id, title: Text(verbatim: program.recorridoName), gear: program.recorridoWeek,
                                        isOn: isStarted && opened == program.id, isLargeType: false)
                        .guideTap("abre:\(program.id)", stage)
                        .transition(GuideRelay.arrival)
                }
            }
            .frame(minHeight: Self.shelf, alignment: .top)
            .guideWaits(need)
        }
    }

    private static let most = 3
    /// Tres programas: al filtrar, lo de abajo no brinca.
    private static let shelf: CGFloat = 220

    // MARK: Una tarjeta a la vez

    private func cards(_ stage: GuideStage) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            GuideTitle(title: Text("Programas"), detail: Text("\(front + 1) de \(Self.deck.count)"))
            ZStack {
                ForEach(Array(Self.deck.enumerated()), id: \.element.id) { index, program in
                    if abs(index - front) <= 1 {
                        card(program).visualEffect { [front, offset] content, proxy in
                            content.offset(x: CGFloat(index - front) * (proxy.size.width + CenitSpacing.item) + offset) // diseño: libre — una tarjeta de ancho más su aire
                        }
                    }
                }
            }
            .guideDrag("tarjeta", stage)
            GuideButton(Text("Ver el programa"), "frente", stage)
        }
    }

    private func card(_ program: Program) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.line) {
            Maniqui(key: RecorridoShowcase.of(program.id)?.cover ?? GuideExercise.squat.rawValue, moves: false)
                .frame(maxWidth: .infinity)
                .frame(height: Self.figure)
                .padding(.bottom, CenitSpacing.item)
            Text(verbatim: program.recorridoName).cenitFont(.cardTitle).lineLimit(1).minimumScaleFactor(Self.shrinks)
            Text(verbatim: program.recorridoWeek).cenitText(.supporting).lineLimit(1)
        }
        .padding(CenitSpacing.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(program.recorridoType.tint(.selected), in: RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private static let figure: CGFloat = 150
    private static let shrinks = 0.8

    // MARK: Un programa

    var showsSheet: Bool { opened != nil }
    var sheetScene: String { "\(opened ?? "")\(isStarted)" }

    @ViewBuilder
    func sheet(_ stage: GuideStage) -> some View {
        if let opened, let program = ProgramCatalog.program(opened) {
            let week = isPaused || hasPast ? Self.pastWeek : 1
            GuideTitle(title: Text(verbatim: program.recorridoName),
                       detail: isPaused ? Text("En pausa. Tu lugar se guarda.")
                           : isStarted ? Text("Tu programa · semana \(week) de \(program.weeksCount)") : Text(verbatim: program.recorridoWeek))
            if isStarted {
                weeks(program, now: week)
                if hasPast {
                    GuideButton(isPaused ? Text("Reanudar el programa") : Text("Pausar el programa"), "pausa", stage, role: isPaused ? .primary : .secondary)
                } else {
                    GuideButton(Text("Ver otros"), "cierra", stage, role: .secondary)
                }
            } else {
                if let reason = RecorridoReason.reasons(of: program.id).first {
                    VStack(alignment: .leading, spacing: CenitSpacing.line) {
                        Text("Por qué funciona").cenitFont(.rowTitle)
                        Text(verbatim: reason.plain).cenitText(.supporting).fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                GuideButton(hasOther ? Text("Cambiar a este programa") : Text("Empezar este programa"), "empieza", stage)
            }
        }
    }

    /// Un programa que ya llevas semanas siguiendo.
    var hasPast = false
    private static let pastWeek = 3

    private func weeks(_ program: Program, now: Int) -> some View {
        HStack(alignment: .bottom, spacing: CenitSpacing.inline) {
            ForEach(0..<program.weeksCount, id: \.self) { week in
                RoundedRectangle(cornerRadius: CenitRadius.tick, style: .continuous)
                    .fill(week < now ? program.recorridoType.color : program.recorridoType.tint(.selected))
                    .frame(maxWidth: .infinity)
                    .frame(height: Self.weekBase + CGFloat(week) * Self.weekStep)
            }
        }
        .opacity(isPaused ? CenitAlpha.disabled : 1)
        .accessibilityHidden(true)
    }

    private static let weekBase: CGFloat = 28
    private static let weekStep: CGFloat = 4
}
