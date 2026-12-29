import SwiftUI
import CenitCore
import CenitDesign

// MARK: - Otro peso para la serie que sigue

/// Lo que se propone en el descanso cuando la serie salió mucho más dura o más fácil de lo buscado.
struct NextWeightSuggestion: Equatable {
    var weight: Double
    /// Salió más dura: baja. Si no, sobró mucho: sube un paso.
    var harder: Bool
}

extension SessionModel {
    /// Las reps en reserva que se buscan cuando la regla no dice otra cosa.
    static let usualReserve = 2.0

    /// Nil: no hay nada que proponer. Solo entre series del mismo ejercicio y con el mismo peso, y nunca cuando el peso de hoy
    /// es ligero a propósito (semana ligera, descarga), sale de un porcentaje o lo eliges tú.
    var nextWeightSuggestion: NextWeightSuggestion? {
        guard let run = rest, let next = current, next.slot == run.after.slot, unreviewedWatchSet(run.after) == nil,
              let log = session.log(run.after), let spec = session.spec(next), let exercise = session.exercise(next.slot),
              log.kind.isWorking, !log.kind.isTimed, log.kind != .drop, spec.kind.isWorking, !spec.kind.isTimed, spec.kind != .drop,
              let info = info(for: exercise), let proposal = info.proposal,
              proposal.reason.trigger != .lightWeek, proposal.reason.weekKind ?? .normal == .normal else { return nil }
        let used = log.performance.weight
        // El peso que viene es otro (una pirámide, o ya lo cambiaste): se respeta. Y con tu puro peso no se propone nada: no
        // sabemos si tienes a la mano una máquina de ayuda o un cinturón de lastre.
        guard abs(draftWeight - used) < 1e-9, used != 0 else { return nil }
        var reserve = Self.usualReserve
        switch proposal.reason.rule {
        case .percentOfTrainingMax: return nil
        case .reserve(_, let target, _): reserve = target
        case .linear, .doubleProgression, nil: break
        }
        let planned = session.spec(run.after)
        let expected = planned?.targetRPE ?? 10 - reserve
        // Lo que tocaba: si faltaron reps, fue al límite aunque no lo hayas anotado.
        let missed = log.performance.reps < (planned?.reps ?? 0)
        guard let logged = missed ? 10 : log.rpe else { return nil }
        let kind = info.loadKind
        let adjusted = Progression.adjustNextSet(plannedWeight: used, lastWeight: used, reps: spec.reps ?? log.performance.reps,
                                                 expectedRPE: expected, loggedRPE: logged, increment: kind.step, equipment: kind.equipment)
        guard abs(adjusted.weight - used) > 1e-9 else { return nil }
        return NextWeightSuggestion(weight: adjusted.weight, harder: adjusted.weight < used)
    }

    /// Lo pone en la serie que sigue; al hacerla, las que faltan lo heredan. Se puede regresar con «Cambiar».
    func acceptNextWeight(_ suggestion: NextWeightSuggestion) {
        let bodyweight = currentExercise.flatMap { info(for: $0) }?.isBodyweight ?? false
        draftWeight = suggestion.weight
        publishDraft()
        announce(String(localized: "Siguiente serie con \(SessionText.mass(suggestion.weight, bodyweight: bodyweight))",
                        comment: "VoiceOver al aceptar otro peso para la serie que sigue: 75 kg"))
    }
}

/// «Salió más pesada de lo esperado» con «Usar 75 kg» bajo la serie que sigue. Ignorarlo no cambia nada.
struct NextWeightRow: View {
    let model: SessionModel
    let motion: Animation?

    var body: some View {
        if let suggestion = model.nextWeightSuggestion {
            let info = model.currentExercise.flatMap { model.info(for: $0) }
            let mass = info?.isPair == true ? SessionText.pairMass(suggestion.weight)
                : SessionText.mass(suggestion.weight, bodyweight: info?.isBodyweight ?? false)
            CenitAdaptiveRow(spacing: CenitSpacing.item) {
                Text(suggestion.harder ? "Salió más pesada de lo esperado" : "Te sobraron muchas reps")
                    .cenitText(.supporting)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button { withAnimation(motion) { model.acceptNextWeight(suggestion) } } label: {
                    Text("Usar \(mass)", comment: "Botón en el descanso: usar otro peso en la serie que sigue, «Usar 75 kg»")
                }
                .buttonStyle(.cenitCapsule(.secondary, size: .filter))
                .fixedSize()
            }
            .transition(.opacity)
        }
    }
}
