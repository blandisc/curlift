import SwiftUI
import WatchKit
import HealthKit

/// La app del reloj: las pantallas del Apple Watch v1. En Debug, un ajuste ("Vista de depuración", deslizando a la
/// izquierda) cambia a la vista de depuración del motor.
@main
struct CenitWatchApp: App {
    @WKApplicationDelegateAdaptor(WatchAppDelegate.self) private var delegate

    var body: some Scene {
        WindowGroup {
            Group {
                #if DEBUG
                WatchDebugRoot()
                #else
                WatchRootView(manager: WorkoutManager.shared, connector: WatchConnector.shared)
                #endif
            }
            // La letra topa a lo que cabe en esta pantalla (en la raíz, para que lo vea cada `@ScaledMetric`).
            .watchTextCap()
            #if DEBUG
            // Variantes de las demos (afuera del tope, para que el tope las ajuste a esta pantalla).
            .demoVariants()
            #endif
            // Los botones de abajo se acomodan a la curva de esta pantalla (el Ultra es más redondo).
            .environment(\.watchScreenSize, WKInterfaceDevice.current().screenBounds.size)
        }
    }
}

final class WatchAppDelegate: NSObject, WKApplicationDelegate {
    func applicationDidFinishLaunching() {
        Task { @MainActor in
            WatchConnector.shared.activate()
            // La carátula (Smart Stack y complicaciones) sigue lo que pasa en la app.
            WatchGlanceWriter.shared.start()
            // RETOMAR-A: si watchOS no retomó solo el entrenamiento que quedó a medias, se pregunta si seguir o terminar.
            try? await Task.sleep(for: .seconds(3))
            WorkoutManager.shared.offerLeftover()
        }
    }

    func applicationDidBecomeActive() {
        Task { @MainActor in WorkoutManager.shared.askIfStillOpen() }
    }

    /// WatchOS cerró la app a media rutina (memoria, un fallo) y la vuelve a abrir: se retoma el entrenamiento.
    func handleActiveWorkoutRecovery() {
        Task { @MainActor in WorkoutManager.shared.recoverActiveWorkout() }
    }

    /// El iPhone empezó una sesión (`HKHealthStore.startWatchApp`): el reloj abre su entrenamiento (o, si ya entrenaba,
    /// se reconecta).
    func handle(_ workoutConfiguration: HKWorkoutConfiguration) {
        Task { @MainActor in
            await WorkoutManager.shared.requestAuthorization()
            await WorkoutManager.shared.start(fromPhone: true)
        }
    }
}

#if DEBUG
extension View {
    /// `-cenitRelojMunecaAbajo` y `-cenitRelojLetra <tamaño>` sobre cualquier demo.
    @ViewBuilder func demoVariants() -> some View {
        let sizes: [String: DynamicTypeSize] = ["xs": .xSmall, "s": .small, "m": .medium, "l": .large, "xl": .xLarge, "xxl": .xxLarge, "xxxl": .xxxLarge,
                                                "ax1": .accessibility1, "ax2": .accessibility2, "ax3": .accessibility3,
                                                "ax4": .accessibility4, "ax5": .accessibility5]
        let wristDown = WatchDemo.wristDown
        let lowered = transformEnvironment(\.isLuminanceReduced) { if wristDown { $0 = true } }
        if let letter = WatchDemo.letter, let size = sizes[letter] {
            lowered.dynamicTypeSize(size)
        } else {
            lowered
        }
    }
}

/// Debug: las pantallas, o la vista de depuración si el ajuste está encendido (o con `-cenitRelojSimulado`).
struct WatchDebugRoot: View {
    @AppStorage(WatchDebugToggle.key) private var debugView = false

    var body: some View {
        if debugView || ProcessInfo.processInfo.arguments.contains("-cenitRelojSimulado") {
            MotionDebugView(manager: WorkoutManager.shared)
        } else {
            WatchRootView(manager: WorkoutManager.shared, connector: WatchConnector.shared)
                .task { WatchDemo.applyLaunchArgument() }
        }
    }
}

/// El ajuste de Debug que cambia a la vista de depuración.
struct WatchDebugToggle: View {
    static let key = "cenit.debug.vistaDepuracion"
    /// PROVISIONAL: solo en Debug, sin traducir. Para entrar está al fondo de «Tus rutinas»; para salir, el interruptor de
    /// la vista de depuración.
    static let title = "Depuración"
    @AppStorage(WatchDebugToggle.key) private var debugView = false

    var body: some View {
        // PROVISIONAL: solo en Debug, sin diseño.
        Toggle(isOn: $debugView) { Text(verbatim: Self.title) }
    }
}
#endif
