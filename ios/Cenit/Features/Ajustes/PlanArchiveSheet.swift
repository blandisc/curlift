import SwiftUI
import SwiftData
import CenitDesign
import UniformTypeIdentifiers

/// Una copia de plantillas en la carpeta que la persona eligió. La entrega al proveedor
/// de archivos no es una confirmación de que iCloud ya terminó de subir el archivo.
@MainActor
enum PlanBackup {
    static let failureKey = "cenit.planBackupFailure"

    static func automatic(context: ModelContext, now: Date) async {
        let folder = PlanArchiveFolder.shared
        let status = await folder.status()
        guard status.configured, !Task.isCancelled, !context.hasChanges,
              status.lastSaved.map({ !Calendar.current.isDate($0, inSameDayAs: now) }) ?? true else { return }
        do {
            let archive = try PlanArchive.make(from: context, now: now)
            guard !Task.isCancelled else { return }
            try await folder.saveIfNeeded(archive)
            UserDefaults.standard.removeObject(forKey: failureKey)
        } catch {
            UserDefaults.standard.set(true, forKey: failureKey)
        }
    }
}

struct PlanArchiveSheet: View {
    @Environment(\.modelContext) private var context
    @State private var status: PlanArchiveFolder.Status?
    @State private var selecting = false
    @State private var choosingFolder = false
    @State private var candidate: PlanArchive?
    @State private var working = false
    @State private var message: Text?
    @AppStorage(PlanBackup.failureKey) private var failed = false
    private let folder = PlanArchiveFolder.shared

    var body: some View {
        SettingsDetailSheet(Text("Copias de rutinas"), closeDisabled: working) {
            SettingsDetailCard {
                if let candidate {
                    VStack(alignment: .leading, spacing: CenitSpacing.item) {
                        Text(candidate.createdAt.formatted(date: .long, time: .shortened)).cenitText(.rowTitle)
                        Text("\(candidate.routines.count) rutinas").cenitText(.supporting)
                        Text("Las nuevas se añaden sin días asignados. Tu historial y tus rutinas actuales se conservan.")
                            .cenitText(.supporting)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    CapsuleButton(.primary, fullWidth: true, wraps: true) { restore(candidate) } label: { Text("Añadir rutinas") }
                        .settingsDetailBreak()
                    CapsuleButton(.secondary, fullWidth: true, wraps: true) { self.candidate = nil; message = nil } label: { Text("Volver sin añadir") }
                } else {
                    Text("Para guardar en la nube, elige una carpeta en iCloud Drive. Curlift guarda una copia al elegirla y, si hay cambios, al abrir la app otro día.")
                        .cenitText(.supporting)
                    VStack(alignment: .leading, spacing: CenitSpacing.item) {
                        Label("Rutinas y sus ejercicios", systemImage: "folder").cenitText(.rowTitle)
                        Text("Incluye nombres, series y cargas previstas. No incluye sesiones, datos de Salud, fotos ni notas.")
                            .cenitText(.supporting)
                        if let name = status?.folderName, let date = status?.lastSaved {
                            CenitSeparator()
                            Text(verbatim: name).cenitText(.rowTitle)
                            Text("Guardado en la carpeta el \(date.formatted(date: .abbreviated, time: .shortened))")
                                .cenitText(.meta)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .settingsDetailBreak()
                    if failed {
                        Text("No se pudo guardar la copia. Revisa la carpeta o elige otra.").cenitText(.supporting)
                    }
                    if status?.configured == true {
                        CapsuleButton(.primary, fullWidth: true, wraps: true) { save() } label: { Text("Guardar ahora") }
                            .settingsDetailBreak()
                    }
                    CapsuleButton(status?.configured == true ? .secondary : .primary, fullWidth: true, wraps: true) {
                        choose(folder: true)
                    } label: {
                        if status?.configured == true { Text("Cambiar carpeta") } else { Text("Elegir carpeta") }
                    }
                    .padding(.top, status?.configured == true ? 0 : CenitSpacing.item)
                    CapsuleButton(.secondary, fullWidth: true, wraps: true) { choose(folder: false) } label: { Text("Recuperar rutinas") }
                    if status?.configured == true {
                        Button("Desactivar copias automáticas") {
                            working = true
                            Task {
                                await folder.disconnect()
                                failed = false
                                status = await folder.status()
                                message = Text("Copias desactivadas. Los archivos se conservan.")
                                working = false
                            }
                        }
                        .buttonStyle(.cenitCapsule(.secondary, size: .compact, fullWidth: true, wraps: true))
                    }
                }
                if working { ProgressView() }
                if let message { message.cenitText(.supporting).fixedSize(horizontal: false, vertical: true) }
            }
        }
        .disabled(working)
        .task { status = await folder.status() }
        .fileImporter(isPresented: $selecting, allowedContentTypes: choosingFolder ? [.folder] : [.json, .data]) { result in
            do {
                let url = try result.get()
                if choosingFolder { save(to: url) } else { read(url) }
            } catch {
                if (error as? CocoaError)?.code != .userCancelled { message = Text("No se pudo abrir la selección.") }
            }
        }
    }

    private func choose(folder: Bool) {
        message = nil
        choosingFolder = folder
        selecting = true
    }

    private func save(to url: URL? = nil) {
        guard !working else { return }
        working = true
        message = nil
        Task {
            defer { working = false }
            do {
                let archive = try PlanArchive.make(from: context, now: .now)
                guard !archive.routines.isEmpty else {
                    message = Text("Crea una rutina antes de guardar una copia.")
                    return
                }
                if let url { try await folder.configure(url, archive: archive) }
                else { try await folder.save(archive) }
                failed = false
                status = await folder.status()
                message = Text("Copia guardada")
            } catch {
                failed = true
                status = await folder.status()
                if url != nil, let old = status?.folderName {
                    message = Text("Se mantiene la carpeta anterior: \(old). Puedes desactivar las copias automáticas.")
                }
            }
        }
    }

    private func read(_ url: URL) {
        working = true
        Task {
            defer { working = false }
            do {
                candidate = try await Task.detached(priority: .userInitiated) {
                    let scoped = url.startAccessingSecurityScopedResource()
                    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                    return try PlanArchive.readFile(url)
                }.value
            } catch {
                message = Text("Elige un archivo de rutinas de Curlift. Tus datos no cambiaron.")
            }
        }
    }

    private func restore(_ archive: PlanArchive) {
        do {
            let count = try archive.restore(into: context)
            message = count > 0 ? Text("Rutinas añadidas: \(count)") : Text("Ya tienes estas rutinas.")
            candidate = nil
        } catch {
            message = Text("No se pudieron añadir las rutinas. Tus datos no cambiaron.")
        }
    }
}
