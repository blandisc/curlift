import SwiftUI
import CenitCore
import CenitDesign

/// Editar una serie hecha: el número con peso y reps que se tocan por separado, el esfuerzo (RPE), "Guardar" y "Borrar esta
/// serie". El cambio actualiza el historial y el siguiente peso.
///
/// Si la contó el reloj y nadie la ha revisado (Agregados v1): "La contó tu reloj: 9 reps · revísala" y, bajo el número,
/// "Eran 10" (la rep más o menos más probable, `WatchRepAlternative`; pasa a `watchCorrected`) y "Está bien" (pasa a
/// `watchConfirmed`). Sin tocar nada, se queda `watchAutomatic`.
///
/// Por tipo: en una serie por tiempo se tocan los segundos (T1-B); en un drop, cada tramo (T3-B); en una unilateral, los dos
/// lados o solo uno (T4-B).
struct EditDoneSetSheet: View {
    @Environment(\.dismiss) private var dismiss
    let model: SessionModel
    let ref: SetRef

    var body: some View {
        let exercise = model.session.exercise(ref.slot)
        let info = exercise.flatMap { model.info(for: $0) }
        let spec = model.session.spec(ref)
        let log = model.session.log(ref)
        let alternative = model.watchAlternativeReps(ref)
        let done = Text("\(exercise?.name ?? "") · hecha")
        let subtitle = alternative != nil ? Text(SessionText.keepingUnits(SessionText.watchReview(reps: log?.performance.reps ?? 0))) : done
        DoneSetEditor(title: spec?.kind == .warmup ? Text("Calentamiento \(model.setNumber(ref))") : Text("Editar serie \(model.setNumber(ref)) ya registrada"),
                          subtitle: subtitle, correctedSubtitle: done,
                          weight: log?.performance.weight ?? 0, reps: log?.performance.reps ?? 0,
                          effort: log?.rpe.map { EffortLevel(rpe: $0) }, kind: log?.kind ?? spec?.kind ?? .normal,
                          seconds: log?.seconds ?? spec?.seconds, dropSegments: log?.dropSegments ?? [], side: log?.side ?? .both,
                          isBodyweight: info?.isBodyweight ?? false, isPair: info?.isPair ?? false,
                          pairPerSide: info.map { PairedDumbbells.bothHandsPerLeg.contains($0.key) } ?? false,
                          loadKind: info?.loadKind ?? .barbell, repRange: info?.repRange, watchAlternative: alternative,
                          kindChoices: WorkoutSession.doneKinds(from: log?.kind ?? spec?.kind ?? .normal),
                          onSave: { change in
                              model.editDoneSet(ref, change)
                              dismiss()
                          },
                          onDelete: {
                              model.deleteDoneSet(ref)
                              dismiss()
                          })
    }
}

/// Lo que se guarda al corregir una serie hecha.
struct DoneSetChange: Equatable {
    var weight: Double
    var reps: Int
    var effort: EffortLevel?
    /// Serie por tiempo: los segundos.
    var seconds: Int?
    /// Drop: sus tramos después del primero.
    var dropSegments: [SetPerformance] = []
    /// Unilateral: ambos lados o solo uno.
    var side: SetSide = .both
    /// El tipo nuevo, si se cambió. Nil: el mismo.
    var kind: SetKind? = nil
}

/// El contenido de "Editar una serie hecha", sin la hoja: sirve a la sesión en curso y a una sesión pasada (Historial).
struct DoneSetEditor: View {
    let title: Text
    let subtitle: Text
    /// El subtítulo cuando ya corregiste lo que contó el reloj (sin «revísala»).
    let correctedSubtitle: Text?
    let initialWeight: Double
    let initialReps: Int
    let initialEffort: EffortLevel?
    let kind: SetKind
    let initialSeconds: Int?
    let initialSegments: [SetPerformance]
    let initialSide: SetSide
    let isBodyweight: Bool
    /// Dos mancuernas: el peso es el de cada una y se ve "2 ×", como en la placa.
    let isPair: Bool
    /// Por pierna con una mancuerna en cada mano: el «2×» se queda aunque la serie sea por lado.
    let pairPerSide: Bool
    /// Con qué se carga: el paso de la regla y de los − +, como en la serie de ahora.
    let loadKind: LoadKind
    let repRange: ClosedRange<Int>?
    /// Hoja a pantalla completa (editar una sesión pasada) o a la medida (en la sesión).
    let large: Bool
    private let background = CenitColor.sheet
    /// La contó el reloj y falta revisarla: las reps de "Eran N" (Agregados v1). "Está bien" guarda lo que contó.
    let watchAlternative: Int?
    /// Los tipos a los que puede pasar la serie (los que se miden igual). Vacío: no se ofrece.
    let kindChoices: [SetKind]
    /// La pantalla que presenta el editor decide a dónde regresar al guardar o borrar.
    var onSave: (DoneSetChange) -> Void
    var onDelete: () -> Void

    /// Los segundos se mueven de 5 en 5 en la regla.
    static let secondsStep = 5

    @State private var weight: Double = 0
    @State private var reps: Int = 0
    @State private var effort: EffortLevel?
    @State private var seconds: Int = 0
    @State private var segments: [SetPerformance] = []
    @State private var side: SetSide = .both
    /// El tipo elegido en la hoja. Nil: el de la serie.
    @State private var chosenKind: SetKind?
    @State private var choosesKind = false
    /// El tramo que se ve en el número: 0 es el primero.
    @State private var segment = 0
    /// Como en la serie de ahora: abre con los − + a la vista y la regla, las reps o el teclado salen al tocar un número.
    @State private var editor: PlateEditor?
    /// El peso, las reps y los segundos al abrir la regla, para «Deshacer».
    @State private var editStart: (weight: Double, reps: Int, seconds: Int)?
    @State private var loaded = false
    /// "Borrar esta serie" pregunta antes: no tiene deshacer y queda a un pulgar de "Guardar".
    @State private var confirmingDelete = false
    /// Lo que se va escribiendo en el teclado.
    @State private var typed = ""
    @State private var typedAssisted = false
    @Environment(\.locale) private var locale
    @Environment(\.cenitLandscape) private var landscape
    @Environment(\.cenitShort) private var short
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(title: Text, subtitle: Text, correctedSubtitle: Text? = nil, weight: Double, reps: Int, effort: EffortLevel?, kind: SetKind, seconds: Int?,
         dropSegments: [SetPerformance] = [], side: SetSide = .both, isBodyweight: Bool, isPair: Bool = false, pairPerSide: Bool = false, loadKind: LoadKind,
         repRange: ClosedRange<Int>?, watchAlternative: Int? = nil, kindChoices: [SetKind] = [],
         large: Bool = false, onSave: @escaping (DoneSetChange) -> Void, onDelete: @escaping () -> Void) {
        self.large = large
        self.title = title
        self.subtitle = subtitle
        self.correctedSubtitle = correctedSubtitle
        self.initialWeight = weight
        self.initialReps = reps
        self.initialEffort = effort
        self.kind = kind
        self.initialSeconds = seconds
        self.initialSegments = kind == .drop ? dropSegments : []
        self.initialSide = side
        self.isBodyweight = isBodyweight
        self.isPair = isPair
        self.pairPerSide = pairPerSide
        self.loadKind = loadKind
        self.repRange = repRange
        self.watchAlternative = watchAlternative
        self.kindChoices = kindChoices
        self.onSave = onSave
        self.onDelete = onDelete
    }

    private var isTimed: Bool { kind.isTimed }
    /// El tipo que se ve: el elegido en la hoja o el de la serie.
    private var shownKind: SetKind { chosenKind ?? kind }

    private var changed: Bool {
        loaded && (weight != initialWeight || reps != initialReps || effort != initialEffort ||
                   seconds != (initialSeconds ?? 0) || segments != initialSegments ||
                   side != initialSide || shownKind != kind)
    }

    var body: some View {
        // «Guardar» y «Borrar» van fijos al pie de la hoja (en el Duo cerrado se salían de la pantalla).
        CenitSheetScreen(title, subtitle: keepsWatchCount ? subtitle : correctedSubtitle ?? subtitle,
                         fit: large || short ? .large : .content, background: background, pinned: true) {
            SessionEditClose(changed: changed)
        } content: {
            if !segments.isEmpty {
                SegmentedCapsule(selection: $segment, options: (0...segments.count).map {
                    .init($0, title: Text("Tramo \($0 + 1)"))
                })
                .accessibilityLabel(Text("Tramo del drop"))
                .onChange(of: segment) { close() }
                let before = segment == 0 ? SetPerformance(weight: initialWeight, reps: initialReps) : initialSegments[segment - 1]
                let after = SetPerformance(weight: shownWeight, reps: shownReps)
                if before != after {
                    TrainingSummaryText(String(localized: "Antes \(FinText.performance(before, bodyweight: isBodyweight)) · Ahora \(FinText.performance(after, bodyweight: isBodyweight))"))
                        .cenitText(.supporting, numeric: true).fixedSize(horizontal: false, vertical: true)
                }
            }
            VStack(alignment: .leading, spacing: CenitSpacing.item) {
                number
                if shownKind == .unilateral { SetSideRow(side: side, motion: motion) { side = $0 } }
                if isBodyweight, !isTimed { SetBodyLoadRow(load: bodyLoad, motion: motion, onSelect: selectBodyLoad) }
                if let editor {
                    editBar(editor)
                    switch editor {
                    case .weight: ruler
                    case .reps: repsRow
                    case .keypad: keypad
                    }
                }
            }
            // Las dos alternativas reservan el mismo espacio. Solo Guardar confirma el conteo.
            if let watchAlternative {
                let corrected = !keepsWatchCount
                ZStack(alignment: .top) {
                    CapsuleButton(.secondary, fullWidth: true) {
                        withAnimation(motion) {
                            close()
                            reps = watchAlternative
                        }
                    } label: {
                        Text(SessionText.watchAlternative(watchAlternative))
                    }
                        .opacity(corrected ? 0 : 1).allowsHitTesting(!corrected).accessibilityHidden(corrected)
                    CapsuleButton(.secondary, fullWidth: true) {
                        withAnimation(motion) {
                            close()
                            weight = initialWeight
                            reps = initialReps
                        }
                    } label: {
                        Text("Regresar a \(SessionText.keepingUnits(FinText.performance(SetPerformance(weight: initialWeight, reps: initialReps), bodyweight: isBodyweight, pair: showsPair)))",
                             comment: "Editar una serie que contó el reloj, ya corregida: regresar a 34 kg × 9")
                    }
                    .opacity(corrected ? 1 : 0).allowsHitTesting(corrected).accessibilityHidden(!corrected)
                }
            }
            if kindChoices.count > 1 { kindRow }
            // En el Duo cerrado, primero lo que se toca: la ayuda baja y el esfuerzo no queda bajo «Guardar».
            if short { effortPicker; help } else { help; effortPicker }
        } footer: {
            // Donde falta alto (acostado o el Duo cerrado), lado a lado.
            let layout = landscape || (short && !typeSize.isAccessibilitySize) ? AnyLayout(HStackLayout(spacing: CenitSpacing.group)) : AnyLayout(VStackLayout(spacing: CenitSpacing.group))
            layout {
                Button {
                    onSave(change())
                } label: { Text("Guardar") }
                    .buttonStyle(.cenitCapsule(.primary, size: .primary, fullWidth: true))
                    // Una serie por tiempo sin segundos no se guarda (al borrar lo escrito en el teclado).
                    .disabled(isTimed && seconds <= 0)
                Button {
                    confirmingDelete = true
                } label: {
                    Text("Borrar esta serie")
                        .cenitFont(.rowTitle)
                        .foregroundStyle(CenitColor.destructive)
                        .frame(maxWidth: .infinity, minHeight: CenitButtonHeight.compact)
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                // En el botón y no en el `Group`: un modificador en el grupo se repite en cada parte.
                .cenitConfirm(isPresented: $confirmingDelete, title: Text("¿Borrar esta serie?"),
                              message: Text("Se quita de hoy y de tu historial. No se puede deshacer."),
                              confirm: Text("Borrar"), cancel: Text("Conservar la serie")) {
                    onDelete()
                }
            }
        }
        .interactiveDismissDisabled(changed)
        .onAppear(perform: load)
    }

    // MARK: Los controles de la serie de ahora (`SetLoadControls`)

    private var motion: Animation? { CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion) }
    private var assisted: Bool { isBodyweight && shownWeight < 0 }
    /// Con tu peso, la ayuda va con los pasos de la máquina (`SessionModel.weightControlKind`).
    private var controlKind: LoadKind { isBodyweight ? (assisted ? .machine : .bodyweight) : loadKind }
    private var showsPair: Bool { isPair && !isTimed && shownKind != .drop && (shownKind != .unilateral || pairPerSide) }

    private func toggle(_ value: PlateEditor) {
        typed = ""
        if editor == nil { editStart = (shownWeight, shownReps, seconds) }
        editor = editor == value ? nil : value
    }

    private func close() {
        typed = ""
        editor = nil
        editStart = nil
    }

    private func undo() {
        if let start = editStart {
            setShown(weight: start.weight)
            setShown(reps: start.reps)
            seconds = start.seconds
        }
        close()
    }

    /// +1 pesa más: con ayuda de la máquina, menos contrapeso; al llegar a cero queda «Tu peso».
    private func nudgeWeight(_ direction: Int) {
        typed = ""
        setShown(weight: Self.nudged(shownWeight, direction, isBodyweight: isBodyweight, kind: controlKind))
    }

    /// El mismo paso que da la serie de ahora (`SessionModel.nudgeWeightControl`).
    nonisolated static func nudged(_ weight: Double, _ direction: Int, isBodyweight: Bool, kind: LoadKind) -> Double {
        guard isBodyweight, weight < 0 else { return max(0, Weight.clean(weight + Double(direction) * kind.step)) }
        let next = direction > 0 ? kind.equipment.next(below: -weight) : kind.equipment.next(above: -weight)
        return next.map { $0 == 0 ? 0 : -$0 } ?? weight
    }

    private func editBar(_ editor: PlateEditor) -> some View {
        // En un drop, «Antes · Ahora» ya va bajo los tramos.
        let before = isTimed || !segments.isEmpty ? nil : editStart.map {
            FinText.performance(SetPerformance(weight: $0.weight, reps: $0.reps), bodyweight: isBodyweight, pair: showsPair)
        }
        return SetLoadEditBar(editor: editor, isTimed: isTimed, before: before, motion: motion, onUndo: undo, onToggle: toggle)
    }

    // Con tu peso, la regla mueve los kilos de la ayuda o del lastre (el signo lo pone el modo).
    private var ruler: some View {
        SetWeightRuler(kind: controlKind, assisted: assisted, selected: abs(shownWeight),
                       onSet: { setShown(magnitude: $0) }, onNudge: { nudgeWeight(assisted ? -$0 : $0) })
    }

    private var repsRow: some View {
        SetRepsRow(reps: shownReps, range: repRange) { setShown(reps: $0) }
    }

    private var keypad: some View {
        SetKeypad(isTimed: isTimed, step: isTimed ? Double(Self.secondsStep) : controlKind.step, onKey: typeKey) { direction in
            if isTimed {
                typed = ""
                seconds = max(0, seconds + direction * Self.secondsStep)
            } else {
                nudgeWeight(assisted ? -direction : direction)
            }
        }
    }

    /// Se escribe en la unidad que se muestra y se guarda en kilos, como en la placa (`SessionModel.key`).
    private func typeKey(_ key: NumberPad.Key) {
        let separator = locale.decimalSeparator ?? "."
        if typed.isEmpty { typedAssisted = isBodyweight && shownWeight < 0 }
        switch key {
        case .digit(let n): if typed.count < 6 { typed.append(String(n)) }
        case .decimal: if !typed.contains(separator) { typed.append(typed.isEmpty ? "0" + separator : separator) }
        case .delete: if !typed.isEmpty { typed.removeLast() }
        }
        if isTimed {
            seconds = Int((Double(typed.replacingOccurrences(of: separator, with: ".")) ?? 0).rounded())
        } else if let value = Double(typed.replacingOccurrences(of: separator, with: ".")) {
            setShown(weight: MassText.kilograms(typedAssisted ? -value : value))
        } else if typed.isEmpty {
            setShown(weight: 0)
        }
    }

    // MARK: El tramo que se ve

    private var shownWeight: Double { segment == 0 ? weight : segments[segment - 1].weight }
    private var shownReps: Int { segment == 0 ? reps : segments[segment - 1].reps }

    /// Los kilos de la regla o del teclado con el signo del modo: con ayuda de la máquina, negativos.
    private func setShown(magnitude value: Double) {
        setShown(weight: isBodyweight && shownWeight < 0 ? -value : value)
    }

    // MARK: Tu peso, lastre o ayuda

    private var bodyLoad: SessionModel.BodyLoad { shownWeight < 0 ? .assist : shownWeight > 0 ? .added : .own }

    /// Cambia el modo conservando los kilos, como en la serie de ahora.
    private func selectBodyLoad(_ mode: SessionModel.BodyLoad) {
        let machine = LoadKind.machine
        let magnitude = abs(shownWeight) > 0 ? abs(shownWeight) : LoadKind.bodyweight.step
        typed = ""
        switch mode {
        case .own: setShown(weight: 0)
        case .added: setShown(weight: magnitude)
        case .assist:
            if editor != .weight { toggle(.weight) }
            setShown(weight: -max(machine.step, machine.equipment.rounded(magnitude)))
        }
    }

    private var keepsWatchCount: Bool {
        !loaded || Self.reviewsWatch(weight: weight, reps: reps, initialWeight: initialWeight, initialReps: initialReps)
    }

    /// El atajo del reloj («Eran 10») solo mientras la serie sigue como él la contó.
    nonisolated static func reviewsWatch(weight: Double, reps: Int, initialWeight: Double, initialReps: Int) -> Bool {
        weight == initialWeight && reps == initialReps
    }

    private func setShown(weight raw: Double) {
        let value = Weight.clean(raw)
        if segment == 0 { weight = value } else { segments[segment - 1].weight = value }
    }

    private func setShown(reps value: Int) {
        if segment == 0 { reps = value } else { segments[segment - 1].reps = value }
    }

    private func change() -> DoneSetChange {
        DoneSetChange(weight: weight, reps: reps, effort: effort, seconds: isTimed ? seconds : nil,
                      dropSegments: segments, side: shownKind == .unilateral ? side : kind == .unilateral ? .both : initialSide,
                      kind: chosenKind.flatMap { $0 == kind ? nil : $0 })
    }

    /// "Tipo de serie · Normal ›", con los mismos nombres que el editor de rutina.
    private var kindRow: some View {
        CenitAdaptiveRow(spacing: CenitSpacing.item) {
            Text("Tipo de serie").cenitText(.supporting).frame(maxWidth: .infinity, alignment: .leading)
            Button { choosesKind = true } label: {
                HStack(spacing: CenitSpacing.inline) {
                    Text(RoutineDraft.kindName(shownKind))
                        .cenitFont(.supporting, weight: .semibold)
                        .foregroundStyle(CenitColor.label)
                        .lineLimit(1).minimumScaleFactor(CenitShrink.standard)
                    Image(systemName: "chevron.right")
                        .cenitIcon(.chevron)
                        .foregroundStyle(CenitColor.tertiaryLabel)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: CenitButtonHeight.minTapTarget)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Tipo de serie: \(RoutineDraft.kindName(shownKind))"))
            .sheet(isPresented: $choosesKind) {
                SetKindSheet(kinds: kindChoices, selected: shownKind) { choice in
                    withAnimation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)) { chosenKind = choice }
                }
            }
        }
        // El renglón mide 44 para el toque; sin esto, su aire se suma al de la hoja y queda más separado que lo demás.
        .padding(.vertical, -CenitSpacing.xs) // diseño: libre — descuenta el aire del toque de 44
    }

    private var number: some View {
        let pair = showsPair && shownWeight > 0
        let weightText = isTimed ? seconds.formatted()
            : assisted || pair ? MassText.number(abs(shownWeight))
            : SessionText.weight(shownWeight, bodyweight: isBodyweight)
        let label: Text = isTimed ? Text(SessionText.seconds(seconds))
            : pair ? Text("2 mancuernas de \(SessionText.mass(shownWeight, bodyweight: false)) por \(shownReps) repeticiones")
            : Text("\(SessionText.mass(shownWeight, bodyweight: isBodyweight)) por \(shownReps) repeticiones")
        let repsUnit: Text = switch shownKind {
        case .unilateral: side == .both ? Text("por lado") : Text("reps")
        case .failure, .amrap: Text("al fallo")
        default: Text("reps")
        }
        return SetLoadNumber(weightText: weightText, weightPrefix: pair ? SessionText.pairPrefix : nil,
                             unitText: isTimed ? String(localized: "s", comment: "Unidad de segundos")
                                : isBodyweight && shownWeight == 0 ? "" : MassText.symbol(),
                             repsText: isTimed ? nil : shownReps.formatted(), repsUnit: repsUnit,
                             editor: editor, accessibilityLabel: label,
                             onTapWeight: { withAnimation(motion) { toggle(isTimed ? .keypad : .weight) } },
                             onTapReps: isTimed ? nil : { withAnimation(motion) { toggle(.reps) } },
                             onHoldWeight: { withAnimation(motion) { if editor != .keypad { toggle(.keypad) } } },
                             nudges: editor == nil && !isTimed ? .init(weight: shownWeight, reps: shownReps, isBodyweight: isBodyweight) : nil,
                             motion: motion,
                             onNudgeWeight: nudgeWeight,
                             onStepReps: isTimed ? nil : { delta in withAnimation(motion) { setShown(reps: max(1, shownReps + delta)) } })
    }

    private var help: some View {
        Text("Actualiza tu historial y tu siguiente peso.")
            .cenitText(.supporting)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var effortPicker: some View {
        let levels = EffortLevel.allCases
        return VStack(alignment: .leading, spacing: short ? CenitSpacing.item : CenitSpacing.group) {
            Text("¿Qué tan dura fue?").cenitFont(.supporting)
            EffortBars(labels: levels.map { Text(SessionText.effortName($0)) },
                       accessibilityLabels: levels.map { Text(SessionText.effortAccessibility($0)) },
                       selection: effort.flatMap { levels.firstIndex(of: $0) }) { index in
                effort = effort == levels[index] ? nil : levels[index]
            }
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        }
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        weight = initialWeight
        reps = initialReps
        effort = initialEffort
        seconds = initialSeconds ?? 0
        segments = initialSegments
        side = initialSide
    }
}
