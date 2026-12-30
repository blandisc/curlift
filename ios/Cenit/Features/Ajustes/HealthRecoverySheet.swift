import SwiftUI
import SwiftData
import CenitDesign

/// Lo que se ve y se elige en «Faltan en Apple Salud» (`HealthRecovery`).
@MainActor
@Observable
final class HealthRecoveryModel {
    enum Phase: Hashable {
        case loading, ready
        /// Salud no contestó.
        case unreadable
        /// Contestó, pero solo con lo de Cénit: podría haber otros y no se ven.
        case blind
    }

    /// Lo que dice el renglón de Ajustes.
    enum Entry: Hashable {
        case none
        /// Sin número si no se pudo revisar Salud.
        case missing(Int?)
        case added(Int)
    }

    private(set) var phase: Phase = .loading
    private(set) var items: [HealthRecovery.Item] = []
    /// Los que se desmarcaron: siguen así aunque la lista se vuelva a leer. Los demás van marcados.
    private var excluded: Set<PersistentIdentifier> = []
    /// Los que quedaron solo en Cénit, se haya podido revisar Salud o no.
    private var pending = 0
    /// Los que ya se agregaron desde aquí y se pueden quitar.
    private(set) var recovered = 0
    /// Lo que pasó al agregar, hasta que se vuelve a tocar algo.
    private(set) var result: HealthRecovery.Result?
    private(set) var undoFailed = false
    /// Se está agregando o quitando. Leer no cuenta: mientras se lee, los toques valen igual.
    enum Operation { case add, undo }
    private(set) var operation: Operation?
    var isWorking: Bool { operation != nil }
    private(set) var isReading = false
    @ObservationIgnored private var reading: Task<Void, Never>?

    private let context: ModelContext
    private let store: (any HealthStoring)?
    private let affected: DateInterval

    init(context: ModelContext, store: (any HealthStoring)? = HealthServices.store, affected: DateInterval = HealthRecovery.affected) {
        self.context = context
        self.store = store
        self.affected = affected
    }

    var missing: [HealthRecovery.Item] { items.filter { $0.status == .missing } }
    var selected: Set<PersistentIdentifier> { Set(missing.map(\.id)).subtracting(excluded) }

    var entry: Entry {
        if phase == .loading { return .none }
        if phase == .ready ? !missing.isEmpty : pending > 0 { return .missing(phase == .ready ? missing.count : nil) }
        return recovered > 0 ? .added(recovered) : .none
    }

    func load() async {
        guard !isWorking else { return }
        await finishReading()
        guard !isWorking else { return }
        isReading = true
        let task = Task {
            await refresh()
            isReading = false
            reading = nil
        }
        reading = task
        await task.value
    }

    private func finishReading() async { while let reading { await reading.value } }

    func forgetResult() { result = nil; undoFailed = false }

    private func refresh() async {
        guard let store else { return phase = .unreadable }
        pending = HealthRecovery.candidates(in: context, affected: affected).count
        do {
            recovered = try await HealthRecovery.recovered(store: store, affected: affected).count
            items = HealthRecovery.settle(try await HealthRecovery.find(in: context, store: store, affected: affected), context: context)
            phase = .ready
        } catch HealthError.onlyOwnVisible {
            phase = .blind
        } catch {
            phase = .unreadable
        }
    }

    func toggle(_ item: HealthRecovery.Item) {
        guard item.status == .missing, !isWorking else { return }
        excluded.formSymmetricDifference([item.id])
        forgetResult()
    }

    func add() async {
        let chosen = missing.filter { selected.contains($0.id) }.map(\.workout)
        guard let store, !isWorking, !chosen.isEmpty else { return }
        operation = .add
        defer { operation = nil }
        undoFailed = false
        await finishReading()
        result = await HealthRecovery.add(chosen, context: context, store: store)
        await refresh()
    }

    func undo() async {
        guard let store, !isWorking else { return }
        operation = .undo
        defer { operation = nil }
        result = nil
        await finishReading()
        do {
            _ = try await HealthRecovery.undo(context: context, store: store, affected: affected)
            undoFailed = false
        } catch {
            undoFailed = true
        }
        await refresh()
    }
}

/// Ajustes → Apple Salud → «Entrenamientos que faltan»: los que se quedaron solo en Cénit, para elegir cuáles se agregan.
/// Nada se escribe hasta tocar el botón, y lo agregado se puede quitar desde aquí.
struct HealthRecoverySheet: View {
    @State var model: HealthRecoveryModel
    @State private var confirmsUndo = false
    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        SettingsDetailSheet(title, showsFooter: showsActions, closeDisabled: model.isWorking) {
            subtitle?.cenitText(.supporting).fixedSize(horizontal: false, vertical: true)
            switch model.phase {
            case .loading:
                ProgressView().frame(maxWidth: .infinity, minHeight: CenitButtonHeight.row)
            case .unreadable:
                Text("No se pudo leer Apple Salud. Revisa el permiso y vuelve a intentarlo.").cenitText(.supporting)
                    .fixedSize(horizontal: false, vertical: true)
            case .blind:
                Text("Curlift no ve los entrenamientos de otras apps y podría duplicarlos. En Salud, entra a tu perfil, Apps, Curlift y deja que lea tus entrenamientos. Si ya lo permitiste, es que no hay ninguno de otra app y no se puede comprobar.")
                    .cenitText(.supporting)
                    .fixedSize(horizontal: false, vertical: true)
            case .ready:
                ready
            }
        } footer: {
            footer
        }
        .task { await model.load() }
        .cenitConfirm(isPresented: $confirmsUndo, title: Text("¿Quitarlos de Apple Salud?"),
                      message: Text("Se quitan solo los que agregaste desde aquí. Siguen en tu Historial de Curlift."),
                      confirm: Text("Quitar"), cancel: Text("Conservarlos")) { Task { await model.undo() } }
    }

    private var offersAdd: Bool {
        !model.missing.isEmpty && (!model.selected.isEmpty || (model.result?.added ?? 0) == 0)
    }

    private var showsActions: Bool {
        switch model.phase {
        case .loading: false
        case .ready: offersAdd || model.recovered > 0
        case .blind, .unreadable: true
        }
    }

    private var title: Text {
        if model.phase == .unreadable || model.phase == .blind { return Text("Apple Salud") }
        return isDone ? Text("Apple Salud está al día") : Text("Faltan en Apple Salud")
    }

    /// Ya no queda ninguno por agregar.
    private var isDone: Bool { model.phase == .ready && model.missing.isEmpty }

    /// Lo que acaba de pasar o, si no, qué hacer. Va aquí y no como renglón: con palomita se confundía con los de la lista.
    private var subtitle: Text? {
        // Aunque después no se haya podido volver a leer Salud, lo que sí se agregó se dice.
        if let added = model.result?.added, added > 0 { return Text("Agregaste \(added) entrenamientos") }
        guard model.phase == .ready else { return nil }
        return isDone ? Text("No falta ninguno.") : Text("Están en Curlift, pero no llegaron a Salud. Elige cuáles agregar.")
    }

    @ViewBuilder
    private var ready: some View {
        if let failed = model.result?.failed, failed > 0 {
            Text("\(failed) no se pudieron agregar. Vuelve a intentarlo.").cenitText(.supporting)
                .fixedSize(horizontal: false, vertical: true)
        }
        if model.undoFailed {
            Text("No se pudieron quitar todos. Vuelve a intentarlo.").cenitText(.supporting)
                .fixedSize(horizontal: false, vertical: true)
        }
        if !model.items.isEmpty {
            VStack(alignment: .leading, spacing: CenitSpacing.group) {
                VStack(spacing: 0) {
                    ForEach(model.items) { item in
                        row(item)
                        if item.id != model.items.last?.id { CenitSeparator() }
                    }
                }
                if !model.missing.isEmpty {
                    Text("Van con su hora y duración, y el esfuerzo si lo elegiste. Sin calorías ni pulso.").cenitText(.meta)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    @ViewBuilder
    private func row(_ item: HealthRecovery.Item) -> some View {
        let isOn = model.selected.contains(item.id)
        if item.status == .missing {
            Button { model.toggle(item) } label: {
                rowLabel(item, symbol: isOn ? "checkmark.circle.fill" : "circle",
                         color: isOn ? CenitColor.label : CenitColor.tertiaryLabel, detail: when(item.workout))
            }
            .buttonStyle(.cenitPress)
            .disabled(model.isWorking)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
        } else {
            rowLabel(item, symbol: "minus.circle", color: CenitColor.tertiaryLabel, detail: when(item.workout), reason: reason(item.status))
                .accessibilityElement(children: .combine)
        }
    }

    private func rowLabel(_ item: HealthRecovery.Item, symbol: String, color: Color, detail: Text, reason: Text? = nil) -> some View {
        HStack(spacing: CenitSpacing.group) {
            Image(systemName: symbol).cenitIcon(.inRow).foregroundStyle(color).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CenitSpacing.line) {
                Text(verbatim: item.workout.routineName).cenitFont(.rowTitle)
                    .foregroundStyle(reason == nil ? CenitColor.label : CenitColor.secondaryLabel)
                detail.cenitText(.meta)
                reason?.cenitText(.meta)
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .cenitListRow()
        .contentShape(.rect)
    }

    /// «lun 21 dic, 18:05 · 52 min»; con letra muy grande, la duración va en su propio renglón.
    private func when(_ workout: Workout) -> Text {
        let minutes = max(1, Int((PastSession.duration(of: workout) / 60).rounded()))
        let day = workout.startedAt.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).hour().minute())
        let duration = String(localized: "\(minutes) min")
        return Text(verbatim: day + (typeSize.isAccessibilitySize ? "\n" : " · ") + duration)
    }

    private func reason(_ status: HealthRecovery.Status) -> Text? {
        switch status {
        case .missing: nil
        case .alreadySaved: nil // `settle` los saca de la lista.
        case .overlaps(let source): source.isEmpty ? Text("Ya hay otro a esa hora") : Text("Ya hay otro a esa hora: \(source)")
        }
    }

    @ViewBuilder
    private var retryLabel: some View {
        if model.isReading { ProgressView() } else { Text("Reintentar") }
    }

    @ViewBuilder
    private var footer: some View {
        switch model.phase {
        case .loading:
            EmptyView()
        case .unreadable:
            CapsuleButton(.primary, fullWidth: true, wraps: true) { Task { await model.load() } } label: { retryLabel }
                .disabled(model.isReading)
            CapsuleButton(.secondary, fullWidth: true, wraps: true) { openURL(HealthStatus.healthAppURL) } label: { Text("Abrir Salud") }
        case .blind:
            CapsuleButton(.primary, fullWidth: true, wraps: true) { openURL(HealthStatus.healthAppURL) } label: { Text("Abrir Salud") }
            CapsuleButton(.secondary, fullWidth: true, wraps: true) { Task { await model.load() } } label: { retryLabel }
                .disabled(model.isReading)
        case .ready:
            if offersAdd {
                CapsuleButton(.primary, fullWidth: true, wraps: true) { Task { await model.add() } } label: {
                    if model.operation == .add {
                        ProgressView { Text("Agregar \(model.selected.count) a Apple Salud") }.labelsHidden()
                    } else if model.selected.isEmpty {
                        Text("Elige al menos uno")
                    } else {
                        Text("Agregar \(model.selected.count) a Apple Salud")
                    }
                }
                .disabled(model.selected.isEmpty || model.isWorking)
            }
            if model.recovered > 0 {
                CapsuleButton(.secondary, fullWidth: true, wraps: true) { confirmsUndo = true } label: {
                    if model.operation == .undo {
                        ProgressView { Text("Quitar los que agregué") }.labelsHidden()
                    } else {
                        Text("Quitar los que agregué")
                    }
                }
                .disabled(model.isWorking)
            }
        }
    }
}

/// El renglón que la abre, en la hoja de Apple Salud. Solo aparece si falta alguno o si hay algo que quitar. Quien cuenta y
/// quien presenta la hoja es `HealthSheet`, que siempre existe: este renglón cambia, o se va, con la hoja abierta encima.
struct HealthRecoveryRow: View {
    let model: HealthRecoveryModel
    let open: () -> Void

    var body: some View {
        switch model.entry {
        case .none: EmptyView()
        case .missing(let count):
            DisclosureRow(Text("Entrenamientos que faltan"), value: count.map { Text(verbatim: "\($0)") }, action: open)
        case .added(let count):
            DisclosureRow(Text("Entrenamientos agregados"), value: Text(verbatim: "\(count)"), action: open)
        }
    }
}
