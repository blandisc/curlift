import AppIntents
import Foundation

/// Lo que se puede hacer desde la Live Activity y la isla.
public enum CenitActivityAction: String, Codable, Hashable, Sendable, CaseIterable {
    /// "Hecha · 34 × 10": marca la serie con lo que toca.
    case completeSet
    /// "Saltar serie": salta la serie.
    case skipSet
    /// "Saltar descanso".
    case skipRest
    /// "+30 s" al descanso.
    case extendRest
    /// "−30 s" al descanso (nunca baja de lo que ya pasó: lo cuida la sesión).
    case shortenRest
}

/// Quien atiende las acciones de la Live Activity. En la app es `SessionActivityBridge`, que se registra al arrancar
/// (`CenitActivityActions.handler = SessionActivityBridge(app:)`): aplica la acción a la sesión abierta y la sesión
/// actualiza la actividad con su estado nuevo.
public protocol CenitActivityActionHandling: Sendable {
    @MainActor func handle(_ action: CenitActivityAction) async
}

/// El buzón de las acciones: el intent publica aquí y el que esté registrado las atiende.
@MainActor
public enum CenitActivityActions {
    /// Se publica por `NotificationCenter` con la acción en `userInfo[actionKey]` (el `rawValue`).
    public static let notification = Notification.Name("CenitActivityAction")
    public static let actionKey = "action"

    /// Quien atiende las acciones. `nil` hasta que la app lo registre.
    public static var handler: (any CenitActivityActionHandling)?

    /// La última acción publicada (pruebas y diagnóstico).
    public private(set) static var lastAction: CenitActivityAction?

    /// Quien empieza la sesión de hoy cuando se toca "Empezar la de hoy" en el Centro de control. La app lo registra al
    /// arrancar; `nil` en la extensión.
    public static var startToday: (@MainActor () async -> Void)?

    /// "Elige el peso" en la Live Activity o la isla (la serie no tiene peso): abre la sesión en esa serie con el teclado
    /// del peso. La app lo registra al arrancar; `nil` en la extensión.
    public static var chooseWeight: (@MainActor () async -> Void)?

    /// Publica la acción: la avisa por `NotificationCenter` y se la pasa al `handler`, si hay.
    public static func publish(_ action: CenitActivityAction) async {
        lastAction = action
        NotificationCenter.default.post(name: notification, object: nil, userInfo: [actionKey: action.rawValue])
        await handler?.handle(action)
    }
}

extension CenitActivityAction: AppEnum {
    public static let typeDisplayRepresentation: TypeDisplayRepresentation = "Acción de la sesión"
    public static let caseDisplayRepresentations: [CenitActivityAction: DisplayRepresentation] = [
        .completeSet: "Serie hecha",
        .skipSet: "Saltar serie",
        .skipRest: "Saltar descanso",
        .extendRest: "Sumar 30 s al descanso",
        .shortenRest: "Quitar 30 s al descanso",
    ]
}

/// El botón de la Live Activity. Como es `LiveActivityIntent`, corre dentro del proceso de la app
/// (aunque se toque en la pantalla bloqueada) y solo publica la acción.
public struct CenitActivityActionIntent: LiveActivityIntent {
    public static let title: LocalizedStringResource = "Acción de la sesión"
    public static let isDiscoverable = false

    @Parameter(title: "Acción")
    public var action: CenitActivityAction

    public init() {}

    public init(_ action: CenitActivityAction) {
        self.action = action
    }

    @MainActor
    public func perform() async throws -> some IntentResult {
        await CenitActivityActions.publish(action)
        return .result()
    }
}

/// "Empezar la de hoy" en el Centro de control (`StartTodayControl`). Como el botón "Marcar serie", vive en este paquete
/// para estar en la app y en la extensión, sin App Group: abre Cénit (`supportedModes` en primer plano) y ahí corre, con lo
/// que la app registró en `CenitActivityActions.startToday` (la sesión de hoy, o la que ya está abierta).
public struct CenitStartTodayIntent: AppIntent {
    public static let title: LocalizedStringResource = "Empezar la sesión de hoy"
    public static let isDiscoverable = false
    public static let supportedModes: IntentModes = .foreground(.immediate)

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        await CenitActivityActions.startToday?()
        return .result()
    }
}

/// "Elige el peso" de la Live Activity y la isla, cuando la serie que toca no tiene peso: "Hecha" no puede marcar un 0, así
/// que este botón abre Cénit (`supportedModes` en primer plano) en esa serie con el teclado del peso, con lo que la app
/// registró en `CenitActivityActions.chooseWeight`.
public struct CenitChooseWeightIntent: AppIntent {
    public static let title: LocalizedStringResource = "Elegir el peso de la serie"
    public static let isDiscoverable = false
    public static let supportedModes: IntentModes = .foreground(.immediate)

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        await CenitActivityActions.chooseWeight?()
        return .result()
    }
}

/// Registra los intents de este paquete. La app y la extensión lo incluyen en su propio `AppIntentsPackage`.
public struct CenitActivityIntents: AppIntentsPackage {}
