import SwiftUI
import CenitCore
import CenitDesign

// MARK: - Saltar de ejercicio

/// Acabas A, B está ocupado, haces C y al acabar C la app te regresa a B (`WorkoutSession.waiting`). Lo de aquí solo lee la
/// sesión; el cambio de ejercicio es `doNow(_)` (el mismo de «Hacer este ahora»), así el reloj, que recibe la sesión entera,
/// sigue igual.
extension SessionModel {
    /// Los demás ejercicios con series pendientes, en el orden de la sesión: primero los que dejaste esperando.
    func otherPending(than slot: String) -> [String] {
        let waiting = session.waiting
        let rest = session.exercises.map(\.id).filter { id in
            !waiting.contains(id) && session.exercise(id).map { ex in
                ex.sets.indices.contains { session.status(of: SetRef(slot: id, index: $0)) == .pending }
            } ?? false
        }
        return (waiting + rest).filter { $0 != slot && canDoNow($0) }
    }

    /// El descanso es entre dos ejercicios: lo último que hiciste es de otro bloque que el que sigue.
    var isBetweenExercises: Bool {
        guard rest != nil, let next = current, let last = session.logs.last?.ref else { return false }
        let blocks = session.blocks
        return blocks.firstIndex { $0.contains(last.slot) } != blocks.firstIndex { $0.contains(next.slot) }
    }

    /// El que sigue lo dejaste pendiente antes (para decir «lo dejaste pendiente»).
    var currentWasWaiting: Bool { current.map { session.waiting.contains($0.slot) } ?? false }

    /// Mientras haces otro: el primero que te espera (nil si no hay).
    var waitingWhileWorking: SessionExercise? {
        guard let slot = session.waiting.first(where: { $0 != current?.slot }) else { return nil }
        return session.exercise(slot)
    }

    /// «3 series · 34 kg × 10»: lo que le falta a un ejercicio.
    func pendingSummary(_ slot: String, withLoad: Bool = true) -> String {
        guard let ex = session.exercise(slot) else { return "" }
        let pending = ex.sets.indices.filter { [.pending, .current].contains(session.status(of: SetRef(slot: slot, index: $0))) }
        let count = pending.count == 1 ? String(localized: "1 serie") : String(localized: "\(pending.count) series")
        guard withLoad, let spec = pending.first.map({ ex.sets[$0] }), !spec.kind.isTimed else { return count }
        let info = info(for: ex)
        // La de ahora ya puede tener peso en la placa aunque el plan no lo traiga.
        let isCurrent = current?.slot == slot
        let pair = info?.isPair == true && PairedDumbbells.shows(in: spec.kind, key: ex.exerciseID)
        let load = SessionText.upcomingLoad(weight: isCurrent ? draftWeight : spec.weight, reps: isCurrent ? draftReps : spec.reps ?? 0,
                                            pair: pair, bodyweight: info?.isBodyweight ?? false,
                                            missing: isCurrent ? weightMissing : asksWeight(spec, of: ex))
        return "\(count) · \(load)"
    }
}

/// En el descanso entre ejercicios: grande «Sigue: B» con «Empezar B» y, abajo, los demás pendientes con «Hacer ahora».
struct NextExerciseChoices: View {
    let model: SessionModel
    let motion: Animation?
    var body: some View {
        if let ref = model.current, let next = model.session.exercise(ref.slot) {
            let others = model.otherPending(than: next.id)
            VStack(alignment: .leading, spacing: CenitSpacing.item) {
                HStack(spacing: CenitSpacing.group) {
                    VStack(alignment: .leading, spacing: CenitSpacing.line) {
                        // La cabecera de la tarjeta ya dice el nombre del que sigue (con su figura): aquí no se repite.
                        Text(verbatim: model.currentWasWaiting
                             ? [String(localized: "Lo dejaste pendiente"), model.pendingSummary(next.id, withLoad: false)].joined(separator: " · ")
                             : String(localized: "Sigue") + ": " + SessionText.keepingUnits(model.pendingSummary(next.id)))
                            // «Sigue: …», igual que la fila del descanso entre series (antes «Sigue · …» aquí y «Sigue: …» allá).
                            .cenitText(.supporting, numeric: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                // Sin «Empezar …»: el botón grande de abajo ya empieza el que sigue (eran dos botones para lo mismo).
                if !others.isEmpty {
                    // Empieza otro grupo: a 12 (`group`) de la línea de arriba, no pegado a 8 como si fuera su segundo renglón.
                    Text("¿Ocupado? Haz otro y vuelves después").cenitText(.meta)
                        .padding(.top, CenitSpacing.inline)
                    ForEach(others.prefix(1), id: \.self) { slot in
                        if let ex = model.session.exercise(slot) {
                            DoNowRow(exercise: ex, detail: model.pendingSummary(slot, withLoad: false)) { withAnimation(motion) { model.doNow(slot) } }
                        }
                    }
                }
            }
            .padding(.top, CenitSpacing.inline)
            .overlay(alignment: .top) { CenitSeparator() }
        }
    }
}

/// Un ejercicio pendiente con su figura y «Hacer ahora».
struct DoNowRow: View {
    let exercise: SessionExercise
    let detail: String
    let action: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: CenitSpacing.group) {
            ExerciseThumb(size: .list, key: exercise.exerciseID, name: exercise.name)
            // «Hacer ahora» debajo del nombre: así el nombre usa todo el ancho y no deja una palabra sola en el segundo
            // renglón («Elevaciones / laterales»).
            VStack(alignment: .leading, spacing: CenitSpacing.item) {
                VStack(alignment: .leading, spacing: CenitSpacing.line) {
                    Text(exercise.name).cenitFont(.bodyText).cenitExerciseName()
                    TrainingSummaryText(detail).cenitText(.meta, numeric: true)
                }
                Button("Hacer ahora", action: action)
                    .buttonStyle(.cenitCapsule(.secondary, size: .compact, wraps: true))
                    .accessibilityLabel(Text("Hacer \(exercise.name) ahora"))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(minHeight: CenitButtonHeight.minTapTarget)
        .padding(.vertical, CenitSpacing.inline) // las figuras se tocaban de una fila a otra
    }
}

/// Volver a lo pendiente conserva las series que ya hiciste del ejercicio alterno.
struct WaitingLine: View {
    let exercise: SessionExercise
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label { Text("Volver a \(exercise.name)") } icon: { Image(systemName: "hourglass") }
                .labelStyle(PlateRowLabelStyle(iconOnly: false))
                .cenitText(.supporting)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: CenitButtonHeight.minTapTarget, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Reemplazar por cualquiera

extension SessionModel {
    /// «Busca cualquier ejercicio»: toda la biblioteca (no solo el mismo músculo), menos lo que ya está hoy, con su peso.
    func searchAlternatives(for slot: String, query: String) -> [Alternative] {
        let words = query.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .split(separator: " ").map(String.init)
        guard !words.isEmpty, let ex = session.exercise(slot) else { return [] }
        let catalog = catalog()
        guard let original = catalog.first(where: { $0.key == ex.exerciseID }) else { return [] }
        let work = ex.sets.indices.filter { session.status(of: SetRef(slot: slot, index: $0)) != .done }
            .map { ex.sets[$0] }.first { $0.kind.isWorking }
        let request = AlternativesRequest(original: original, originalWeight: work?.weight ?? 0, targetReps: work?.reps ?? 10,
                                          reason: .busy, excluded: Set(session.exercises.map(\.exerciseID)),
                                          available: ActiveGym.setup.availableLoads)
        return catalog
            .filter { entry in
                let name = entry.name.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
                return !request.excluded.contains(entry.key) && words.allSatisfy { name.contains($0) }
            }
            .prefix(Self.searchLimit)
            .map { CatalogAlternatives.alternative($0, request: request) }
    }

    static let searchLimit = 20
}
