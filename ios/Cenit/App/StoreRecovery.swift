import SwiftUI
import CenitDesign

/// Cuando el almacén no abre (después de reintentar): nada se borra en silencio. Los archivos se pueden exportar tal cual
/// y "Empezar de nuevo" los aparta a una carpeta de respaldo junto al almacén antes de abrir uno vacío.
enum StoreRecovery {
    /// El almacén y sus archivos de SQLite que existen (`default.store`, `-wal`, `-shm`).
    static func files(of store: URL, fileManager: FileManager = .default) -> [URL] {
        [store, URL(fileURLWithPath: store.path + "-wal"), URL(fileURLWithPath: store.path + "-shm")]
            .filter { fileManager.fileExists(atPath: $0.path) }
    }

    /// Las fotos pesadas no van dentro del almacén: SwiftData las deja en una carpeta oculta a su lado (`.default_SUPPORT`).
    static func photos(of store: URL, fileManager: FileManager = .default) -> URL? {
        let folder = store.deletingLastPathComponent()
            .appending(path: ".\(store.deletingPathExtension().lastPathComponent)_SUPPORT", directoryHint: .isDirectory)
        return fileManager.fileExists(atPath: folder.path) ? folder : nil
    }

    /// Mueve los archivos del almacén y sus fotos a `Respaldo <fecha>` en la misma carpeta. O se mueve todo o nada: medio
    /// almacén aquí y medio allá no abriría en ningún lado. Devuelve la carpeta.
    @discardableResult
    static func moveAside(_ store: URL, now: Date = .now, fileManager: FileManager = .default) throws -> URL {
        let stamp = now.formatted(.iso8601.year().month().day().time(includingFractionalSeconds: false))
            .replacingOccurrences(of: ":", with: "-")
        let folder = store.deletingLastPathComponent().appending(path: "Respaldo \(stamp)", directoryHint: .isDirectory)
        try fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
        var items = files(of: store, fileManager: fileManager)
        if let photos = photos(of: store, fileManager: fileManager) { items.append(photos) }
        var moved: [(from: URL, to: URL)] = []
        do {
            for item in items {
                let target = folder.appending(path: item.lastPathComponent)
                try fileManager.moveItem(at: item, to: target)
                moved.append((from: item, to: target))
            }
        } catch {
            for step in moved.reversed() { try? fileManager.moveItem(at: step.to, to: step.from) }
            throw error
        }
        return folder
    }

    /// «Empezar de nuevo»: lo de antes se aparta, y Claude y ChatGPT dejan de leer su copia. Si no se pudo apartar, nada cambia.
    @MainActor
    static func startOver(_ store: URL) throws {
        try moveAside(store)
        AssistantServices.disconnectEverything()
    }
}

/// La pantalla de recuperación: reintentar, exportar una copia de los archivos o empezar de nuevo (con confirmación y
/// guardando lo de antes aparte).
struct StoreRecoveryView: View {
    let detail: String
    let files: [URL]
    var onRetry: () -> Void
    var onStartOver: () -> Void

    @State private var confirmsStartOver = false

    /// El aire de arriba: el aviso empieza a media altura del área segura, sin encabezado.
    private static let topAir: CGFloat = 64
    /// El ancho de lectura del aviso en tamaño regular.
    private static let width: CGFloat = CenitWidth.form

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CenitSpacing.stack) {
                Image(systemName: "externaldrive.badge.exclamationmark")
                    .cenitFont(.screenTitle, weight: .regular)
                    .foregroundStyle(CenitColor.secondaryLabel)
                    .accessibilityHidden(true)
                Text("No pudimos abrir tus datos")
                    // D2-B: es el título más grande de esta pantalla (no tiene encabezado): lleva la negrita.
                    .cenitFont(.sectionTitle, weight: .bold)
                    .accessibilityAddTraits(.isHeader)
                Text("Tus entrenamientos siguen guardados en este iPhone. Intenta otra vez; si no abre, guarda una copia antes de empezar de nuevo.")
                    .cenitFont(.bodyText)
                    .foregroundStyle(CenitColor.secondaryLabel)
                VStack(spacing: CenitSpacing.group) {
                    Button("Reintentar", action: onRetry)
                        .buttonStyle(.cenitCapsule(.primary, size: .primary, fullWidth: true))
                    if !files.isEmpty {
                        ShareLink(items: files) { Text("Exportar una copia") }
                            .buttonStyle(.cenitCapsule(.secondary, size: .primary, fullWidth: true))
                    }
                    Button("Empezar de nuevo", role: .destructive) { confirmsStartOver = true }
                        .buttonStyle(.cenitCapsule(.outline, size: .primary, fullWidth: true))
                }
                Text(verbatim: detail)
                    .cenitFont(.chartLabel)
                    .foregroundStyle(CenitColor.secondaryLabel)
                    .textSelection(.enabled)
            }
            .padding(.horizontal, CenitSpacing.screenMargin)
            .padding(.top, Self.topAir)
            .frame(maxWidth: Self.width, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .cenitScreenBackground()
        .foregroundStyle(CenitColor.label)
        .confirmationDialog(Text("¿Empezar de nuevo?"), isPresented: $confirmsStartOver, titleVisibility: .visible) {
            Button("Empezar de nuevo", role: .destructive, action: onStartOver)
            Button("Conservar mis datos", role: .cancel) {}
        } message: {
            Text("Tus datos actuales se guardan aparte en este iPhone y Curlift abre vacío.")
        }
    }
}
