import SwiftUI
import CenitDesign

/// El reloj, con la misma pantalla que ves en la muñeca.
struct GuideWatch: GuidePiece {
    enum Phase { case start, set, rest, count }
    enum Side { case none, doubleTap, phone }

    var phase = Phase.set
    var side = Side.none
    var countsReps = false
    var weight = 60.0
    var reps = 10
    var done = 1
    var left: Double = 120
    var isAway = false
    var isPinching = false

    private static let sets = 4
    private static let rest: Double = 120
    private static let pointsPerClick: CGFloat = 14
    /// Lo que cambia el peso cada paso de la corona, con barra.
    private static let click = 5.0
    private static let counted = 9
    private static let scale: CGFloat = 1.3

    mutating func tap(_ key: GuideKey, _ run: inout GuideRun) -> Bool {
        switch key.name {
        case "empieza": phase = .set; done = 0
        case "hecha":
            if countsReps, phase == .set { phase = .count; reps = Self.counted } else { finish(&run) }
        case "si": finish(&run)
        case "sigue": run.clock = false; if done >= Self.sets { done = 0 }; phase = .set
        case "boton":
            switch phase {
            case .start: return tap(GuideKey("empieza"), &run)
            case .set: return tap(GuideKey("hecha"), &run)
            case .count: return tap(GuideKey("si"), &run)
            case .rest: return tap(GuideKey("sigue"), &run)
            }
        case "gira": if phase == .count { reps += 1 } else { weight += Self.click }
        case "pellizco": isPinching = true; run.later.append((520, "suelta"))
        case "suelta": isPinching = false; return tap(GuideKey(phase == .rest ? "sigue" : "hecha"), &run)
        case "lejos": isAway.toggle()
        default: return false
        }
        return true
    }

    private mutating func finish(_ run: inout GuideRun) {
        done = min(Self.sets, done + 1)
        phase = .rest
        left = Self.rest
        run.clock = true
    }

    mutating func tick(_ seconds: Double, _ run: inout GuideRun) {
        left = max(0, left - seconds)
        if left == 0 { run.clock = false; phase = .set }
    }

    func dragged(_ key: GuideKey, by distance: CGSize, width: CGFloat) -> GuideWatch? {
        guard key.name == "corona" else { return nil }
        var next = self
        let clicks = Int((-distance.height / Self.pointsPerClick).rounded())
        if phase == .count { next.reps = max(1, reps + clicks) } else { next.weight = max(0, weight + Double(clicks) * Self.click) }
        return next
    }

    private var screen: CenitWatchDrawing.Screen {
        let name = String(localized: GuideExercise.bench.name)
        switch phase {
        case .start:
            return .init(title: String(localized: "Hoy"), exercise: String(localized: "Empuje B"), number: "55", note: String(localized: "min"),
                         button: String(localized: "Empezar"), sets: 0, share: 0)
        case .set:
            return .init(title: String(localized: "Serie \(min(done + 1, Self.sets)) de \(Self.sets)"), exercise: name, number: GuideText.mass(weight),
                         note: "× \(reps)", button: String(localized: "Hecha"), sets: Self.sets, share: Double(done) / Double(Self.sets))
        case .rest:
            return .init(title: String(localized: "Descanso"), exercise: name, number: GuideText.clock(left),
                         note: String(localized: "Sigue \(GuideText.mass(weight)) × \(10)"), button: String(localized: "Empezar"), sets: Self.sets,
                         share: left / Self.rest)
        case .count:
            return .init(title: String(localized: "Tu reloj contó"), exercise: name, number: "\(reps)", note: String(localized: "Gira si contó mal"),
                         button: String(localized: "Listo"), sets: Self.sets, share: Double(done) / Double(Self.sets))
        }
    }

    func main(_ stage: GuideStage) -> some View {
        let size = CGSize(width: CenitWatchDrawing.size.width * Self.scale, height: CenitWatchDrawing.size.height * Self.scale)
        return VStack(spacing: CenitSpacing.group) {
            HStack(spacing: CenitSpacing.stack) {
                CenitWatchDrawing(screen, color: stage.tone.color, scale: Self.scale)
                    .overlay(alignment: .bottom) {
                        // El botón y la corona del dibujo, para tocarlos.
                        Color.clear.contentShape(Rectangle())
                            .frame(width: size.width * Self.button.width, height: size.height * Self.button.height)
                            .guideTap(actionKey, stage)
                            .accessibilityLabel(Text(verbatim: screen.button))
                            .padding(.bottom, size.height * Self.button.bottom)
                    }
                    .overlay(alignment: .trailing) {
                        Color.clear.frame(width: CenitButtonHeight.minTapTarget, height: size.height * Self.crown).guideDrag("corona", stage)
                            .accessibilityElement()
                            .accessibilityLabel(Text("Corona"))
                            .accessibilityAdjustableAction { direction in
                                stage.player?.dragged("corona", by: CGSize(width: 0, height: direction == .increment ? -Self.pointsPerClick : Self.pointsPerClick))
                                stage.player?.dropped("corona")
                            }
                    }
                switch side {
                case .none: EmptyView()
                case .doubleTap: pinch(stage)
                case .phone: phone(stage)
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    /// Dónde están el botón y la corona, como parte del dibujo.
    private static let button = (width: CGFloat(0.8), height: CGFloat(0.16), bottom: CGFloat(0.13))
    private static let crown: CGFloat = 0.4

    private var actionKey: String {
        switch phase {
        case .start: "empieza"
        case .set: "hecha"
        case .rest: "sigue"
        case .count: "si"
        }
    }

    private func pinch(_ stage: GuideStage) -> some View {
        VStack(spacing: CenitSpacing.group) {
            Image(systemName: isPinching ? "hand.pinch.fill" : "hand.pinch").cenitIcon(.hero)
                .foregroundStyle(isPinching ? stage.tone.color : CenitColor.label)
                .frame(width: Self.phoneSize.width, height: CenitButtonHeight.session)
            Text("Junta los dedos dos veces").cenitText(.meta).multilineTextAlignment(.center)
        }
        .frame(width: Self.sideWidth)
        .guideTap("pellizco", stage)
    }

    private func phone(_ stage: GuideStage) -> some View {
        VStack(spacing: CenitSpacing.group) {
            RoundedRectangle(cornerRadius: Self.phoneRadius, style: .continuous)
                .strokeBorder(isAway ? CenitColor.separator : CenitColor.label, lineWidth: CenitStroke.now)
                .frame(width: Self.phoneSize.width, height: Self.phoneSize.height)
                .overlay {
                    if !isAway {
                        VStack(spacing: 0) {
                            Text(verbatim: "\(done)").cenitFont(.dataNumber).contentTransition(.numericText())
                            (done == 1 ? Text("serie") : Text("series")).cenitText(.meta)
                        }
                    }
                }
                .opacity(isAway ? CenitAlpha.half : 1)
            (isAway ? Text("iPhone en el casillero") : Text("iPhone contigo")).cenitText(.meta).multilineTextAlignment(.center)
        }
        .frame(width: Self.sideWidth)
        .guideTap("lejos", stage)
    }

    private static let sideWidth: CGFloat = 96
    private static let phoneSize = CGSize(width: 64, height: 120)
    private static let phoneRadius: CGFloat = 16
}

// MARK: - Pantalla bloqueada, Siri, widget y controles

struct GuideOutside: GuidePiece {
    enum Face { case locked, siri, widget }

    var face = Face.locked
    var isResting = false
    var left: Double = 120
    var rest: Double = 120
    var set = 1
    var alerts = false
    var asked: Int?
    var shown = 0

    mutating func tap(_ key: GuideKey, _ run: inout GuideRun) -> Bool {
        switch key.name {
        case "hecha": isResting = true; left = rest; alerts = false; run.clock = true
        case "saltar": isResting = false; run.clock = false; set = set % 3 + 1
        case "t": left = max(1, left + key.value)
        case "di": asked = key.number
        case "w": shown = key.number
        default: return false
        }
        return true
    }

    mutating func tick(_ seconds: Double, _ run: inout GuideRun) {
        left = max(0, left - seconds)
        guard left == 0 else { return }
        run.clock = false
        isResting = false
        set = min(3, set + 1)
        alerts = true
    }

    @ViewBuilder
    func main(_ stage: GuideStage) -> some View {
        switch face {
        case .locked: locked(stage)
        case .siri: siri(stage)
        case .widget: widget(stage)
        }
    }

    private func locked(_ stage: GuideStage) -> some View {
        VStack(spacing: CenitSpacing.stack) {
            Text(verbatim: "9:41").cenitFont(.stageNumber).foregroundStyle(CenitColor.secondaryLabel)
            VStack(alignment: .leading, spacing: CenitSpacing.group) {
                HStack(spacing: CenitSpacing.group) {
                    GuideFigure(exercise: .dumbbellPress)
                    GuideTitle(title: Text(GuideExercise.dumbbellPress.name),
                               detail: isResting ? Text("Descanso · sigue la serie \(set + 1)") : Text("Serie \(set) de \(3)"))
                }
                HStack(alignment: .firstTextBaseline) {
                    if isResting {
                        Text(verbatim: GuideText.clock(left)).cenitFont(.heroNumber).foregroundStyle(stage.tone.color).contentTransition(.numericText())
                    } else {
                        Text(verbatim: "\(GuideText.mass(34)) × 10").cenitFont(.heroNumber)
                    }
                    Spacer()
                }
                GuideBar(share: isResting ? left / rest : Double(set) / 3)
                if isResting {
                    GuideButton(Text("Saltar descanso"), "saltar", stage, role: .secondary)
                } else {
                    GuideButton(Text("Hecha"), "hecha", stage)
                }
            }
            .guideScene(isResting)
            .padding(CenitSpacing.cardPadding)
            .background(CenitFill(), in: RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
            if alerts {
                GuideRow(Text("Descanso terminado"), detail: Text("Sigue la serie \(set): \(GuideText.number(34)) × 10"), icon: "bell.fill")
                    .padding(.horizontal, CenitSpacing.group)
                    .padding(.vertical, CenitSpacing.item)
                    .background(CenitFill(), in: RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
                    .transition(GuideRelay.arrival)
            }
        }
    }

    private static var phrases: [(ask: Text, answer: Text)] {
        [(Text("«Qué me toca hoy en Curlift»"), Text("Hoy toca Empuje B, 55 minutos.")),
         (Text("«Serie hecha en Curlift»"), Text("Listo: \(GuideText.mass(34)) por 10. Empieza tu descanso.")),
         (Text("«Mi semana en Curlift»"), Text("Llevas 2 entrenamientos de 4."))]
    }

    private func siri(_ stage: GuideStage) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            HStack(spacing: CenitSpacing.group) {
                Circle().fill(asked == nil ? AnyShapeStyle(CenitFill()) : AnyShapeStyle(stage.tone.color)).frame(width: Self.orb, height: Self.orb)
                (asked.map { Self.phrases[$0].answer } ?? Text("Dile a Siri una de estas"))
                    .cenitFont(.cardTitle).foregroundStyle(asked == nil ? CenitColor.secondaryLabel : CenitColor.label)
                    .frame(maxWidth: .infinity, minHeight: Self.orb * 2, alignment: .leading)
            }
            ForEach(Self.phrases.indices, id: \.self) { index in
                GuideRow(Self.phrases[index].ask, icon: "mic") { if asked == index { GuideCheck() } }.guideTap("di:\(index)", stage)
            }
        }
    }

    private static let orb: CGFloat = 44

    private func widget(_ stage: GuideStage) -> some View {
        let captions = [Text("Widget: lo de hoy y cómo va tu semana"), Text("Control: abre la sesión de hoy de un toque"),
                        Text("Control o botón Acción: marca tu serie sin abrir la app")]
        return VStack(spacing: CenitSpacing.stack) {
            HStack(spacing: CenitSpacing.group) {
                VStack(alignment: .leading, spacing: CenitSpacing.inline) {
                    Text("Hoy toca").cenitText(.meta)
                    GuideRoutine.push.name.cenitFont(.cardTitle)
                    Spacer(minLength: 0)
                    HStack(alignment: .bottom) {
                        Text("\(2) de \(4)").cenitText(.supporting, numeric: true)
                        Spacer(minLength: 0)
                        Maniqui(key: GuideExercise.dumbbellPress.rawValue, moves: false).frame(width: Self.figure, height: Self.figure)
                    }
                }
                .padding(CenitSpacing.cardPadding)
                .frame(width: Self.tile, height: Self.tile, alignment: .topLeading)
                .modifier(ChosenTile(isOn: shown == 0))
                .guideTap("w:0", stage)
                VStack(spacing: CenitSpacing.group) {
                    control(Text("Empezar la de hoy"), CenitSymbol.play, 1, stage)
                    control(Text("Marcar serie"), "checkmark", 2, stage)
                }
                .frame(height: Self.tile)
            }
            captions[shown].cenitText(.supporting).multilineTextAlignment(.center).lineLimit(2, reservesSpace: true)
        }
        .frame(maxWidth: .infinity)
    }

    private static let tile: CGFloat = 156
    private static let figure: CGFloat = 64

    private func control(_ title: Text, _ icon: String, _ index: Int, _ stage: GuideStage) -> some View {
        HStack(spacing: CenitSpacing.item) {
            Image(systemName: icon).cenitIcon(.inRow)
            title.cenitFont(.supporting, weight: .semibold).lineLimit(2).minimumScaleFactor(CenitShrink.tight).multilineTextAlignment(.leading)
        }
        .foregroundStyle(CenitColor.label)
        .padding(.horizontal, CenitSpacing.group)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .modifier(ChosenTile(isOn: shown == index))
        .guideTap("w:\(index)", stage)
    }
}

/// Un cuadro de la pantalla de inicio; el escogido lleva el color del tema.
private struct ChosenTile: ViewModifier {
    let isOn: Bool
    @Environment(\.trainingType) private var type

    func body(content: Content) -> some View {
        content
            .background(isOn ? AnyShapeStyle(type.tint(.selected)) : AnyShapeStyle(CenitFill()), in: RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
            .overlay { if isOn { RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous).strokeBorder(type.color, lineWidth: CenitStroke.now) } }
    }
}
