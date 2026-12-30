import SwiftUI
import SwiftData
import UniformTypeIdentifiers
import CenitCore
import CenitDesign

// Respaldo de Cénit en Ajustes: crear el archivo, cuándo fue el último y restaurar. La restauración también se abre desde la
// bienvenida ("Tengo un respaldo de Cénit", `RestoreBackupSheet`).

/// El texto del respaldo.
enum BackupText {
    /// El valor de la fila: "Hoy", "Ayer", "Hace 12 días" o "Nunca".
    static func lastValue(_ last: Date?, now: Date, calendar: Calendar = .current) -> String {
        guard let last else { return String(localized: "Nunca", comment: "Respaldo: nunca se hizo uno") }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: last), to: calendar.startOfDay(for: now)).day ?? 0
        switch days {
        case ..<1: return String(localized: "Hoy", comment: "Respaldo: el último fue hoy")
        case 1: return String(localized: "Ayer", comment: "Respaldo: el último fue ayer")
        default: return String(localized: "Hace \(days) días", comment: "Respaldo: el último")
        }
    }

    /// Lo que dice la hoja: "Último respaldo: hace 12 días" o "Todavía no tienes un respaldo".
    static func lastLine(_ last: Date?, now: Date) -> String {
        guard last != nil else { return String(localized: "Todavía no tienes un respaldo") }
        return String(localized: "Último respaldo: \(lastValue(last, now: now).lowercased(with: AppLanguage.locale))")
    }

    /// "214 sesiones, 5 rutinas y 21 ejercicios propios".
    static func contents(_ summary: CenitBackup.Summary) -> String {
        var parts = [String(localized: "\(summary.workouts) sesiones", comment: "Respaldo: lo que trae")]
        parts.append(String(localized: "\(summary.routines) rutinas", comment: "Respaldo: lo que trae"))
        if summary.customExercises > 0 {
            parts.append(String(localized: "\(summary.customExercises) ejercicios propios", comment: "Respaldo: lo que trae"))
        }
        if summary.programs > 0 { parts.append(String(localized: "tu programa", comment: "Respaldo: lo que trae")) }
        return parts.formatted(.list(type: .and).locale(AppLanguage.locale))
    }

    /// "Del".
    static func date(_ backup: CenitBackup) -> String {
        let day = backup.createdAt.formatted(.dateTime.day().month(.abbreviated).year().locale(AppLanguage.locale))
        return String(localized: "Del \(day)", comment: "Respaldo: la fecha en que se hizo")
    }

    /// Por qué no se puede usar el archivo.
    static func error(_ error: BackupReadError) -> String {
        switch error {
        case .notABackup:
            String(localized: "Este archivo no es un respaldo de Curlift. Elige el que empieza con «curlift-respaldo» o, si es de antes, con «cenit-respaldo».")
        case .newerFormat:
            String(localized: "Este respaldo lo hizo una versión más nueva de Curlift. Actualiza la app y vuelve a intentarlo. Tus datos no cambiaron.")
        case .damaged:
            String(localized: "Este respaldo está dañado o incompleto y no se puede usar. Tus datos no cambiaron.")
        }
    }
}

/// El respaldo como documento, para guardarlo en Archivos.
struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

/// Ajustes → Respaldo: crear el archivo con todo y restaurar uno.
struct BackupSheet: View {
    var allowRestore = true
    @Environment(AppModel.self) private var app
    @Environment(\.modelContext) private var context
    @State private var document: BackupDocument?
    @State private var exporting = false
    @State private var exportFailed = false
    @State private var last = BackupLog.last()

    @State private var picked: CenitBackup?
    @State private var exportedOmissions: Int?
    @State private var pendingOmissions = 0
    @State private var showingPlans = false

    var body: some View {
        SettingsDetailSheet(picked == nil ? Text("Respaldo") : Text("Revisar respaldo")) {
            if picked == nil {
                SettingsDetailCard { BackupComparison(file: nil, last: last) }
                if allowRestore {
                    SettingsDetailCard {
                        DisclosureRow(Text("Copias de rutinas"), subtitle: Text("Puedes usar iCloud Drive")) {
                            showingPlans = true
                        }
                    }
                }
            }
            SettingsDetailCard {
                if picked == nil {
                    Text("El respaldo completo incluye tu historial y datos de salud. Guárdalo en «En mi iPhone». No incluye claves.")
                        .cenitText(.supporting)
                        .fixedSize(horizontal: false, vertical: true)
                    CapsuleButton(.primary, fullWidth: true, wraps: true) { create() } label: { Text("Crear respaldo") }
                        .settingsDetailBreak()
                    if let exportedOmissions, exportedOmissions > 0 { BackupPhotoWarning() }
                }
                if exportFailed {
                    Text("No se pudo crear el respaldo. Inténtalo otra vez.")
                        .cenitText(.supporting).foregroundStyle(CenitColor.destructive)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if allowRestore {
                    RestorePanel(picked: $picked, onBackup: create, exportedOmissions: exportedOmissions)
                }
            }
        }
        .sheet(isPresented: $showingPlans) { PlanArchiveSheet() }
        .fileExporter(isPresented: $exporting, document: document, contentType: .json,
                      defaultFilename: CenitBackup.fileName(app.now)) { result in
            if case .success = result {
                BackupLog.record(.now)
                last = BackupLog.last()
                exportedOmissions = pendingOmissions
            } else if case .failure(let error) = result, (error as? CocoaError)?.code != .userCancelled {
                exportFailed = true
            }
            document = nil
        }
    }

    private func create() {
        do {
            let backup = try BackupExport.make(from: context, now: .now)
            pendingOmissions = backup.omittedPhotos
            document = BackupDocument(data: try backup.encoded())
            exportFailed = false
            exporting = true
        } catch {
            exportFailed = true
        }
    }
}

/// En la bienvenida: "Tengo un respaldo de Cénit".
struct RestoreBackupSheet: View {
    var onRestored: () -> Void

    @State private var picked: CenitBackup?

    var body: some View {
        CenitSheetScreen(fit: .content, background: CenitColor.background) {
            if picked == nil {
                SheetHeader(Text("Tengo un respaldo de Curlift"),
                            subtitle: Text("Elige el archivo que guardaste y Curlift queda como lo dejaste."))
            } else {
                SheetHeader(Text("Revisar respaldo"))
            }
            RestorePanel(picked: $picked, onRestored: onRestored)
        }
    }
}

private struct BackupPhotoWarning: View {
    var body: some View {
        Label("La copia que guardaste no incluye todas las fotos. Algunas superan el límite de tamaño.", systemImage: "exclamationmark.triangle")
            .cenitText(.supporting).fixedSize(horizontal: false, vertical: true)
    }
}

/// Las dos fuentes usan las mismas unidades y cuentan solo sesiones terminadas.
private struct BackupComparison: View {
    let file: CenitBackup?
    var last: Date?
    @Environment(AppModel.self) private var app
    @Environment(\.dynamicTypeSize) private var typeSize
    @Query(filter: #Predicate<Workout> { $0.endedAt != nil }) private var workouts: [Workout]
    @Query private var routines: [Routine]
    @Query(filter: #Predicate<Workout> { $0.endedAt == nil }) private var open: [Workout]

    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.cardPadding) {
            source(Text("En este iPhone"), symbol: "iphone", sessions: workouts.count, plans: routines.count,
                   detail: file == nil ? Text(BackupText.lastLine(last, now: app.now)) : nil)
            if let file {
                if !open.isEmpty {
                    Label("Restaurar reemplazará también tu sesión en curso.", systemImage: "exclamationmark.triangle")
                        .cenitText(.supporting)
                }
                CenitSeparator()
                let summary = file.summary
                source(Text("Archivo elegido"), symbol: "doc", sessions: summary.workouts, plans: summary.routines,
                       detail: Text(BackupText.date(file)))
                if summary.programs > 0 {
                    Text("Incluye tu programa").cenitText(.supporting)
                }
                if summary.customExercises > 0 {
                    Text("\(summary.customExercises) ejercicios propios").cenitText(.supporting)
                }
                if summary.openSession {
                    Text("Trae una sesión en curso: la retomas al restaurar.").cenitText(.supporting)
                }
                if file.omittedPhotos > 0 {
                    Text("\(file.omittedPhotos) fotos eran muy grandes y no vienen.").cenitText(.supporting)
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func source(_ title: Text, symbol: String, sessions: Int, plans: Int, detail: Text?) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.item) {
            let heading = Label { title.cenitFont(.rowTitle) } icon: { Image(systemName: symbol).cenitIcon(.inButton) }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: CenitSpacing.item) {
                    heading.fixedSize()
                    Spacer(minLength: 0)
                    detail?.cenitText(.meta).fixedSize()
                }
                VStack(alignment: .leading, spacing: CenitSpacing.inline) {
                    heading
                    detail?.cenitText(.meta)
                }
            }
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: CenitSpacing.item))
                : AnyLayout(HStackLayout(spacing: CenitSpacing.cardGap))
            layout {
                metric(sessions, Text("Sesiones"))
                metric(plans, Text("Rutinas"))
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func metric(_ value: Int, _ name: Text) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.line) {
            Text(value.formatted()).cenitText(.dataNumber, numeric: true)
            name.cenitText(.supporting)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Restaurar: elegir el archivo, ver lo que trae y confirmar que reemplaza lo de ahora.
struct RestorePanel: View {
    @Binding var picked: CenitBackup?
    var onBackup: (() -> Void)?
    var exportedOmissions: Int?
    @State private var fileFailed = false
    var onRestored: () -> Void = {}

    @Environment(AppModel.self) private var app
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var picking = false
    @State private var readError: BackupReadError?
    @State private var confirming = false
    @State private var restoreFailed = false

    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            if let picked {
                if onBackup == nil { CenitCard { BackupComparison(file: picked) } }
                else { BackupComparison(file: picked) }
                Text("Al restaurar, los datos del archivo reemplazarán los de este iPhone.")
                    .cenitText(.supporting).fixedSize(horizontal: false, vertical: true)
                if let onBackup {
                    if let exportedOmissions, exportedOmissions > 0 {
                        BackupPhotoWarning()
                    } else if exportedOmissions != nil {
                        Label("Copia guardada", systemImage: "checkmark.circle.fill").cenitText(.supporting)
                    } else {
                        CapsuleButton(.primary, fullWidth: true, wraps: true, action: onBackup) { Text("Guardar una copia antes") }
                    }
                }
                CapsuleButton(.destructive, fullWidth: true, wraps: true) { confirming = true } label: { Text("Restaurar este respaldo") }
                Button { picking = true } label: {
                    Text("Elegir otro archivo").cenitText(.supporting, weight: .semibold)
                        .frame(maxWidth: .infinity, minHeight: CenitButtonHeight.minTapTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            } else {
                CapsuleButton(.secondary, fullWidth: true, wraps: true) { picking = true } label: { Text("Restaurar un respaldo") }
            }
            if fileFailed {
                Text("No se pudo abrir el archivo. Verifica que esté descargado y elige otro si hace falta.").cenitText(.meta)
            }
            if let readError {
                Text(BackupText.error(readError)).cenitFont(.meta).foregroundStyle(CenitColor.secondaryLabel)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if restoreFailed {
                Text("No se pudo restaurar el respaldo. Tus datos siguen como estaban.")
                    .cenitFont(.meta).foregroundStyle(CenitColor.secondaryLabel)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .fileImporter(isPresented: $picking, allowedContentTypes: [.json, .data]) { result in
            do {
                let url = try result.get()
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                read(try Data(contentsOf: url))
            } catch {
                guard (error as? CocoaError)?.code != .userCancelled else { return }
                picked = nil
                restoreFailed = false
                readError = nil
                fileFailed = true
            }
        }
        .cenitConfirm(isPresented: $confirming, title: Text("¿Reemplazar tus datos con este respaldo?"),
                      message: Text("Todo lo que tienes ahora en este iPhone se borra y queda lo del respaldo: \(picked.map { BackupText.contents($0.summary) } ?? ""). No se puede deshacer."),
                      confirm: Text("Reemplazar mis datos"), cancel: Text("Conservar mis datos")) { restore() }
        #if DEBUG
        .task { openDemo() }
        #endif
    }

    private func read(_ data: Data) {
        fileFailed = false
        restoreFailed = false
        do {
            picked = try CenitBackup.read(data)
            readError = nil
        } catch {
            picked = nil
            readError = error
        }
    }

    private func restore() {
        guard let picked else { return }
        do {
            try app.restoreBackup(picked, context: context)
            ChatStore.reset()
            dismiss()
            onRestored()
        } catch {
            restoreFailed = true
        }
    }

    #if DEBUG
    /// La muestra anterior tiene menos sesiones para comprobar que la vista distingue ambas fuentes.
    private func openDemo() {
        let state = LaunchFlags.string("cenitAjustes")
        guard state == "restaurar" || state == "restaurar-confirma", picked == nil,
              var backup = try? BackupExport.make(from: context, now: app.now) else { return }
        if LaunchFlags.string("cenitCopiaAnterior") == "YES" {
            backup.createdAt = app.now.addingTimeInterval(-7 * 86_400)
            backup.workouts = Array(backup.workouts.sorted { $0.startedAt < $1.startedAt }.prefix(200))
        }
        guard let data = try? backup.encoded() else { return }
        read(data)
        if state == "restaurar-confirma" { confirming = true }
    }
    #endif
}
