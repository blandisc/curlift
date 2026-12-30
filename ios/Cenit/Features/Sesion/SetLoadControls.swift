import SwiftUI
import CenitCore
import CenitDesign

// El peso y las reps de una serie, para cambiarlos: el número en dos mitades con sus − +, la regla, las reps y el teclado.
// Los usan la serie de ahora (`WorkingPanel`) y «Editar serie» (`DoneSetEditor`), en la sesión y desde el Historial. Un
// cambio de acomodo se hace aquí y llega a las dos; lo cuida `EditarSerieIgualTests`.

/// El número: peso y reps en dos mitades iguales con el divisor en medio, cada una con sus − +.
struct SetLoadNumber: View {
    let weightText: String
    var weightPrefix: String?
    let unitText: String
    /// Nil: una serie por tiempo, un solo número.
    let repsText: String?
    var repsUnit = Text("reps")
    let editor: PlateEditor?
    let accessibilityLabel: Text
    var isBench = false
    /// Nil: el número solo se lee.
    var onTapWeight: (() -> Void)?
    var onTapReps: (() -> Void)?
    var onHoldWeight: (() -> Void)?
    /// Los − + bajo cada mitad; nil mientras hay una regla abierta.
    var nudges: SetLoadNudges.Values?
    var motion: Animation?
    var onNudgeWeight: (Int) -> Void = { _ in }
    var onStepReps: ((Int) -> Void)?

    private var underline: SetNumber.Field? {
        switch editor {
        case .weight, .keypad: .weight
        case .reps: .reps
        case nil: nil
        }
    }

    var body: some View {
        SetNumber(weightText: weightText, weightPrefix: weightPrefix, unitText: unitText, repsText: repsText, repsUnit: repsUnit,
                  underline: underline, accessibilityLabel: accessibilityLabel,
                  onTapWeight: onTapWeight, onTapReps: onTapReps,
                  // Deslizar sobre las reps las cambia de una en una; mantener presionado el peso abre el teclado.
                  onStepReps: onStepReps, onHoldWeight: onHoldWeight)
            .withSteppers(nudges.map { values in
                { field in
                    AnyView(SetLoadNudges(values: values, field: field, motion: motion) { direction in
                        field == .weight ? onNudgeWeight(direction) : onStepReps?(direction)
                    })
                }
            })
            // Peso y reps en dos mitades iguales. En modo banco el número es más grande y sigue en un renglón.
            .inHalves(repsText != nil && !isBench)
            .environment(\.setNumberProminence, isBench ? .bench : .compact)
    }
}

// MARK: - Tarjeta compacta

/// «− +» de 44 bajo cada número (centrados bajo su valor, sin repetir «kg» ni «reps»).
struct SetLoadNudges: View {
    struct Values: Equatable {
        let weight: Double
        let reps: Int
        /// Con tu peso, el − agrega ayuda y nunca se apaga.
        let isBodyweight: Bool
        var assisted: Bool { isBodyweight && weight < 0 }
    }

    let values: Values
    let field: SetNumber.Field
    let motion: Animation?
    /// −1 o +1.
    let onStep: (Int) -> Void

    var body: some View {
        let weight = field == .weight
        HStack(spacing: CenitSpacing.item) {
            RoundIconButton(weight ? (values.assisted ? Text("Más ayuda") : Text("Menos peso")) : Text("Menos reps"), systemImage: "minus", size: .regular) {
                withAnimation(motion) { onStep(-1) }
            }
            // El − se apaga donde ya no baja (0 kg, 1 rep), en vez de no hacer nada.
            .disabled(weight ? !values.isBodyweight && values.weight <= 0 : values.reps <= 1)
            RoundIconButton(weight ? (values.assisted ? Text("Menos ayuda") : Text("Más peso")) : Text("Más reps"), systemImage: "plus", size: .regular) {
                withAnimation(motion) { onStep(1) }
            }
        }
        // Cada paso se siente en la mano, como en la regla.
        .sensoryFeedback(.selection, trigger: weight ? values.weight : Double(values.reps))
    }
}

// MARK: - Debajo del número

/// «Los dos · Izquierdo · Derecho», en una serie por lado.
struct SetSideRow: View {
    let side: SetSide
    let motion: Animation?
    let onSelect: (SetSide) -> Void

    var body: some View {
        SegmentedCapsule(selection: Binding(get: { side }, set: { value in withAnimation(motion) { onSelect(value) } }),
                         options: [
                            .init(.both, title: Text("Los dos")),
                            .init(.left, title: Text("Izquierdo")),
                            .init(.right, title: Text("Derecho")),
                         ])
            .accessibilityLabel(Text("Lado"))
            .sensoryFeedback(.selection, trigger: side)
            .zIndex(-1) // su toque de 46 va detrás: − y +, justo arriba, conservan el suyo entero
    }
}

/// «Ayuda · Tu peso · Lastre», con tu peso.
struct SetBodyLoadRow: View {
    let load: SessionModel.BodyLoad
    let motion: Animation?
    let onSelect: (SessionModel.BodyLoad) -> Void

    var body: some View {
        SegmentedCapsule(selection: Binding(get: { load }, set: { value in withAnimation(motion) { onSelect(value) } }),
                         options: [
                            .init(.assist, title: Text(LocalizedStringResource("Ayuda (carga)", defaultValue: "Ayuda", comment: "La máquina te ayuda en dominadas y fondos"))),
                            .init(.own, title: Text("Tu peso")),
                            .init(.added, title: Text("Lastre")),
                         ])
            .accessibilityLabel(Text("Cómo cargas tu peso"))
            .sensoryFeedback(.selection, trigger: load)
    }
}

// MARK: - Mientras se edita

/// Arriba de la regla: «Deshacer» regresa a lo de antes y cierra; en medio, lo que tenías; a la derecha, el teclado o la regla.
struct SetLoadEditBar: View {
    let editor: PlateEditor
    let isTimed: Bool
    /// «34 kg × 10». Nil: no hay un antes que decir.
    let before: String?
    let motion: Animation?
    let onUndo: () -> Void
    let onToggle: (PlateEditor) -> Void

    var body: some View {
        HStack(spacing: CenitSpacing.item) {
            Button { withAnimation(motion) { onUndo() } } label: {
                Label("Deshacer", systemImage: CenitSymbol.undo).cenitFont(.meta, weight: .semibold)
            }
            .buttonStyle(.cenitCapsule(.secondary, size: .filter))
            .fixedSize()
            Spacer(minLength: CenitSpacing.item)
            if let before {
                // Entero o nada: en el Duo cerrado salía «antes 2×…». «Deshacer» ya regresa a lo de antes.
                ViewThatFits(in: .horizontal) {
                    Text("antes \(before)", comment: "Sesión, al editar: antes 34 kg × 10")
                        .cenitText(.meta, numeric: true).lineLimit(1).fixedSize()
                    Color.clear.frame(width: 0, height: 0)
                }
                .layoutPriority(-1)
                Spacer(minLength: CenitSpacing.item)
            }
            // En una serie por tiempo la regla es del peso y el teclado, de los segundos: no se cambia de uno a otro.
            if editor == .keypad, !isTimed {
                toggle(.weight) { Label("Regla", systemImage: "ruler") }
            } else if !isTimed {
                toggle(.keypad) { Label("Teclado", systemImage: "keyboard") }
            }
        }
        .padding(.top, CenitSpacing.inline)
    }

    private func toggle(_ next: PlateEditor, label: () -> some View) -> some View {
        let label = label()
        return Button { withAnimation(motion) { onToggle(next) } } label: { label.cenitFont(.meta, weight: .semibold) }
            .buttonStyle(.cenitCapsule(.secondary, size: .filter))
            .fixedSize()
    }
}

/// La regla de peso con − y + de un paso a los lados. `selected`, en positivo: el signo lo pone el modo.
struct SetWeightRuler: View {
    let kind: LoadKind
    let assisted: Bool
    let selected: Double
    let onSet: (Double) -> Void
    /// −1 o +1: un paso menos o más en lo que se ve.
    let onNudge: (Int) -> Void

    /// 13 marcas alrededor del peso, con el paso del equipo.
    nonisolated static func values(around selected: Double, step: Double, kind: LoadKind, assisted: Bool) -> [Double] {
        let center = assisted ? kind.equipment.rounded(selected) : selected
        let values = (-6...6).map { Weight.clean(center + Double($0) * step) }.filter { $0 >= 0 }
        // Conserva la selección exacta, incluso si se capturó a mano una carga entre dos placas.
        return !assisted || values.contains(selected) ? values : (values + [selected]).sorted()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.item) {
            WeightRuler(values: Self.values(around: selected, step: kind.step, kind: kind, assisted: assisted),
                        selected: selected, style: .session) { onSet($0) }
                .sensoryFeedback(.selection, trigger: selected)
            HStack(spacing: CenitSpacing.item) {
                CapsuleButton(verbatim: MassText.number(-kind.step, sign: true), role: .outline, size: .compact) { onNudge(-1) }
                    .fixedSize()
                Text(SessionText.rulerCaption(kind, assisted: assisted))
                    .cenitText(.meta).frame(maxWidth: .infinity)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                CapsuleButton(verbatim: MassText.number(kind.step, sign: true), role: .outline, size: .compact) { onNudge(1) }
                    .fixedSize()
            }
        }
        .padding(.top, CenitSpacing.item)
    }
}

/// La fila de reps, con el rango objetivo.
struct SetRepsRow: View {
    @State private var count = 5
    let reps: Int
    let range: ClosedRange<Int>?
    var target: Int?
    let onSet: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.item) {
            RepsPicker(values: RepsPicker.values(around: reps, count: count), selected: reps, target: range) { onSet($0) }
                .onGeometryChange(for: Int.self) { proxy in
                    // Conserva el centro y deja al menos 44 pt por opción, además del espacio entre ellas.
                    let gap = CenitSpacing.inline
                    let slots = Int((proxy.size.width + gap) / (CenitButtonHeight.minTapTarget + gap)) // diseño: libre — capacidad de la fila de reps
                    return max(1, min(9, slots.isMultiple(of: 2) ? slots - 1 : slots))
                } action: { count = $0 }
                .sensoryFeedback(.selection, trigger: reps)
            Group {
                if let range {
                    TrainingSummaryText(String(localized: "Objetivo \(range.lowerBound) a \(range.upperBound) · los puntos marcan el rango"))
                } else if let target {
                    TrainingSummaryText(String(localized: "Objetivo \(target) reps"))
                }
            }
            .cenitText(.meta)
        }
        .padding(.top, CenitSpacing.item)
    }
}

/// El teclado, con un paso menos y uno más.
struct SetKeypad: View {
    let isTimed: Bool
    /// En kilos, o en segundos si es por tiempo (de 5 en 5, T1-B).
    let step: Double
    let onKey: (NumberPad.Key) -> Void
    let onNudge: (Int) -> Void
    /// Solo si ya hay una serie de este ejercicio hoy (en la primera no hay "anterior").
    var onSameAsPrevious: (() -> Void)?

    var body: some View {
        VStack(spacing: CenitSpacing.item) {
            NumberPad(onKey: onKey)
            if let onSameAsPrevious {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: CenitSpacing.item) {
                        steps
                        CapsuleButton("Igual que la anterior", role: .outline, size: .compact, action: onSameAsPrevious)
                    }
                    VStack(spacing: CenitSpacing.item) {
                        steps
                        Button("Igual que la anterior", action: onSameAsPrevious)
                            .buttonStyle(.cenitCapsule(.outline, size: .compact, fullWidth: true, wraps: true))
                    }
                }
            } else {
                steps
            }
        }
        .padding(.top, CenitSpacing.item)
    }

    private var steps: some View {
        HStack(spacing: CenitSpacing.item) {
            nudge(-1)
            nudge(1)
        }
    }

    private func nudge(_ direction: Int) -> some View {
        let value = Double(direction) * step
        return CapsuleButton(verbatim: isTimed ? SessionText.secondsStep(Int(value)) : MassText.number(value, sign: true),
                             role: .outline, size: .compact, fullWidth: true) { onNudge(direction) }
    }
}
