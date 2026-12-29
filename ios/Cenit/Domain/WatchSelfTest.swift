#if DEBUG
import Foundation
import WatchConnectivity
import CenitMotion

/// Prueba del enlace con el reloj en aparatos de verdad. Abre una sesión libre, espera a que el reloj la siga, marca una
/// serie, espera a que el reloj la vea y la descarta (el reloj tira su entrenamiento: nada llega a Salud). Cada paso queda
/// en la bitácora con «PRUEBA-RELOJ» y cuánto tardó. Si ya hay una sesión abierta no toca nada.
@MainActor
enum WatchSelfTest {
    static var isEnabled: Bool { LaunchFlags.has("-cenitPruebaReloj") }

    static func run(app: AppModel) {
        guard isEnabled else { return }
        Task { @MainActor in
            let say: (String) -> Void = { line in
                watchLog.notice("PRUEBA-RELOJ \(line, privacy: .public)")
                trace(line)
            }
            try? await Task.sleep(for: .seconds(3))
            let wc = WCSession.default
            say("inicio · emparejado=\(wc.isPaired) instalado=\(wc.isWatchAppInstalled) alAlcance=\(wc.isReachable)")
            // Lo que dejó una prueba cortada a la mitad (una sesión libre de hace menos de una hora con a lo más una serie) se
            // descarta; una sesión de verdad no se toca.
            if let open = app.session, open.isFree, open.session.logs.count <= 1,
               Date.now.timeIntervalSince(open.session.startedAt) < 3600 {
                say("descarta lo que dejó una prueba anterior")
                open.discard()
                app.close()
                try? await Task.sleep(for: .seconds(5))
            }
            // Sin series no hay nada que perder ni que llegue a Salud.
            if LaunchFlags.has("-cenitPruebaRelojDescarta"), let open = app.session, open.session.logs.isEmpty {
                say("descarta «\(open.session.routineName)» (sin series), con permiso")
                open.discard()
                app.close()
                try? await Task.sleep(for: .seconds(5))
            }
            if let open = app.session {
                say("sesión abierta: «\(open.session.routineName)» terminada=\(open.isFinished) descartada=\(open.isDiscarded) reloj=\(open.watchLink) enlace=\(open.watch != nil) series=\(open.session.logs.count) última hace \(Int(Date.now.timeIntervalSince(open.lastActivity) / 60)) min")
                do {
                    let data = try WatchMessage.state(open.watchState).encoded()
                    say("el estado se arma bien: \(data.count) bytes")
                } catch {
                    say("FALLA · el estado NO se puede armar: \(error)")
                }
                for second in stride(from: 5, through: 40, by: 5) {
                    try? await Task.sleep(for: .seconds(5))
                    say("+\(second) s · sesión=\(app.session != nil) reloj=\(app.session?.watchLink ?? .none) alAlcance=\(wc.isReachable)")
                }
                say("ABORTA · ya hay una sesión abierta; no se toca")
                return
            }
            guard let context = CenitAgents.container?.mainContext else { return }
            let start = Date.now
            app.startFree(context: context)
            guard let model = app.session else { say("ABORTA · no abrió la sesión"); return }
            // Conectado de verdad: el reloj contestó algo después de empezar (no basta con tener un espejo, que puede ser viejo).
            let connected = await wait(seconds: 60) { (WatchLink.shared.lastHeard ?? .distantPast) > start }
            say(connected ? "CONECTADO: el reloj contestó en \(elapsed(start)) s" : "FALLA · el reloj no contestó en 60 s")
            if connected, let key = model.frequentExercises(limit: 1).first?.key ?? model.catalog().first?.key {
                _ = model.addExercise(key: key)
                try? await Task.sleep(for: .seconds(4))
                let marked = Date.now
                model.complete()
                say("serie marcada en el iPhone (\(key))")
                // El reloj contesta lo que ve con su siguiente pedido; basta con que el enlace siga vivo.
                try? await Task.sleep(for: .seconds(8))
                let alive = model.watchLink == .connected && (WatchLink.shared.lastHeard ?? .distantPast) > start
                say(alive ? "sigue conectado \(elapsed(marked)) s después de la serie" : "FALLA · se perdió el reloj tras la serie")
            }
            model.discard()
            app.close()
            say("FIN · sesión descartada en \(elapsed(start)) s; el reloj debe volver a su inicio")
        }
    }

    private static func wait(seconds: Double, until condition: () -> Bool) async -> Bool {
        let deadline = Date.now.addingTimeInterval(seconds)
        while Date.now < deadline {
            if condition() { return true }
            try? await Task.sleep(for: .milliseconds(250))
        }
        return condition()
    }

    /// También en Documentos/prueba-reloj.txt, para leerlo desde la Mac con `devicectl device copy from`.
    static func trace(_ line: String) {
        let url = URL.documentsDirectory.appending(path: "prueba-reloj.txt")
        let text = "\(Date.now.formatted(.dateTime.hour().minute().second())) \(line)\n"
        guard let data = text.data(using: .utf8) else { return }
        if let handle = try? FileHandle(forWritingTo: url) {
            defer { try? handle.close() }
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: data)
        } else {
            try? data.write(to: url)
        }
    }

    private static func elapsed(_ since: Date) -> String { String(format: "%.1f", Date.now.timeIntervalSince(since)) }
}
#endif
