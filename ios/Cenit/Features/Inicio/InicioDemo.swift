import SwiftUI
import SwiftData
import CenitCore
import CenitDesign

/// `-cenitFresh YES`: arranca como instalación nueva, en un almacén en memoria (solo el catálogo, "Antes de empezar"
/// y después el Primer día). Apple Salud es la de verdad.
enum FirstRunLaunch {
    static func isFresh(_ defaults: UserDefaults = .standard) -> Bool {
        LaunchFlags.bool("cenitFresh", defaults)
    }
}

/// La raíz mientras dura "Antes de empezar": al terminar elige la pestaña (o Explorar) y da paso a las pestañas.
struct OnboardingRoot: View {
    let step: OnboardingModel.Step
    let app: AppModel
    /// En las demos (`-cenitScreen inicio-…`) los permisos no abren las hojas del sistema.
    let isDemo: Bool
    var onDone: () -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        OnboardingView(model: OnboardingModel(context: context, step: step, now: { [app] in app.now })) { exit in
            switch exit {
            case .firstDay, .start:
                // La sesión ya se inició con la rutina exacta de la vista previa.
                app.tab = .entrenar
            case .explore:
                app.tab = .entrenar
                app.entrenarRoute = .explore
            }
            withAnimation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion)) { onDone() }
        }
        .environment(app)
        .environment(\.healthAuthorizer, isDemo ? PreviewHealthAuthorizer() as any HealthAuthorizing : HealthKitAuthorizer())
        .environment(\.notificationAuthorizer, isDemo ? PreviewNotificationAuthorizer() as any NotificationAuthorizing : SystemNotificationAuthorizer())
    }
}

// MARK: - `-cenitScreen inicio-… | primer-…`

extension DemoScreen {
    /// Los estados de "Antes de empezar" y del Primer día: un almacén con solo el catálogo, como una instalación nueva.
    var isFirstRun: Bool { onboardingStep != nil || firstDayTab != nil }

    /// El paso de "Antes de empezar" del render del mismo nombre.
    var onboardingStep: OnboardingModel.Step? {
        switch self {
        case .inicioBienvenida: .welcome
        case .inicioObjetivo: .goal
        case .inicioPlan: .plan
        case .inicioHistorial: .history
        default: nil
        }
    }

    /// Las fichas de progreso viven dentro de Hoy, en la zona «Cómo vas».
    var firstDayScroll: String? { self == .primerProgreso ? "como-vas" : nil }

    var firstDayTab: AppTab? {
        switch self {
        case .primerHoy: .entrenar
        case .primerProgreso: .entrenar
        default: nil
        }
    }

#if DEBUG || MUESTRA || VACIA
    /// Primer día: quien eligió fuerza, 3 días y "Empezar de cero". Con `-cenitToday 2026-10-26` la semana es la del render
    /// (lunes, miércoles y viernes).
    @MainActor
    func prepareFirstRun(app: AppModel, context: ModelContext, today: Date) {
        guard let tab = firstDayTab else { return }
        let model = OnboardingModel(context: context, now: { today })
        model.goal = .strength
        model.daysPerWeek = 3
        model.saveGoal()
        model.complete()
        app.tab = tab
    }
#endif
}
