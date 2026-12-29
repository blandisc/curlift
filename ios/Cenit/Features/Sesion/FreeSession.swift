import SwiftUI
import SwiftData
import CenitCore
import CenitDesign

// Sesión libre: "Empezar sin plan" de Entrenar y "Libre" de Hoy. La sesión empieza sin ejercicios; la placa vacía invita a
// agregar el primero (la hoja de agregar de siempre) y abajo van "Los que más haces" con +. Al agregar, la sesión sigue
// normal. Al terminar, el Fin ofrece "Guardar como rutina".

extension AppModel {
    /// "Empezar sin plan": abre una sesión libre a pantalla completa (si ya hay una sesión abierta, pregunta como Empezar;
    /// una ya terminada se suelta primero).
    func startFree(context: ModelContext, phoneOnly: Bool = false) {
        guard !asksBeforeStarting(.free, context: context, phoneOnly: phoneOnly) else { return }
        let model = SessionModel(freeWith: context, clock: clock)
        prepare(model, phoneOnly: phoneOnly)
        adopt(model, presented: true)
    }
}

extension SessionModel {
    /// "Los que más haces": lo que más sesiones lleva en el historial y todavía no está hoy.
    func frequentExercises(limit: Int = FreeSessionPlate.frequentCount) -> [CatalogEntry] {
        let today = Set(session.exercises.map(\.exerciseID))
        let sorted = catalog().filter { $0.sessions > 0 && !today.contains($0.key) }
            .sorted { $0.sessions != $1.sessions ? $0.sessions > $1.sessions : $0.name < $1.name }
        return Array(sorted.prefix(limit))
    }
}

/// Arma la rutina de "Guardar como rutina" con lo que se hizo en una sesión libre: cada ejercicio con al menos una serie
/// hecha, con sus series tal como salieron (peso, reps, tipo y lado), en el orden de hoy.
enum FreeSessionRoutine {
    /// El nombre que se propone: "Rutina del jueves 22".
    static func suggestedName(for date: Date) -> String {
        let day = date.formatted(.dateTime.weekday(.wide).day()).replacingOccurrences(of: ",", with: "")
        return String(localized: "Rutina del \(day)", comment: "Nombre propuesto al guardar una sesión libre como rutina")
    }

    @MainActor
    static func draft(from session: WorkoutSession, name: String, exercise: (String) -> Exercise?) -> RoutineDraft {
        var draft = RoutineDraft()
        draft.name = name
        var muscles: [MuscleGroup: Int] = [:]
        for item in session.exercises {
            let logs = session.logs.filter { $0.ref.slot == item.id }.sorted { $0.ref.index < $1.ref.index }
            guard !logs.isEmpty, let found = exercise(item.exerciseID) else { continue }
            let sets = logs.map { log in
                RoutineDraft.DraftSet(spec: SetSpec(kind: log.kind == .amrap ? .failure : log.kind, weight: log.performance.weight,
                                                    reps: log.kind.isTimed ? nil : log.performance.reps, side: log.side,
                                                    seconds: log.seconds, dropWeights: log.dropSegments.map(\.weight)))
            }
            muscles[found.muscle, default: 0] += logs.filter(\.kind.isWorking).count
            draft.items.append(RoutineDraft.DraftItem(exerciseKey: found.key, name: found.localizedName, muscle: found.muscle,
                                                      loadKind: found.loadKind, isBodyweight: found.isBodyweight, sets: sets,
                                                      restSetting: found.restSetting))
        }
        // El tipo: el del músculo con más series (empuje, tirón, pierna…); sin series, full body.
        let order = draft.items.map(\.muscle)
        if let top = muscles.max(by: { a, b in a.value != b.value ? a.value < b.value
                                         : (order.firstIndex(of: a.key) ?? 0) > (order.firstIndex(of: b.key) ?? 0) }) {
            draft.type = top.key.trainingType
        } else {
            draft.type = SessionModel.freeType
        }
        return draft
    }
}

/// La placa vacía de la sesión libre y "Los que más haces". Con ejercicios ya hechos, la placa pregunta por el siguiente.
struct FreeSessionPlate: View {
    static let frequentCount = 3

    let model: SessionModel

    /// El círculo del +.
    @ScaledMetric(relativeTo: .largeTitle) private var circle: CGFloat = 72

    var body: some View {
        let started = !model.session.exercises.isEmpty
        VStack(alignment: .leading, spacing: CenitSpacing.stack) {
            VStack(spacing: CenitSpacing.group) {
                Image(systemName: "plus")
                    .cenitIcon(.hero)
                    .foregroundStyle(CenitColor.secondaryLabel)
                    .frame(width: circle, height: circle)
                    .background(CenitColor.fill, in: Circle())
                    .accessibilityHidden(true)
                VStack(spacing: CenitSpacing.inline) {
                    Text(started ? "¿Algo más?" : "Agrega lo que vas a hacer")
                        .cenitFont(.sectionTitle)
                        .accessibilityAddTraits(.isHeader)
                    Text(started ? "Agrega otro ejercicio o termina la sesión"
                         : "Uno por uno. Curlift recuerda tus pesos y al terminar puedes guardarla como rutina.")
                        .cenitText(.supporting)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .multilineTextAlignment(.center)
                Button { model.destination = .addExercise } label: { Text("Agregar ejercicio") }
                    .buttonStyle(.cenitCapsule(started ? .secondary : .primary, size: .primary, fullWidth: true))
            }
            .padding(.vertical, CenitSpacing.stack)
            .padding(.horizontal, CenitSpacing.cardPadding)
            .frame(maxWidth: .infinity)
            .background {
                // La tarjeta con su sombra; la sombra va solo en el fondo, no en el texto.
                RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous).fill(CenitColor.card).cenitShadow(.choice)
            }
            FreeFrequentList(model: model)
        }
    }
}

/// «Los que más haces» con su + para agregar en un toque.
struct FreeFrequentList: View {
    let model: SessionModel
    @State private var frequent: [CatalogEntry] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !frequent.isEmpty {
                Text("Los que más haces")
                    .cenitText(.supporting)
                    .padding(.horizontal, CenitSpacing.inline)
                    .padding(.bottom, CenitSpacing.inline)
                    .accessibilityAddTraits(.isHeader)
                ForEach(Array(frequent.enumerated()), id: \.element.key) { index, entry in
                    row(entry)
                        .overlay(alignment: .top) {
                            if index > 0 { CenitSeparator() }
                        }
                }
            }
        }
        .task(id: model.session.exercises.map(\.exerciseID)) { frequent = model.frequentExercises() }
    }

    private func row(_ entry: CatalogEntry) -> some View {
        HStack(spacing: CenitSpacing.group) {
            // Cada ejercicio con su figura, como en la sesión (antes, el mismo dibujo para todos).
            ExerciseThumb(size: .row, key: entry.key, name: entry.name, isElevated: false)
                .trainingType(entry.muscle.trainingType)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text(entry.name).cenitFont(.bodyText)
                Text(Self.detail(entry)).cenitText(.meta)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            RoundIconButton(Text("Agregar \(entry.name)"), systemImage: "plus", size: .inRow) {
                model.addExercise(key: entry.key)
            }
        }
        .cenitListRow()
        .padding(.horizontal, CenitSpacing.inline)
        .accessibilityElement(children: .contain)
    }

    /// "Pecho · barra".
    static func detail(_ entry: CatalogEntry) -> String {
        "\(entry.muscle.localizedName) · \(entry.equipment.lowercased(with: .autoupdatingCurrent))"
    }
}
