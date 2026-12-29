import SwiftUI
import CenitCore
import CenitDesign

/// Lo recién hecho y cómo regresarlo, para la tarjeta de la sesión (`SessionUndoLine`) o, sin tarjeta, el renglón sobre el botón.
extension SessionModel {
    func undoNotice(motion: Animation?) -> SessionNotice? {
        guard let undo else { return nil }
        let watchRef = watchNotice
        return SessionNotice(message: undoText(undo.kind), short: Text(undoShort(undo.kind)),
                             actionTitle: watchRef == nil ? Text("Deshacer") : Text("Corregir"),
                             systemImage: watchRef == nil ? CenitSymbol.undo : "pencil",
                             color: isRecordNotice(undo.kind) ? CenitColor.Topic.record : CenitColor.label,
                             until: undoHasDeadline ? undo.shownAt.addingTimeInterval(Self.undoSeconds) : nil,
                             duration: Self.undoSeconds) { [self] in
            if let watchRef {
                destination = .editDoneSet(watchRef)
            } else {
                withAnimation(motion) { performUndo() }
            }
        } dismiss: { [self] in
            withAnimation(motion) { dismissUndo() }
        }
    }

    /// Solo una serie hecha se deshace desde la tarjeta («Deshacer serie 2»). Lo demás va sobre el botón con lo que pasó,
    /// «Quitaste press inclinado · Deshacer»: bajo el nombre del que sigue parecía deshacer algo de ese otro.
    var undoLivesInPlate: Bool {
        guard case .set = undo?.kind else { return false }
        return current != nil && !isReordering
    }

    private func isRecordNotice(_ kind: UndoNotice.Kind) -> Bool {
        guard case .set(let ref) = kind else { return false }
        return celebratingRecord == ref && unreviewedWatchSet(ref) == nil
    }

    /// El texto del aviso; el de un récord va en dorado (el dorado que se lee sobre el aviso, que va al revés que la pantalla).
    func undoText(_ kind: UndoNotice.Kind) -> Text {
        if case .set(let ref) = kind, celebratingRecord == ref, unreviewedWatchSet(ref) == nil,
           let name = session.exercise(ref.slot)?.name {
            // Un renglón con la copa y la marca, «🏆 Récord 100 kg × 6»; sin la marca, el nombre.
            guard let log = session.log(ref) else {
                return Text("Récord en \(name.inSentence)", comment: "Aviso de deshacer al romper un récord")
                    .foregroundStyle(CenitColor.Topic.record)
            }
            let bodyweight = session.exercise(ref.slot).flatMap { info(for: $0) }?.isBodyweight ?? false
            let pair = pairIDs.contains(log.exerciseID) && PairedDumbbells.shows(in: log.kind, key: log.exerciseID)
            let mark = SessionText.load(weight: log.performance.weight, reps: log.performance.reps, pair: pair, bodyweight: bodyweight)
            return Text("\(Image(systemName: "trophy.fill")) Récord \(mark)",
                        comment: "Aviso de deshacer al romper un récord, en un renglón: copa, Récord 100 kg · 6 reps")
                .foregroundStyle(CenitColor.Topic.record)
        }
        return Text(undoMessage(kind))
    }

    /// Junto a ±30 s cabe un renglón corto.
    func undoShort(_ kind: UndoNotice.Kind) -> String {
        guard case .set(let ref) = kind else { return String(localized: "Deshacer") }
        let log = session.log(ref)
        if let log, unreviewedWatchSet(ref) != nil {
            let bodyweight = session.exercise(ref.slot).flatMap { info(for: $0) }?.isBodyweight ?? false
            return String(localized: "Corregir \(SessionText.unbreakablePerformance(log.performance, bodyweight: bodyweight))",
                          comment: "Junto a ±30 s: corregir la serie que contó el reloj, 34 × 9")
        }
        if isRecordNotice(kind) {
            return String(localized: "Deshacer récord", comment: "Junto a ±30 s: quita la serie que acaba de romper un récord")
        }
        if log == nil || session.spec(ref)?.kind == .warmup { return String(localized: "Deshacer") }
        return String(localized: "Deshacer serie \(setNumber(ref))", comment: "Junto a ±30 s: quita la serie recién marcada")
    }

    private func undoMessage(_ kind: UndoNotice.Kind) -> String {
        switch kind {
        case .skipped(let ref, _):
            return String(localized: "Saltaste la serie \(setNumber(ref))", comment: "Aviso de deshacer al saltar una serie")
        case .set(let ref):
            if let log = unreviewedWatchSet(ref) {
                let bodyweight = session.exercise(ref.slot).flatMap { info(for: $0) }?.isBodyweight ?? false
                return SessionText.watchCounted(set: setNumber(ref), performance: log.performance, bodyweight: bodyweight)
            }
            if session.spec(ref)?.kind == .warmup { return String(localized: "Calentamiento hecho") }
            // Un tramo de un drop a medias (T3-B): "Tramo 1 hecho"; deshacer quita ese tramo.
            if let open = session.inProgress, open.ref == ref {
                return String(localized: "Tramo \(open.dropSegments.count + 1) hecho", comment: "Aviso de deshacer de un tramo del drop")
            }
            return String(localized: "Serie \(setNumber(ref)) hecha")
        case .removed(let name, _, _):
            return String(localized: "Quitaste \(name.inSentence)")
        case .skippedExercise(let name, _):
            return String(localized: "Saltaste \(name.inSentence)", comment: "Aviso de deshacer al saltar un ejercicio")
        case .switched(let name, _):
            return String(localized: "Ahora: \(name)", comment: "Aviso de deshacer al cambiar de ejercicio desde la lista")
        }
    }
}
