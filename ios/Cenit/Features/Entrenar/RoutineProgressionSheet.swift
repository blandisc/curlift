import SwiftUI
import CenitCore
import CenitDesign
import CenitInsights

/// Lo que se elige en "Cómo sube": una de las cuatro reglas de CenitCore o "Tú decides", con sus ajustes. Es un valor:
/// la hoja lo edita y "Listo" lo pasa al ejercicio de la rutina (`RoutineDraft.DraftItem`).
struct ProgressionChoice: Equatable {
    enum Kind: String, CaseIterable, Identifiable {
        case double, linear, percent, reserve, manual
        var id: String { rawValue }
    }

    var kind: Kind
    var range: ClosedRange<Int>
    /// Kilos que sube (doble progresión, lineal, y por ciclo en 5/3/1).
    var increment: Double
    var trainingMax: Double
    var reserveReps: Int
    var targetRIR: Int
    /// Lo que no se ve en la hoja y se conserva de la regla que había (fallas antes de bajar, la tabla del 5/3/1…).
    var linearFailures = 3
    var linearDeload = 0.10
    var weeks: [PercentWeek] = PercentWeek.wendler
    var minimumAMRAPReps = 1

    /// Los rangos que se recorren con − y + (más el que traiga la rutina).
    static let ranges: [ClosedRange<Int>] = [3...5, 5...8, 6...8, 8...10, 8...12, 10...12, 10...15, 12...15, 15...20]

    /// Desde el ejercicio de la rutina: la regla que tiene (o la del ejercicio, o lineal) con sus números; lo que falta,
    /// de sus series (las reps de la primera serie de trabajo) y del equipo (el paso).
    init(item: RoutineDraft.DraftItem, fallback: ProgressionRule?, estimatedTrainingMax: Double?) {
        let step = item.loadKind.step
        let firstWork = item.workingSets.first { !$0.kind.isTimed }
        let reps = max(1, firstWork?.reps ?? 8)
        kind = .linear
        range = item.repRange ?? reps...(reps + 2)
        increment = step
        let base = (firstWork?.weight ?? 0) / PercentWeek.wendler[0].topPercent
        trainingMax = item.trainingMax ?? estimatedTrainingMax ?? max(step, (base / step).rounded() * step)
        reserveReps = reps
        targetRIR = 2
        switch item.progression ?? fallback ?? .linear(increment: step) {
        case .linear(let increment, let failures, let deload):
            kind = .linear
            self.increment = increment
            linearFailures = failures
            linearDeload = deload
        case .doubleProgression(let minReps, let maxReps, let increment):
            kind = .double
            if minReps <= maxReps { range = minReps...maxReps }
            self.increment = increment
        case .percentOfTrainingMax(let weeks, let increment, let minimum):
            kind = .percent
            if !weeks.isEmpty { self.weeks = weeks }
            self.increment = increment
            minimumAMRAPReps = minimum
        case .reserve(let reps, let rir, let increment):
            kind = .reserve
            reserveReps = reps
            targetRIR = Int(rir.rounded())
            self.increment = increment
        }
        if item.isManualProgression { kind = .manual }
    }

    /// La regla que se guarda. Nil: "Tú decides".
    var rule: ProgressionRule? {
        switch kind {
        case .double: .doubleProgression(minReps: range.lowerBound, maxReps: range.upperBound, increment: increment)
        case .linear: .linear(increment: increment, failuresBeforeDeload: linearFailures, deloadFraction: linearDeload)
        case .percent: .percentOfTrainingMax(weeks: weeks, cycleIncrement: increment, minimumAMRAPReps: minimumAMRAPReps)
        case .reserve: .reserve(reps: reserveReps, targetRIR: Double(targetRIR), increment: increment)
        case .manual: nil
        }
    }

    /// Lo pasa al ejercicio de la rutina.
    func apply(to item: inout RoutineDraft.DraftItem) {
        item.isManualProgression = kind == .manual
        item.progression = rule
        if kind == .double { item.repRange = range }
        if kind == .percent { item.trainingMax = trainingMax }
    }

    // MARK: Rango con − y +

    private var rangeSteps: [ClosedRange<Int>] {
        (Self.ranges.contains(range) ? Self.ranges : Self.ranges + [range]).sorted { ($0.lowerBound, $0.upperBound) < ($1.lowerBound, $1.upperBound) }
    }

    var canLowerRange: Bool { rangeSteps.first != range }
    var canRaiseRange: Bool { rangeSteps.last != range }

    mutating func moveRange(by offset: Int) {
        let steps = rangeSteps
        guard let index = steps.firstIndex(of: range), steps.indices.contains(index + offset) else { return }
        range = steps[index + offset]
    }
}

extension ProgressionChoice.Kind {
    var title: Text {
        switch self {
        case .double: Text("Doble progresión")
        case .linear: Text("Lineal")
        case .percent: Text("% del Training Max")
        case .reserve: Text("Por reserva")
        case .manual: Text("Tú decides")
        }
    }

    var subtitle: Text {
        switch self {
        case .double: Text("Sube cuando llegas al tope del rango")
        case .linear: Text("Sube un poco cada vez que completas todo")
        case .percent: Text("5/3/1: porcentajes por semana")
        case .reserve: Text("Según cuántas reps te sobraron (RIR)")
        case .manual: Text("Sin regla: Curlift solo te recuerda la vez pasada")
        }
    }
}

/// Cómo sube: las cinco reglas con su marca, los ajustes de la elegida y la frase que la explica (plantilla de
/// `CenitInsights`). "Listo" la guarda en el ejercicio; el editor la escribe en `RoutineExercise.progressionData` con
/// "Listo" del editor.
struct RoutineProgressionSheet: View {
    let name: String
    let loadKind: LoadKind
    var currentWeight: Double? = nil
    @State var choice: ProgressionChoice
    var onDone: (ProgressionChoice) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        CenitSheetScreen(background: CenitColor.sheet) {
            VStack(alignment: .leading, spacing: CenitSpacing.group) {
                header
                options
            }
            if choice.kind != .manual { settings }
            if let currentWeight, currentWeight > 0, choice.kind == .linear || choice.kind == .double {
                Text("Ejemplo sin redondear · \(MassText.string(currentWeight)) → \(MassText.string(currentWeight + choice.increment))")
                    .cenitText(.supporting)
            }
            Text("Los cambios se aplican al guardar la rutina.").cenitText(.meta)
            Text(explanation)
                .cenitText(.meta)
                .fixedSize(horizontal: false, vertical: true)
                .contentTransition(.opacity)
        }
    }

    // MARK: Las reglas

    private var options: some View {
        VStack(spacing: 0) {
            ForEach(Array(ProgressionChoice.Kind.allCases.enumerated()), id: \.element) { index, kind in
                RadioRow(kind.title, subtitle: kind.subtitle, isOn: choice.kind == kind) { choice.kind = kind }
                    .overlay(alignment: .top) {
                        if index > 0 { CenitSeparator() }
                    }
            }
        }
    }

    // MARK: Cabecera

    private var header: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: CenitSpacing.group))
            : AnyLayout(HStackLayout(alignment: .top, spacing: CenitSpacing.group))
        return layout {
            SheetHeader(Text("Cómo sube"), subtitle: Text("\(name) · lo decide Curlift, tú eliges la regla"))
            Button("Elegir regla") {
                onDone(choice)
                dismiss()
            }
            .buttonStyle(.cenitCapsule(.primary, size: .filter))
        }
    }

    // MARK: Ajustes de la regla elegida

    private var settings: some View {
        VStack(spacing: CenitSpacing.item) {
            switch choice.kind {
            case .double:
                StepperRow(title: Text("Rango de reps"),
                           value: String(localized: "\(choice.range.lowerBound) a \(choice.range.upperBound)", comment: "Rango de reps: 8 a 10"),
                           canDecrement: choice.canLowerRange, canIncrement: choice.canRaiseRange,
                           onDecrement: { choice.moveRange(by: -1) }, onIncrement: { choice.moveRange(by: 1) })
                incrementRow(Text("Sube de"))
            case .linear:
                incrementRow(Text("Sube de"))
            case .percent:
                StepperRow(title: Text("Training Max"), value: MassText.string(choice.trainingMax),
                           canDecrement: choice.trainingMax - loadKind.step >= loadKind.step, canIncrement: true,
                           onDecrement: { choice.trainingMax -= loadKind.step }, onIncrement: { choice.trainingMax += loadKind.step })
                weeksTable
            case .reserve:
                StepperRow(title: Text("Reps"), value: choice.reserveReps.formatted(),
                           canDecrement: choice.reserveReps > 1, canIncrement: choice.reserveReps < Self.maxReps,
                           onDecrement: { choice.reserveReps -= 1 }, onIncrement: { choice.reserveReps += 1 })
                StepperRow(title: Text("Reps en reserva"), value: choice.targetRIR.formatted(),
                           canDecrement: choice.targetRIR > 0, canIncrement: choice.targetRIR < Self.maxRIR,
                           onDecrement: { choice.targetRIR -= 1 }, onIncrement: { choice.targetRIR += 1 })
            case .manual:
                EmptyView()
            }
        }
        .padding(CenitSpacing.cardPadding)
        .background(CenitColor.fill, in: RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
    }

    private static let maxReps = 20
    private static let maxRIR = 4
    private static let maxIncrementSteps = 10.0

    private func incrementRow(_ title: Text) -> some View {
        let step = loadKind.step
        return StepperRow(title: title, value: MassText.string(choice.increment),
                          canDecrement: choice.increment - step >= step - 1e-9,
                          canIncrement: choice.increment + step <= step * Self.maxIncrementSteps + 1e-9,
                          onDecrement: { choice.increment -= step }, onIncrement: { choice.increment += step })
    }

    /// La tabla del 5/3/1 por omisión: cada semana con sus porcentajes y reps ("65 % × 5 · 75 % × 5 · 85 % × 5+").
    private var weeksTable: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.inline) {
            ForEach(Array(choice.weeks.enumerated()), id: \.offset) { index, week in
                HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.group) {
                    Text("Semana \(index + 1)").cenitFont(.meta)
                    Spacer(minLength: CenitSpacing.item)
                    Text(Self.weekLine(week))
                        .cenitText(.meta, numeric: true)
                        .multilineTextAlignment(.trailing)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.top, CenitSpacing.inline)
    }

    static func weekLine(_ week: PercentWeek) -> String {
        week.sets.map { set in
            let percent = set.percent.formatted(.percent.precision(.fractionLength(0)))
            return "\(percent) × \(set.reps)\(set.amrap ? "+" : "")"
        }.joined(separator: " · ")
    }

    // MARK: La frase

    /// La frase de la regla elegida, de la plantilla de `CenitInsights` (el modelo no hace falta: la regla ya lo dice).
    private var explanation: String {
        InsightServices.current.ruleTemplate(RuleInsightInput(rule: choice.rule, equipment: loadKind.insightEquipment, step: loadKind.step,
                                                              trainingMax: choice.kind == .percent ? choice.trainingMax : nil)).text
    }
}

/// Una fila de ajuste de la hoja: el nombre a la izquierda y "− valor +" a la derecha, con círculos del color de la hoja.
/// VoiceOver la ajusta con subir y bajar.
private struct StepperRow: View {
    let title: Text
    let value: String
    let canDecrement: Bool
    let canIncrement: Bool
    var onDecrement: () -> Void
    var onIncrement: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: CenitSpacing.item))
            : AnyLayout(HStackLayout(spacing: CenitSpacing.group))
        layout {
            title.cenitFont(.bodyText).frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: CenitSpacing.item) {
                button("minus", enabled: canDecrement, action: onDecrement)
                Text(value).cenitFont(.rowNumber).lineLimit(1).fixedSize()
                button("plus", enabled: canIncrement, action: onIncrement)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(Text(value))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: if canIncrement { onIncrement() }
            case .decrement: if canDecrement { onDecrement() }
            @unknown default: break
            }
        }
    }

    private func button(_ systemImage: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .cenitIcon(.inRow)
                .foregroundStyle(enabled ? CenitColor.label : CenitColor.tertiaryLabel)
                .frame(width: CenitButtonHeight.roundInRow, height: CenitButtonHeight.roundInRow)
                .background(CenitColor.sheet, in: Circle())
                .cenitTouchTarget(CenitButtonHeight.roundInRow)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}
