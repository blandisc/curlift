import Testing
import Foundation
import SwiftData
import SQLite3
@testable import Cenit

/// La huella del esquema: cada modelo con sus atributos (tipo, opcional, opciones) y sus relaciones, en texto estable.
enum SchemaFingerprint {
    static func text(_ schema: Schema) -> String {
        var lines: [String] = []
        for entity in schema.entities.sorted(by: { $0.name < $1.name }) {
            lines.append(entity.name)
            for attribute in entity.attributes.sorted(by: { $0.name < $1.name }) {
                let options = attribute.options.map { String(describing: $0) }.sorted()
                lines.append("  \(attribute.name): \(String(describing: attribute.valueType))\(attribute.isOptional ? "?" : "")"
                             + (options.isEmpty ? "" : " [\(options.joined(separator: ", "))]"))
            }
            for relationship in entity.relationships.sorted(by: { $0.name < $1.name }) {
                lines.append("  \(relationship.name) → \(relationship.destination) \(relationship.isToOneRelationship ? "1" : "n")"
                             + " \(String(describing: relationship.deleteRule)) inversa: \(relationship.inverseName ?? "-")")
            }
        }
        return lines.joined(separator: "\n") + "\n"
    }
}

/// El candado del esquema. Un cambio incompatible de un modelo dejaría el almacén de quien ya usa la app sin abrir. Estas
/// pruebas truenan antes de que eso salga
/// - la huella del esquema de hoy contra `Fixtures/esquema-v3.txt`, y las de V1 y V2 congelados contra las suyas
/// - los almacenes SQLite reales hechos con cada versión (`Fixtures/almacen-v1.store`, `-v2`, `-v3`), que el código de hoy tiene
///   que abrir (migrando si hace falta) y leer igual que su respaldo guardado (`almacen-v1.json`, `-v2`, `-v3`);
/// - las filas de esos almacenes, leídas del archivo con SQL antes y después de actualizar: ninguna se pierde ni cambia.
///
/// El procedimiento al cambiar un modelo es: versión nueva del esquema y su etapa de migración. Para volver a
/// generar los archivos de la versión de hoy (solo al declarar una versión nueva del esquema; los de V1 y V2 nunca se tocan):
/// `TEST_RUNNER_CENIT_REGENERAR_ESQUEMA=1 xcodebuild test-without-building … -only-testing:CenitTests/SchemaLockTests`.
@MainActor
@Suite("Candado del esquema", .serialized)
struct SchemaLockTests {
    static let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appending(path: "Fixtures")
    static let fingerprintURL = fixtures.appending(path: "esquema-v3.txt")
    static let storeURL = fixtures.appending(path: "almacen-v3.store")
    static let contentsURL = fixtures.appending(path: "almacen-v3.json")
    /// Lo que tiene la gente con la versión 2 (del 10 nov): no se regenera nunca.
    static let v2FingerprintURL = fixtures.appending(path: "esquema-v2.txt")
    static let v2StoreURL = fixtures.appending(path: "almacen-v2.store")
    static let v2ContentsURL = fixtures.appending(path: "almacen-v2.json")
    /// Lo que tiene la gente con la versión 1 (hasta el 10 nov 2026): no se regenera nunca.
    static let v1FingerprintURL = fixtures.appending(path: "esquema-v1.txt")
    static let v1StoreURL = fixtures.appending(path: "almacen-v1.store")
    static let v1ContentsURL = fixtures.appending(path: "almacen-v1.json")
    static var regenerating: Bool { ProcessInfo.processInfo.environment["CENIT_REGENERAR_ESQUEMA"] == "1" }

    static let howTo = """
    Cambió la forma de un modelo de SwiftData. Si se publica así, el almacén de quien ya usa Curlift puede no abrir.
    Qué hacer para cambiar un modelo sin perder datos:
    1. Congela los modelos de hoy en CenitSchemaV3 (una copia de sus clases, solo con lo guardado).
    2. Declara CenitSchemaV4 con los modelos nuevos y agrega la etapa V3 → V4 a CenitMigrationPlan.
    3. Deja los almacen-v*.store de antes como están (es lo que tiene la gente) y comprueba que la prueba los abre.
    4. Genera esquema-v4.txt y almacen-v4.* con TEST_RUNNER_CENIT_REGENERAR_ESQUEMA=1.
    5. Agrega el campo nuevo al respaldo (Backup.swift) y sube CenitBackup.currentFormatVersion si cambia el archivo.
    """

    @Test("La huella del esquema no cambió")
    func fingerprintIsLocked() throws {
        let current = SchemaFingerprint.text(CenitSchema.current)
        if Self.regenerating {
            try FileManager.default.createDirectory(at: Self.fixtures, withIntermediateDirectories: true)
            try current.write(to: Self.fingerprintURL, atomically: true, encoding: .utf8)
            return
        }
        try Self.expect(current, equals: Self.fingerprintURL)
    }

    @Test("V1 sigue congelado: su huella es la de los almacenes que ya tiene la gente")
    func v1IsFrozen() throws {
        try Self.expect(SchemaFingerprint.text(Schema(versionedSchema: CenitSchemaV1.self)), equals: Self.v1FingerprintURL)
        #expect(CenitMigrationPlan.schemas.count == 3)
        #expect(CenitMigrationPlan.stages.count == 2)
        // V2 es V1 más tu peso anotado; V3 es V2 más lo escrito sobre cada rutina.
        let v1 = Set(Schema(versionedSchema: CenitSchemaV1.self).entities.map(\.name))
        let v2 = Set(Schema(versionedSchema: CenitSchemaV2.self).entities.map(\.name))
        let v3 = Set(CenitSchema.current.entities.map(\.name))
        #expect(v2.subtracting(v1) == ["BodyWeightEntry"])
        #expect(v1.isSubset(of: v2))
        #expect(v3.subtracting(v2) == ["RoutineNote"])
        #expect(v2.isSubset(of: v3))
    }

    @Test("V2 sigue congelado: su huella es la de los almacenes que ya tiene la gente")
    func v2IsFrozen() throws {
        try Self.expect(SchemaFingerprint.text(Schema(versionedSchema: CenitSchemaV2.self)), equals: Self.v2FingerprintURL)
    }

    @Test("El almacén hecho con el esquema V1 abre con el código de hoy (migra a V3) y se lee igual")
    func v1StoreStillOpens() throws {
        let context = try #require(try Self.open(Self.v1StoreURL))
        var read = try BackupExport.make(from: context, now: .distantPast)
        // La semana ligera vive en los ajustes del aparato, no en el almacén.
        read.lightWeeks = nil
        var saved = try CenitBackup.read(try Data(contentsOf: Self.v1ContentsURL)).contents
        // El archivo guardado es del formato 1; lo de adentro tiene que ser igual.
        saved.formatVersion = CenitBackup.currentFormatVersion
        #expect(read.workouts.count == saved.workouts.count, "\(Self.howTo)")
        #expect(read.contents == saved, "Lo que se lee del almacén V1 cambió.\n\(Self.howTo)")
        // Ya migrado, guarda tu peso.
        context.insert(BodyWeightEntry(date: canvasToday, kilograms: 80))
        try context.save()
        #expect(try context.fetchCount(FetchDescriptor<BodyWeightEntry>()) == 1)
    }

    @Test("El almacén hecho con el esquema V2 abre con el código de hoy (migra a V3) y se lee igual, sin notas")
    func v2StoreStillOpens() throws {
        let context = try #require(try Self.open(Self.v2StoreURL))
        #expect(try context.fetchCount(FetchDescriptor<RoutineNote>()) == 0, "Las rutinas de antes quedan sin nota")
        var read = try BackupExport.make(from: context, now: .distantPast)
        read.lightWeeks = nil
        var saved = try CenitBackup.read(try Data(contentsOf: Self.v2ContentsURL)).contents
        saved.formatVersion = CenitBackup.currentFormatVersion
        #expect(read.bodyWeights?.isEmpty == false, "El almacén V2 trae pesos anotados")
        #expect(read.contents == saved, "Lo que se lee del almacén V2 cambió.\n\(Self.howTo)")
        // Ya migrado, guarda una nota sin tocar su rutina.
        let key = try #require(read.routines.first?.key)
        RoutineNotes.write("Agarre cerrado", for: key, in: context)
        try context.save()
        #expect(RoutineNotes.note(for: key, in: context)?.note == "Agarre cerrado")
        #expect(try BackupExport.make(from: context, now: .distantPast).routines == read.routines)
    }

    @Test("Actualizar no pierde ni cambia una sola fila de rutinas, sesiones, series y pesos", arguments: [1, 2])
    func everyRowSurvives(version: Int) throws {
        let original = Self.fixtures.appending(path: "almacen-v\(version).store")
        let before = try Self.rows(original)
        for table in Self.tables where version > 1 || table != "ZBODYWEIGHTENTRY" {
            #expect(before[table]?.isEmpty == false, "\(table) sin filas: la prueba no estaría comprobando nada")
        }
        let copy = try Self.copy(original)
        let container = try CenitSchema.makeContainer(inMemory: false, iCloud: false, url: copy)
        #expect(try ModelContext(container).fetchCount(FetchDescriptor<Routine>()) == before["ZROUTINE"]?.count)
        #expect(Self.lost(before, try Self.rows(copy)).isEmpty, "\(Self.howTo)")
    }

    /// El control de la prueba de arriba: con una fila menos en cualquiera de las tablas, tiene que fallar.
    @Test("Si se pierde una fila al actualizar, la comprobación lo dice", arguments: ["ZROUTINE", "ZROUTINEEXERCISE", "ZROUTINESET",
                                                                                "ZWORKOUT", "ZWORKOUTSET", "ZBODYWEIGHTENTRY"])
    func aLostRowIsNoticed(table: String) throws {
        let before = try Self.rows(Self.v2StoreURL)
        let copy = try Self.copy(Self.v2StoreURL)
        try Self.run("DELETE FROM \(table) WHERE Z_PK = (SELECT MAX(Z_PK) FROM \(table))", on: copy)
        let container = try CenitSchema.makeContainer(inMemory: false, iCloud: false, url: copy)
        #expect(try ModelContext(container).fetchCount(FetchDescriptor<UserProfile>()) >= 0)
        #expect(Self.lost(before, try Self.rows(copy)) == [table])
    }

    @Test("El almacén hecho con el esquema V3 abre con el código de hoy y se lee igual, con sus notas")
    func v3StoreStillOpens() throws {
        if Self.regenerating { try Self.regenerateStore() }
        let context = try #require(try Self.open(Self.storeURL))
        var read = try BackupExport.make(from: context, now: .distantPast)
        // La semana ligera vive en los ajustes del aparato, no en el almacén.
        read.lightWeeks = nil
        let saved = try CenitBackup.read(try Data(contentsOf: Self.contentsURL))
        #expect(read.workouts.count == saved.workouts.count, "\(Self.howTo)")
        #expect(read.routineNotes?.isEmpty == false, "El almacén V3 trae notas")
        #expect(read.contents == saved.contents, "Lo que se lee del almacén V3 cambió.\n\(Self.howTo)")
    }

    private static func expect(_ current: String, equals url: URL) throws {
        let saved = try String(contentsOf: url, encoding: .utf8)
        let added = Set(current.split(separator: "\n")).subtracting(saved.split(separator: "\n")).sorted()
        let removed = Set(saved.split(separator: "\n")).subtracting(current.split(separator: "\n")).sorted()
        #expect(current == saved, """
        \(Self.howTo)
        Nuevo: \(added.joined(separator: " | "))
        Ya no está: \(removed.joined(separator: " | "))
        """)
    }

    /// Una copia del almacén, abierta con el código de hoy (nil si no abre: la prueba ya lo dijo).
    private static func open(_ store: URL) throws -> ModelContext? {
        let copy = try copy(store)
        do {
            return ModelContext(try CenitSchema.makeContainer(inMemory: false, iCloud: false, url: copy))
        } catch {
            Issue.record("El almacén \(store.lastPathComponent) ya no abre: \(error)\n\(Self.howTo)")
            return nil
        }
    }

    private static func copy(_ store: URL) throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appending(path: "candado-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let copy = folder.appending(path: "Cenit.store")
        try FileManager.default.copyItem(at: store, to: copy)
        return copy
    }

    /// Las tablas donde vive lo que la persona hizo.
    private static let tables = ["ZROUTINE", "ZROUTINEEXERCISE", "ZROUTINESET", "ZWORKOUT", "ZWORKOUTSET", "ZBODYWEIGHTENTRY"]

    /// Todas las filas de esas tablas, con todas sus columnas, leídas del archivo sin pasar por la app. Menos dos que lleva el
    /// sistema: el número de la tabla (cambia al agregar otra) y el de veces que se guardó.
    private static func rows(_ store: URL) throws -> [String: [String]] {
        var result: [String: [String]] = [:]
        for table in tables {
            let columns = try run("SELECT name FROM pragma_table_info('\(table)') ORDER BY name", on: store)
                .filter { !["Z_ENT", "Z_OPT"].contains($0) }
            guard !columns.isEmpty else { continue }
            let row = columns.map { "'\($0)=' || quote(\($0))" }.joined(separator: " || '|' || ")
            result[table] = try run("SELECT \(row) FROM \(table) ORDER BY Z_PK", on: store)
        }
        return result
    }

    /// Las tablas de antes que ya no son iguales.
    private static func lost(_ before: [String: [String]], _ after: [String: [String]]) -> [String] {
        before.keys.filter { before[$0] != after[$0] }.sorted()
    }

    /// Corre una consulta y devuelve la primera columna.
    @discardableResult
    private static func run(_ sql: String, on store: URL) throws -> [String] {
        var db: OpaquePointer?
        defer { sqlite3_close(db) }
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        guard sqlite3_open(store.path, &db) == SQLITE_OK, sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else {
            throw CocoaError(.fileReadUnknown, userInfo: [NSLocalizedDescriptionKey: String(cString: sqlite3_errmsg(db))])
        }
        var values: [String] = []
        while true {
            switch sqlite3_step(statement) {
            case SQLITE_ROW: values.append(sqlite3_column_text(statement, 0).map { String(cString: $0) } ?? "")
            case SQLITE_DONE: return values
            default: throw CocoaError(.fileReadUnknown, userInfo: [NSLocalizedDescriptionKey: String(cString: sqlite3_errmsg(db))])
            }
        }
    }

    /// Hace el almacén de muestra con el esquema de hoy: el almacén rico de `BackupTests`, restaurado en disco y copiado a
    /// un solo archivo (`VACUUM INTO`, sin el `-wal`).
    private static func regenerateStore() throws {
        let backup = try BackupExport.make(from: try richBackupContext(), now: .distantPast)
        let folder = FileManager.default.temporaryDirectory.appending(path: "generar-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "Cenit.store")
        do {
            let container = try CenitSchema.makeContainer(inMemory: false, iCloud: false, url: url)
            let context = ModelContext(container)
            Seed.catalog(in: context)
            try BackupRestore.apply(backup, to: context)
            try context.save()
        }
        try? FileManager.default.removeItem(at: storeURL)
        var db: OpaquePointer?
        guard sqlite3_open(url.path, &db) == SQLITE_OK else { throw CocoaError(.fileReadUnknown) }
        defer { sqlite3_close(db) }
        let sql = "VACUUM INTO '\(storeURL.path.replacingOccurrences(of: "'", with: "''"))'"
        guard sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK else {
            throw CocoaError(.fileWriteUnknown, userInfo: [NSLocalizedDescriptionKey: String(cString: sqlite3_errmsg(db))])
        }
        // Lo que se guardó, leído de vuelta del almacén en disco (lo que la prueba compara).
        let reopened = ModelContext(try CenitSchema.makeContainer(inMemory: false, iCloud: false, url: url))
        var contents = try BackupExport.make(from: reopened, now: .distantPast, appVersion: "")
        // La semana ligera vive en los ajustes del aparato, no en el almacén.
        contents.lightWeeks = nil
        try contents.encoded().write(to: contentsURL, options: .atomic)
    }
}
