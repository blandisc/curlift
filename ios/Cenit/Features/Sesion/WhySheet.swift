import SwiftUI
import CenitCore
import CenitDesign
import CenitInsights

/// Por qué sube, se queda o baja: se abre al tocar «La vez pasada» en la placa.
///
/// Lo que cambia hoy es el título; debajo, tus últimas sesiones subiendo hasta hoy y una sola frase con la razón. La frase
/// es la plantilla de `Progression`: sale al instante y la hoja no cambia de alto. Al deslizar sobre la gráfica, la frase
/// cuenta las series de ese día.
struct WhySheet: View {
    let model: SessionModel
    let slot: String

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var climb: Climb?
    /// La sesión pasada bajo el dedo; nil: la frase de siempre.
    @State private var picked: Int?

    init(model: SessionModel, slot: String) {
        self.model = model
        self.slot = slot
        _climb = State(initialValue: Climb(model: model, slot: slot))
    }

    var body: some View {
        let exercise = model.session.exercise(slot)
        let info = exercise.flatMap { model.info(for: $0) }
        CenitSheetScreen(Text(verbatim: SessionText.keepingUnits(SessionText.change(in: SessionText.hint(info)))), subtitle: Text(exercise?.name ?? ""),
                         background: CenitColor.background) {
            if let climb { ClimbChart(climb: climb, picked: $picked) }
            if let input = model.progressionInsight(for: slot) {
                // Reserva el alto del día más largo para que al deslizar no se tape el estudio.
                ZStack(alignment: .topLeading) {
                    Text(SessionText.keepingUnits(model.insights.progressionTemplate(input).text))
                        .cenitFont(.bodyText)
                        .opacity(pickedDetail == nil ? 1 : 0)
                        .accessibilityHidden(pickedDetail != nil)
                    if let climb {
                        ForEach(climb.steps.indices, id: \.self) { index in
                            if let detail = climb.steps[index].detail {
                                Text(verbatim: SessionText.keepingUnits(detail))
                                    .cenitFont(.bodyText, numeric: true)
                                    .opacity(picked == index ? 1 : 0)
                                    .accessibilityHidden(picked != index)
                            }
                        }
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                if let evidence = ProgressionEvidence(input.proposal, isBodyweight: input.isBodyweight) { support(evidence) }
            }
        } footer: {
            Button { dismiss() } label: { Text("Entendido") }
                .buttonStyle(.cenitCapsule(.primary, size: .primary, fullWidth: true))
        }
    }

    /// En qué se apoya la razón: qué dice el estudio, a quién estudió, qué no contesta y su ficha en PubMed.
    private func support(_ evidence: ProgressionEvidence) -> some View {
        let english = AppLanguage.isEnglish
        return VStack(alignment: .leading, spacing: CenitSpacing.item) {
            CenitSeparator()
            if let claim = evidence.claim {
                Text(verbatim: claim.text.resolved(english: english)).cenitText(.supporting)
                Text("A quién se estudió: \(claim.who.resolved(english: english)). \(claim.gap.resolved(english: english))").cenitText(.meta)
            }
            Text(verbatim: evidence.ownRule).cenitText(.meta)
            ForEach(evidence.claim?.sources ?? []) { study in
                if let url = study.url {
                    Button { openURL(url) } label: {
                        HStack(spacing: CenitSpacing.item) {
                            Text("Ver el estudio: \(study.citation.resolved(english: english))").cenitFont(.supporting, weight: .semibold)
                                .multilineTextAlignment(.leading)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Image(systemName: CenitSymbol.external).cenitIcon(.chevron)
                                .foregroundStyle(CenitColor.tertiaryLabel).accessibilityHidden(true)
                        }
                        .frame(minHeight: CenitButtonHeight.minTapTarget)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.cenitPress)
                    .accessibilityAddTraits(.isLink)
                    .accessibilityHint(Text("Abre PubMed"))
                    .accessibilityIdentifier("session.why.study")
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var pickedDetail: String? { picked.flatMap { climb?.steps[$0].detail } }
}

/// En qué se apoya lo que toca hoy: el estudio, si hay uno, y aparte lo que decide Cénit. Nil si la razón no necesita
/// ninguno (falta un dato, tu equipo no da más).
struct ProgressionEvidence: Equatable {
    var claim: ProgramClaim?
    /// Lo que ningún estudio fija.
    var ownRule: String

    /// Lo más que sugería la guía del ACSM de 2009 de una vez.
    static let largestStep = 0.10

    init?(_ proposal: ProgressionProposal, isBodyweight: Bool) {
        guard proposal.reason.weekKind ?? .normal == .normal else { return nil }
        switch proposal.reason.trigger {
        case .lightWeek, .noHistory, .noEffortData, .equipmentLimit, .leftEarly, .percentOfTrainingMax, .trainingMaxCycle,
             .effortAboveExpected, .effortBelowExpected, .effortAsExpected:
            return nil
        case .comeback:
            claim = ProgramClaim.claim("volver")
            ownRule = String(localized: "Cuánto bajar al volver es criterio de Curlift.")
            return
        default: break
        }
        switch proposal.change {
        case .decrease:
            ownRule = String(localized: "Cuánto bajar es criterio de Curlift: no encontramos un estudio que lo fije.")
        case .addReps:
            claim = ProgramClaim.claim("subirreps")
            ownRule = String(localized: "Cuántas reps sumar es criterio de Curlift.")
        case .increase, .hold:
            claim = ProgramClaim.claim("subir")
            ownRule = switch proposal.reason.rule {
            case .doubleProgression: String(localized: "Curlift espera a que todas tus series lleguen al tope de reps; ese momento es criterio nuestro.")
            case .reserve: String(localized: "Curlift compara las reps que te sobraron con tu meta; esa cuenta es criterio nuestro.")
            default: String(localized: "Curlift sube cuando completas todas tus series; ese momento es criterio nuestro.")
            }
            if let step = Self.step(proposal, isBodyweight: isBodyweight), step > Self.largestStep {
                ownRule += " " + String(localized: "Hoy subes \(step.formatted(.percent.precision(.fractionLength(0)).locale(AppLanguage.locale))), más de lo que sugería esa guía.")
            }
        }
    }

    /// Cuánto sube, contra la carga completa (con su barra). Nil si no sube o si es sobre tu peso.
    static func step(_ proposal: ProgressionProposal, isBodyweight: Bool) -> Double? {
        let load = proposal.previousWeight + (proposal.reason.equipment.barWeight ?? 0)
        guard proposal.change == .increase, !isBodyweight, load > 0 else { return nil }
        return ((proposal.delta / load) * 100).rounded() / 100
    }
}

/// Tus últimas sesiones de un ejercicio y lo que toca hoy, en kilos o, si el peso no cambia, en reps.
struct Climb: Equatable {
    struct Step: Equatable {
        /// Nil: hoy.
        var date: Date?
        var value: Double
        var text: String
        /// Lo que no cabe en el punto: «3 dic · 30 kg · 10, 9 y 8 reps». Nil: hoy, que aún no pasa.
        var detail: String?
    }

    var steps: [Step]
    var trend: SessionText.Trend

    /// Cuántas sesiones pasadas caben sin apretar las etiquetas.
    static let past = 4

    @MainActor
    init?(model: SessionModel, slot: String) {
        guard let exercise = model.session.exercise(slot), let info = model.info(for: exercise), let last = info.lastTime,
              let proposal = info.proposal else { return nil }
        let done: [(Date, [SetPerformance])] = model.pastOutcomes(of: exercise.exerciseID).compactMap { outcome in
            guard let date = outcome.date, !outcome.sets.isEmpty else { return nil }
            return (date, outcome.sets)
        }
        self.init(done: done, last: last, today: SetPerformance(weight: proposal.weight, reps: proposal.reps),
                  bodyweight: info.isBodyweight, trend: SessionText.trend(info))
    }

    init(done: [(Date, [SetPerformance])], last: SetPerformance, today: SetPerformance, bodyweight: Bool, trend: SessionText.Trend) {
        let recent = done.isEmpty ? [(Date?.none, [last])] : done.suffix(Self.past).map { (Date?.some($0.0), $0.1) }
        let days = (recent + [(nil, [today])]).map { date, sets in
            (date, sets, sets.max { ($0.weight, $0.reps) < ($1.weight, $1.reps) } ?? last)
        }
        let byWeight = Set(days.map(\.2.weight)).count > 1
        steps = days.map { date, sets, set in
            Step(date: date, value: byWeight ? set.weight : Double(set.reps),
                 text: byWeight ? SessionText.mass(set.weight, bodyweight: bodyweight) : String(localized: "\(set.reps) reps"),
                 detail: date.map { Self.detail($0, sets, bodyweight: bodyweight) })
        }
        self.trend = trend
    }

    /// Las series de un día; el peso va una vez si fue el mismo en todas.
    private static func detail(_ date: Date, _ sets: [SetPerformance], bodyweight: Bool) -> String {
        let day = HoyStrengthCard.day(date)
        if let weight = sets.first?.weight, sets.allSatisfy({ $0.weight == weight }) {
            let reps = sets.map { "\($0.reps)" }.formatted(.list(type: .and))
            return "\(day) · \(SessionText.mass(weight, bodyweight: bodyweight)) · " + String(localized: "\(reps) reps")
        }
        return "\(day) · " + sets.map { "\(SessionText.mass($0.weight, bodyweight: bodyweight)) × \($0.reps)" }.formatted(.list(type: .and))
    }

    /// La altura de cada punto, de 0 (abajo) a 1; todos iguales, a la mitad.
    var heights: [Double] {
        let values = steps.map(\.value)
        guard let low = values.min(), let high = values.max(), high > low else { return values.map { _ in 0.5 } }
        return values.map { ($0 - low) / (high - low) }
    }
}

/// Un punto por sesión, con su peso arriba y su fecha abajo, unidos por una línea; el de hoy, grande y con su color.
/// Al deslizar de lado se elige una sesión; al soltar regresa a hoy.
private struct ClimbChart: View {
    let climb: Climb
    @Binding var picked: Int?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .footnote) private var labelHeight: CGFloat = 22
    private static let plot: CGFloat = 72
    private static let dot: CGFloat = CenitSpacing.item
    private static let todayDot: CGFloat = CenitSpacing.cardPadding

    var body: some View {
        // Con letra de accesibilidad las columnas no caben (pesos y fechas salían con «…»): un renglón por sesión.
        if typeSize.isAccessibilitySize { list } else { chart }
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.item) {
            ForEach(Array(climb.steps.enumerated()), id: \.offset) { index, step in
                let isToday = index == climb.steps.count - 1
                // La fecha y su peso; si no caben en un renglón, el peso baja.
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.item) {
                        day(index).cenitFont(.meta).foregroundStyle(CenitColor.secondaryLabel).fixedSize()
                        Spacer(minLength: CenitSpacing.item)
                        weight(step.text, isToday: isToday).fixedSize()
                    }
                    VStack(alignment: .leading, spacing: CenitSpacing.line) {
                        day(index).cenitFont(.meta).foregroundStyle(CenitColor.secondaryLabel)
                        weight(step.text, isToday: isToday)
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: climb.steps.map { $0.detail ?? $0.text }.formatted(.list(type: .and))))
        .accessibilityHint(Text("Tus últimas sesiones y lo que toca hoy"))
    }

    private func weight(_ text: String, isToday: Bool) -> some View {
        Text(verbatim: SessionText.keepingUnits(text)).cenitFont(.bodyText, weight: .semibold, numeric: true)
            .foregroundStyle(isToday && climb.trend == .up ? CenitColor.Progress.strong.color : CenitColor.label)
    }

    private func day(_ index: Int) -> Text {
        if index == climb.steps.count - 1 { return Text("Hoy") }
        if let date = climb.steps[index].date { return Text(verbatim: HoyStrengthCard.day(date)) }
        return Text("La vez pasada")
    }

    private var chart: some View {
        let heights = climb.heights
        let accent = climb.trend == .up ? CenitColor.Progress.strong.color : CenitColor.label
        return VStack(spacing: CenitSpacing.group) {
            GeometryReader { proxy in
                let column = proxy.size.width / CGFloat(max(1, heights.count))
                let points = heights.enumerated().map { index, height in
                    CGPoint(x: column * (CGFloat(index) + 0.5), y: labelHeight + Self.todayDot + Self.plot * (1 - height))
                }
                Path { $0.addLines(points) }
                    .stroke(CenitColor.Chart.muted.color, style: StrokeStyle(lineWidth: CenitStroke.now, lineCap: .round, lineJoin: .round))
                // El último tramo, el de hoy, en su color.
                Path { $0.addLines(Array(points.suffix(2))) }
                    .stroke(accent, style: StrokeStyle(lineWidth: CenitStroke.curve, lineCap: .round))
                ForEach(Array(points.enumerated()), id: \.offset) { index, point in
                    let isToday = index == points.count - 1
                    let isOn = index == picked ?? points.count - 1
                    let size = isOn ? Self.todayDot : Self.dot
                    Circle().fill(isToday ? accent : isOn ? CenitColor.label : CenitColor.secondaryLabel)
                        .frame(width: size, height: size)
                        .position(point)
                    Text(verbatim: SessionText.keepingUnits(climb.steps[index].text))
                        .cenitFont(isToday ? .bodyText : .meta, weight: .semibold, numeric: true)
                        .foregroundStyle(isOn ? CenitColor.label : CenitColor.secondaryLabel)
                        .lineLimit(1).minimumScaleFactor(CenitShrink.number)
                        .frame(width: column, height: labelHeight)
                        .position(x: point.x, y: point.y - labelHeight / 2 - Self.dot)
                }
                Color.clear.contentShape(Rectangle())
                    .simultaneousGesture(
                        DragGesture(minimumDistance: BodyTile.dragStart)
                            .onChanged { drag in
                                // De lado elige; hacia abajo sigue cerrando la hoja.
                                guard picked != nil || abs(drag.translation.width) > abs(drag.translation.height) else { return }
                                let nearest = min(max(0, Int(drag.location.x / column)), points.count - 1)
                                let next = nearest == points.count - 1 ? nil : nearest
                                if next != picked { withAnimation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)) { picked = next } }
                            }
                            .onEnded { _ in withAnimation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)) { picked = nil } }
                    )
            }
            .frame(height: labelHeight + Self.plot + Self.todayDot * 2)
            HStack(spacing: 0) {
                ForEach(Array(climb.steps.enumerated()), id: \.offset) { index, _ in
                    let isOn = index == picked ?? climb.steps.count - 1
                    day(index)
                    .cenitFont(.meta, weight: isOn ? .semibold : .regular)
                    .foregroundStyle(isOn ? CenitColor.label : CenitColor.secondaryLabel)
                    .lineLimit(1).minimumScaleFactor(CenitShrink.tight)
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .sensoryFeedback(.selection, trigger: picked)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: climb.steps.map { $0.detail ?? $0.text }.formatted(.list(type: .and))))
        .accessibilityHint(Text("Tus últimas sesiones y lo que toca hoy"))
    }
}
