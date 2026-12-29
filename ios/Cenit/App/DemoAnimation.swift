#if DEBUG
import SwiftUI
import CenitCore
import CenitDesign

/// `-cenitDemoAnimar <momento>` (solo Debug, sobre una demo `-cenitScreen`): dispara sola, al abrir, la animación de un
/// momento de la sesión, para grabarla en el simulador sin tocarlo (auditoría, parte A).
///
/// - `marcar` (sobre `ses-encurso`): marca la serie.
/// - `record` (sobre `ses-record`): marca la serie que rompe el récord.
/// - `finDescanso` (sobre `ses-descanso-tiempo`): termina el descanso solo.
/// - `ultima` (sobre `ses-ultima`): marca el último tramo y pasa al Fin.
/// - `deshacer` (sobre `ses-encurso`): marca y deshace.
/// - `saltar` (sobre `ses-encurso`): salta la serie que sigue.
enum DemoAnimation: String {
    case mark = "marcar"
    case record
    case restEnd = "finDescanso"
    case last = "ultima"
    case undo = "deshacer"
    case skip = "saltar"

    static var current: DemoAnimation? {
        LaunchFlags.string("cenitDemoAnimar").flatMap(DemoAnimation.init(rawValue:))
    }

    /// Lo que se espera antes de empezar (lo que tarda en abrir y en empezar a grabar).
    static let lead: Duration = .seconds(3)

    @MainActor
    func run(app: AppModel) {
        Task { @MainActor in
            try? await Task.sleep(for: Self.lead)
            guard let model = app.session else { return }
            let tick = CenitMotion.tick
            switch self {
            case .mark, .record:
                withAnimation(tick) { model.primaryAction() }
            case .restEnd:
                withAnimation(CenitMotion.settle) { model.endRest(ready: true) }
                try? await Task.sleep(for: .milliseconds(600))
                withAnimation(CenitMotion.settle) { model.settleReadyRest() }
            case .last:
                // El tramo que falta antes del último, sin prisa, y luego el que termina.
                while !model.finishesNow, model.current != nil {
                    withAnimation(tick) { model.primaryAction() }
                    try? await Task.sleep(for: .milliseconds(1200))
                }
                withAnimation(tick) { model.primaryAction() }
            case .undo:
                withAnimation(tick) { model.primaryAction() }
                try? await Task.sleep(for: .milliseconds(1500))
                withAnimation(tick) { model.performUndo() }
            case .skip:
                guard let current = model.current else { return }
                withAnimation(tick) { model.skip(SetRef(slot: current.slot, index: current.index + 1)) }
            }
        }
    }
}
#endif
