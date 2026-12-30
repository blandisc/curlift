import SwiftUI
import UIKit
import CenitDesign
import CenitMotion

/// Compartir las grabaciones del reloj: un renglón que saca las nuevas. Solo aparece si hay alguna.
struct ShareRecordingsRows: View {
    private let archive: MotionRecordingArchive
    @State private var state: ShareState
    @State private var shelf: MotionRecordingShelf
    @State private var outgoing: [URL]?
    @State private var deleteFailed = false
    @State private var confirmsDelete = false

    enum ShareState { case ready, preparing, failed }

    init(archive: MotionRecordingArchive, state: ShareState = .ready) {
        self.archive = archive
        _state = State(initialValue: state)
        _shelf = State(initialValue: MotionRecordingShelf(archive.items()))
    }

    var body: some View {
        if deleteFailed {
            Text("No se completó el borrado. Revisa las grabaciones e inténtalo de nuevo.").cenitText(.supporting)
        }
        if deleteFailed && shelf.toDelete.isEmpty {
            Button("Reintentar") { erase([]) }
                .buttonStyle(.cenitCapsule(.secondary, size: .compact))
        }
        if !shelf.toDelete.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                ActionRow(systemImage: "square.and.arrow.up", title: Text("Compartir grabaciones"), subtitle: subtitle, action: share)
                    .disabled(state == .preparing)
                    .background(ActivityPresenter(items: $outgoing, onFinish: finished))
                ActionRow(systemImage: "trash", title: Text("Borrar grabaciones"),
                          subtitle: Text("Todas las de este iPhone, incluso las compartidas"), role: .destructive) {
                    confirmsDelete = true
                }
                .disabled(state == .preparing)
            }
            .cenitConfirm(isPresented: $confirmsDelete, title: Text("¿Borrar \(shelf.toDelete.count) grabaciones?"),
                          message: Text("Las copias que enviaste se conservan. No se puede deshacer."),
                          confirm: Text("Borrar"), cancel: Text("Conservarlas")) {
                erase(shelf.toDelete)
            }
        }
    }

    private func erase(_ confirmed: [URL]) {
        do {
            try archive.eraseRecordings(confirmed: confirmed)
            deleteFailed = false
            state = .ready
        } catch {
            deleteFailed = true
        }
        reload()
    }

    private var subtitle: Text {
        switch state {
        case .preparing: Text("Preparando…")
        case .failed: Text("No se pudieron compartir. Toca para intentar otra vez.")
        case .ready: shelf.newCount == 0 ? Text("Ya las compartiste") : Text("\(shelf.newCount) nuevas · \(Self.size(shelf.newBytes))")
        }
    }

    /// En megas enteros: «29 MB».
    static func size(_ bytes: Int) -> String {
        let megas = max(1, (Double(bytes) / 1_000_000).rounded())
        return Int64(megas * 1_000_000).formatted(.byteCount(style: .file, allowedUnits: .mb))
    }

    private func reload() { shelf = MotionRecordingShelf(archive.items()) }

    private func share() {
        reload()
        let urls = shelf.toShare, archive = archive
        guard !urls.isEmpty else { return }
        state = .preparing
        Task {
            outgoing = await Task.detached(priority: .userInitiated) { archive.prepare(urls) }.value
        }
    }

    /// Solo cuentan como compartidas si la hoja terminó bien: si se cancela, siguen como nuevas.
    func finished(_ urls: [URL], _ result: ActivityResult) {
        switch result {
        case .completed:
            do {
                try archive.markShared(urls)
                state = .ready
            } catch {
                state = .failed
            }
        case .cancelled: state = .ready
        case .failed: state = .failed
        }
        reload()
    }
}

enum ActivityResult: Equatable {
    case completed, cancelled, failed

    init(completed: Bool, error: (any Error)?) {
        self = completed ? .completed : error == nil ? .cancelled : .failed
    }
}

/// La hoja de compartir del sistema, cuando hace falta saber si terminó (`ShareLink` no lo dice). Va de fondo del botón: en ancho
/// regular (iPhone Duo abierto) sale de él.
private struct ActivityPresenter: UIViewControllerRepresentable {
    @Binding var items: [URL]?
    var onFinish: ([URL], ActivityResult) -> Void

    func makeUIViewController(context: Context) -> UIViewController { UIViewController() }

    func updateUIViewController(_ host: UIViewController, context: Context) {
        guard let urls = items, host.presentedViewController == nil else { return }
        // Fuera de la actualización de SwiftUI, que no deja presentar ni cambiar estado.
        Task { @MainActor in
            guard items != nil, host.presentedViewController == nil else { return }
            guard host.view.window != nil else {
                items = nil
                onFinish(urls, .cancelled)
                return
            }
            let sheet = UIActivityViewController(activityItems: urls, applicationActivities: nil)
            // Copiar o imprimir no las saca del iPhone.
            sheet.excludedActivityTypes = [.copyToPasteboard, .print, .assignToContact, .addToReadingList]
            sheet.popoverPresentationController?.sourceView = host.view
            sheet.popoverPresentationController?.sourceRect = host.view.bounds
            sheet.completionWithItemsHandler = { _, completed, _, error in
                let result = ActivityResult(completed: completed, error: error)
                items = nil
                onFinish(urls, result)
            }
            host.present(sheet, animated: true)
        }
    }
}
