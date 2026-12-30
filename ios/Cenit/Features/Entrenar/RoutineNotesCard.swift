import SwiftUI
import SwiftData
import CenitCore
import CenitDesign

/// Lo escrito sobre la rutina, entre su foto y sus ejercicios: por qué está hecha así, si salió de un programa de Curlift, y
/// tu nota. Son dos renglones: nunca se confunde lo de Curlift con lo tuyo. Todo vive en `RoutineNote`, aparte de tus
/// rutinas y tus entrenamientos.
struct RoutineNotesCard: View {
    let routine: Routine

    @Query private var notes: [RoutineNote]
    @State private var isOpen = false
    @State private var writes = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.modelContext) private var context

    init(routine: Routine) {
        self.routine = routine
        let key = routine.key
        _notes = Query(filter: #Predicate<RoutineNote> { $0.routineKey == key }, sort: \.updatedAt, order: .reverse)
    }

    var body: some View {
        let note = notes.first, exercises = Set(routine.sortedItems.compactMap { $0.exercise?.key })
        let reasons = note?.explanation.map { RecorridoReason.reasons(of: $0, exercises: exercises) } ?? []
        VStack(alignment: .leading, spacing: 0) {
            if let explanation = note?.explanation, note?.editedExplanation != nil || !reasons.isEmpty {
                curlift(explanation, reasons: reasons, edited: note?.editedExplanation, exercises: exercises)
                RowSeparator()
            }
            yours(note?.note)
        }
        .cenitRaisedCard()
        .sheet(isPresented: $writes) { RoutineNoteSheet(routineKey: routine.key, name: routine.localizedName, text: note?.note ?? "") }
        #if DEBUG
        // `-cenitNota cerrada | abierta | escribir` (capturas, con los datos de ejemplo): con la explicación de un programa.
        .task {
            let state = LaunchFlags.string("cenitNota")
            if state != nil, notes.isEmpty, let program = ProgramCatalog.program("musculo-6") {
                RoutineNotes.explain(routine.key, program: program, day: (program.rotation ?? program.days)[0], in: context)
            }
            switch state {
            case "abierta": isOpen = true
            case "escribir": writes = true
            default: break
            }
        }
        #endif
    }

    // MARK: De Curlift

    @ViewBuilder
    private func curlift(_ explanation: RoutineExplanation, reasons: [RecorridoReason], edited: String?, exercises: Set<String>) -> some View {
        Button {
            withAnimation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion)) { isOpen.toggle() }
        } label: {
            line(title: Text("Por qué está hecha así"), text: Text(verbatim: Self.summary(explanation, exercises: exercises, edited: edited != nil))) {
                Image(systemName: "chevron.down").cenitIcon(.chevron).foregroundStyle(CenitColor.secondaryLabel)
                    .rotationEffect(.degrees(isOpen ? 180 : 0))
            }
        }
        .buttonStyle(.cenitPress)
        .accessibilityValue(isOpen ? Text("Abierta") : Text("Cerrada"))
        .accessibilityIdentifier("rutina.porque")
        .sensoryFeedback(.selection, trigger: isOpen)
        if isOpen {
            VStack(alignment: .leading, spacing: CenitSpacing.group) {
                if let edited {
                    Text(verbatim: edited).cenitText(.bodyText).fixedSize(horizontal: false, vertical: true).padding(.horizontal, CenitSpacing.item)
                } else {
                    RecorridoReasons(reasons: reasons, type: routine.trainingType)
                    Text("La escribió Curlift con estudios publicados. Ningún profesional la ha revisado. Los enlaces abren PubMed.")
                        .cenitText(.meta)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, CenitSpacing.item)
                }
            }
            .padding(.horizontal, CenitSpacing.item)
            .padding(.bottom, CenitSpacing.cardPadding)
            .transition(.opacity)
        }
    }

    /// «Curlift · Pecho, hombro y tríceps»: quién la escribió y de qué se trata; si le cambiaste los ejercicios, de qué programa salió.
    static func summary(_ explanation: RoutineExplanation, exercises: Set<String>, edited: Bool, english: Bool = AppLanguage.isEnglish) -> String {
        let about = edited ? String(localized: "con tus cambios", comment: "Nota de la rutina: la explicación de Curlift que cambiaste")
            : (explanation.about(for: exercises) ?? explanation.programName).resolved(english: english)
        return "Curlift · \(about)"
    }

    // MARK: Tuya

    private func yours(_ note: String?) -> some View {
        Button { writes = true } label: {
            if let note {
                line(title: Text("Tu nota"), text: Text(verbatim: note)) {
                    Image(systemName: "pencil").cenitIcon(.inRow).foregroundStyle(CenitColor.secondaryLabel)
                }
            } else {
                line(title: Text("Agregar una nota tuya"), text: nil) {
                    Image(systemName: "plus").cenitIcon(.inRow).foregroundStyle(CenitColor.secondaryLabel)
                }
            }
        }
        .buttonStyle(.cenitPress)
        .accessibilityIdentifier("rutina.nota")
    }

    private func line(title: Text, text: Text?, @ViewBuilder icon: () -> some View) -> some View {
        HStack(spacing: CenitSpacing.group) {
            VStack(alignment: .leading, spacing: CenitSpacing.line) {
                title.cenitFont(.bodyText, weight: .semibold).foregroundStyle(CenitColor.label)
                text?.cenitText(.meta)
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            icon().accessibilityHidden(true)
        }
        .padding(.horizontal, CenitSpacing.cardPadding)
        .padding(.vertical, CenitSpacing.group)
        .frame(minHeight: CenitButtonHeight.row)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// Tu nota de la rutina. Vacía, se quita.
struct RoutineNoteSheet: View {
    let routineKey: String
    let name: String
    /// La que ya estaba. Con ella, guardar sin texto la quita; sin ella no hay qué guardar.
    let written: String
    @State private var text: String
    @State private var saveFailed = false

    @Environment(AppModel.self) private var app
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    init(routineKey: String, name: String, text: String) {
        self.routineKey = routineKey
        self.name = name
        written = text
        _text = State(initialValue: text)
    }

    static func canSave(_ text: String, over written: String) -> Bool {
        !written.isEmpty || !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        TrainingNoteSheet(subtitle: Text("Se queda con \(name). Solo tú la ves."), changed: text != written) {
            NoteField(text: $text, prompt: Text("El asiento en el 4, sin rebotar abajo"))
            if saveFailed { Text("No se pudo guardar tu último cambio.").cenitText(.supporting) }
        } footer: {
            Button {
                // La nota puede crearse o borrarse. Solo se revierte su propia edición.
                let edit = ModelContext(context.container)
                RoutineNotes.write(text, for: routineKey, in: edit, now: app.now)
                saveFailed = !SaveProblems.current.saveDraft(edit) { edit.rollback() }
                if !saveFailed { dismiss.closingKeyboard() }
            } label: { Text("Guardar mi nota") }
                .buttonStyle(.cenitCapsule(.primary, size: .primary, fullWidth: true))
                .disabled(!Self.canSave(text, over: written))
                .accessibilityIdentifier("rutina.nota.guardar")
        }
    }
}
