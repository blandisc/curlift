import Testing
import Foundation
import SwiftUI
import SwiftData
import UIKit
import CenitCore
import CenitDesign
import CenitTools
import CenitConnect
import CenitConnectTesting
@testable import Cenit

/// Tu asistente v1: aplicar, descartar, deshacer, rehacer, conflicto, el modelo del iPhone, la clave, los permisos y quitar
/// la conexión; los textos de los cambios; Días por semana; y la pantalla a 820 y en AX3.
@MainActor
@Suite("Tu asistente", .serialized)
struct AssistantTests {
    @Test("La demostración intercepta Probar sin contactar al proveedor")
    func offlineDemo() async throws {
        let connector = AssistantDemo.connector()
        try #require(AssistantDemo.isOffline(connector))
        let before = AssistantDemo.interceptedRequests
        let result = await connector.test()
        #expect(AssistantDemo.interceptedRequests > before)
        #expect(result == .failed(.offline))
        #expect(!ConnectorServices.externalEnabled)
    }

    /// El almacén con los cambios del diseño (1 propuesto, 3 recientes).
    private func seeded() throws -> (AssistantModel, ModelContext) {
        let context = try makeContext()
        AssistantDemo.seedChanges(context: context, today: canvasToday)
        return (AssistantModel(context: context, now: canvasToday, connector: ConnectorServices.memorySettings()), context)
    }

    private func routine(_ name: String, _ context: ModelContext) -> Routine? {
        try? context.fetch(FetchDescriptor<Routine>(predicate: #Predicate { $0.name == name })).first
    }

    @Test("Los cambios del canvas: uno por revisar y tres recientes, con quién, cuándo y su botón")
    func rowsLikeTheCanvas() throws {
        let (model, _) = try seeded()
        #expect(model.pending.count == 1)
        let proposal = try #require(model.pending.first)
        #expect(proposal.title == "Crear la rutina «Brazos»")
        #expect(proposal.detail == "4 ejercicios · 12 series · los viernes")
        #expect(proposal.byline == "DeepSeek · hace 5 min")
        #expect(model.recent.map(\.title) == ["Movió Pierna al viernes", "Registró Rápido · 25 min", "Cambió press banca a 4 × 5"])
        #expect(model.recent.map(\.byline) == ["Siri · ayer", "Siri · lunes", "DeepSeek · 15 oct · deshecho"])
        #expect(model.recent.map(\.action) == [.undo, .undo, .redo])
        #expect(AssistantModel.pendingValue(1) == "1 por revisar")
        #expect(AssistantModel.pendingValue(0) == nil)
    }

    @Test("Aplicar crea la rutina; descartar no toca nada")
    func applyAndDiscard() throws {
        let (model, context) = try seeded()
        let id = try #require(model.pending.first?.id)
        #expect(routine("Brazos", context) == nil)
        model.apply(id)
        model.apply(id)
        model.discard(id)
        #expect(model.problem == nil)
        #expect(routine("Brazos", context) != nil)
        #expect(model.pending.isEmpty)
        #expect(model.recent.first?.title == "Creó la rutina Brazos")

        let (other, otherContext) = try seeded()
        other.discard(try #require(other.pending.first?.id))
        #expect(other.pending.isEmpty && routine("Brazos", otherContext) == nil)
        #expect(other.recent.first?.byline.hasSuffix("descartado") == true)
    }

    @Test func movementPreviewShowsBothDays() throws {
        let (model, context) = try seeded()
        let id = try #require(model.recent.first?.id)
        var change = try #require(PersistentAgentChangeLog(context: context).record(id: id)?.change)
        change.status = .proposed
        let text = AssistantChangeText(context: context, now: canvasToday)
        let detail = try #require(text.detail(change))
        #expect(detail.contains("lunes"))
        #expect(detail.contains("viernes"))
        #expect(detail.contains("→"))
    }

    @Test("Deshacer y rehacer: Pierna vuelve al lunes y otra vez al viernes")
    func undoRedo() throws {
        let (model, context) = try seeded()
        let move = try #require(model.recent.first)
        #expect(routine("Pierna", context)?.weekdays == [5])
        model.undo(move.id)
        #expect(routine("Pierna", context)?.weekdays == [1])
        #expect(model.recent.first { $0.id == move.id }?.action == .redo)
        model.redo(move.id)
        #expect(routine("Pierna", context)?.weekdays == [5])
        #expect(model.problem == nil)
    }

    @Test("Conflicto: si la persona cambió la rutina después, no se pisa y se explica")
    func conflict() throws {
        let (model, context) = try seeded()
        let move = try #require(model.recent.first)
        routine("Pierna", context)?.weekdays = [2]
        try context.save()
        model.undo(move.id)
        #expect(routine("Pierna", context)?.weekdays == [2])
        #expect(model.problem?.contains("cambiaste esa rutina después") == true)
        #expect(model.recent.first?.action == .undo)
    }

    @Test("El interruptor del modelo del iPhone se guarda")
    func onDeviceSwitch() throws {
        let suite = "cenit.pruebas.asistente.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let previous = ConnectorServices.defaults
        ConnectorServices.defaults = defaults
        defer { ConnectorServices.defaults = previous }
        let (model, _) = try seeded()
        #expect(model.usesOnDeviceModel)
        model.usesOnDeviceModel = false
        #expect(!ConnectorServices.usesOnDeviceModel)
        #expect(!AssistantModel(context: model.context, now: canvasToday).usesOnDeviceModel)
    }

    @Test("Un modelo externo: la clave, Probar, los permisos (salud aparte) y quitar la conexión")
    func connector() async throws {
        let server = FakeProviderServer()
        server.enqueue(FakeProviderServer.text("ok"))
        let settings = ConnectorSettings(secrets: InMemorySecretStore(), ledger: ConsentLedger(), storage: InMemoryConnectorConfigStorage(),
                                         session: server.session)
        let context = try makeContext()
        let model = AssistantModel(context: context, now: canvasToday, connector: settings)
        #expect(model.externalValue == "Sin conectar")
        settings.select(.deepseek)
        #expect(model.externalValue == "Sin clave")
        try settings.saveKey("sk-prueba-00004f2a")
        #expect(settings.maskedKey() == "sk-••••••••••4f2a")
        #expect(model.externalValue == "DeepSeek")
        guard case .succeeded = await settings.test() else { Issue.record("Probar debía funcionar"); return }
        try settings.setAllowed(.routines, true)
        try settings.setAllowed(.history, true)
        #expect(!settings.isAllowed(.health))
        #expect(throws: ConsentError.self) { try settings.setAllowed(.health, true) }
        settings.allowHealth()
        #expect(settings.isAllowed(.health))
        #expect(settings.disconnect())
        #expect(model.externalValue == "Sin conectar")
        #expect(!settings.hasKey(.deepseek))
    }

    @Test("Días por semana: el valor de la fila")
    func daysValue() throws {
        let context = try makeContext()
        #expect(TuData.daysValue(nil) == inRunLanguage("Sin elegir", en: "Not chosen"))
        #expect(TuData.spokenDays(nil) == TuData.daysValue(nil))
        let state = OnboardingState.current(in: context)
        state.daysPerWeek = 3
        state.plannedWeekdays = [1, 3, 5]
        #expect(TuData.daysValue(state) == "3 · L, X y V")
    }

    // MARK: Tamaños

    private func render<V: View>(_ view: V, name: String, size: CGSize, regular: Bool, dark: Bool = false,
                                 typeSize: UIContentSizeCategory = .large) throws {
        let host = UIHostingController(rootView: view)
        host.traitOverrides.horizontalSizeClass = regular ? .regular : .compact
        host.traitOverrides.userInterfaceStyle = dark ? .dark : .light
        host.traitOverrides.preferredContentSizeCategory = typeSize
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(origin: .zero, size: size)
        window.rootViewController = host
        window.isHidden = false
        host.view.frame = window.bounds
        host.view.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.8))
        let image = UIGraphicsImageRenderer(size: size).image { _ in
            host.view.drawHierarchy(in: host.view.bounds, afterScreenUpdates: true)
        }
        window.isHidden = true
        #expect(image.size == size)
        if let dir = ProcessInfo.processInfo.environment["CENIT_CAPTURE_DIR"], let data = image.pngData() {
            try data.write(to: URL(fileURLWithPath: dir).appending(path: "asistente-\(name).png"))
        }
    }

    private func screens() -> [(String, AnyView)] {
        [("asistente", AnyView(NavigationStack { AssistantView(onBack: {}) })),
         // Las hojas, dibujadas solas (una hoja presentada no sale en la captura).
         ("conectar", AnyView(ExternalModelSheet(settings: AssistantDemo.connector()).background(CenitColor.sheet))),
         ("dias", AnyView(DaysPerWeekSheet(now: canvasToday).background(CenitColor.sheet)))]
    }

    @Test func regular820AndAX3() throws {
        let context = try makeContext()
        AssistantDemo.seedChanges(context: context, today: canvasToday)
        let app = AppModel(clock: FixedClock(now: canvasToday))
        for (name, view) in screens() {
            let view = view.environment(app).modelContainer(context.container)
            try render(view, name: "820-\(name)", size: CGSize(width: 820, height: 1180), regular: true)
            try render(view, name: "ax3-\(name)", size: CGSize(width: 402, height: 2600), regular: false, typeSize: .accessibilityExtraLarge)
            try render(view, name: "oscuro-\(name)", size: CGSize(width: 402, height: 874), regular: false, dark: true)
        }
    }
}

@Suite("Copias de rutinas en Archivos", .serialized)
struct PlanArchiveFolderTests {
    private let suite = "PlanArchiveFolderTests.\(UUID().uuidString)"
    private let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)

    private func store() throws -> PlanArchiveFolder {
        let defaults = try #require(UserDefaults(suiteName: suite))
        return PlanArchiveFolder(defaults: defaults)
    }

    private func clean() {
        UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite)
        try? FileManager.default.removeItem(at: folder)
    }

    private var archive: PlanArchive {
        let date = Date(timeIntervalSinceReferenceDate: 0)
        let routine = RoutineRecord(key: "prueba", name: "Prueba", nameEN: "Test", toneRaw: "full",
                                    estimatedMinutes: 10, createdAt: date, weekdaysRaw: "", sortOrder: 0, items: [])
        return PlanArchive(createdAt: date, routines: [routine], exercises: [])
    }

    private func files() throws -> [URL] {
        try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
    }

    @Test func optInRestartAndDisconnect() async throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { clean() }
        let first = try store()
        try await first.saveIfNeeded(archive)
        #expect(try files().isEmpty)
        try await first.configure(folder, archive: archive)
        let reopened = try store()
        let status = await reopened.status()
        #expect(status.configured)
        #expect(status.folderName == folder.lastPathComponent)
        #expect(status.lastSaved != nil)
        try await reopened.save(archive)
        let copies = try files()
        #expect(copies.count == 2)
        let day = archive.createdAt.formatted(Date.ISO8601FormatStyle(timeZone: .current).year().month().day())
        for url in copies {
            #expect(url.lastPathComponent.hasPrefix("curlift-rutinas-\(day)-"))
            #expect(url.pathExtension == "json")
            let copy = try JSONDecoder().decode(PlanArchive.self, from: Data(contentsOf: url))
            #expect(copy == archive)
        }
        await reopened.disconnect()
        let disconnected = await first.status()
        #expect(!disconnected.configured)
        #expect(disconnected.folderName == nil)
        #expect(disconnected.lastSaved == nil)
        await #expect(throws: PlanArchiveFolder.Failure.notConfigured) { try await first.save(archive) }
        #expect(try files().count == 2)
    }

    @Test func replacesMissingCopyAfterRestart() async throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { clean() }
        let writer = try store()
        try await writer.configure(folder, archive: archive)
        let original = try #require(files().first)
        try FileManager.default.removeItem(at: original)
        let reopened = try store()
        try await reopened.saveIfNeeded(archive)
        let replacement = try #require(files().first)
        #expect(replacement != original)
        let restored = try JSONDecoder().decode(PlanArchive.self, from: Data(contentsOf: replacement))
        #expect(restored == archive)
        try await reopened.saveIfNeeded(archive)
        #expect(try files().count == 1)
    }

    @Test func automaticCopiesAndFailedChange() async throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { clean() }
        let writer = try store()
        try await writer.configure(folder, archive: archive)
        let original = try #require(files().first)
        let data = try Data(contentsOf: original)
        let status = await writer.status()
        await #expect(throws: PlanArchiveFolder.Failure.writeFailed) {
            try await writer.configure(original, archive: archive)
        }
        let unchanged = await writer.status()
        #expect(unchanged.lastSaved == status.lastSaved)
        #expect(unchanged.folderName == status.folderName)
        var later = archive
        later.createdAt = .now
        try await writer.saveIfNeeded(later)
        try await writer.saveIfNeeded(PlanArchive(createdAt: .now, routines: [], exercises: []))
        #expect(try files().count == 1)
        later.routines[0].name = "Otra"
        try await writer.saveIfNeeded(later)
        #expect(try files().count == 2)
        #expect(try Data(contentsOf: original) == data)
        PlanArchiveFolder.clear(in: try #require(UserDefaults(suiteName: suite)))
        try await writer.saveIfNeeded(archive)
        #expect(try files().count == 2)
        #expect(await writer.status().configured == false)
    }
}
