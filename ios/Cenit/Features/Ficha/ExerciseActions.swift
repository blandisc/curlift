import SwiftUI
import SwiftData
import CenitCore
import CenitDesign

// El menú ··· de un ejercicio fuera de la sesión (Ficha v3: cuatro opciones) y lo que abre: agregar a una rutina,
// editar el ejercicio (Nuevo ejercicio en modo edición), compartir y ocultar de la biblioteca con deshacer.
// Lo usan la Ficha (···) y la Biblioteca (deslizar → Agregar o Más, y mantener presionado).

/// Lo que se abre encima: una hoja a la vez (el menú cambia a la de agregar sin cerrar y abrir a mano).
enum ExerciseActionSheet: Identifiable, Hashable {
    case menu(String)
    case addToRoutine(String)
    case note(String)

    var id: String {
        switch self {
        case .menu(let key): "menu-\(key)"
        case .addToRoutine(let key): "add-\(key)"
        case .note(let key): "note-\(key)"
        }
    }
}

/// Crear o editar un ejercicio.
enum ExerciseFormTarget: Identifiable, Hashable {
    /// Nuevo, con el nombre escrito (o vacío).
    case create(name: String)
    case edit(String)

    var id: String {
        switch self {
        case .create(let name): "create-\(name)"
        case .edit(let key): "edit-\(key)"
        }
    }
}

/// Las hojas, el formulario y el aviso con deshacer de un lugar (la Ficha o la Biblioteca).
@MainActor
@Observable
final class ExerciseActions {
    struct Notice: Identifiable {
        let id = UUID()
        var message: String
        var undo: (() -> Void)?
    }

    var sheet: ExerciseActionSheet?
    var form: ExerciseFormTarget?
    var notice: Notice?
    /// Lo que sigue cuando la hoja termina de cerrarse (abrir el formulario o volver a la sesión).
    var afterDismiss: (() -> Void)?

    func show(_ message: String, undo: (() -> Void)? = nil) {
        notice = Notice(message: message, undo: undo)
    }

    func createRoutine(with key: String, in app: AppModel) {
        dismiss { app.routineEditor = .newWithExercise(key) }
    }

    /// Cierra la hoja y, ya cerrada, hace `then`.
    func dismiss(then: @escaping () -> Void) {
        afterDismiss = then
        sheet = nil
    }
}

extension View {
    /// Monta las hojas del menú ··· de un ejercicio, el formulario y el aviso con deshacer.
    /// - Parameters:
    ///   - session: si la ficha viene de la sesión, reemplazar y editar se hacen allá.
    ///   - onHidden: al ocultar (la Biblioteca cierra la ficha y muestra el aviso ella misma).
    func exerciseActions(_ actions: ExerciseActions, origin: FichaOrigin, session: FichaSessionHooks? = nil,
                         onHidden: ((String) -> Void)? = nil) -> some View {
        modifier(ExerciseActionsHost(actions: actions, origin: origin, session: session, onHidden: onHidden))
    }
}

private struct ExerciseActionsHost: ViewModifier {
    @Bindable var actions: ExerciseActions
    @Environment(AppModel.self) private var app
    let origin: FichaOrigin
    let session: FichaSessionHooks?
    let onHidden: ((String) -> Void)?

    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .sheet(item: $actions.sheet, onDismiss: {
                let next = actions.afterDismiss
                actions.afterDismiss = nil
                next?()
            }) { sheet in
                switch sheet {
                case .menu(let key):
                    FichaMenuSheet(key: key, origin: origin, onChoose: { choose($0, key: key) })
                case .addToRoutine(let key):
                    AddToRoutineSheet(key: key, onCreate: {
                        actions.createRoutine(with: key, in: app)
                    }) { entry, routine in
                        let name = entry.exercise?.localizedName ?? ""
                        actions.show(String(localized: "Agregaste \(name.inSentence) a \(routine)")) {
                            LibraryActions.undoAdd(entry, context: context)
                        }
                    }
                case .note(let key):
                    FichaNoteSheet(key: key, origin: origin)
                }
            }
            .fullScreenCover(item: $actions.form) { target in
                ExerciseFormView(target: target)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if let notice = actions.notice {
                    UndoToast(Text(notice.message), actionTitle: Text("Deshacer")) {
                        notice.undo?()
                        actions.notice = nil
                    }
                    .padding(.horizontal, CenitSpacing.screenMargin)
                    .padding(.bottom, CenitSpacing.group)
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                    .task(id: notice.id) {
                        try? await Task.sleep(for: .seconds(SessionModel.undoSeconds))
                        if actions.notice?.id == notice.id {
                            withAnimation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion)) { actions.notice = nil }
                        }
                    }
                }
            }
            .animation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion), value: actions.notice?.id)
    }

    private func choose(_ choice: FichaMenuChoice, key: String) {
        switch choice {
        case .replace:
            actions.dismiss { session?.replace() }
        case .addToRoutine:
            actions.sheet = .addToRoutine(key)
        case .edit:
            if let session {
                actions.dismiss { session.edit() }
            } else {
                actions.dismiss { actions.form = .edit(key) }
            }
        case .hide(let hidden):
            actions.sheet = nil
            LibraryActions.setHidden(hidden, key: key, context: context)
            let name = LibraryActions.exercise(key, in: context)?.localizedName.inSentence ?? ""
            if hidden {
                if let onHidden {
                    onHidden(key)
                } else {
                    actions.show(String(localized: "Ocultaste \(name)")) {
                        LibraryActions.setHidden(false, key: key, context: context)
                    }
                }
            } else {
                actions.show(String(localized: "\(name.sentenceCased) vuelve a la biblioteca"))
            }
        }
    }
}

// MARK: - El menú ···

enum FichaMenuChoice: Hashable {
    case replace, addToRoutine, edit
    /// Ocultar (true) o volver a mostrar (false).
    case hide(Bool)
}

/// La hoja del menú ···: el nombre arriba y cuatro acciones; ocultar va en rojo.
struct FichaMenuSheet: View {
    @Environment(\.dismiss) private var dismiss
    let key: String
    let origin: FichaOrigin
    let onChoose: (FichaMenuChoice) -> Void

    @Environment(AppModel.self) private var app
    @Query private var matches: [Exercise]
    @Query(sort: \Workout.startedAt) private var workouts: [Workout]

    init(key: String, origin: FichaOrigin, onChoose: @escaping (FichaMenuChoice) -> Void) {
        self.key = key
        self.origin = origin
        self.onChoose = onChoose
        _matches = Query(filter: #Predicate<Exercise> { $0.key == key })
    }

    var body: some View {
        CenitSheetScreen(matches.first.map { Text($0.localizedName) }, subtitle: subtitle, pinned: true) {
            HoySheetClose { dismiss.closingKeyboard() }
        } content: {
            if let exercise = matches.first {
                let data = FichaData(exercise: exercise, workouts: workouts, now: app.now)
                VStack(alignment: .leading, spacing: 0) {
                    if origin.isSession {
                        ActionRow(systemImage: CenitSymbol.replace, title: Text("Reemplazar en esta sesión"),
                                  subtitle: Text("Ocupada, me aburre, me molesta o no hay equipo")) { onChoose(.replace) }
                    } else {
                        ActionRow(systemImage: "text.badge.plus", title: Text("Agregar a una rutina"),
                                  subtitle: Text("Elige la rutina y en qué lugar va")) { onChoose(.addToRoutine) }
                    }
                    ActionRow(systemImage: "pencil", title: Text("Editar el ejercicio"),
                              subtitle: Text("Nombre, equipo, músculos y tu foto")) { onChoose(.edit) }
                    ShareLink(item: data.shareText, subject: Text(exercise.localizedName)) {
                        ActionRowLabel(systemImage: "square.and.arrow.up", title: Text("Compartir"),
                                       subtitle: Text("Su ficha y tu mejor marca"))
                            .accessibilityElement(children: .combine)
                    }
                    .buttonStyle(.plain)
                    if exercise.isHidden {
                        ActionRow(systemImage: "eye", title: Text("Mostrar en la biblioteca"),
                                  subtitle: Text("Vuelve a aparecer al buscar")) { onChoose(.hide(false)) }
                    } else {
                        ActionRow(systemImage: "eye.slash", title: Text("Ocultar de la biblioteca"),
                                  subtitle: Text("Conservas el historial. Para recuperarlo, ve a Ajustes › Ejercicios ocultos."), role: .destructive) { onChoose(.hide(true)) }
                    }
                }
                // Cada fila ya trae su aire arriba y abajo: sumado al de la hoja dejaba un hueco tras el título y al pie.
                .padding(.vertical, -CenitSpacing.s) // diseño: libre — descuenta el aire de la primera y la última fila
            }
        } footer: { EmptyView() }
    }

    private var subtitle: Text? {
        matches.first.map { Text(FichaData(exercise: $0, workouts: workouts, now: app.now).menuSubtitle) }
    }
}

// MARK: - Agregar a una rutina

/// "Agregar a una rutina": eliges la rutina y en qué lugar va (al principio o después de un ejercicio; una superserie
/// no se parte).
struct AddToRoutineSheet: View {
    let key: String
    let onAdded: (RoutineExercise, String) -> Void

    let onCreate: () -> Void
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Routine.createdAt) private var routines: [Routine]
    @Query(sort: \Workout.startedAt) private var workouts: [Workout]
    @Query private var matches: [Exercise]
    @State private var routineKey: String?
    @State private var order: Int?
    @State private var saveFailed = false

    /// El punto del tipo de cada rutina.
    private static let dot: CGFloat = 10

    init(key: String, onCreate: @escaping () -> Void, onAdded: @escaping (RoutineExercise, String) -> Void) {
        self.key = key
        self.onCreate = onCreate
        self.onAdded = onAdded
        _matches = Query(filter: #Predicate<Exercise> { $0.key == key })
    }

    var body: some View {
        CenitSheetScreen(Text("Agregar a una rutina"), subtitle: Text(matches.first?.localizedName ?? ""),
                         fit: routines.isEmpty ? .content : .large, showsFooter: routineKey != nil, pinned: true) {
            HoySheetClose { dismiss.closingKeyboard() }
        } content: {
            if let routine = routines.first(where: { $0.key == routineKey }) {
                place(in: routine)
            } else {
                list
            }
        } footer: {
            if let routine = routines.first(where: { $0.key == routineKey }) {
                Button {
                    guard let exercise = matches.first, let order,
                          let entry = LibraryActions.add(exercise, to: routine, at: order, workouts: workouts, context: context)
                    else {
                        saveFailed = true
                        return
                    }
                    dismiss.closingKeyboard()
                    onAdded(entry, routine.localizedName)
                } label: { Text("Agregar a \(routine.localizedName)") }
                    .buttonStyle(.cenitCapsule(.primary, size: .primary, fullWidth: true, wraps: true))
                    .disabled(matches.first == nil || order == nil)
            }
        }
    }

    @ViewBuilder
    private var list: some View {
        if routines.isEmpty {
            // Sin rutinas: decirlo y llevar a crear una (no una hoja vacía).
            VStack(alignment: .leading, spacing: CenitSpacing.group) {
                CenitEmptyState(systemImage: "list.bullet", title: Text("Todavía no tienes rutinas"),
                                message: Text("Crea una y agrégale este ejercicio."))
                Button(action: onCreate) { Text("Crear rutina") }
                    .buttonStyle(.cenitCapsule(.primary, size: .primary, fullWidth: true))
            }
        } else {
            routineRows
        }
    }

    private var routineRows: some View {
        SeparatedRows {
            ForEach(Routine.ordered(routines)) { routine in
                Button { routineKey = routine.key; order = routine.sortedItems.count } label: {
                    HStack(spacing: CenitSpacing.group) {
                        TypeDot(routine.trainingType, filled: true, diameter: Self.dot)
                        VStack(alignment: .leading, spacing: CenitSpacing.line) {
                            Text(routine.localizedName).cenitFont(.bodyText)
                            Text("\(routine.sortedItems.count) ejercicios").cenitFont(.supporting)
                                .foregroundStyle(CenitColor.secondaryLabel)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        Image(systemName: "chevron.right").cenitIcon(.chevron)
                            .foregroundStyle(CenitColor.tertiaryLabel).accessibilityHidden(true)
                    }
                    .cenitListRow()
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func place(in routine: Routine) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.stack) {
            HStack {
                Button { routineKey = nil; saveFailed = false } label: {
                    Label { Text("Rutinas") } icon: { Image(systemName: "chevron.left") }
                        .cenitFont(.supporting, weight: .semibold)
                        .cenitTouchTarget(text: .supporting)
                }
                .buttonStyle(.plain)
                .foregroundStyle(CenitColor.secondaryLabel)
                Spacer()
            }
            Text("¿En qué lugar va en \(routine.localizedName)?").cenitFont(.rowTitle).accessibilityAddTraits(.isHeader)
            if saveFailed { Text("No se pudo guardar tu último cambio.").cenitText(.supporting) }
            SeparatedRows {
                ForEach(LibraryActions.slots(in: routine), id: \.order) { slot in
                    RadioRow(slot.after.map { Text("Después de \($0)") } ?? Text("Al principio"), isOn: order == slot.order) {
                        order = slot.order
                    }
                }
            }
        }
    }
}

// MARK: - La nota

/// Las dos notas se pueden cerrar sin confirmar hasta que se escriba algo.
struct TrainingNoteSheet<Content: View, Footer: View>: View {
    let subtitle: Text
    let changed: Bool
    @ViewBuilder var content: () -> Content
    @ViewBuilder var footer: () -> Footer
    @Environment(\.dismiss) private var dismiss
    @State private var confirmsDiscard = false

    var body: some View {
        CenitSheetScreen(Text("Tu nota"), subtitle: subtitle, pinned: true) {
            HoySheetClose {
                if changed { confirmsDiscard = true } else { dismiss.closingKeyboard() }
            }
        } content: { content() } footer: { footer() }
        .interactiveDismissDisabled(changed)
        .cenitConfirm(isPresented: $confirmsDiscard, title: Text("¿Descartar los cambios?"),
                      confirm: Text("Descartar"), cancel: Text("Seguir editando")) { dismiss.closingKeyboard() }
    }
}

/// Donde se escribe una nota, de un ejercicio o de una rutina.
struct NoteField: View {
    @Binding var text: String
    let prompt: Text

    /// Unas cinco líneas antes de crecer.
    private static let height: CGFloat = 120

    @State private var selection: TextSelection?
    @FocusState private var isFocused: Bool

    var body: some View {
        TextField(text: $text, selection: $selection, prompt: prompt, axis: .vertical) { Text("Tu nota") }
            .focused($isFocused)
            // Al abrir una nota ya escrita sigues donde acaba: iOS dejaba el cursor al principio y borrar no hacía nada.
            .onChange(of: isFocused) { _, isFocused in
                if isFocused, !text.isEmpty { selection = TextSelection(insertionPoint: text.endIndex) }
            }
            .lineLimit(3...8)
            .cenitFont(.bodyText)
            .padding(CenitSpacing.controlPadding)
            .frame(minHeight: Self.height, alignment: .topLeading)
            .background(CenitColor.fill, in: RoundedRectangle(cornerRadius: CenitRadius.row, style: .continuous))
    }
}

/// "Tu nota · Editar" fuera de la sesión: la nota del ejercicio en su rutina (o del ejercicio si no está en ninguna).
struct FichaNoteSheet: View {
    let key: String
    let origin: FichaOrigin

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(AppModel.self) private var app
    @Query private var matches: [Exercise]
    @Query(sort: \Routine.createdAt) private var routines: [Routine]
    @State private var text = ""
    @State private var written = ""
    @State private var saveFailed = false
    @State private var loaded = false

    init(key: String, origin: FichaOrigin) {
        self.key = key
        self.origin = origin
        _matches = Query(filter: #Predicate<Exercise> { $0.key == key })
    }

    var body: some View {
        TrainingNoteSheet(subtitle: Text(matches.first?.localizedName ?? ""), changed: text != written) {
            NoteField(text: $text, prompt: Text("Escribe algo para la próxima vez"))
            if saveFailed { Text("No se pudo guardar tu último cambio.").cenitText(.supporting) }
        } footer: {
            Button { save() } label: { Text("Guardar") }
                .buttonStyle(.cenitCapsule(.primary, size: .primary, fullWidth: true))
        }
        .onAppear {
            guard !loaded, let exercise = matches.first else { return }
            loaded = true
            text = FichaData(exercise: exercise, workouts: [], now: app.now).note(routines: routines, origin: origin) ?? ""
            written = text
        }
    }

    private func save() {
        guard let exercise = matches.first,
              FichaNotes.save(text, exercise: exercise, origin: origin, routines: routines, context: context) else {
            saveFailed = true
            return
        }
        dismiss.closingKeyboard()
    }
}

@MainActor
enum FichaNotes {
    /// La ficha de Biblioteca edita la nota general. Una rutina apunta a su fila exacta.
    @discardableResult
    static func save(_ text: String, exercise: Exercise, origin: FichaOrigin, routines: [Routine], context: ModelContext,
                     target: (any SaveTarget)? = nil, english: Bool = AppLanguage.isEnglish) -> Bool {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let value = clean.isEmpty ? nil : clean
        let data = FichaData(exercise: exercise, workouts: [], now: .now)
        let item = data.noteItem(routines: routines, origin: origin)
        // Si la fila desapareció durante la edición, no escribir en otro ejercicio ni en la nota global.
        if case .routine = origin, item == nil { return false }
        if let item {
            let previous = (item.pinnedNote, item.pinnedNoteEN)
            if english { item.pinnedNoteEN = value } else { item.pinnedNote = value }
            return SaveProblems.current.saveDraft(target ?? context) {
                (item.pinnedNote, item.pinnedNoteEN) = previous
            }
        }
        let previous = exercise.note
        exercise.note = value
        return SaveProblems.current.saveDraft(target ?? context) { exercise.note = previous }
    }
}
