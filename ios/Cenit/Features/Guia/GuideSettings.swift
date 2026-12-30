import SwiftUI
import CenitConnect
import CenitDesign

/// Tus ajustes: gimnasio, unidades, Salud, respaldo, exportar, avisos, calentamiento y borrar.
struct GuideSettings: GuidePiece {
    enum Face { case gym, unit, health, backup, export, alerts, warmup, erase }

    var face: Face
    var missing: Set<Double> = []
    var usesPounds = false
    var isConnected = false
    /// 0, sin respaldo; 1, creado; 2, restaurado.
    var backup = 0
    var isExported = false
    var warmsUp = false
    var asksErase = false
    var switches: Set<String> = ["vib", "son"]

    mutating func tap(_ key: GuideKey, _ run: inout GuideRun) -> Bool {
        switch key.name {
        case "placa": missing.formSymmetricDifference([key.value])
        case "lb": usesPounds = key.arg == "1"
        case "con": isConnected.toggle()
        case "crea": backup = 1
        case "rest": backup = 2
        case "otra": backup = 0
        case "x": isExported = true
        case "on": warmsUp.toggle()
        case "tg": switches.formSymmetricDifference([key.arg])
        case "bor": asksErase = true
        case "nob", "cierra": asksErase = false
        default: return false
        }
        return true
    }

    @ViewBuilder
    func main(_ stage: GuideStage) -> some View {
        switch face {
        case .gym: gym(stage)
        case .unit: unit(stage)
        case .health: health(stage)
        case .backup: backup(stage)
        case .export: export(stage)
        case .alerts: alerts(stage)
        case .warmup: warmup(stage)
        case .erase: erase(stage)
        }
    }

    // MARK: Gimnasio

    private static let plates: [Double] = [25, 20, 15, 10, 5, 2.5, 1.25]

    private func gym(_ stage: GuideStage) -> some View {
        let smallest = Self.plates.last { !missing.contains($0) } ?? 0
        // Con una barra de 20: lo más cerca de 82.5 que se arma con los discos que hay.
        let weight = smallest <= 1.25 ? 82.5 : smallest <= 2.5 ? 85.0 : 80
        return VStack(alignment: .leading, spacing: CenitSpacing.stack) {
            GuideTitle(title: Text("Mi gimnasio"), detail: Text("Lleno: los hay"))
            HStack(alignment: .bottom, spacing: CenitSpacing.inline) {
                ForEach(Self.plates.indices, id: \.self) { index in
                    let plate = Self.plates[index], isHere = !missing.contains(plate), size = Self.plate - CGFloat(index) * Self.plateStep
                    VStack(spacing: CenitSpacing.item) {
                        Circle().strokeBorder(isHere ? CenitColor.label : CenitColor.tertiaryLabel, lineWidth: isHere ? size * Self.rim : CenitStroke.hairline)
                            .frame(width: size, height: size)
                            .frame(height: Self.plate)
                        Text(verbatim: GuideText.digits(GuideText.pounds ? [55, 45, 35, 25, 10, 5, 2.5][index] : plate)).cenitText(.chartLabel, numeric: true).lineLimit(1).minimumScaleFactor(CenitShrink.tight)
                    }
                    .frame(maxWidth: .infinity)
                    .guideTap("placa:\(GuideKeyNumber.text(plate))", stage)
                    .accessibilityAddTraits(isHere ? .isSelected : [])
                }
            }
            HStack {
                VStack(alignment: .leading, spacing: CenitSpacing.line) {
                    Text("Te tocan \(GuideText.pounds ? GuideText.shown(180) : GuideText.mass(82.5))").cenitFont(.rowTitle)
                    Text("Con tus discos se arma").cenitText(.meta)
                }
                Spacer(minLength: CenitSpacing.item)
                Text(verbatim: GuideText.pounds ? GuideText.shown(smallest <= 1.25 ? 180 : smallest <= 2.5 ? 185 : 175) : GuideText.mass(weight)).cenitFont(.dataNumber).contentTransition(.numericText())
            }
        }
    }

    private static let plate: CGFloat = 44
    private static let plateStep: CGFloat = 4
    private static let rim: CGFloat = 0.3

    // MARK: Unidades

    private func unit(_ stage: GuideStage) -> some View {
        VStack(spacing: CenitSpacing.stack) {
            HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.item) {
                Text(verbatim: usesPounds ? "75" : "34").cenitFont(.sessionNumber).contentTransition(.numericText())
                Text(verbatim: usesPounds ? "lb" : "kg").cenitText(.sectionTitle)
            }
            GuideOptions(key: "lb", options: [("0", Text("Kilos")), ("1", Text("Libras"))], selected: usesPounds ? "1" : "0", stage: stage)
            Text("Cambia cómo ves los pesos. Tu historial se conserva.").cenitText(.supporting).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Salud

    private func health(_ stage: GuideStage) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            HStack(spacing: CenitSpacing.group) {
                GuideTitle(title: Text("Apple Salud"), detail: isConnected ? Text("Conectado") : Text("Sin conectar"))
                Image(systemName: isConnected ? "heart.fill" : "heart").cenitIcon(.hero).foregroundStyle(isConnected ? CenitColor.Intensity.pulse : CenitColor.tertiaryLabel)
            }
            healthRow(Text("Pulso"), Text("Entra a Curlift"), "waveform.path.ecg")
            healthRow(Text("Tu peso"), Text("Entra a Curlift y se guarda en Salud"), "scalemass")
            healthRow(Text("Entrenamientos"), Text("Se guardan en Salud"), "dumbbell")
            GuideButton(isConnected ? Text("Conectado") : Text("Conectar Apple Salud"), "con", stage, role: isConnected ? .secondary : .primary)
        }
    }

    private func healthRow(_ title: Text, _ detail: Text, _ icon: String) -> some View {
        GuideRow(title, detail: detail, icon: icon) { if isConnected { GuideCheck() } }
    }

    // MARK: Respaldo

    private func backup(_ stage: GuideStage) -> some View {
        VStack(spacing: CenitSpacing.stack) {
            ZStack {
                ForEach(GuideRoutine.allCases.indices, id: \.self) { index in
                    let spread = CGFloat(index) - CGFloat(GuideRoutine.allCases.count - 1) / 2
                    RoundedRectangle(cornerRadius: CenitRadius.tight, style: .continuous)
                        .fill(GuideRoutine.allCases[index].type.color)
                        .frame(width: Self.card.width, height: Self.card.height)
                        .offset(x: backup == 1 ? 0 : spread * Self.cardStep)
                        .scaleEffect(backup == 1 ? Self.tucked : 1)
                        .opacity(backup == 1 ? 0 : 1)
                }
                Image(systemName: "doc.fill").cenitIcon(.hero).foregroundStyle(CenitColor.label)
                    .frame(width: CenitButtonHeight.session, height: Self.card.height)
                    .scaleEffect(backup == 1 ? Self.file : Self.tucked)
                    .opacity(backup == 1 ? 1 : 0)
            }
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)
            VStack(spacing: CenitSpacing.line) {
                (backup == 2 ? Text("Todo de vuelta") : Text("Todo lo tuyo en un archivo")).cenitFont(.rowTitle)
                Text("\(214) sesiones · \(6) rutinas · tu programa").cenitText(.meta, numeric: true)
            }
            Group {
                switch backup {
                case 0: GuideButton(Text("Crear respaldo"), "crea", stage)
                case 1: GuideButton(Text("Restaurar este respaldo"), "rest", stage)
                default: GuideButton(Text("Restaurado"), "otra", stage, role: .secondary, systemImage: "checkmark")
                }
            }
            .guideScene(backup)
        }
    }

    private static let card = CGSize(width: 60, height: 80)
    private static let cardStep: CGFloat = 68
    private static let tucked: CGFloat = 0.6
    private static let file: CGFloat = 1.6

    // MARK: Exportar

    private func export(_ stage: GuideStage) -> some View {
        let reps = [10, 10, 9]
        let name = String(localized: GuideExercise.dumbbellPress.name)
        return VStack(alignment: .leading, spacing: CenitSpacing.stack) {
            GuideTitle(title: Text("Exportar"), detail: Text("\(214) sesiones en CSV"))
            Grid(alignment: .leading, horizontalSpacing: CenitSpacing.group, verticalSpacing: CenitSpacing.group) {
                GridRow {
                    Text("Fecha"); Text("Ejercicio"); Text(verbatim: GuideText.symbol); Text("Reps")
                }
                .cenitText(.meta)
                ForEach(reps.indices, id: \.self) { index in
                    GridRow {
                        Text(verbatim: "23/12")
                        Text(verbatim: name).lineLimit(1).minimumScaleFactor(CenitShrink.tight)
                        Text(verbatim: GuideText.number(34))
                        Text(verbatim: "\(reps[index])")
                    }
                    .cenitFont(.supporting, numeric: true)
                    .opacity(isExported ? 1 : CenitAlpha.disabled)
                }
            }
            GuideButton(isExported ? Text("Compartir CSV") : Text("Exportar"), "x", stage, role: isExported ? .secondary : .primary, systemImage: "square.and.arrow.up")
        }
    }

    // MARK: Avisos

    private func alerts(_ stage: GuideStage) -> some View {
        VStack(spacing: CenitSpacing.item) {
            toggle("vib", Text("Vibración"), Text("Al terminar el descanso"), stage)
            toggle("son", Text("Sonido"), Text("Al terminar el descanso"), stage)
            toggle("pan", Text("Pantalla siempre encendida"), Text("El iPhone no se bloquea mientras entrenas"), stage)
            toggle("rec", Text("Recordatorio"), Text("Los días que te toca entrenar"), stage)
        }
    }

    private func toggle(_ key: String, _ title: Text, _ detail: Text, _ stage: GuideStage) -> some View {
        MonoToggle(title, subtitle: detail, isOn: Binding(get: { switches.contains(key) }, set: { _ in stage.tap("tg:\(key)") }))
            .frame(minHeight: CenitButtonHeight.row)
            .overlay(alignment: .trailing) { Color.clear.frame(width: CenitButtonHeight.minTapTarget).guideSpot("tg:\(key)").allowsHitTesting(false) }
    }

    // MARK: Calentamiento

    private func warmup(_ stage: GuideStage) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.stack) {
            HStack(alignment: .bottom, spacing: CenitSpacing.item) {
                ForEach([40, 60, 80, 100], id: \.self) { percent in
                    let isWork = percent == 100
                    VStack(spacing: CenitSpacing.inline) {
                        Text(verbatim: "\(percent)").cenitFont(.rowNumber)
                        RoundedRectangle(cornerRadius: CenitRadius.tight, style: .continuous)
                            .fill(isWork ? stage.tone.color : stage.tone.type.tint(.selected))
                            .frame(height: Self.ramp * CGFloat(percent) / 100)
                        (isWork ? Text("Trabajo") : Text(verbatim: CenitFormat.percent(Double(percent) / 100))).cenitText(.chartLabel, numeric: true)
                    }
                    .frame(maxWidth: .infinity)
                    .opacity(isWork || warmsUp ? 1 : 0)
                    .offset(y: isWork || warmsUp ? 0 : CenitSpacing.stack)
                }
            }
            MonoToggle(Text("Calentamiento sugerido"), subtitle: Text("Antes de las pesadas con barra"),
                       isOn: Binding(get: { warmsUp }, set: { _ in stage.tap("on") }))
                .overlay(alignment: .trailing) { Color.clear.frame(width: CenitButtonHeight.minTapTarget).guideSpot("on").allowsHitTesting(false) }
        }
    }

    private static let ramp: CGFloat = 130

    // MARK: Borrar

    private func erase(_ stage: GuideStage) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.stack) {
            GuideTitle(title: Text("Tus datos"), detail: Text("\(214) sesiones · \(6) rutinas · tu programa"))
            GuideRow(Text("Respaldo"), detail: Text("Haz uno antes"), icon: "externaldrive")
            GuideButton(Text("Borrar todos mis datos"), "bor", stage, role: .destructive, systemImage: "trash")
        }
    }

    var showsSheet: Bool { asksErase }

    func sheet(_ stage: GuideStage) -> some View {
        VStack(spacing: CenitSpacing.group) {
            GuideTitle(title: Text("¿Borrar todos tus datos?"), detail: Text("No se puede deshacer."))
            GuideButton(Text("Borrar todo"), "nob", stage, role: .destructive)
            GuideButton(Text("Conservar mis datos"), "nob", stage)
        }
    }
}

enum GuideKeyNumber {
    /// Un número para una tecla: siempre con punto.
    static func text(_ value: Double) -> String { value == value.rounded() ? "\(Int(value))" : "\(value)" }
}

// MARK: - Traer lo que ya tienes

struct GuideImport: GuidePiece {
    enum Face { case file, assistant }

    var face: Face
    var step = 0
    var isClear = false
    var isSaved = false

    mutating func tap(_ key: GuideKey, _ run: inout GuideRun) -> Bool {
        switch key.name {
        case "p": step = key.number
        case "dud": isClear = true
        case "g": isClear = true; isSaved = true
        default: return false
        }
        return true
    }

    @ViewBuilder
    func main(_ stage: GuideStage) -> some View {
        Group {
            if face == .file { file(stage) } else if step < 3 { steps(stage) } else { review(stage) }
        }
        .guideScene(face == .file ? step : max(2, step))
    }

    private func file(_ stage: GuideStage) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            ZStack(alignment: .top) {
                VStack(spacing: CenitSpacing.item) {
                    GuideRow(Text(verbatim: "Strong"), detail: Text(verbatim: "strong.csv"), icon: "doc")
                    GuideRow(Text(verbatim: "Hevy"), detail: Text(verbatim: "workouts.csv"), icon: "doc")
                }
                .opacity(step == 0 ? 1 : 0)
                GuideMonth(days: GuideHistory.december, showsInitials: false).opacity(step == 0 ? 0 : 1)
            }
            HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.item) {
                Text(verbatim: step == 0 ? "0" : "186").cenitFont(.dataNumber).contentTransition(.numericText())
                (step == 2 ? Text("sesiones en tu historial") : Text("sesiones encontradas")).cenitText(.supporting)
            }
            switch step {
            case 0: GuideButton(Text("Elegir el archivo"), "p:1", stage)
            case 1: GuideButton(Text("Guardar"), "p:2", stage)
            default: GuideButton(Text("Guardado"), "p:0", stage, role: .secondary, systemImage: "checkmark")
            }
        }
    }

    private func steps(_ stage: GuideStage) -> some View {
        let titles = [Text("Copia las instrucciones"), Text("Pégalas en tu IA"), Text("Trae su respuesta")]
        return VStack(alignment: .leading, spacing: CenitSpacing.stack) {
            ForEach(titles.indices, id: \.self) { index in
                HStack(spacing: CenitSpacing.group) {
                    ZStack {
                        Circle().fill(step > index ? AnyShapeStyle(stage.tone.color) : AnyShapeStyle(CenitFill()))
                        if step > index {
                            Image(systemName: "checkmark").cenitIcon(.inRow).foregroundStyle(CenitColor.background)
                        } else {
                            Text(verbatim: "\(index + 1)").cenitFont(.rowNumber)
                        }
                    }
                    .frame(width: CenitButtonHeight.round, height: CenitButtonHeight.round)
                    titles[index].cenitFont(.cardTitle).foregroundStyle(step >= index ? CenitColor.label : CenitColor.secondaryLabel)
                    Spacer(minLength: 0)
                }
                .guideTap("p:\(index + 1)", stage)
            }
            let ask = Text("3 días, 45 minutos, tengo mancuernas y una banca.")
            ChatBubble(ask, accessibilityLabel: ask).opacity(step > 1 ? 1 : 0)
        }
    }

    private func review(_ stage: GuideStage) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            GuideTitle(title: Text("Revisa tu plan"), detail: Text("\(3) días · \(15) ejercicios"))
            GuideRow(Text(GuideExercise.dumbbellPress.name), detail: Text(verbatim: "3 × 8–12"), figure: .dumbbellPress) { GuideCheck() }
            GuideRow(Text(GuideExercise.row.name), detail: Text(verbatim: "3 × 8–12"), figure: .row) { GuideCheck() }
            GuideRow(isClear ? Text(GuideExercise.shoulder.name) : Text("«Press hombros manc.»"),
                     detail: isClear ? Text(verbatim: "3 × 12") : Text("¿Es press militar con mancuernas?"), figure: .shoulder) {
                if isClear { GuideCheck() } else { Text("Sí, es ese").cenitFont(.supporting, weight: .semibold).fixedSize() }
            }
            .guideTap("dud", stage)
            GuideButton(isSaved ? Text("Guardado") : Text("Guardar"), "g", stage, role: isSaved ? .secondary : .primary, systemImage: isSaved ? "checkmark" : nil)
        }
    }
}

// MARK: - Tu asistente, Claude y ChatGPT

struct GuideChat: GuidePiece {
    enum Face { case ask, connect }

    var face = Face.ask
    /// 0, nada; 1, pensando; 2, propuesto; 3, aplicado.
    var turn = 0
    var isConnected = false
    var allowed: Set<Int> = [0, 1, 2]

    mutating func tap(_ key: GuideKey, _ run: inout GuideRun) -> Bool {
        switch key.name {
        case "pide": if turn == 0 { turn = 1; run.later.append((900, "responde")) }
        case "responde": turn = 2
        case "n": turn = key.number
        case "con": isConnected = true
        case "per": allowed.formSymmetricDifference([key.number])
        default: return false
        }
        return true
    }

    func main(_ stage: GuideStage) -> some View {
        Group {
            if face == .connect, !isConnected { permissions(stage) } else { chat(stage) }
        }
        .guideScene("\(isConnected)\(turn)")
    }

    private func permissions(_ stage: GuideStage) -> some View {
        let rows = [(Text("Rutinas y planes"), Text("Qué te toca y cuándo")), (Text("Historial y récords"), Text("Fechas, ejercicios, pesos y reps")),
                    (Text("Proponer cambios"), Text("Cada uno espera tu sí en Curlift"))]
        return VStack(alignment: .leading, spacing: CenitSpacing.group) {
            GuideTitle(title: Text("Claude y ChatGPT"), detail: Text("El historial puede incluir hora y duración de Salud. Tus notas y fotos quedan fuera."))
            ForEach(rows.indices, id: \.self) { index in
                MonoToggle(rows[index].0, subtitle: rows[index].1, isOn: Binding(get: { allowed.contains(index) }, set: { _ in stage.tap("per:\(index)") }))
                    .frame(minHeight: CenitButtonHeight.row)
                    .overlay(alignment: .trailing) { Color.clear.frame(width: CenitButtonHeight.minTapTarget).guideSpot("per:\(index)").allowsHitTesting(false) }
            }
            GuideButton(Text("Conectar"), "con", stage)
        }
    }

    private func chat(_ stage: GuideStage) -> some View {
        let ask = Text(GuideAsk.text), answer = Text("Te lo dejé para que lo revises.")
        return VStack(alignment: .leading, spacing: CenitSpacing.stack) {
            if turn > 0 {
                ChatBubble(ask, accessibilityLabel: ask).frame(maxWidth: .infinity, alignment: .trailing)
                if turn == 1 {
                    ProgressView().tint(CenitColor.secondaryLabel)
                } else {
                    answer.cenitFont(.bodyText)
                    GuideProposal(isApplied: turn == 3, stage: stage)
                }
            } else {
                GuideButton(ask, "pide", stage, role: .secondary)
            }
        }
    }
}

/// Lo que se le pide al asistente en los ejemplos. Es un cambio de los que el servicio sabe proponer, así que no puede ofrecer otra
/// cosa (cambiar un ejercicio, crear una rutina); lo que se dibuja sale de aquí.
enum GuideAsk {
    static let text: LocalizedStringResource = "Una serie más de sentadilla"
    static let exercise = GuideExercise.squat
    static let change = AssistantProposal.Change.sets(routine: "ejemplo", exercise: exercise.rawValue, position: 1, before: sets(3), after: sets(4))

    /// Cuántas series tenía y cuántas quedarían.
    static var count: (before: Int, after: Int) {
        guard case .sets(_, _, _, let before, let after) = change else { return (0, 0) }
        return (before.count, after.count)
    }

    private static func sets(_ count: Int) -> [CopyShape.Serie] { Array(repeating: .init(k: exercise.kilograms, r: 8), count: count) }
}

/// «3 → 4 series»: al aplicarlo, lo de antes se apaga.
struct GuideSetsChange: View {
    var isApplied = false

    var body: some View {
        let count = GuideAsk.count
        HStack(spacing: CenitSpacing.inline) {
            Text(verbatim: "\(count.before)").opacity(isApplied ? CenitAlpha.disabled : 1)
            Image(systemName: "arrow.right").cenitIcon(.inRow).foregroundStyle(CenitColor.secondaryLabel)
            Text("\(count.after) series")
        }
        .cenitFont(.rowTitle, numeric: true)
        .lineLimit(1).fixedSize()
        .accessibilityElement(children: .combine)
    }
}

/// Dos botones iguales, lado a lado. Si el texto más largo no cabe en su mitad van uno sobre otro, con el principal arriba.
struct GuidePair: Layout {
    private static let gap = CenitSpacing.item

    static func isStacked(widest: CGFloat, width: CGFloat) -> Bool { widest * 2 + gap > width }

    private func plan(_ width: CGFloat?, _ subviews: Subviews) -> (width: CGFloat, height: CGFloat, isStacked: Bool) {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }, widest = sizes.map(\.width).max() ?? 0
        return (width ?? widest * 2 + Self.gap, sizes.map(\.height).max() ?? 0, width.map { Self.isStacked(widest: widest, width: $0) } ?? false)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let plan = plan(proposal.width, subviews)
        return CGSize(width: plan.width, height: plan.isStacked ? plan.height * 2 + Self.gap : plan.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let plan = plan(bounds.width, subviews), half = plan.isStacked ? bounds.width : (bounds.width - Self.gap) / 2
        for (index, view) in subviews.enumerated() {
            let place = plan.isStacked ? CGPoint(x: bounds.minX, y: bounds.minY + (index == 0 ? plan.height + Self.gap : 0))
                : CGPoint(x: bounds.minX + CGFloat(index) * (half + Self.gap), y: bounds.minY)
            view.place(at: place, anchor: .topLeading, proposal: ProposedViewSize(width: half, height: plan.height))
        }
    }
}

/// Un cambio que espera tu sí: el ejercicio, lo que cambia y sus dos botones.
struct GuideProposal: View {
    var isApplied = false
    let stage: GuideStage

    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            (isApplied ? Text("Cambio aplicado") : Text("Por revisar")).cenitText(.meta)
            HStack(spacing: CenitSpacing.group) {
                GuideFigure(exercise: GuideAsk.exercise, size: GuideFigure.card)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: CenitSpacing.group) {
                        Text(GuideAsk.exercise.name).cenitFont(.rowTitle)
                        Spacer(minLength: 0)
                        GuideSetsChange(isApplied: isApplied)
                    }
                    VStack(alignment: .leading, spacing: CenitSpacing.line) {
                        Text(GuideAsk.exercise.name).cenitFont(.rowTitle)
                        GuideSetsChange(isApplied: isApplied)
                    }
                }
            }
            if isApplied {
                GuideButton(Text("Deshacer"), "n:2", stage, role: .secondary, systemImage: CenitSymbol.undo)
            } else {
                GuidePair {
                    GuideButton(Text("Descartar"), "n:0", stage, role: .secondary)
                    GuideButton(Text("Aplicar el cambio"), "n:3", stage)
                }
            }
        }
        .padding(CenitSpacing.cardPadding)
        .background(CenitFill(), in: RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
    }
}
