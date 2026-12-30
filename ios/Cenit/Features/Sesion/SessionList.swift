import SwiftUI
import CenitCore
import CenitDesign

/// La lista de la sesión: filas plegadas y, en el bloque actual, la placa.
struct SessionList: View {
    static let plateID = "placa"
    /// El final del editor (teclado, regla o reps): al abrirlo, la lista sube hasta aquí y no hasta el final de la placa,
    /// así el nombre del ejercicio no se esconde bajo la cabecera.
    static let editorEndID = "fin-del-editor"

    let model: SessionModel
    var motion: Animation?
    /// Si la placa se ve completa en pantalla (para desplazar la lista hacia ella cuando cambia de ejercicio).
    var onPlateVisibility: (Bool) -> Void = { _ in }
    var onPlateHeight: (CGFloat) -> Void = { _ in }
    var onAfterPlate: (String, CGFloat) -> Void = { _, _ in }
    /// Si bajaste la lista: entonces todo se ve, aunque quede a medias.
    var scrolled = false
    @State private var afterPlateWhole = true

    var body: some View {
        let blocks = model.session.blocks
        let current = model.currentBlock
        let next = Self.nextSlot(in: model.session, current: current)
        if model.isReordering {
            reordering(blocks: blocks, next: next)
        } else {
            list(blocks: blocks, current: current, next: current?.count == 1 ? next : nil)
        }
    }

    /// Al salir del bloque, el motor retoma primero lo pospuesto y luego el orden de series.
    static func nextSlot(in session: WorkoutSession, current: [String]?) -> String? {
        guard let current else { return nil }
        return session.waiting.first { !current.contains($0) }
            ?? session.steps.first { !current.contains($0.slot) && session.status(of: $0) == .pending }?.slot
    }

    private func reordering(blocks: [[String]], next: String?) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            HStack {
                Text("Arrastra o usa las flechas para cambiar el orden")
                    .cenitText(.supporting)
                Spacer(minLength: CenitSpacing.item)
            }
            .padding(.horizontal, CenitSpacing.inline)
            ReorderStack(items: blocks, lifted: model.liftedBlock, onMove: { model.moveBlock(at: $0, to: $1) }) { block, lifted in
                let index = blocks.firstIndex(of: block) ?? 0
                HStack(spacing: CenitSpacing.inline) {
                    VStack(spacing: 0) {
                        ForEach(block, id: \.self) { slot in
                            if let exercise = model.session.exercise(slot) {
                                FoldedRow(model: model, exercise: exercise,
                                          state: rowState(slot: slot, next: next),
                                          showsHandle: true)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                    HStack(spacing: CenitSpacing.inline) {
                        RoundIconButton(Text("Subir"), systemImage: "arrow.up") { model.moveBlock(block, by: -1) }
                            .disabled(index == blocks.startIndex)
                        RoundIconButton(Text("Bajar"), systemImage: "arrow.down") { model.moveBlock(block, by: 1) }
                            .disabled(index == blocks.count - 1)
                    }
                }
                .reorderLift(lifted)
                .accessibilityElement(children: .contain)
                .accessibilityActions {
                    if index > 0 { Button("Subir") { model.moveBlock(block, by: -1) } }
                    if index < blocks.count - 1 { Button("Bajar") { model.moveBlock(block, by: 1) } }
                }
            }
        }
    }

    private func list(blocks: [[String]], current: [String]?, next: String?) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(blocks, id: \.self) { block in
                if block == current {
                    SessionPlate(model: model, block: block, motion: motion)
                        .padding(.horizontal, -CenitSpacing.inline) // diseño: libre — la placa sobresale 4 de la columna de la lista, como en el diseño
                        .padding(.vertical, CenitSpacing.group)
                        .id(Self.plateID)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { onPlateHeight($0) }
                        .onScrollVisibilityChange(threshold: 0.95, onPlateVisibility)
                        .transition(.opacity)
                } else {
                    ForEach(block, id: \.self) { slot in
                        if let exercise = model.session.exercise(slot) {
                            let hidden = !scrolled && slot == afterPlateSlot(blocks) && !afterPlateWhole
                            FoldedRow(model: model, exercise: exercise,
                                      state: rowState(slot: slot, next: next))
                                // El renglón se puede buscar para dejarlo a la vista sobre el aviso de deshacer.
                                .id(slot)
                                // El que sigue justo bajo la tarjeta se ve entero o nada; a medias bajo «Hecha» parecía
                                // roto. En cuanto bajas la lista, aparece (si no, al bajar faltaba un rato).
                                .opacity(hidden ? 0 : 1)
                                .allowsHitTesting(!hidden)
                                .accessibilityHidden(hidden)
                                .onScrollVisibilityChange(threshold: 0.98) { whole in
                                    if slot == afterPlateSlot(blocks) { withAnimation(motion) { afterPlateWhole = whole } }
                                }
                                // Y avisa su alto, para bajar la lista y mostrarlo cuando cabe con la tarjeta.
                                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                                    if slot == afterPlateSlot(blocks) { onAfterPlate(slot, height) }
                                }
                            if let prompt = model.effortPrompt, prompt.slot == slot, model.currentBlock?.contains(slot) != true {
                                EffortRow(model: model, ref: prompt)
                                    .padding(.horizontal, CenitSpacing.inline)
                                    .padding(.bottom, CenitSpacing.group)
                                    .transition(.opacity)
                            }
                        }
                    }
                }
            }
        }
    }

    /// El primer renglón que queda justo bajo la tarjeta, en el orden de la lista.
    private func afterPlateSlot(_ blocks: [[String]]) -> String? {
        guard let current = model.currentBlock, let i = blocks.firstIndex(of: current), i + 1 < blocks.count else { return nil }
        return blocks[i + 1].first
    }

    private func rowState(slot: String, next: String?) -> FoldedRow.State {
        if model.isBlockSkipped([slot]) { return .skipped }
        if model.isBlockDone([slot]) { return .done }
        if model.currentBlock?.contains(slot) == true { return .current }
        return slot == next ? .next : .later
    }
}

/// Una fila plegada: imagen, nombre, "Sigue · 3 × 15 · 12 kg" y los puntos chicos de sus series.
struct FoldedRow: View {
    enum State { case done, current, next, later, skipped }

    let model: SessionModel
    let exercise: SessionExercise
    let state: State
    /// En "Cambiar el orden" lleva el asa antes de los puntos.
    var showsHandle = false

    private var info: ExerciseInfo? { model.info(for: exercise) }

    /// Cuánto se atenúa la letra de la fila. Lo ya hecho o saltado no se atenúa: va en gris y con su señal.
    static func textDim(_ state: State) -> Double { state == .later ? 0.62 : 1 }

    static func nameInk(_ state: State) -> DynamicHex {
        isPast(state) ? CenitColor.Hex.secondaryLabel : CenitColor.Hex.label
    }

    private static func isPast(_ state: State) -> Bool { state == .done || state == .skipped }

    /// La figura sí se atenúa en lo pasado: es un dibujo, no se lee.
    private var figureDim: Double {
        switch state {
        case .done: 0.4
        case .skipped: 0.35
        case .next, .current: 1
        case .later: 0.62
        }
    }

    private var canReviewSets: Bool {
        state == .done && !showsHandle && !model.isReordering && !model.isPaused
    }

    private var hasRecord: Bool {
        model.session.records.contains { $0.ref.slot == exercise.id }
    }

    var body: some View {
        // HN: sin botón ni flecha; la fila se ve como siempre, con los puntos vacíos de sus series, y tocarla lo pasa a la
        // tarjeta (el aviso lo deshace).
        HStack(spacing: CenitSpacing.group) {
            if !showsHandle { figure }
            details
        }
        .padding(.horizontal, CenitSpacing.inline)
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private var details: some View {
        let row = HStack(spacing: CenitSpacing.group) {
            text(oneLine: false)
            if showsHandle {
                Image(systemName: "equal")
                    .cenitIcon(.inButton)
                    .foregroundStyle(CenitColor.secondaryLabel)
                    .accessibilityHidden(true)
            } else {
                SetDotStrip(model: model, exercise: exercise).opacity(Self.textDim(state))
            }
        }
        .cenitListRow()
        .accessibilityElement(children: .combine)
        if showsDoNow || canReviewSets {
            row.contentShape(Rectangle())
                .onTapGesture {
                    if showsDoNow { doNow() }
                    else { model.destination = .exerciseMenu(slot: exercise.id) }
                }
                .accessibilityAddTraits(.isButton)
                .accessibilityAction {
                    if showsDoNow { doNow() }
                    else { model.destination = .exerciseMenu(slot: exercise.id) }
                }
                .accessibilityHint(showsDoNow ? Text("Hacer \(exercise.name) ahora") : Text("Revisar las series"))
                .accessibilityIdentifier(showsDoNow ? "session.doNow.\(exercise.id)" : "session.row.\(exercise.id)")
        } else {
            row.accessibilityIdentifier("session.row.\(exercise.id)")
        }
    }

    private func doNow() {
        withAnimation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)) { model.doNow(exercise.id, undoable: true) }
    }

    private var figure: some View {
        Button { model.destination = .exerciseInfo(slot: exercise.id) } label: {
            ExerciseThumb(size: .row, key: exercise.exerciseID, name: exercise.name)
                .opacity(figureDim)
                .cenitTouchTarget(ExerciseImage.Size.row.diameter)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Cómo se hace \(exercise.name) y tu evolución"))
    }

    private func text(oneLine: Bool) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.line) {
            Text(exercise.name)
                .cenitFont(.bodyText, weight: state == .next ? .semibold : .regular)
                .cenitExerciseName()
                .foregroundStyle(Color(dynamic: Self.nameInk(state)))
                .lineLimit(oneLine ? 1 : nil)
            HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.inline) {
                if state == .done {
                    Image(systemName: "checkmark")
                        .cenitIcon(.chevron)
                        .foregroundStyle(CenitColor.secondaryLabel)
                        .accessibilityLabel(Text("Hecho"))
                }
                adaptiveSubtitle
                    .cenitText(.meta, numeric: true)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .fixedSize(horizontal: oneLine, vertical: false)
        .frame(maxWidth: .infinity, alignment: .leading)
        .opacity(Self.textDim(state))
    }


    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Cualquier pendiente se toca para hacerlo ya, en la serie, en el descanso y entre dos ejercicios; no al ordenar ni en
    /// pausa.
    var showsDoNow: Bool {
        Self.showsDoNow(state: state, canDoNow: model.canDoNow(exercise.id), reordering: showsHandle || model.isReordering,
                        paused: model.isPaused)
    }

    static func showsDoNow(state: State, canDoNow: Bool, reordering: Bool, paused: Bool) -> Bool {
        (state == .next || state == .later) && canDoNow && !reordering && !paused
    }

    @ViewBuilder private var adaptiveSubtitle: some View {
        let line = subtitle
        if state == .done, hasRecord, let separator = line.range(of: " · ", options: .backwards),
           line.runs.contains(where: { $0.inlinePresentationIntent?.contains(.stronglyEmphasized) == true }) {
            ViewThatFits(in: .horizontal) {
                Text(line).fixedSize()
                VStack(alignment: .leading, spacing: CenitSpacing.line) {
                    Text(AttributedString(line[..<separator.lowerBound]))
                    Text("Récord").fontWeight(.semibold).foregroundStyle(CenitColor.Topic.record)
                }
            }
        } else if info?.isFirstTime == true, state != .done, state != .skipped,
                  let separator = line.range(of: " · ", options: .backwards),
                  line.characters.contains("×") {
            ViewThatFits(in: .horizontal) {
                Text(line).fixedSize()
                VStack(alignment: .leading, spacing: CenitSpacing.line) {
                    Text(AttributedString(line[..<separator.lowerBound]))
                    Text(AttributedString(line[separator.upperBound...]))
                }
            }
        } else {
            Text(line)
        }
    }

    private var subtitle: AttributedString {
        var line = SessionText.foldedSubtitle(exercise: exercise, info: info, done: state == .done,
                                              skipped: state == .skipped, record: hasRecord)
        // El récord es dorado en toda la app, nunca el color de la rutina ni el gris de la fila.
        for run in line.runs where run.inlinePresentationIntent?.contains(.stronglyEmphasized) == true {
            line[run.range].foregroundColor = CenitColor.Topic.record
        }
        guard state == .next else { return line }
        var lead = AttributedString(localized: "**Sigue** · \(String(line.characters))")
        for run in lead.runs where run.inlinePresentationIntent?.contains(.stronglyEmphasized) == true {
            lead[run.range].foregroundColor = CenitColor.label
        }
        return lead
    }
}

/// Los puntos chicos de las series de un ejercicio (fila plegada).
struct SetDotStrip: View {
    let model: SessionModel
    let exercise: SessionExercise

    var body: some View {
        SessionDotRows(count: exercise.sets.count) { index in
            SessionDot(model: model, ref: SetRef(slot: exercise.id, index: index), size: .small)
        }
    }
}

/// Seis marcas caben junto al nombre en el Duo cerrado. Las demás siguen abajo.
struct SessionDotRows<Dot: View>: View {
    let count: Int
    @ViewBuilder let dot: (Int) -> Dot

    var body: some View {
        let columns = 6
        VStack(alignment: .leading, spacing: SetDot.slotSpacing) {
            ForEach(Array(stride(from: 0, to: count, by: columns)), id: \.self) { start in
                HStack(spacing: SetDot.slotSpacing) {
                    ForEach(start..<min(start + columns, count), id: \.self) { index in
                        dot(index).frame(width: SetDot.slot(.small), height: SetDot.slot(.small))
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// El punto de una serie con su estado y su tipo.
struct SessionDot: View {
    let model: SessionModel
    let ref: SetRef
    var size: SetDot.Size

    var body: some View {
        let spec = model.session.spec(ref)
        let status: SetDot.Status = switch model.session.status(of: ref) {
        case .done: .done
        case .current: .now
        case .pending: .pending
        case .skipped: .skipped
        }
        let isRecord = model.session.records.contains { $0.ref == ref }
        SetDot(status, kind: spec.map(Self.kind) ?? .normal, isRecord: isRecord, size: size)
    }

    static func kind(_ spec: SetSpec) -> SetDot.Kind {
        switch spec.kind {
        case .warmup: .warmup
        case .drop: .drop
        case .failure, .amrap: .failure
        case .unilateral: .perSide
        case .timed: .timed
        case .normal, .restPause, .myoReps, .cluster, .emom: .normal
        }
    }
}
