import SwiftUI
import SwiftData
import PhotosUI
import UIKit
import CenitCore
import CenitDesign

/// Nuevo ejercicio v1, a pantalla completa: Cancelar, el título y Crear; la foto (opcional), el nombre grande, equipo, cómo
/// se mide, músculo principal, secundarios, por lado, cómo sube y descanso. El mismo formulario edita uno que existe
/// ("Editar el ejercicio" de la ficha y de la sesión).
struct ExerciseFormView: View {
    let target: ExerciseFormTarget
    /// Al guardar (Importar lo usa para elegir el ejercicio recién creado).
    var onSaved: ((Exercise) -> Void)?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var draft = ExerciseDraft()
    @State private var original = ExerciseDraft()
    @State private var loaded = false
    /// Sube al guardar para dar un toque suave.
    @State private var savedCount = 0
    @State private var photo: PhotosPickerItem?
    @State private var confirmsCancel = false
    @FocusState private var nameFocused: Bool

    init(target: ExerciseFormTarget, onSaved: ((Exercise) -> Void)? = nil) {
        self.target = target
        self.onSaved = onSaved
    }

    private var editing: Exercise? {
        guard case .edit(let key) = target else { return nil }
        return LibraryActions.exercise(key, in: context)
    }

    private var isCustom: Bool { editing?.isCustom ?? true }

    @State private var more = false
    @Query private var library: [Exercise]

    private var duplicate: Bool {
        guard draft.canSave else { return false }
        let current = editing
        if let current, ExerciseDraft.sameName(current.localizedName, draft.trimmedName) { return false }
        return library.contains { $0.key != current?.key && ExerciseDraft.matches(draft.trimmedName, exercise: $0) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CenitSpacing.stack) {
                    nameField
                    if duplicate {
                        Text("Ese nombre ya existe. Añade la variante o revisa Ajustes › Ejercicios ocultos.")
                            .cenitText(.supporting)
                    }
                    VStack(alignment: .leading, spacing: CenitSpacing.item) {
                        segment(Text("Cómo se mide"), selection: $draft.measure,
                                options: ExerciseMeasure.allCases.map { .init($0, title: Text(Self.measureTitle($0))) })
                        Text(Self.measureHint(draft.measure))
                            .cenitFont(.meta)
                            .foregroundStyle(CenitColor.secondaryLabel)
                            .padding(.horizontal, CenitSpacing.inline)
                    }
                    if draft.measure.carriesWeight {
                        segment(Text("Equipo"), selection: $draft.equipment,
                                options: ExerciseDraft.Equipment.allCases.map { .init($0, title: Text($0.title)) })
                    } else {
                        Label("Con tu peso", systemImage: "figure.strengthtraining.functional")
                            .cenitText(.supporting)
                    }
                    rows
                    Text(isCustom ? "Solo lo ves tú. Puedes editarlo desde su ficha." : "Los cambios se guardan en tu biblioteca.")
                        .cenitFont(.meta)
                        .foregroundStyle(CenitColor.secondaryLabel)
                        .padding(.horizontal, CenitSpacing.inline)
                }
                .padding(.horizontal, CenitSpacing.screenMargin)
                .padding(.bottom, CenitSpacing.screenBottom)
                .frame(maxWidth: sizeClass == .regular ? SessionSheet<EmptyView>.regularWidth : .infinity)
                .frame(maxWidth: .infinity)
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                topBar.padding(.horizontal, CenitSpacing.screenMargin)
                    .padding(.bottom, CenitSpacing.item)
                    .frame(maxWidth: sizeClass == .regular ? SessionSheet<EmptyView>.regularWidth : .infinity)
                    .frame(maxWidth: .infinity)
                    .cenitScreenBackground()
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .defaultScrollAnchor(DemoClock.scrollTarget == "fondo" ? .bottom : .top)
            .cenitBalancedEdges()
            .cenitScreenBackground()
            .foregroundStyle(CenitColor.label)
            .ownHeader()
            .navigationDestination(for: FormField.self) { field in
                FormChoiceView(field: field, draft: $draft)
            }
        }
        .interactiveDismissDisabled(draft != original)
        .onAppear(perform: load)
        .onChange(of: photo) { _, item in
            Task {
                guard let item, let data = try? await item.loadTransferable(type: Data.self) else { return }
                draft.photoData = Self.downsized(data)
            }
        }
        .cenitConfirm(isPresented: $confirmsCancel, title: Text("¿Descartar los cambios?"),
                      confirm: Text("Descartar"), cancel: Text("Seguir editando")) { dismiss.closingKeyboard() }
    }

    // MARK: Arriba

    private var topBar: some View {
        let title = Text(editing == nil ? "Nuevo ejercicio" : "Editar ejercicio")
            .cenitFont(.rowTitle)
            .accessibilityAddTraits(.isHeader)
        let cancel = Button {
            if draft != original { confirmsCancel = true } else { dismiss.closingKeyboard() }
        } label: {
            Text("Cancelar").fixedSize().padding(.horizontal, CenitSpacing.line)
        }
        .buttonStyle(.cenitCapsule(.secondary, size: .compact))
        .accessibilityIdentifier("ejercicio.cancelar")
        let confirm = Button { save() } label: {
            Text(editing == nil ? "Crear" : "Guardar").fixedSize()
        }
        .buttonStyle(.cenitCapsule(.primary, size: .compact))
        .accessibilityIdentifier("ejercicio.guardar")
        .disabled(!draft.canSave || duplicate)
        .sensoryFeedback(.impact(weight: .light), trigger: savedCount)
        let buttons = ViewThatFits(in: .horizontal) {
            HStack(spacing: CenitSpacing.item) {
                cancel
                Spacer(minLength: 0)
                confirm
            }
            VStack(alignment: .leading, spacing: CenitSpacing.item) {
                cancel
                confirm
            }
        }
        return VStack(alignment: .leading, spacing: CenitSpacing.item) {
            buttons
            if !nameFocused || !typeSize.isAccessibilitySize {
                title.fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.top, CenitSpacing.headerGap)
    }

    private var photoPicker: some View {
        VStack(spacing: CenitSpacing.item) {
            PhotosPicker(selection: $photo, matching: .images) { [photoData = draft.photoData] in
                ZStack {
                    if let data = photoData, let image = UIImage(data: data) {
                        Image(uiImage: image).resizable().scaledToFill()
                    } else {
                        Circle().strokeBorder(CenitColor.tertiaryLabel, lineWidth: CenitStroke.hairline)
                        Image(systemName: "camera")
                            .font(CenitTextStyle.sectionTitle.font.weight(.regular))
                            .foregroundStyle(CenitColor.secondaryLabel)
                    }
                }
                .frame(width: Self.photoSize, height: Self.photoSize)
                .cenitClip(Circle())
                .contentShape(Circle())
            }
            .accessibilityLabel(draft.photoData == nil ? Text("Agregar foto") : Text("Cambiar foto"))
            Text("Foto · opcional")
                .cenitFont(.meta)
                .foregroundStyle(CenitColor.secondaryLabel)
            if draft.photoData != nil {
                Button("Quitar foto") { draft.photoData = nil; photo = nil }
                    .buttonStyle(.plain)
                    .cenitFont(.meta, weight: .semibold)
                    .foregroundStyle(CenitColor.destructive)
                    .cenitTouchTarget(text: .meta)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var nameField: some View {
        TextField(text: $draft.name, prompt: Text("Nombre").foregroundStyle(CenitColor.secondaryLabel), axis: .vertical) {
            Text("Nombre del ejercicio")
        }
        .cenitFont(.screenTitle)
        .focused($nameFocused)
        .submitLabel(.done)
        .padding(.horizontal, CenitSpacing.inline)
        .padding(.bottom, CenitSpacing.item)
        .overlay(alignment: .bottom) {
            Rectangle().fill(CenitColor.separator).frame(height: CenitStroke.hairline)
        }
    }

    private func segment<Value: Hashable>(_ title: Text, selection: Binding<Value>,
                                          options: [SegmentedCapsule<Value>.Option]) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.item) {
            title.cenitFont(.supporting).foregroundStyle(CenitColor.secondaryLabel)
                .padding(.horizontal, CenitSpacing.inline)
            ReadableOptions(selection: selection, options: options)
        }
    }

    // MARK: Filas

    private var rows: some View {
        VStack(spacing: 0) {
            row(.primary, title: Text("Músculo principal"), detail: Text("Define dónde cuenta tu serie"),
                value: draft.primary.localizedName, strong: true)
            row(.unilateral, title: Text("Por lado"), detail: Text("Cada serie se hace con un brazo y luego con el otro"),
                value: draft.unilateral ? String(localized: "Sí") : String(localized: "No"))
            DisclosureGroup("Más opciones", isExpanded: $more) {
                row(.secondary, title: Text("Secundarios"), detail: Text("Cuentan como media serie"),
                    value: draft.secondary.isEmpty ? String(localized: "Ninguno")
                        : draft.secondary.map(\.localizedName).formatted(.list(type: .and)))
                if draft.measure.carriesWeight {
                    row(.progression, title: Text("Cómo sube"), detail: Text("La regla para tu siguiente peso"),
                        value: ImportText.ruleName(draft.progression.rule(step: draft.load.step)))
                }
                row(.rest, title: Text("Descanso"), detail: Text("Al terminar cada serie"), value: Self.restName(draft.rest))
                photoPicker.padding(.top, CenitSpacing.group)
            }
            .cenitFont(.bodyText)
            .padding(.vertical, CenitSpacing.group)
            if !more {
                Text(draft.measure.carriesWeight
                     ? "\(ImportText.ruleName(draft.progression.rule(step: draft.load.step))) · \(Self.restName(draft.rest))"
                     : Self.restName(draft.rest))
                    .cenitText(.meta)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, CenitSpacing.inline)
    }

    private func row(_ field: FormField, title: Text, detail: Text, value: String, strong: Bool = false) -> some View {
        NavigationLink(value: field) {
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: CenitSpacing.inline))
                : AnyLayout(HStackLayout(spacing: CenitSpacing.item))
            layout {
                VStack(alignment: .leading, spacing: CenitSpacing.line) {
                    title.cenitFont(.bodyText)
                    detail.cenitFont(.meta).foregroundStyle(CenitColor.secondaryLabel)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: CenitSpacing.item) {
                    Text(value)
                        .cenitFont(.supporting)
                        .foregroundStyle(strong ? CenitColor.label : CenitColor.secondaryLabel)
                        .multilineTextAlignment(.trailing)
                        .fixedSize(horizontal: false, vertical: true)
                    Image(systemName: "chevron.right")
                        .cenitIcon(.chevron)
                        .foregroundStyle(CenitColor.tertiaryLabel)
                        .accessibilityHidden(true)
                }
            }
            .cenitListRow()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }

    // MARK: Textos

    static func measureTitle(_ measure: ExerciseMeasure) -> String {
        switch measure {
        case .weightAndReps: String(localized: "Peso y reps")
        case .reps: String(localized: "Solo reps")
        case .time: String(localized: "Tiempo")
        case .weightAndTime: String(localized: "Peso y tiempo")
        }
    }

    static func measureHint(_ measure: ExerciseMeasure) -> String {
        switch measure {
        case .weightAndReps: String(localized: "Cada serie guarda peso y repeticiones.")
        case .reps: String(localized: "Para peso corporal: lagartijas, dominadas.")
        case .time: String(localized: "Para planchas o isométricos: cada serie guarda segundos.")
        case .weightAndTime: String(localized: "Para paseo del granjero, trineo o plancha con peso: cada serie guarda peso y segundos.")
        }
    }

    static func restName(_ rest: RestSetting) -> String {
        switch rest {
        case .automatic: String(localized: "Automático")
        case .fixed(let seconds): SessionText.clock(Double(seconds))
        case .manual: String(localized: "Manual")
        default: String(localized: "Por pulso")
        }
    }

    // MARK: Cargar y guardar

    private func load() {
        guard !loaded else { return }
        loaded = true
        switch target {
        case .create(let name):
            if DemoScreen.fromLaunchArguments() == .nuevoEjercicio {
                draft = .canvasExample
            } else {
                draft.name = name
                nameFocused = name.isEmpty
            }
            original = ExerciseDraft()
            original.name = name
        case .edit:
            more = true
            if let editing { draft = ExerciseDraft(editing) }
            original = draft
        }
    }

    private func save() {
        guard draft.canSave, !duplicate else { return }
        let exercise: Exercise
        if let editing {
            let restore = ExerciseDraft.restorePoint(for: editing)
            draft.apply(to: editing)
            guard SaveProblems.current.saveDraft(context, revert: restore) else { return }
            exercise = editing
        } else {
            guard case .create = target else { return }
            exercise = draft.insert(in: context)
            guard SaveProblems.current.saveDraft(context, revert: { context.delete(exercise) }) else { return }
        }
        savedCount += 1
        onSaved?(exercise)
        dismiss.closingKeyboard()
    }

    /// La foto se guarda chica (lado mayor de 800; la de perfil, 256) para no llenar el almacén.
    static func downsized(_ data: Data, side maxSide: CGFloat = 800) -> Data? {
        guard let image = UIImage(data: data) else { return nil }
        let side = max(image.size.width, image.size.height)
        let scale = min(1, maxSide / max(side, 1))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let resized = UIGraphicsImageRenderer(size: size, format: format).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
        return resized.jpegData(compressionQuality: 0.8)
    }

    /// Medidas del diseño.
    private nonisolated static let photoSize: CGFloat = 112
}

/// Las filas que abren una lista para elegir.
enum FormField: Hashable {
    case primary, secondary, unilateral, progression, rest
}

/// Elegir el valor de una fila del formulario.
private struct FormChoiceView: View {
    let field: FormField
    @Binding var draft: ExerciseDraft
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CenitSpacing.stack) {
                HStack {
                    RoundIconButton(Text("Atrás"), systemImage: "chevron.left") { dismiss.closingKeyboard() }
                    Spacer()
                }
                SheetHeader(title, subtitle: subtitle)
                SeparatedRows { options }
            }
            .padding(.horizontal, CenitSpacing.screenMargin)
            .padding(.bottom, CenitSpacing.screenBottom)
        }
        .cenitScreenBackground()
        .foregroundStyle(CenitColor.label)
        .ownHeader()
    }

    private var title: Text {
        switch field {
        case .primary: Text("Músculo principal")
        case .secondary: Text("Secundarios")
        case .unilateral: Text("Por lado")
        case .progression: Text("Cómo sube")
        case .rest: Text("Descanso")
        }
    }

    private var subtitle: Text {
        switch field {
        case .primary: Text("Define dónde cuenta tu serie")
        case .secondary: Text("Cuentan como media serie")
        case .unilateral: Text("Cada serie se hace con un brazo y luego con el otro")
        case .progression: Text("La regla para tu siguiente peso")
        case .rest: Text("Al terminar cada serie")
        }
    }

    @ViewBuilder
    private var options: some View {
        switch field {
        case .primary:
            ForEach(MuscleGroup.allCases, id: \.self) { muscle in
                RadioRow(Text(muscle.localizedName), isOn: draft.primary == muscle) {
                    draft.primary = muscle
                    draft.secondary.removeAll { $0 == muscle }
                    dismiss.closingKeyboard()
                }
            }
        case .secondary:
            ForEach(MuscleGroup.allCases.filter { $0 != draft.primary }, id: \.self) { muscle in
                let on = draft.secondary.contains(muscle)
                Button {
                    if on { draft.secondary.removeAll { $0 == muscle } } else { draft.secondary.append(muscle) }
                } label: {
                    HStack {
                        Text(muscle.localizedName).cenitFont(.bodyText).frame(maxWidth: .infinity, alignment: .leading)
                        CheckMark(isOn: on)
                    }
                    .cenitListRow()
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
            }
        case .unilateral:
            RadioRow(Text("Sí"), subtitle: Text("Un lado y luego el otro"), isOn: draft.unilateral) { draft.unilateral = true; dismiss.closingKeyboard() }
            RadioRow(Text("No"), subtitle: Text("Los dos lados a la vez"), isOn: !draft.unilateral) { draft.unilateral = false; dismiss.closingKeyboard() }
        case .progression:
            ForEach(ExerciseDraft.Progression.allCases, id: \.self) { value in
                RadioRow(Text(ImportText.ruleName(value.rule(step: draft.load.step))), subtitle: Text(Self.explain(value)),
                         isOn: draft.progression == value) {
                    draft.progression = value
                    dismiss.closingKeyboard()
                }
            }
        case .rest:
            ForEach(ExerciseDraft.restChoices, id: \.self) { value in
                RadioRow(Text(ExerciseFormView.restName(value)), subtitle: value == .automatic ? Text("Según el tipo de serie") : nil,
                         isOn: draft.rest == value) {
                    draft.rest = value
                    dismiss.closingKeyboard()
                }
            }
        }
    }

    static func explain(_ value: ExerciseDraft.Progression) -> String {
        switch value {
        case .double(let a, let b):
            String(localized: "Sube el peso cuando todas tus series llegan a \(b); si no, una rep más (desde \(a)).")
        case .linear:
            String(localized: "Sube el peso cada vez que completas todas tus series.")
        }
    }
}
