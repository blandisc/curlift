import Foundation
import SwiftData
import Observation
import os

// Avisar cuando un guardado falla. Antes cada pantalla hacía `try? context.save` y un error se perdía en silencio: la
// persona seguía entrenando creyendo que todo quedaba guardado. Ahora todo guardado pasa por `context.saveOrReport`: si
// falla, se registra (os.Logger, categoría "guardado") y la app muestra UN aviso discreto con "Reintentar"
// (`SaveProblemNotice`). Los fallos que siguen mientras el aviso está a la vista no lo repiten; si la persona lo cierra, no
// vuelve a salir en un minuto (`quietPeriod`). Un guardado bueno del mismo almacén lo quita solo.

/// Algo que se puede guardar: el `ModelContext` de SwiftData en la app; en las pruebas, uno que falla a propósito.
@MainActor
protocol SaveTarget: AnyObject {
    func save() throws
}

extension ModelContext: SaveTarget {}

/// El observador de la app para los guardados que fallan. Hay uno (`current`); las pruebas usan el suyo.
@MainActor
@Observable
final class SaveProblems {
    /// El aviso a la vista. `failures` cuenta los fallos desde que salió (no se vuelve a mostrar por cada uno).
    struct Notice: Identifiable, Equatable {
        let id = UUID()
        var failures: Int
    }

    /// El de la app (las pruebas lo cambian con `withCurrent`).
    static var current = SaveProblems()

    /// Tras cerrar el aviso, los fallos nuevos no lo vuelven a mostrar durante este tiempo.
    static let quietPeriod: TimeInterval = 60
    var canRetry: Bool { !pending.isEmpty }
    private(set) var diagnostic = ""

    private func recordDiagnostic(_ error: any Error) {
        let failure = error as NSError
        diagnostic = "\(failure.domain) · \(failure.code)"
    }

    private(set) var notice: Notice?
    /// Todos los fallos registrados (para las pruebas y el registro).
    private(set) var totalFailures = 0
    /// Cuántas veces salió el aviso.
    private(set) var timesShown = 0
    /// El almacén con cambios sin guardar: "Reintentar" lo vuelve a guardar.
    private var pending: [any SaveTarget] = []
    private var draftFailureOrigin: String?
    private var quietUntil: Date?
    var now: () -> Date

    private static let log = Logger(subsystem: "com.cenit.app", category: "guardado")

    init(now: @escaping () -> Date = { .now }) {
        self.now = now
    }

    /// Si la pantalla conserva el borrador, solo ella puede repetir la operación completa.
    func saveDraft(_ target: any SaveTarget, origin: String = #fileID, revert: () -> Void) -> Bool {
        do {
            try target.save()
            let wasPending = pending.contains { $0 === target }
            pending.removeAll { $0 === target }
            if pending.isEmpty && (draftFailureOrigin == origin || wasPending) { clear() }
            return true
        } catch {
            revert()
            report(error, target: nil, origin: origin)
            draftFailureOrigin = origin
            return false
        }
    }

    /// Guarda y, si falla, lo registra y avisa. Devuelve si se guardó.
    @discardableResult
    func save(_ target: any SaveTarget, origin: String) -> Bool {
        do {
            try target.save()
            if let index = pending.firstIndex(where: { $0 === target }) {
                pending.remove(at: index)
                if pending.isEmpty { clear() }
            }
            return true
        } catch {
            report(error, target: target, origin: origin)
            return false
        }
    }

    /// Registra un fallo (también los que no son de SwiftData, como no poder codificar la sesión) y muestra el aviso si
    /// no está a la vista ni en su minuto de silencio.
    func report(_ error: any Error, target: (any SaveTarget)?, origin: String) {
        draftFailureOrigin = nil
        totalFailures += 1
        recordDiagnostic(error)
        if let target, !pending.contains(where: { $0 === target }) { pending.append(target) }
        Self.log.error("No se pudo guardar (\(origin, privacy: .public)): \(String(describing: error), privacy: .private)")
        if notice != nil {
            notice?.failures += 1
            return
        }
        if target == nil, let quietUntil, now() < quietUntil { return }
        notice = Notice(failures: 1)
        timesShown += 1
    }

    /// "Reintentar": vuelve a guardar lo pendiente. Si sale bien, el aviso se va; si no, se queda.
    @discardableResult
    func retry() -> Bool {
        let targets = pending
        for target in targets { save(target, origin: "retry") }
        if pending.isEmpty { clear() }
        return pending.isEmpty
    }

    /// Solo se puede cerrar un aviso sin recuperación automática.
    func dismiss() {
        guard notice != nil, !canRetry else { return }
        notice = nil
        quietUntil = now().addingTimeInterval(Self.quietPeriod)
    }

    private func clear() {
        notice = nil
        draftFailureOrigin = nil
        diagnostic = ""
        pending.removeAll()
        quietUntil = nil
    }

    #if DEBUG
    /// `-cenitGuardado falla` (capturas): el aviso como sale tras un guardado fallido.
    func showDemoNotice() {
        report(CocoaError(.fileWriteUnknown), target: nil, origin: "demo")
    }
    #endif
}

extension ModelContext {
    /// Guarda; si falla, lo registra y la app muestra el aviso de "No se pudo guardar" (`SaveProblems`). Reemplaza
    /// `try? context.save()`, que se tragaba el error.
    @MainActor
    @discardableResult
    func saveOrReport(_ origin: String = #fileID, line: Int = #line) -> Bool {
        SaveProblems.current.save(self, origin: "\(origin):\(line)")
    }
}
