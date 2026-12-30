import SwiftUI
import CenitCore
import CenitDesign
import CenitInsights

// Las hojas de la sesión: el contenedor, el enrutador y las hojas cortas (salir, menú ···, nota y las pendientes). Las
// largas viven en su archivo: descanso, reemplazar, plan y agregar, editar una serie hecha.

/// La hoja de antes, ya sobre la receta `CenitSheetScreen` (margen 24, 40 desde la manija, 24 entre partes). Las hojas
/// de la sesión usan la receta directo; esta envoltura queda para las hojas de otras pantallas que todavía la llaman
/// (Ficha, Historial, Ajustes) y se borra cuando dejen de usarla.
struct SessionSheet<Content: View>: View {
    /// Detenciones: a la medida o solo alta (agregar ejercicio, que lleva el teclado).
    enum Fit { case content, large }

    var fit: Fit = .content
    /// El fondo: el del sistema en la sesión; blanco o gris elevado (`CenitColor.sheet`) en Editar rutina.
    var background: Color = CenitColor.background
    @ViewBuilder var content: Content

    var body: some View {
        CenitSheetScreen(fit: fit == .large ? .large : .content, background: background) { content }
    }

    /// Ancho de lectura de una hoja en tamaño regular (lo usa Nuevo ejercicio).
    static var regularWidth: CGFloat { CenitSheetScreen<EmptyView, EmptyView, EmptyView>.regularWidth }
}

/// Lo que se presenta para cada destino.
struct SessionDestinationView: View {
    let destination: SessionDestination
    @Bindable var model: SessionModel
    var onFinish: () -> Void
    var onDiscard: () -> Void

    var body: some View {
        Group {
            switch destination {
            case .exit: ExitSheet(model: model, onFinish: onFinish, onDiscard: onDiscard)
            case .plan: PlanSheet(model: model)
            case .addExercise: AddExerciseSheet(model: model)
            case .rest(let ref): RestSheet(model: model, ref: ref)
            case .note(let slot): NoteSheet(model: model, slot: slot)
            case .exerciseMenu(let slot): ExerciseMenuSheet(model: model, slot: slot)
            case .replace(let slot): ReplaceSheet(model: model, slot: slot)
            case .editDoneSet(let ref): EditDoneSetSheet(model: model, ref: ref)
            case .exerciseInfo(let slot): SessionFichaSheet(model: model, slot: slot)
            case .editExercise(let slot): ExerciseFormView(target: .edit(model.session.exercise(slot)?.exerciseID ?? slot))
            case .why(let slot): WhySheet(model: model, slot: slot)
            case .plates: PlatesSheet(model: model)
            case .setKind(let ref):
                SetKindSheet(subtitle: Text("Serie \(model.setNumber(ref)) · solo hoy"), kinds: SessionModel.sessionKinds,
                             selected: model.session.spec(ref)?.kind ?? .normal,
                             onSkip: model.nextSkippable(in: ref.slot) == nil ? nil : { model.skip(ref) }) { model.setKind($0, for: ref) }
            }
        }
        .trainingType(model.type)
    }
}

// MARK: - Salir

/// La X: pausar, terminar y guardar, o descartar (con confirmación).
struct ExitSheet: View {
    let model: SessionModel
    var onFinish: () -> Void
    var onDiscard: () -> Void
    /// Desde Inicio, «Seguir entrenando» abre la sesión; dentro de ella basta con cerrar la hoja.
    var onContinue: () -> Void = {}

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// La pregunta antes de descartar, en la misma hoja (pedido: una hoja de Cénit, no el diálogo del sistema). "Conservar
    /// la sesión" vuelve a las opciones: el que cancela dice qué conservas. Sin series no hay nada que conservar y se queda
    /// "Seguir entrenando".
    @State private var confirming: Confirmation?

    enum Confirmation { case discard, empty }

    var body: some View {
        Group {
            switch confirming {
            case .discard:
                CenitConfirmSheet(title: Text("¿Descartar la sesión?"), message: Text(Self.discardMessage(model.progress.done)),
                                  confirm: Text("Descartar"), cancel: Text("Conservar la sesión"), inPlace: true,
                                  onConfirm: discard, onCancel: back)
            case .empty:
                CenitConfirmSheet(title: Text("No registraste series"),
                                  message: Text("Un entrenamiento sin series no cuenta para tu semana ni se guarda en Salud."),
                                  confirm: Text("Descartar"), cancel: Text("Seguir entrenando"), inPlace: true,
                                  onConfirm: discard, onCancel: back)
            case nil:
                options
            }
        }
        .animation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion), value: confirming)
        #if DEBUG
        // `-cenitScreen ses-salir -cenitSalir descartar` (capturas): la pregunta ya abierta.
        .onAppear { if LaunchFlags.string("cenitSalir") == "descartar" { confirming = .discard } }
        #endif
    }

    private var options: some View {
        CenitSheetScreen(Text(model.session.routineName),
                         subtitle: Text("\(SessionText.clock(model.elapsed)) · \(model.progress.done) de \(model.progress.total) series"),
                         background: CenitColor.background) {
            SeparatedRows {
                if model.isPaused {
                    ActionRow(systemImage: "play.fill", title: Text("Reanudar"), subtitle: Text("El tiempo y el descanso siguen")) {
                        model.resume(); dismiss.closingKeyboard()
                    }
                } else {
                    ActionRow(systemImage: CenitSymbol.pause, title: Text("Pausar"), subtitle: Text("El tiempo y el descanso se detienen")) {
                        model.pause(); dismiss.closingKeyboard()
                    }
                }
                ActionRow(systemImage: "flag", title: model.hasLoggedSets ? Text("Revisar y terminar") : Text("Terminar sesión"), subtitle: Text(unfinishedDescription)) {
                    // Sin ninguna serie no hay entrenamiento que guardar: se pregunta si se descarta.
                    if model.hasLoggedSets { dismiss.closingKeyboard(); onFinish() } else { confirming = .empty }
                }
                ActionRow(systemImage: "trash", title: Text("Descartar la sesión"), subtitle: Text("No se guarda nada"),
                          role: .destructive) {
                    confirming = model.hasLoggedSets ? .discard : .empty
                }
            }
            .padding(.top, -CenitSpacing.item) // diseño: libre — la primera fila trae su relleno de 12: se acerca al título como en el diseño
        } footer: {
            Button { dismiss.closingKeyboard(); onContinue() } label: { Text(model.isPaused ? "Volver a la sesión" : "Seguir entrenando") }
                .buttonStyle(.cenitCapsule(.primary, size: .primary, fullWidth: true))
        }
    }

    private var unfinishedDescription: String {
        let count = model.pendingWorkCount
        let pending = count == 1 ? String(localized: "Queda una serie de trabajo pendiente")
            : String(localized: "Quedan \(count) series de trabajo pendientes")
        let sides = model.session.exercises.compactMap { exercise -> String? in
            guard let side = model.pendingSide(in: exercise.id) else { return nil }
            return side == .right ? String(localized: "\(exercise.name) · pendiente el lado derecho")
                : String(localized: "\(exercise.name) · pendiente el lado izquierdo")
        }
        let lines = (count > 0 ? [pending] : []) + sides
        return lines.isEmpty ? String(localized: "Lo que falta queda como no hecho") : lines.joined(separator: "\n")
    }

    private func discard() {
        dismiss.closingKeyboard()
        onDiscard()
    }

    private func back() { confirming = nil }

    /// "Se borran las 7 series de hoy. No se puede deshacer."
    static func discardMessage(_ sets: Int) -> String {
        sets == 1 ? String(localized: "Se borra la serie de hoy. No se puede deshacer.")
            : String(localized: "Se borran las \(sets) series de hoy. No se puede deshacer.",
                     comment: "Descartar la sesión: Se borran las 7 series de hoy. No se puede deshacer.")
    }
}

// MARK: - Menú del ejercicio

/// El menú ···: tres acciones grandes —cambiar por otro, hacer otro ahora, ver cómo se hace— y abajo, en chico, «Más»: +
/// serie, nota, descanso y quitar (en rojo). Lo demás que ya había (saltar, tipo de serie, superserie, orden, editar) sigue
/// en «Más opciones».
struct ExerciseMenuSheet: View {
    let model: SessionModel
    let slot: String

    @Environment(\.dismiss) private var dismiss
    /// «Hacer otro ahora» enseña aquí mismo los pendientes para elegir uno.
    @State private var choosingOther = false
    @Environment(\.accessibilityReduceMotion) private var reduceMenuMotion
    @State private var showsMore = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        CenitSheetScreen(background: CenitColor.background) {
            if let exercise = model.session.exercise(slot) {
                let info = model.info(for: exercise)
                HStack(spacing: CenitSpacing.rowInset) {
                    ExerciseThumb(size: .list, key: exercise.exerciseID, name: exercise.name)
                    VStack(alignment: .leading, spacing: CenitSpacing.line) {
                        // El título de la hoja, con el rol de título de hoja como las demás.
                        Text(exercise.name).cenitText(.sectionTitle).accessibilityAddTraits(.isHeader)
                        let line = subtitle(info)
                        if !line.isEmpty { TrainingSummaryText(line).cenitText(.supporting) }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
                if !exercise.sets.isEmpty {
                    VStack(alignment: .leading, spacing: CenitSpacing.item) {
                        Text("Series").cenitText(.meta).accessibilityAddTraits(.isHeader)
                        CenitCarousel {
                            SessionSetStrip(model: model, exercise: exercise,
                                            motion: CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMenuMotion))
                        }
                        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
                    }
                }
                if model.nextSkippable(in: slot) != nil {
                    pendingActions
                }
            }
        }
    }

    @ViewBuilder private var pendingActions: some View {
        SeparatedRows {
            ActionRow(systemImage: CenitSymbol.replace, title: Text("Cambiar por otro"),
                      subtitle: Text("El que quieras, solo hoy o siempre")) {
                model.destination = .replace(slot: slot)
            }
            // Empezar otro sin acabar el de ahora (la máquina se liberó); lo que falte vuelve después.
            if model.canDoNow(slot) {
                ActionRow(systemImage: "arrow.turn.down.right", title: Text("Hacer este ahora"),
                          subtitle: Text("Lo que te falta del otro se queda para después")) {
                    dismiss.closingKeyboard()
                    model.doNow(slot)
                }
            } else if !model.otherPending(than: slot).isEmpty {
                ActionRow(systemImage: "arrow.turn.down.right", title: Text("Hacer otro ahora"),
                          subtitle: Text("Vuelves a este después")) {
                    withAnimation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMenuMotion)) { choosingOther.toggle() }
                }
                if choosingOther {
                    ForEach(model.otherPending(than: slot), id: \.self) { other in
                        if let ex = model.session.exercise(other) {
                            DoNowRow(exercise: ex, detail: model.pendingSummary(other, withLoad: false)) {
                                model.doNow(other)
                                model.destination = nil
                                dismiss.closingKeyboard()
                            }
                        }
                    }
                }
            }
            ActionRow(systemImage: "info.circle", title: Text("Ver cómo se hace"), subtitle: Text("Video, animación y tu evolución")) {
                model.destination = .exerciseInfo(slot: slot)
            }
        }
        VStack(alignment: .leading, spacing: CenitSpacing.item) {
            Text("Más").cenitText(.meta).accessibilityAddTraits(.isHeader)
            // Dos por renglón, del mismo ancho: en una sola fila no cabían y bajaban una por una.
            LazyVGrid(columns: typeSize.isAccessibilitySize ? [GridItem(.flexible())]
                      : [GridItem(.flexible(), spacing: CenitSpacing.item), GridItem(.flexible())],
                      spacing: CenitSpacing.item) { smallActions }
            Button {
                withAnimation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMenuMotion)) { showsMore.toggle() }
            } label: {
                Label(showsMore ? "Menos opciones" : "Más opciones", systemImage: showsMore ? "chevron.up" : "chevron.down")
                    .cenitText(.meta)
                    .frame(minHeight: CenitButtonHeight.minTapTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.cenitPress)
            // Pegadas a su botón: como bloque aparte de la hoja quedaba un hueco entre «Menos opciones» y la primera.
            if showsMore {
                moreRows.padding(.top, -CenitSpacing.s) // diseño: libre — el botón ya trae su aire para tocarse
            }
        }
    }

    /// «+ serie · Nota · Descanso · Quitar», en chico.
    @ViewBuilder private var smallActions: some View {
        Button { model.addSet(to: slot); dismiss.closingKeyboard() } label: { Label("Serie", systemImage: "plus") }
            .buttonStyle(.cenitCapsule(.secondary, size: .compact, fullWidth: true))
            .accessibilityLabel(Text("Agregar una serie"))
        Button { model.destination = .note(slot: slot) } label: { Label("Nota", systemImage: "note.text") }
            .buttonStyle(.cenitCapsule(.secondary, size: .compact, fullWidth: true))
        if let ref = model.current?.slot == slot ? model.current : model.nextSkippable(in: slot) {
            Button { model.destination = .rest(ref) } label: { Label("Descanso", systemImage: "timer") }
                .buttonStyle(.cenitCapsule(.secondary, size: .compact, fullWidth: true))
        }
        Button { dismiss.closingKeyboard(); model.removeExercise(slot) } label: { Label("Quitar", systemImage: "trash") }
            .buttonStyle(.cenitCapsule(.destructive, size: .compact, fullWidth: true))
            .accessibilityLabel(Text("Quitar de esta sesión"))
    }

    /// Lo de antes que no cabe en lo grande: saltar, tipo de serie, superserie, orden y editar.
    private var moreRows: some View {
        SeparatedRows {
            // Saltar una serie sin quitar el ejercicio (la máquina ocupada, una molestia).
            if let skippable = model.nextSkippable(in: slot) {
                ActionRow(systemImage: "forward.end", title: Text("Saltar esta serie"),
                          subtitle: Text("Serie \(model.setNumber(skippable)) · puedes deshacerlo")) {
                    dismiss.closingKeyboard()
                    model.skip(skippable)
                }
            }
            // SK: pasa al siguiente; queda "Saltado hoy" y se deshace.
            if model.canSkipExercise(slot) {
                ActionRow(systemImage: "forward", title: Text("Saltar este ejercicio"),
                          subtitle: Text("Pasa al siguiente · puedes deshacerlo")) {
                    dismiss.closingKeyboard()
                    model.skipWholeExercise(slot)
                }
            }
            // El tipo de la serie que toca de este ejercicio, solo hoy.
            if let ref = model.nextSkippable(in: slot), let kind = model.session.spec(ref)?.kind {
                ActionRow(systemImage: "square.stack.3d.up", title: Text("Tipo de la serie \(model.setNumber(ref))"),
                          subtitle: Text("\(RoutineDraft.kindName(kind)) · solo hoy")) {
                    model.destination = .setKind(ref)
                }
            }
            // SK: superserie con el que sigue, solo en esta sesión.
            if let next = model.nextExerciseName(after: slot) {
                ActionRow(systemImage: CenitSymbol.superset, title: Text("Superserie con el siguiente"),
                          subtitle: Text("\(next) · solo hoy")) {
                    dismiss.closingKeyboard()
                    model.supersetWithNext(slot)
                }
            }
            ActionRow(systemImage: "arrow.up.arrow.down", title: Text("Cambiar el orden"),
                      subtitle: Text("Mueve este ejercicio en la sesión")) {
                dismiss.closingKeyboard()
                model.isReordering = true
            }
            ActionRow(systemImage: "pencil", title: Text("Editar el ejercicio"), subtitle: Text("Nombre, equipo y notas")) {
                model.destination = .editExercise(slot: slot)
            }
        }
    }

    /// "Mancuernas · banco en la muesca 3".
    private func subtitle(_ info: ExerciseInfo?) -> String {
        [info?.equipment, info?.note].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }
}

struct SessionEditClose: View {
    let changed: Bool
    @Environment(\.dismiss) private var dismiss
    @State private var confirming = false

    var body: some View {
        HoySheetClose {
            if changed { confirming = true } else { dismiss.closingKeyboard() }
        }
        .cenitConfirm(isPresented: $confirming, title: Text("¿Descartar los cambios?"),
                      confirm: Text("Descartar"), cancel: Text("Seguir editando")) { dismiss.closingKeyboard() }
    }
}

// MARK: - Nota

/// La nota fijada del ejercicio (en la rutina, se ve cada vez) y las notas rápidas de hoy (en las series de hoy).
///
/// Las notas rápidas salen de lo que pasó en la serie y del ejercicio (`CenitInsights`): primero la plantilla, y si el
/// modelo del teléfono propone otras, entran con un fundido. Las que ya se eligieron hoy siempre se ven.
struct NoteSheet: View {
    let model: SessionModel
    let slot: String

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pinned = ""
    @State private var initialPinned = ""
    @State private var initialToday = TodayNoteParts(free: "", quick: [])

    private var changed: Bool {
        pinned != initialPinned || free != initialToday.free || today != Set(initialToday.quick)
    }

    @State private var today: Set<String> = []
    /// Lo que escribes «solo de hoy», arriba de las notas sugeridas.
    @State private var free = ""
    @State private var loaded = false
    @State private var suggestions: [String]
    @FocusState private var editing: Bool
    @FocusState private var writingToday: Bool

    /// El campo de la nota fijada: cabe una nota de tres renglones sin crecer.
    private static let noteHeight: CGFloat = 120

    init(model: SessionModel, slot: String) {
        self.model = model
        self.slot = slot
        let input = model.notesInsight(for: slot)
        _suggestions = State(initialValue: model.insights.cachedQuickNotes(input) ?? model.insights.quickNotesTemplate(input))
    }

    /// Las elegidas hoy que ya no están entre las sugerencias, y luego las sugerencias.
    private var quickNotes: [String] {
        let kept = today.filter { !suggestions.contains($0) }.sorted()
        return kept + suggestions
    }

    var body: some View {
        CenitSheetScreen(Text("Nota"), subtitle: Text(model.session.exercise(slot)?.name ?? ""),
                         background: CenitColor.background, pinned: true) {
            SessionEditClose(changed: changed)
        } content: {
            VStack(alignment: .leading, spacing: CenitSpacing.item) {
                Text("Fijada a este ejercicio, la ves cada vez")
                    .cenitText(.meta)
                TextField(text: $pinned, prompt: Text("Escribe algo para la próxima vez"), axis: .vertical) {
                    Text("Nota fijada")
                }
                .lineLimit(3...8)
                .cenitFont(.bodyText)
                .focused($editing)
                .padding(CenitSpacing.cardPadding)
                .frame(minHeight: Self.noteHeight, alignment: .topLeading)
                .background(CenitColor.card, in: RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
            }
            // A 0: cada fila trae su relleno de 12, así el campo queda a la misma distancia de su lista que la etiqueta de arriba.
            VStack(alignment: .leading, spacing: 0) {
                Text("Solo de hoy")
                    .cenitText(.meta)
                // Lo que solo tú sabes («me dolió el codo en la 3») casi nunca está entre las sugeridas.
                TextField(text: $free, prompt: Text("Escribe cómo te fue hoy"), axis: .vertical) {
                    Text("Nota de hoy")
                }
                .lineLimit(1...6)
                .cenitFont(.bodyText)
                .focused($writingToday)
                .padding(CenitSpacing.cardPadding)
                .frame(minHeight: CenitButtonHeight.minTapTarget, alignment: .leading)
                .background(CenitColor.card, in: RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
                .padding(.top, CenitSpacing.item)
                SeparatedRows {
                    ForEach(quickNotes, id: \.self) { note in
                        Button {
                            if today.contains(note) { today.remove(note) } else { today.insert(note) }
                        } label: {
                            // La casilla siempre visible: sin ella, las notas parecían texto y no algo que se toca.
                            HStack(spacing: CenitSpacing.group) {
                                Text(note).cenitFont(.bodyText).frame(maxWidth: .infinity, alignment: .leading)
                                CheckMark(isOn: today.contains(note)).accessibilityHidden(true)
                            }
                            .frame(minHeight: CenitButtonHeight.minTapTarget)
                            .cenitListRow()
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(today.contains(note) ? [.isButton, .isSelected] : .isButton)
                    }
                }
            }
        } footer: {
            Button {
                let ordered = quickNotes.filter { today.contains($0) }
                model.saveNote(slot: slot, pinned: pinned == initialPinned ? nil : pinned,
                               today: ordered.isEmpty ? nil : ordered.joined(separator: TodayNoteParts.separator), free: free)
                dismiss.closingKeyboard()
            } label: { Text("Guardar") }
                .buttonStyle(.cenitCapsule(.primary, size: .primary, fullWidth: true))
        }
        .interactiveDismissDisabled(changed)
        .onAppear {
            guard !loaded, let exercise = model.session.exercise(slot) else { return }
            loaded = true
            initialPinned = model.info(for: exercise)?.note ?? ""
            pinned = initialPinned
            let parts = model.todayNoteParts[slot] ?? TodayNoteParts(combined: model.todayNote(slot: slot), known: suggestions)
            initialToday = parts
            today = Set(parts.quick)
            free = parts.free
        }
        .task {
            let refined = await model.insights.quickNotes(model.notesInsight(for: slot))
            guard refined != suggestions else { return }
            withAnimation(InsightMotion.reveal(reduceMotion: reduceMotion)) { suggestions = refined }
        }
    }
}
