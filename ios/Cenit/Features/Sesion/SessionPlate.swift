import SwiftUI
import CenitCore
import CenitDesign

/// La placa de lo de ahora: el ejercicio en curso (o la superserie), su número grande, el descanso y lo que sigue.
struct SessionPlate: View {
    @Bindable var model: SessionModel
    let block: [String]
    var motion: Animation?

    private var isSuperset: Bool { block.count > 1 }
    @Environment(\.trainingType) private var type

    /// El filo de luz de la tarjeta (EB): una línea del color de la rutina en la orilla de arriba.
    static let edge: CGFloat = 2
    static let edgeInset: CGFloat = 28

    var body: some View {
        // Sistema v4: 16 de relleno y entre partes (antes 18, fuera de la escala). Desde el 4 nov 2026 el descanso ya no
        // llena la placa de color: lo cuenta su propio dibujo (respira o la curva del pulso).
        Plate(progress: nil, padding: EdgeInsets(top: CenitSpacing.cardPadding, leading: CenitSpacing.cardPadding,
                                                          bottom: CenitSpacing.cardPadding, trailing: CenitSpacing.cardPadding),
              spacing: CenitSpacing.cardPadding) {
            if isSuperset {
                // Los nombres pueden ocupar otro renglón con letra grande.
                Label { Text(SessionText.supersetLine(block.compactMap { model.session.exercise($0)?.name })) } icon: {
                    Image(systemName: CenitSymbol.superset)
                }
                .cenitText(.meta)
                .fixedSize(horizontal: false, vertical: true)
            }
            let immediate = immediatePartner
            ForEach(Self.ordered(block, active: activeSlot), id: \.self) { slot in
                if let exercise = model.session.exercise(slot) {
                    if !isSuperset || slot == activeSlot {
                        PlateExercise(model: model, exercise: exercise, isActive: slot == model.current?.slot,
                                      isSuperset: isSuperset, motion: motion)
                    } else {
                        SupersetPartnerLine(model: model, exercise: exercise, cue: immediate == slot ? afterText : nil)
                    }
                }
            }
            // La nota y el descanso se consultan desde el menú del ejercicio.
            if model.isPaused || (model.rest != nil && !nextRowSaysIt) || (isSuperset && !model.isResting && immediate == nil) {
                Text(SessionText.keepingUnits(afterText))
                    .cenitFont(model.benchMode ? .supporting : .meta, numeric: true)
                    .foregroundStyle(model.benchMode ? CenitColor.label : CenitColor.secondaryLabel)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, CenitSpacing.group)
                    .overlay(alignment: .top) { CenitSeparator() }
            }
        }
        // Un filo del color de la rutina y un brillo suave alrededor. `-cenitPlaca p1|p2` (capturas) enseña las otras dos.
        .environment(\.plateWash, PlateWash(rawValue: LaunchFlags.string("cenitPlaca") ?? "") ?? .edge)
        .overlay(alignment: .top) {
            Capsule()
                .fill(LinearGradient(colors: [type.color.opacity(0), type.color, type.color.opacity(0)], startPoint: .leading, endPoint: .trailing))
                .frame(height: Self.edge)
                .padding(.horizontal, Self.edgeInset)
                .accessibilityHidden(true)
        }
    }

    /// El ejercicio de la superserie que va completo: el de ahora o, en el descanso, el que sigue (si no, el primero).
    private var activeSlot: String? {
        let slot = model.current?.slot ?? model.rest?.after.slot
        return block.contains(where: { $0 == slot }) ? slot : block.first
    }

    /// El de ahora primero; el compañero, debajo en su renglón.
    static func ordered(_ block: [String], active: String?) -> [String] {
        guard let active, block.contains(active) else { return block }
        return [active] + block.filter { $0 != active }
    }

    /// Si la fila «Sigue» ya dice la serie que viene, la línea «Después: serie 3» sobra.
    private var nextRowSaysIt: Bool {
        if model.isBetweenExercises { return true } // «Sigue: B» ya lo dice
        guard let rest = model.rest, case .set = rest.then else { return false }
        // Por pulso también: el reloj ya dice «faltan 48» y la fila «Sigue: 2 × 34 kg» la serie; «Después: serie 3, cuando
        // baje tu pulso» repetía las dos (pulido de la tarjeta).
        guard let ref = model.current, let spec = model.session.spec(ref) else { return false }
        return !spec.kind.isTimed
    }

    private var immediatePartner: String? {
        guard isSuperset, !model.isPaused, !model.isResting,
              case .supersetNoRest(let next) = model.nextStep, block.contains(next.ref.slot) else { return nil }
        return next.ref.slot
    }

    private var afterText: String {
        if model.isPaused { return String(localized: "En pausa: el tiempo y el descanso están detenidos") }
        // Durante el descanso manda el reloj (la pregunta del esfuerzo va en una fila corta debajo); esta línea dice lo que
        // sigue.
        if let rest = model.rest { return SessionText.whileResting(rest) }
        return SessionText.next(model.nextStep)
    }
}

/// Un ejercicio dentro de la placa. El activo lleva la posición, las cápsulas y el número; el compañero de la
/// superserie va atenuado.
struct PlateExercise: View {
    @Bindable var model: SessionModel
    let exercise: SessionExercise
    let isActive: Bool
    let isSuperset: Bool
    var motion: Animation?

    @Environment(\.trainingType) private var type
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var info: ExerciseInfo? { model.info(for: exercise) }

    /// El panel que entra sube 8 puntos con su fundido; el que sale solo se funde. Con Reducir movimiento, fundidos.
    private var panelTransition: AnyTransition {
        CenitMotion.transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: CenitSpacing.item)), removal: .opacity),
                               reduceMotion: reduceMotion)
    }

    /// Lo que se ve del descanso: el que corre o, un momento, el que acaba de terminar.
    private var showsRest: Bool { model.rest != nil || model.readyRest != nil }


    var body: some View {
        let shortRest = isActive && !model.benchMode && model.showsPulseCurve
        VStack(alignment: .leading, spacing: shortRest ? CenitSpacing.group : CenitSpacing.cardPadding) {
            header
            // En todos los tamaños, «Serie 2 de 3» ya va bajo el nombre; los puntos se quedan en la lista. Entre dos
            // ejercicios los puntos del que sigue están vacíos y empujaban «Sigue / Hacer ahora» fuera.
            if !isActive {
                CenitCarousel {
                    SessionSetStrip(model: model, exercise: exercise, motion: motion, showsAdd: true)
                }
                .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
            }
            if isActive {
                if showsRest {
                    // El reloj desde el primer segundo; la pregunta del esfuerzo, una fila corta debajo.
                    VStack(alignment: .leading, spacing: CenitSpacing.group) {
                        RestPanel(model: model)
                        // Ajustar la serie que sigue sin esperar a que acabe el descanso. Entre dos ejercicios, «Sigue: B»
                        // con «Empezar» y los demás con «Hacer ahora».
                        if model.rest != nil, !model.isPaused, model.isBetweenExercises {
                            NextExerciseChoices(model: model, motion: motion)
                        }
                        else if model.rest != nil, !model.isPaused { NextSetRow(model: model, motion: motion) }
                        // La pregunta va con su ejercicio; la de otro ejercicio, en su renglón de la lista.
                        if let prompt = model.effortPrompt, model.currentBlock?.contains(prompt.slot) ?? true { EffortRow(model: model, ref: prompt) }
                    }
                    .transition(panelTransition)
                } else {
                    VStack(alignment: .leading, spacing: CenitSpacing.cardPadding) {
                        WorkingPanel(model: model, exercise: exercise, motion: motion)
                        // Mientras haces otro, una línea chica recuerda el que te espera.
                        if let waiting = model.waitingWhileWorking, model.canDoNow(waiting.id), !model.isPaused {
                            WaitingLine(exercise: waiting) {
                                withAnimation(motion) { model.doNow(waiting.id, undoable: true) }
                            }
                        }
                    }
                    .transition(panelTransition)
                }
            }
        }
    }

    private var notice: SessionNotice? { isActive && model.undoLivesInPlate ? model.undoNotice(motion: motion) : nil }

    private var header: some View {
        // ⋯ arriba, a la altura del primer renglón del nombre (centrado con la figura quedaba más abajo).
        HStack(alignment: .top, spacing: CenitSpacing.group) {
            Button { model.destination = .exerciseInfo(slot: exercise.id) } label: {
                ExerciseThumb(size: isSuperset || isActive ? .superset : .list, key: exercise.exerciseID,
                              name: exercise.name, animates: isActive)
                    // Del compañero de la superserie solo se atenúa la figura; su nombre y su línea se leen.
                    .opacity(isSuperset && !isActive ? Self.partnerFigure : 1)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Cómo se hace \(exercise.name) y tu evolución"))
            VStack(alignment: .leading, spacing: 0) {
                Text(exercise.name)
                    .cenitFont(isActive || isSuperset ? .cardTitle : .sectionTitle)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                // Una sola línea de contexto bajo el nombre, "Serie 2 de 3 · mancuernas". "Ejercicio 2 de 5" ya lo dice la
                // barra de arriba. En la última serie, "Última serie del entrenamiento" en lugar de "Serie 3 de 3".
                let last = isActive ? SessionText.lastSet(model) : nil
                let main = [isActive ? last ?? model.session.position.flatMap { SessionText.setPosition($0) } : nil,
                            isActive ? SessionText.dropSegment(model) : nil].compactMap { $0 }
                let equipment = (info?.equipment).flatMap { $0.isEmpty ? nil : $0.lowercased(with: .autoupdatingCurrent) }
                let context = main + [equipment].compactMap { $0 }
                // Sin renglón de contexto (un ejercicio tuyo sin equipo), «Deshacer» conserva su lugar.
                if !context.isEmpty || notice != nil {
                    // Si no cabe en un renglón, el equipo baja al siguiente entero (antes quedaba "· barra recta" al inicio
                    // del renglón).
                    ViewThatFits(in: .horizontal) {
                        Text(verbatim: context.isEmpty ? " " : context.joined(separator: " · ").sentenceCased).lineLimit(1)
                        VStack(alignment: .leading, spacing: 0) {
                            if !main.isEmpty { Text(verbatim: main.joined(separator: " · ").sentenceCased) }
                            if let equipment { Text(verbatim: main.isEmpty ? equipment.sentenceCased : equipment) }
                        }
                    }
                    .foregroundStyle(last != nil ? AnyShapeStyle(CenitColor.label) : AnyShapeStyle(CenitColor.secondaryLabel))
                    .cenitText(.supporting, numeric: true)
                    // Recién hecha la serie, «Deshacer serie 2» toma este renglón unos segundos, sin mover nada.
                    .opacity(notice == nil ? 1 : 0)
                    .accessibilityHidden(notice != nil)
                    // Todo el ancho: con «Barra» debajo, «Deshacer» se cortaba a «…».
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(alignment: .leading) {
                        if let notice { SessionUndoLine(notice).transition(.opacity) }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            RoundIconButton(Text("Opciones de \(exercise.name)"), systemImage: "ellipsis", size: .inRow) {
                model.destination = .exerciseMenu(slot: exercise.id)
            }
        }
    }

    /// La figura del compañero de la superserie: atenuada; el texto no.
    static let partnerFigure: Double = 0.5

}

/// La tira conserva la edición de cualquier serie en el menú, incluso después de que venza Deshacer.
struct SessionSetStrip: View {
    let model: SessionModel
    let exercise: SessionExercise
    let motion: Animation?
    var showsAdd = false
    private var info: ExerciseInfo? { model.info(for: exercise) }

    var body: some View {
        HStack(spacing: SetDot.rowSpacing) {
            ForEach(exercise.sets.indices, id: \.self) { index in
                let ref = SetRef(slot: exercise.id, index: index)
                let status = model.session.status(of: ref)
                SetDotColumn(SessionDot(model: model, ref: ref, size: .large).dot,
                             label: Text(label(ref: ref, status: status)),
                             isCurrent: status == .current,
                             accessibilityLabel: Text(accessibility(ref: ref, status: status)),
                             countedByWatch: model.unreviewedWatchSet(ref) != nil,
                             action: status == .done ? { model.destination = .editDoneSet(ref) } : nil)
                    .frame(minWidth: CenitButtonHeight.minTapTarget, minHeight: CenitButtonHeight.minTapTarget)
                    // Tocar un punto que falta (o el de ahora) abre los tipos de serie, solo hoy, y «Saltar esta serie».
                    .modifier(SetKindTap(enabled: status == .pending || status == .current) { model.destination = .setKind(ref) })
            }
            if showsAdd { AddSetColumn { withAnimation(motion) { model.addSet(to: exercise.id) } } }
            Spacer(minLength: 0)
        }
        // Las etiquetas de los puntos son de gráfica: crecen hasta AX1 y no más, para que quepan las columnas.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private func label(ref: SetRef, status: SetStatus) -> String {
        guard let spec = model.session.spec(ref) else { return "" }
        if status == .current { return model.isResting ? String(localized: "sigue") : String(localized: "ahora") }
        // El calentamiento lleva su peso como las demás: el punto chico ya dice que es calentamiento ("cal." se leía
        // como calorías).
        let log = model.session.log(ref)
        return SessionText.compact(spec, performance: log?.performance, seconds: log?.seconds, side: log?.side,
                                   bodyweight: info?.isBodyweight ?? false,
                                   pendingWeight: status == .pending && spec.weight == 0 && !model.loggedZero(in: ref.slot))
    }

    private func accessibility(ref: SetRef, status: SetStatus) -> String {
        let n = model.setNumber(ref)
        if let log = model.unreviewedWatchSet(ref) {
            return SessionText.watchDotAccessibility(set: n, performance: log.performance, bodyweight: info?.isBodyweight ?? false)
        }
        return switch status {
        case .done: String(localized: "Serie \(n), hecha; toca para editar")
        case .current: String(localized: "Serie \(n), ahora")
        case .pending: String(localized: "Serie \(n), pendiente")
        case .skipped: String(localized: "Serie \(n), saltada")
        }
    }
}

extension SessionDot {
    /// El `SetDot` ya resuelto, para meterlo en una columna con etiqueta.
    var dot: SetDot {
        let spec = model.session.spec(ref)
        let status: SetDot.Status = switch model.session.status(of: ref) {
        case .done: .done
        case .current: .now
        case .pending: .pending
        case .skipped: .skipped
        }
        return SetDot(status, kind: spec.map(Self.kind) ?? .normal,
                      isRecord: model.session.records.contains { $0.ref == ref }, size: size,
                      celebrates: model.celebratingRecord == ref)
    }
}

// MARK: - Trabajando: el número, la pista y lo que se edita

struct WorkingPanel: View {
    @Bindable var model: SessionModel
    let exercise: SessionExercise
    var motion: Animation?

    @Environment(\.trainingType) private var type
    @Environment(\.locale) private var locale

    private var info: ExerciseInfo? { model.info(for: exercise) }


    var body: some View {
        if let spec = model.currentSpec {
            VStack(alignment: .leading, spacing: CenitSpacing.item) {
                // En el Duo cerrado, los − y + de cada número justo debajo de él (sin abrir la regla).
                number(spec, steppers: model.editor == nil && model.effortPrompt == nil && !spec.kind.isTimed
                       && model.currentFixedForm == nil)
                // En todos los tamaños, peso y reps con −/+ a la vista (sin abrir la regla). La barra dibujada con sus
                // discos y, debajo, cuáles van por lado «sin la barra», al día con la regla. Tocarla abre los discos por
                // lado y los del gimnasio.
                if let loading = model.plateLoading {
                    Button { model.destination = .plates } label: {
                        VStack(alignment: .leading, spacing: CenitSpacing.inline) {
                            Text("En cada lado", comment: "Encima de los discos dibujados: van en cada lado de la barra")
                                .cenitFont(.rowTitle)
                                .foregroundStyle(CenitColor.label)
                            BarbellPlates(perSide: loading.perSide, pounds: ActiveGym.setup.unit == .pounds,
                                          label: { MassText.nativeNumber($0) }).drawingBothSides()
                            Text(SessionText.plates(loading, unit: ActiveGym.setup.unit))
                                .cenitFont(model.benchMode ? .supporting : .meta, numeric: true)
                                .foregroundStyle(model.benchMode ? CenitColor.label : CenitColor.secondaryLabel)
                                .fixedSize(horizontal: false, vertical: true)
                                .contentTransition(.numericText())
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .combine)
                    .accessibilityHint(Text("Abre los discos por lado"))
                }
                // El cronómetro de la serie por tiempo, con el objetivo y, con "peso y tiempo", el peso.
                if model.offersStopwatch { stopwatchRow(spec) }
                // El lado de la serie por lado, a un toque; tras uno solo, propone el otro.
                if model.offersSide {
                    SetSideRow(side: model.draftSide, motion: motion) { model.setSide($0) }
                    if let side = model.pendingSide(in: exercise.id) {
                        Text(side == .right ? "Pendiente el lado derecho" : "Pendiente el lado izquierdo")
                            .cenitText(.supporting)
                    }
                }
                // Con tu peso, la máquina te ayuda o le pones lastre, a un toque.
                if model.offersBodyLoad { SetBodyLoadRow(load: model.bodyLoad, motion: motion) { model.selectBodyLoad($0) } }
                // La forma fija se lee debajo del número.
                if let form = model.currentFixedForm, model.effortPrompt == nil {
                    Text(form.parts).cenitText(.supporting)
                }
                if model.editor == nil || model.effortPrompt != nil {
                    hint.padding(.top, CenitSpacing.item)
                }
                // Sin descanso que mostrar, la pregunta del esfuerzo va aquí, en su fila corta.
                if let prompt = model.effortPrompt, prompt.slot == exercise.id {
                    EffortRow(model: model, ref: prompt)
                } else {
                    if let editor = model.editor { editBar(editor) }
                    switch model.editor {
                    case .weight: weightEditor
                    case .reps: repsEditor
                    case .keypad: keypad
                    case nil: EmptyView()
                    }
                    if model.editor != nil { Color.clear.frame(height: 0).id(SessionList.editorEndID).accessibilityHidden(true) }
                }
            }
        }
    }

    /// "La vez pasada 32 × 10 · sube 2 kg". Tocar "sube 2 kg" (o "igual", "+1 reps") abre por qué.
    @ViewBuilder
    private var hint: some View {
        if let warmup = model.warmupLine {
            // El calentamiento con su propia pista; la progresión llega con la primera serie de trabajo.
            Text(SessionText.keepingUnits(warmup))
                .cenitFont(model.benchMode ? .bodyText : .supporting, numeric: true)
                .foregroundStyle(model.benchMode ? CenitColor.label : CenitColor.secondaryLabel)
                .fixedSize(horizontal: false, vertical: true)
            Text("Cuenta en el avance, no en tu resumen.")
                .cenitFont(model.benchMode ? .bodyText : .supporting, numeric: true)
                .foregroundStyle(model.benchMode ? CenitColor.label : CenitColor.secondaryLabel)
                .fixedSize(horizontal: false, vertical: true)
        } else if let record = model.recordPreview {
            // El aviso se lee primero y la referencia queda debajo, en el mismo renglón que «La vez pasada».
            HintRow(title: Text(SessionText.keepingUnits(SessionText.recordBefore(record.previous, bodyweight: info?.isBodyweight ?? false, pair: showsPair))),
                    value: Text("Récord posible"), valueColor: CenitColor.Topic.record, isBench: model.benchMode) {
                Image(systemName: "trophy.fill").cenitIcon(.inRow).foregroundStyle(CenitColor.Topic.record)
            }
            .accessibilityElement(children: .combine)
            .transition(.opacity)
        } else {
            progressionHint
        }
    }

    /// Se carga una mancuerna en cada mano: todo peso de la placa lleva "2×".
    private var showsPair: Bool {
        guard let info, info.isPair, let kind = model.currentSpec?.kind else { return false }
        return !kind.isTimed && PairedDumbbells.shows(in: kind, key: info.key)
    }

    /// Lo de la vez pasada y lo que cambia hoy, en un solo renglón. Todo el renglón abre por qué; la primera vez, solo la
    /// frase.
    @ViewBuilder
    private var progressionHint: some View {
        let timed = model.currentSpec?.kind.isTimed ?? false
        let draft = model.needsWeight ? nil : (weight: model.draftWeight, reps: model.draftReps)
        let text = SessionText.hint(info, timed: timed, previous: info?.isBodyweight == true ? nil : model.previousSetPerformance,
                                    draft: draft, pair: showsPair)
        if let last = SessionText.lastDone(info, timed: timed, pair: showsPair) {
            let row = HintRow(title: Text("La vez pasada"), value: Text(verbatim: SessionText.keepingUnits(last)), isBench: model.benchMode) {
                ChangeLabel(text: SessionText.change(in: text), trend: SessionText.trend(info, timed: timed, draft: draft))
            }
            if model.progressionInsight(for: exercise.id) != nil {
                Button { model.destination = .why(slot: exercise.id) } label: { row.showingChevron() }
                    .buttonStyle(.cenitPress)
                    .accessibilityElement(children: .ignore)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityLabel(Text(String(text.characters)))
                    .accessibilityHint(Text("Por qué este peso"))
                    .accessibilityAction { model.destination = .why(slot: exercise.id) }
                    .accessibilityIdentifier("session.lastTime")
            } else {
                row.accessibilityElement(children: .ignore).accessibilityLabel(Text(String(text.characters)))
            }
        } else {
            Text(text)
                .cenitFont(model.benchMode ? .bodyText : .supporting, numeric: true)
                .foregroundStyle(model.benchMode ? CenitColor.label : CenitColor.secondaryLabel)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func number(_ spec: SetSpec, steppers: Bool = false) -> some View {
        let bodyweight = info?.isBodyweight ?? false
        // Sin peso todavía: una raya en lugar de un 0 que parezca planeado.
        // Un drop va tramo por tramo (T3-B): el número es el peso del tramo que toca; "tramo 1 de 3" va bajo el nombre.
        let running = model.isStopwatchRunning
        let fixed = model.currentFixedForm != nil
        // Por tiempo: los segundos de la placa, o los que lleva el cronómetro mientras corre.
        let shownSeconds = model.stopwatchSeconds ?? Int(model.draftWeight.rounded())
        // Dos mancuernas: «2 ×» va chico antes del número, no dentro de él.
        let pair = !bodyweight && !model.needsWeight && showsPair && model.draftWeight > 0 && spec.dropWeights.isEmpty
        let weightText = spec.kind.isTimed ? shownSeconds.formatted()
            : model.needsWeight ? "–"
            : spec.kind == .drop ? SessionText.weight(model.draftWeight, bodyweight: bodyweight)
            : bodyweight && model.bodyLoad == .assist ? MassText.number(model.rulerWeight)
            : pair ? MassText.number(model.draftWeight)
            : SessionText.bigWeight(spec, weight: model.draftWeight, bodyweight: bodyweight)
        let repsUnit: Text = switch spec.kind {
        case .unilateral: model.draftSide == .both ? Text("por lado") : Text("reps")
        case .failure, .amrap: Text("al fallo")
        default: Text("reps")
        }
        let label: Text = spec.kind.isTimed
            ? Text(SessionText.seconds(shownSeconds))
            : model.needsWeight ? Text("Sin peso todavía, \(model.draftReps) repeticiones")
            : pair ? Text("2 mancuernas de \(SessionText.mass(model.draftWeight, bodyweight: false)) por \(model.draftReps) repeticiones")
            : Text("\(SessionText.mass(model.draftWeight, bodyweight: bodyweight)) por \(model.draftReps) repeticiones")
        let step = model.weightControlKind.step
        return SetLoadNumber(weightText: weightText, weightPrefix: pair ? SessionText.pairPrefix : nil,
                             unitText: spec.kind.isTimed ? String(localized: "s", comment: "Unidad de segundos")
                                : bodyweight && model.draftWeight == 0 && !model.needsWeight ? "" : MassText.symbol(),
                             repsText: spec.kind.isTimed ? nil : model.draftReps.formatted(), repsUnit: repsUnit,
                             editor: model.editor, accessibilityLabel: label, isBench: model.benchMode,
                             // Por tiempo, los segundos se tocan y se escriben con el teclado (T1-B).
                             // Con el cronómetro corriendo, el número solo se lee: se para con "Parar".
                             onTapWeight: running ? nil : { withAnimation(motion) { model.toggle(spec.kind.isTimed ? .keypad : .weight) } },
                             // Con forma fija (curl 21) las reps no se tocan.
                             onTapReps: spec.kind.isTimed || fixed ? nil : { withAnimation(motion) { model.toggle(.reps) } },
                             onHoldWeight: running ? nil : { withAnimation(motion) { model.openKeypad() } },
                             nudges: steppers ? .init(weight: model.draftWeight, reps: model.draftReps, isBodyweight: model.isBodyweightNow) : nil,
                             motion: motion,
                             onNudgeWeight: { model.nudgeWeightControl(by: Double($0) * step) },
                             onStepReps: spec.kind.isTimed || fixed ? nil : { delta in withAnimation(motion) { model.stepReps(by: delta) } })
            // El número en dorado cuando con lo que hay en la placa se rompe el récord.
            .environment(\.setNumberTint, model.recordPreview != nil ? CenitColor.Topic.record : nil)
    }

    // MARK: Cronómetro

    /// "Empezar" o "Parar", el objetivo de la serie y, si lleva peso, "con 32 kg" (se toca para la regla).
    private func stopwatchRow(_ spec: SetSpec) -> some View {
        let running = model.isStopwatchRunning
        let reached = running && (model.stopwatchSeconds ?? 0) >= (spec.seconds ?? .max)
        return HStack(spacing: CenitSpacing.item) {
            // Ícono en círculo, sin cápsula de texto.
            RoundIconButton(running ? Text("Parar") : Text("Empezar"), systemImage: running ? "stop.fill" : "play.fill",
                            size: .inRow) {
                withAnimation(motion) { running ? model.stopStopwatch() : model.startStopwatch() }
            }
            .accessibilityHint(running ? Text("Deja el tiempo listo para marcar la serie") : Text("Cuenta hacia arriba"))
            if let target = spec.seconds, target > 0 {
                let objective = Text("Objetivo \(SessionText.seconds(target))",
                                     comment: "Cronómetro de la serie por tiempo: el tiempo planeado")
                let elapsed = model.stopwatchSeconds
                let ratio = elapsed.map { "\(SessionText.clock(Double($0))) / \(SessionText.clock(Double(target)))" }
                (ratio.map { Text(verbatim: $0) } ?? objective)
                    .accessibilityLabel(objective)
                    .cenitFont(.meta, numeric: true)
                    .foregroundStyle(reached ? CenitColor.label : CenitColor.secondaryLabel)
                    .lineLimit(1)
                    .minimumScaleFactor(CenitShrink.standard)
            }
            Spacer(minLength: 0)
            if model.weighsTimed {
                let bodyweight = info?.isBodyweight ?? false
                Button { withAnimation(motion) { model.toggle(.weight) } } label: {
                    Text("con \(SessionText.mass(model.draftLoad, bodyweight: bodyweight))",
                         comment: "Serie por tiempo con peso: con 32 kg")
                        .foregroundStyle(CenitColor.label)
                        .cenitFont(.meta, weight: .semibold, numeric: true)
                        .lineLimit(1)
                        .frame(minHeight: CenitButtonHeight.minTapTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.cenitPress)
                .fixedSize()
                .disabled(running)
                .accessibilityHint(Text("Cambia el peso"))
            }
        }
    }

    private func editBar(_ editor: PlateEditor) -> some View {
        let timed = model.currentSpec?.kind.isTimed == true
        let before = model.editStart.flatMap { start in
            start.missing || timed || model.currentSpec == nil ? nil
                : FinText.performance(SetPerformance(weight: start.weight, reps: start.reps), bodyweight: info?.isBodyweight ?? false, pair: showsPair)
        }
        return SetLoadEditBar(editor: editor, isTimed: timed, before: before, motion: motion,
                              onUndo: { model.cancelEdit() }, onToggle: { model.toggle($0) })
    }

    // MARK: Regla de peso

    private var weightEditor: some View {
        let kind = model.weightControlKind
        let assisted = model.isBodyweightNow && model.bodyLoad == .assist
        return SetWeightRuler(kind: kind, assisted: assisted, selected: model.rulerWeight,
                              onSet: { model.setWeight($0) },
                              onNudge: { model.nudgeWeightControl(by: Double(assisted ? -$0 : $0) * kind.step) })
    }

    // MARK: Reps

    private var repsEditor: some View {
        SetRepsRow(reps: model.draftReps, range: info?.repRange, target: model.currentSpec?.reps) { model.setReps($0) }
    }

    // MARK: Teclado

    private var keypad: some View {
        let timed = model.currentSpec?.kind.isTimed == true
        let assisted = model.isBodyweightNow && model.bodyLoad == .assist
        // Por tiempo, de 5 en 5 segundos (T1-B).
        let step = timed ? Double(DoneSetEditor.secondsStep) : model.weightControlKind.step
        return SetKeypad(isTimed: timed, step: step,
                         onKey: { model.key($0, decimalSeparator: locale.decimalSeparator ?? ".") },
                         onNudge: { model.nudgeWeightControl(by: Double(assisted ? -$0 : $0) * step) },
                         onSameAsPrevious: model.hasPreviousSet ? { model.sameAsPrevious() } : nil)
    }
}

// MARK: - Esfuerzo

/// Un renglón de apoyo bajo el número: qué es, el dato y, a la derecha, lo que cambia. «La vez pasada» y «Récord posible»
/// usan el mismo, para que la tarjeta no brinque al pasar de uno a otro.
struct HintRow<Trailing: View>: View {
    let title: Text
    let value: Text
    var valueColor: Color = CenitColor.label
    var isBench = false
    var hasChevron = false
    @ViewBuilder let trailing: Trailing
    @Environment(\.dynamicTypeSize) private var typeSize

    func showingChevron() -> Self {
        var copy = self
        copy.hasChevron = true
        return copy
    }

    var body: some View {
        // Con letra de accesibilidad, lo que cambia baja a su propio renglón.
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: CenitSpacing.item))
            : AnyLayout(HStackLayout(spacing: CenitSpacing.group))
        layout {
            VStack(alignment: .leading, spacing: CenitSpacing.line) {
                title.cenitText(isBench ? .supporting : .meta, numeric: true)
                value.cenitFont(.bodyText, weight: .semibold, numeric: true).foregroundStyle(valueColor)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: CenitSpacing.item) {
                trailing
                if hasChevron { Image(systemName: "chevron.right").cenitIcon(.chevron).foregroundStyle(CenitColor.tertiaryLabel) }
            }
            .fixedSize()
        }
        .padding(.top, CenitSpacing.group)
        .frame(maxWidth: .infinity, minHeight: CenitButtonHeight.minTapTarget)
        // Una línea, no otra caja dentro de la tarjeta.
        .overlay(alignment: .top) { CenitSeparator() }
        .contentShape(Rectangle())
    }
}

/// «↑ Sube 2 kg» en lila, el color de tu fuerza; «Igual» y «Baja», en gris: el color solo celebra lo que sube.
struct ChangeLabel: View {
    let text: String
    let trend: SessionText.Trend

    var body: some View {
        let up = trend == .up
        HStack(spacing: CenitSpacing.inline) {
            if trend != .same { Image(systemName: up ? "arrow.up" : "arrow.down").cenitIcon(.chevron) }
            Text(verbatim: SessionText.keepingUnits(text)).cenitFont(.bodyText, weight: .semibold, numeric: true).contentTransition(.numericText())
        }
        .foregroundStyle(up ? CenitColor.Progress.strong.color : CenitColor.secondaryLabel)
    }
}

/// "Serie 2, ¿qué tan dura?": una fila corta debajo del reloj del descanso, con las cinco barras de intensidad.
struct EffortRow: View {
    let model: SessionModel
    let ref: SetRef

    var body: some View {
        let levels = EffortLevel.allCases
        let chosen = model.effort(of: ref)
        // Una sola pregunta, siempre igual, sobre la serie que acabas de hacer.
        let question = String(localized: "¿Qué tan dura estuvo?", comment: "La pregunta del esfuerzo de la serie que acabas de hacer")
        VStack(alignment: .leading, spacing: CenitSpacing.inline) {
            // Lo elegido se lee en palabras junto a la pregunta, no solo por las barras llenas (con todas las de la
            // izquierda llenas no se sabía cuál era); también después de que la placa se mueve sola.
            HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.item) {
                Text(question).cenitText(.supporting).fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let chosen {
                    Text(SessionText.effortName(chosen))
                        .cenitFont(.meta, weight: .bold)
                        .foregroundStyle(CenitColor.label)
                        .fixedSize()
                        .accessibilityIdentifier("session.effort.chosen")
                        .contentTransition(.opacity)
                }
            }
            EffortBars(labels: levels.map { Text(SessionText.effortName($0)) },
                       accessibilityLabels: levels.map { Text(SessionText.effortAccessibility($0)) },
                       selection: chosen.flatMap { levels.firstIndex(of: $0) }, compact: true) { index in
                model.setEffort(levels[index], for: ref)
            }
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        }
        .padding(.top, CenitSpacing.group)
        .overlay(alignment: .top) { CenitSeparator() }
    }
}

/// Un punto que falta se toca y abre la hoja con los tipos de serie y «Saltar esta serie».
struct SetKindTap: ViewModifier {
    let enabled: Bool
    let open: () -> Void

    func body(content: Content) -> some View {
        if enabled {
            Button(action: open) { content.contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .accessibilityHint(Text("Cambia su tipo o sáltala"))
        } else {
            content
        }
    }
}

/// La ficha del compañero indica su estado o el paso inmediato sin descanso.
struct SupersetPartnerLine: View {
    let model: SessionModel
    let exercise: SessionExercise

    let cue: String?

    var body: some View {
        let skipped = model.isBlockSkipped([exercise.id])
        let done = model.isBlockDone([exercise.id])
        let status = skipped ? String(localized: "Saltado hoy") :
            (done ? String(localized: "Hecho") : String(localized: "Pendiente"))
        Button { model.destination = .exerciseInfo(slot: exercise.id) } label: {
            Label {
                Text(verbatim: cue ?? "\(exercise.name) · \(status)")
                    .fixedSize(horizontal: false, vertical: true)
            } icon: { Image(systemName: done && !skipped ? "checkmark" : CenitSymbol.superset) }
                .labelStyle(PlateRowLabelStyle(iconOnly: false))
                .cenitText(.meta, numeric: true)
                .frame(maxWidth: .infinity, minHeight: CenitButtonHeight.minTapTarget, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.cenitPress)
        // Conserva el área de toque sin añadir espacio a la placa.
        .padding(.vertical, -CenitSpacing.group) // diseño: libre — el área de toque de 44 sobresale sin empujar el renglón
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text("Cómo se hace y tu evolución"))
        .accessibilityIdentifier("session.superset.partner")
    }
}


/// Los renglones chicos de la placa (descanso, nota, «Pendiente») ponen su ícono en una columna del mismo ancho, así los
/// textos empiezan parejos aunque un ícono sea más ancho que otro.
struct PlateRowLabelStyle: LabelStyle {
    var iconOnly: Bool
    @ScaledMetric(relativeTo: .footnote) private var iconColumn: CGFloat = 20
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: CenitSpacing.inline) {
            configuration.icon.frame(width: iconColumn)
            if !iconOnly { configuration.title }
        }
    }
}
