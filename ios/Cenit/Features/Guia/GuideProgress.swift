import SwiftUI
import CenitCore
import CenitDesign

/// Tu progreso: la gráfica, los récords, tu semana, tu peso y la semana ligera.
struct GuideProgress: GuidePiece {
    enum Face { case strength, records, week, light, body }

    var face = Face.strength
    var lift = GuideExercise.bench
    var selected = 7
    var opened: Int?
    var isComplete = false
    var editsGoal = false
    var goal = 4
    var isLight = false
    var isLogging = false
    var logged = 78.5

    private var values: [Double] {
        switch face {
        case .body: Array(GuideSeries.body.dropLast()) + [logged]
        case .light: GuideSeries.stuck
        default: lift == .bench ? GuideSeries.bench : GuideSeries.squat
        }
    }

    mutating func tap(_ key: GuideKey, _ run: inout GuideRun) -> Bool {
        switch key.name {
        case "q": lift = GuideExercise(rawValue: key.arg) ?? lift; selected = 7
        case "ab": opened = key.number
        case "cierra": opened = nil; isLogging = false
        case "cumple": isComplete = true
        case "metas": editsGoal = true
        case "meta": goal = min(7, max(1, goal + key.number))
        case "ligera": isLight.toggle()
        case "anota": isLogging = true
        case "pb": logged = ((logged + key.value / 10) * 10).rounded() / 10
        case "guarda": isLogging = false; selected = 7
        default: return false
        }
        return true
    }

    func dragged(_ key: GuideKey, by distance: CGSize, width: CGFloat) -> GuideProgress? {
        guard key.name == "dedo", width > 0 else { return nil }
        var next = self
        next.selected = min(values.count - 1, max(0, selected + Int((distance.width / (width / CGFloat(values.count - 1))).rounded())))
        return next
    }

    @ViewBuilder
    func main(_ stage: GuideStage) -> some View {
        switch face {
        case .strength, .body: chart(stage)
        case .records: records(stage)
        case .week: week(stage)
        case .light: light(stage)
        }
    }

    private static let chartHeight: CGFloat = 124
    private static let smallChart: CGFloat = 72

    private func chart(_ stage: GuideStage) -> some View {
        let isBody = face == .body, isLast = selected == values.count - 1
        return VStack(alignment: .leading, spacing: CenitSpacing.group) {
            VStack(alignment: .leading, spacing: CenitSpacing.inline) {
                (isBody ? Text("Tu peso") : Text(lift.name)).cenitFont(.rowTitle)
                HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.inline) {
                    Text(verbatim: isBody ? GuideText.body(values[selected]) : GuideText.number(values[selected])).cenitFont(.stageNumber).contentTransition(.numericText())
                        .foregroundStyle(!isBody && isLast ? CenitColor.Topic.record : CenitColor.label)
                    Text(verbatim: GuideText.symbol).cenitText(.supporting)
                }
                (isLast ? Text("Hoy") : Text("Hace \(values.count - 1 - selected) semanas")).cenitText(.meta, numeric: true)
            }
            GuideLine(values: values, color: stage.tone.color, selected: selected, markColor: !isBody && isLast ? CenitColor.Topic.record : nil)
                .frame(height: Self.chartHeight)
                .guideDrag("dedo", stage)
            if isBody {
                GuideButton(Text("Anotar peso"), "anota", stage, role: .secondary)
            } else {
                GuideOptions(key: "q", options: [(GuideExercise.bench.rawValue, Text(GuideExercise.bench.name)), (GuideExercise.squat.rawValue, Text(GuideExercise.squat.name))],
                             selected: lift.rawValue, stage: stage)
            }
        }
    }

    private struct Mark {
        let exercise: GuideExercise
        let now: String
        let before: String
        let when: Text
    }

    private static var marks: [Mark] {
        [Mark(exercise: .bench, now: "\(GuideText.number(92.5)) × 6", before: "\(GuideText.number(90)) × 6", when: Text("Hoy")),
         Mark(exercise: .squat, now: "\(GuideText.number(112.5)) × 5", before: "\(GuideText.number(110)) × 5", when: Text("Ayer")),
         Mark(exercise: .pulldown, now: "\(GuideText.number(64)) × 10", before: "\(GuideText.number(61)) × 10", when: Text("Hace \(2) semanas"))]
    }

    private func records(_ stage: GuideStage) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            GuideTitle(title: Text("Tus récords"), detail: Text("Este mes"))
            ForEach(Self.marks.indices, id: \.self) { index in
                let mark = Self.marks[index]
                GuideRow(Text(mark.exercise.name), detail: Text("\(mark.when) · antes \(Text(verbatim: mark.before))"), figure: mark.exercise) {
                    Label { Text(verbatim: mark.now) } icon: { Image(systemName: "trophy.fill") }
                        .cenitFont(.rowNumber).foregroundStyle(CenitColor.Topic.record).lineLimit(1).fixedSize()
                }
                .guideTap("ab:\(index)", stage)
            }
            Text("Una serie que supera tu mejor marca se pone dorada en ese momento.").cenitText(.supporting).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func week(_ stage: GuideStage) -> some View {
        let done = isComplete ? 4 : 3
        return VStack(alignment: .leading, spacing: CenitSpacing.stack) {
            HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.item) {
                Text(verbatim: "\(isComplete ? 9 : 8)").cenitFont(.stageNumber).contentTransition(.numericText())
                Text("semanas seguidas").cenitText(.supporting)
            }
            VStack(alignment: .leading, spacing: CenitSpacing.item) {
                HStack {
                    Text("Tu semana").cenitFont(.rowTitle)
                    Spacer()
                    Text("\(done) de \(goal)").cenitFont(.rowNumber).contentTransition(.numericText())
                }
                GuideBar(share: Double(done) / Double(goal))
            }
            VStack(spacing: CenitSpacing.stack) {
                if editsGoal {
                    GuideStepperRow(title: Text("Tu meta"), value: "\(goal)", key: "meta", stage: stage)
                } else {
                    GuideButton(Text("Hacer el que falta"), "cumple", stage)
                    GuideButton(Text("Tu meta"), "metas", stage, role: .secondary)
                }
            }
            .guideScene(editsGoal)
        }
    }

    private func light(_ stage: GuideStage) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            GuideTitle(title: Text(GuideExercise.shoulder.name), detail: Text("Baja una semana para volver a subir."))
            GuideLine(values: values, color: stage.tone.color, selected: values.count - 1).frame(height: Self.smallChart)
            HStack(spacing: CenitSpacing.item) {
                step(Text("Ahora"), GuideText.mass(26), isOn: !isLight)
                step(Text("7 días"), GuideText.mass(22), isOn: isLight)
                step(Text("Después"), GuideText.mass(26), isOn: false)
            }
            GuideButton(isLight ? Text("Quitar semana ligera") : Text("Empezar semana ligera"), "ligera", stage, role: isLight ? .secondary : .primary)
        }
    }

    private func step(_ title: Text, _ value: String, isOn: Bool) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.line) {
            title.cenitText(.meta)
            Text(verbatim: value).cenitFont(.rowNumber)
        }
        .padding(CenitSpacing.group)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(isOn ? AnyShapeStyle(TrainingType.tiron.tint(.selected)) : AnyShapeStyle(CenitFill()), in: RoundedRectangle(cornerRadius: CenitRadius.tight, style: .continuous))
    }

    var showsSheet: Bool { opened != nil || isLogging }

    @ViewBuilder
    func sheet(_ stage: GuideStage) -> some View {
        if let opened, Self.marks.indices.contains(opened) {
            let mark = Self.marks[opened]
            GuideTitle(title: GuideRoutine.push.name, detail: mark.when)
            GuideRow(Text(mark.exercise.name), detail: Text("Serie \(1) de \(3)"), figure: mark.exercise) {
                Text(verbatim: mark.now).cenitFont(.rowNumber).foregroundStyle(CenitColor.Topic.record)
            }
            GuideButton(Text("Cerrar"), "cierra", stage, role: .secondary)
        } else if isLogging {
            GuideTitle(title: Text("Anotar peso"))
            GuideStepperRow(title: Text("Hoy"), value: "\(GuideText.body(logged)) \(GuideText.symbol)", key: "pb", stage: stage)
            GuideButton(Text("Guardar"), "guarda", stage)
        }
    }
}

// MARK: - Historial

/// El mes, una sesión y la que olvidaste anotar.
struct GuideHistory: GuidePiece {
    enum Sheet: String { case session, log, share, menu }

    var sheet: Sheet?
    var month: [GuideRoutine?] = Self.december
    var isEditing = false
    var weight = GuideText.load(32)
    var isRepeated = false
    var showsText = false

    static let december: [GuideRoutine?] = {
        let days: [Character: GuideRoutine] = ["p": .legs, "t": .pull, "e": .push, "f": .full]
        return "te.f..pte.f..pt..f..pte.....".map { days[$0] }
    }()
    private static let forgotten = 18

    mutating func tap(_ key: GuideKey, _ run: inout GuideRun) -> Bool {
        switch key.name {
        case "abre": sheet = Sheet(rawValue: key.arg.components(separatedBy: ":")[0]); isEditing = false; return sheet != nil
        case "cierra": sheet = nil; isEditing = false
        case "edita": sheet = .session; isEditing = true
        case "kg": weight = max(0, weight + key.value * (GuideText.pounds ? 5 : 2))
        case "registra": sheet = nil; month[Self.forgotten] = .legs
        case "repite": isRepeated = true
        case "forma": showsText = key.arg == "1"
        default: return false
        }
        return true
    }

    func main(_ stage: GuideStage) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            HStack {
                GuideTitle(title: Text("Historial"), detail: Text("\(month.compactMap { $0 }.count) sesiones"))
                RoundIconButton(Text("Registrar una sesión"), systemImage: "plus") { stage.tap("abre:log") }.guideSpot("abre:log")
            }
            GuideMonth(days: month, stage: stage)
        }
    }

    var showsSheet: Bool { sheet != nil }
    var sheetScene: String { "\(sheet?.rawValue ?? "")\(isEditing)\(showsText)" }

    @ViewBuilder
    func sheet(_ stage: GuideStage) -> some View {
        switch sheet {
        case .session:
            HStack {
                GuideTitle(title: GuideRoutine.push.name, detail: Text("\(52) min · \(18) series"))
                RoundIconButton(Text("Opciones de la sesión"), systemImage: "ellipsis") { stage.tap("abre:menu") }.guideSpot("abre:menu")
            }
            GuideRow(Text(GuideExercise.dumbbellPress.name), detail: Text(verbatim: "\(GuideText.digits(weight)) × 10 · \(GuideText.digits(weight)) × 10"),
                     figure: .dumbbellPress)
            if isEditing {
                GuideStepperRow(title: Text("Peso"), value: GuideText.shown(weight), key: "kg", stage: stage)
                GuideButton(Text("Listo"), "cierra", stage)
            } else {
                GuideRow(Text(GuideExercise.shoulder.name), detail: Text(verbatim: "\(GuideText.number(22)) × 10 · \(GuideText.number(22)) × 9"), figure: .shoulder)
            }
        case .menu:
            GuideTitle(title: GuideRoutine.push.name)
            GuideRow(Text("Editar"), detail: Text("Series, ejercicios y hora"), icon: "pencil").guideTap("edita", stage)
            GuideRow(Text("Repetir esta sesión"), detail: Text("Empieza hoy con los mismos ejercicios"), icon: "arrow.counterclockwise") {
                if isRepeated { GuideCheck() }
            }
            .guideTap("repite", stage)
            GuideRow(Text("Compartir"), detail: Text("Como texto o como imagen"), icon: "square.and.arrow.up").guideTap("abre:share", stage)
        case .log:
            GuideTitle(title: Text("Registrar una sesión"), detail: Text("Una que hiciste y no anotaste"))
            RadioRow(Text("Con lo de la última vez"), isOn: true) {}
            RadioRow(Text("Vacía"), isOn: false) {}
            GuideRow(Text("Cuándo"), icon: "calendar") { Text(verbatim: "\(GuideWeek.names[4]) 19").cenitText(.supporting, numeric: true) }
            GuideRow(Text("Qué hiciste"), icon: "dumbbell") { GuideRoutine.legs.name.cenitText(.supporting) }
            GuideButton(Text("Registrar"), "registra", stage)
        case .share:
            GuideTitle(title: Text("Compartir"))
            GuideOptions(key: "forma", options: [("0", Text("Imagen")), ("1", Text("Texto"))], selected: showsText ? "1" : "0", stage: stage)
            if showsText {
                VStack(alignment: .leading, spacing: CenitSpacing.inline) {
                    GuideRoutine.push.name.cenitFont(.bodyText)
                    TrainingSummaryText(String(localized: "\(52) min · \(18) series")).cenitFont(.bodyText)
                    Text(verbatim: "\(String(localized: GuideExercise.dumbbellPress.name)): \(GuideText.number(34)) × 10").cenitFont(.bodyText)
                }
                .padding(CenitSpacing.cardPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CenitFill(), in: RoundedRectangle(cornerRadius: CenitRadius.tight, style: .continuous))
            } else {
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: CenitSpacing.inline) {
                        GuideRoutine.push.name.cenitFont(.sectionTitle)
                        TrainingSummaryText(String(localized: "\(52) min · \(18) series")).cenitText(.supporting, numeric: true)
                        Label { Text("\(2) récords") } icon: { Image(systemName: "trophy.fill") }
                            .cenitFont(.supporting, weight: .semibold).foregroundStyle(CenitColor.Topic.record)
                    }
                    Spacer(minLength: CenitSpacing.item)
                    Maniqui(key: GuideExercise.dumbbellPress.rawValue, moves: false).frame(width: Self.figure, height: Self.figure)
                }
                .padding(CenitSpacing.cardPadding)
                .background(TrainingType.empuje.tint(.selected), in: RoundedRectangle(cornerRadius: CenitRadius.tight, style: .continuous))
            }
        case nil: EmptyView()
        }
    }

    private static let figure: CGFloat = 112
}

/// Cuatro semanas en siete columnas, cada día con el color de lo que hiciste.
struct GuideMonth: View {
    let days: [GuideRoutine?]
    var stage: GuideStage?
    var showsInitials = true

    var body: some View {
        Grid(horizontalSpacing: CenitSpacing.inline, verticalSpacing: CenitSpacing.inline) {
            if showsInitials {
                GridRow { ForEach(0..<7, id: \.self) { Text(verbatim: GuideWeek.initials[$0]).cenitText(.chartLabel).accessibilityHidden(true) } }
            }
            ForEach(0..<(days.count / 7), id: \.self) { week in
                GridRow {
                    ForEach(0..<7, id: \.self) { day in
                        let index = week * 7 + day
                        cell(index, days[index])
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func cell(_ index: Int, _ routine: GuideRoutine?) -> some View {
        let circle = ZStack {
            if let routine { Circle().fill(routine.type.color) }
            Text(verbatim: "\(index + 1)").cenitFont(.meta, weight: routine == nil ? .regular : .bold, numeric: true)
                .foregroundStyle(routine == nil ? CenitColor.tertiaryLabel : CenitColor.background)
        }
        .frame(maxWidth: .infinity)
        .frame(height: Self.size)
        if let stage, routine != nil { circle.guideTap("abre:session:\(index)", stage) } else { circle }
    }

    private static let size: CGFloat = 38
}

// MARK: - El final

struct GuideFinish: GuidePiece {
    var isFree = false
    var effort: Int?
    var isSaved = false
    var isRoutine = false

    mutating func tap(_ key: GuideKey, _ run: inout GuideRun) -> Bool {
        switch key.name {
        case "e": effort = key.number
        case "g": isSaved.toggle()
        case "rut": isRoutine.toggle()
        default: return false
        }
        return true
    }

    func main(_ stage: GuideStage) -> some View {
        let levels = EffortLevel.allCases
        return VStack(alignment: .leading, spacing: CenitSpacing.stack) {
            HStack {
                VStack(alignment: .leading, spacing: CenitSpacing.inline) {
                    Text("Hecho").cenitText(.supporting)
                    (isFree ? Text("Rutina del \(GuideWeek.names[2])") : GuideRoutine.push.name).cenitFont(.displayTitle).lineLimit(2)
                }
                Spacer(minLength: CenitSpacing.item)
                Maniqui(key: GuideExercise.dumbbellPress.rawValue, moves: !stage.isStill).frame(width: Self.figure, height: Self.figure)
            }
            HStack(alignment: .top, spacing: CenitSpacing.stack) {
                number("52", Text("min"))
                number("18", Text("series"))
                number("2", Text("récords"), color: CenitColor.Topic.record)
            }
            if isFree {
                GuideRow(isRoutine ? Text("Guardada como rutina") : Text("Guardar como rutina"), detail: Text("Para repetir lo que hiciste hoy"),
                         icon: isRoutine ? "checkmark" : "square.and.arrow.down").guideTap("rut", stage)
            } else {
                VStack(alignment: .leading, spacing: CenitSpacing.item) {
                    HStack {
                        Text("¿Qué tan dura fue?").cenitText(.supporting)
                        Spacer()
                        (effort.map { Text(SessionText.effortName(levels[$0])) } ?? Text("Opcional")).cenitFont(.meta, weight: .bold)
                    }
                    EffortBars(labels: levels.map { Text(SessionText.effortName($0)) }, accessibilityLabels: levels.map { Text(SessionText.effortName($0)) },
                               selection: effort, compact: true) { stage.tap("e:\($0)") }
                        .overlay {
                            HStack(spacing: 0) { ForEach(levels.indices, id: \.self) { Color.clear.guideSpot("e:\($0)") } }.allowsHitTesting(false)
                        }
                }
            }
            GuideButton(isSaved ? Text("Guardado") : Text("Guardar"), "g", stage, role: isSaved ? .secondary : .primary, systemImage: isSaved ? "checkmark" : nil)
        }
    }

    private static let figure: CGFloat = 88

    private func number(_ value: String, _ unit: Text, color: Color = CenitColor.label) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: value).cenitFont(.dataNumber).foregroundStyle(color)
            unit.cenitText(.meta)
        }
    }
}

// MARK: - Biblioteca y la ficha

struct GuideLibrary: GuidePiece {
    enum Face { case search, exercise, new }

    var face = Face.search
    /// Biblioteca abre en Programas; los ejercicios están al lado.
    var shelf = LibraryShelf.programs
    var query = ""
    var showsVideo = false
    var isNamed = false
    var hasMuscle = false
    var isCreated = false

    private static let listed: [GuideExercise] = [.dumbbellPress, .squat, .legPress, .bench, .shoulder, .machinePress, .pulldown, .row, .pushUp]
    private static let mostListed = 4
    private static let mostPrograms = 3
    /// Cuatro renglones: al escribir, lo de abajo no brinca.
    private static let shelf: CGFloat = 200

    mutating func tap(_ key: GuideKey, _ run: inout GuideRun) -> Bool {
        switch key.name {
        case "est": shelf = LibraryShelf(rawValue: key.arg) ?? .programs; query = ""
        case "esc":
            shelf = .exercises
            let text = String(localized: "press man", comment: "Guía: lo que se escribe para encontrar «Press con mancuernas» y «Press militar con mancuernas»")
            if run.isFast { query = text; return true }
            query = ""
            for index in 1...text.count { run.later.append((GuideTyping.pace * 2 * index, "letra")) }
        case "letra":
            let text = String(localized: "press man", comment: "Guía: lo que se escribe para encontrar «Press con mancuernas» y «Press militar con mancuernas»")
            query = String(text.prefix(query.count + 1))
        case "cara": showsVideo = key.arg == "1"
        case "nom": isNamed = true
        case "mus": hasMuscle = true
        case "cre": isCreated = true
        default: return false
        }
        return true
    }

    /// Los que traen todas las letras escritas, en español o en inglés.
    static func found(_ query: String) -> [GuideExercise] {
        let words = GuideSearch.plain(query)
        return listed.filter { exercise in
            let name = GuideSearch.plain(String(localized: exercise.name)) + GuideSearch.plain(exercise.rawValue)
            return words.allSatisfy { word in name.contains { $0.hasPrefix(word) } }
        }
    }

    @ViewBuilder
    func main(_ stage: GuideStage) -> some View {
        switch face {
        case .search: search(stage)
        case .exercise: exercise(stage)
        case .new: new(stage)
        }
    }

    private func search(_ stage: GuideStage) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            GuideField(text: query, prompt: shelf.prompt, icon: "magnifyingglass").guideTap("esc", stage)
            GuideOptions(key: "est", options: LibraryShelf.allCases.map { ($0.rawValue, $0.title) }, selected: shelf.rawValue, stage: stage)
            VStack(spacing: CenitSpacing.item) {
                switch shelf {
                case .programs:
                    ForEach(ProgramNeed.start.programs.prefix(Self.mostPrograms)) { program in
                        RecorridoProgramRow(programID: program.id, title: Text(verbatim: program.recorridoName), gear: program.recorridoWeek,
                                            isOn: false, isLargeType: false).transition(GuideRelay.swap)
                    }
                case .exercises:
                    ForEach(Self.found(query).prefix(Self.mostListed), id: \.self) { exercise in
                        GuideRow(Text(exercise.name), figure: exercise).transition(GuideRelay.arrival)
                    }
                }
            }
            .frame(minHeight: Self.shelf, alignment: .top)
            .guideWaits("\(shelf)\(query)")
        }
    }

    private func exercise(_ stage: GuideStage) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            Maniqui(key: GuideExercise.bench.rawValue, moves: !stage.isStill)
                .frame(maxWidth: .infinity)
                .frame(height: Self.figure)
                .overlay {
                    if showsVideo {
                        Image(systemName: CenitSymbol.play).cenitIcon(.hero).foregroundStyle(CenitColor.onPrimaryAction)
                            .frame(width: CenitButtonHeight.session, height: CenitButtonHeight.session)
                            .background(CenitColor.primaryAction, in: Circle())
                            .transition(GuideRelay.swap)
                    }
                }
            GuideTitle(title: Text(GuideExercise.bench.name), detail: showsVideo ? Text("Video de la técnica, de YouTube") : Text("El movimiento completo, de principio a fin"))
            GuideOptions(key: "cara", options: [("0", Text("Movimiento")), ("1", Text("Video"))], selected: showsVideo ? "1" : "0",
                         stage: stage)
        }
    }

    private static let figure: CGFloat = 180

    private func new(_ stage: GuideStage) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            GuideTitle(title: Text("Nuevo ejercicio"))
            GuideField(text: isNamed ? String(localized: "Press en la máquina azul") : "", prompt: Text("Nombre del ejercicio")).guideTap("nom", stage)
            GuideRow(Text("Músculo principal")) { (hasMuscle ? Text("Pecho") : Text("Elegir")).cenitText(.supporting) }.guideTap("mus", stage)
            GuideRow(Text("Cómo se mide")) { Text("Peso y reps").cenitText(.supporting) }
            GuideRow(Text("Foto · opcional")) { Image(systemName: "camera").cenitIcon(.inRow).foregroundStyle(CenitColor.secondaryLabel) }
            GuideButton(isCreated ? Text("Creado") : Text("Crear"), "cre", stage, role: isCreated ? .secondary : .primary, systemImage: isCreated ? "checkmark" : nil)
        }
    }
}
