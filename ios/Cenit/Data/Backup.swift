import Foundation
import SwiftData
import os
import CenitCore
import CenitDesign

// Respaldo de Cénit: UN archivo JSON con todo lo de la persona, para que sus datos no vivan solo en este iPhone. Se crea en
// Ajustes → Respaldo y se restaura ahí mismo o en la bienvenida ("Tengo un respaldo de Cénit").
//
// El formato (`CenitBackup`, versión `formatVersion`):
// - Son estructuras `Codable` propias, no los `@Model`: así un cambio de los modelos no cambia el archivo sin querer, y
//   un archivo viejo se sigue leyendo. Cada registro lleva los mismos nombres que los atributos del modelo
//   (`BackupTests` revisa que ninguno se quede fuera).
// - Las relaciones van por clave: una serie dice `exerciseKey`; las series van dentro de su sesión, los ejercicios de la
//   rutina dentro de su rutina, las semanas y los días dentro de su programa.
// - Los valores que ya se guardan como JSON (descanso, progresión, la sesión en curso, el cambio del asistente) van tal
//   cual, en base64: se restauran idénticos.
// - Las fechas van en segundos desde el 1 de enero de 2001 (la referencia de Apple): se restauran exactas.
// - Las fotos (ejercicios propios y perfil) van si pesan hasta `photoLimitBytes`; las más grandes se dejan fuera y se
//   cuentan en `omittedPhotos`.
// - **Nunca** lleva claves de API ni nada del Llavero: los modelos externos y sus permisos no viven en el almacén.
// - Los ejercicios del catálogo van enteros: también se les cambia el nombre, los músculos, cómo se miden y la foto. Al
//   restaurar quedan como en el archivo; lo que el catálogo ajustó después se les aplica igual que al actualizar la app
//   (`LibraryCatalog.upgrade`).
//
// Restaurar reemplaza todo en un solo guardado (`BackupRestore.apply`): si algo falla, se deshace y lo de antes queda
// intacto. Un archivo de una versión más nueva o dañado no toca nada.

/// El archivo de respaldo.
struct CenitBackup: Codable, Equatable {
    /// La marca del archivo: lo distingue de cualquier otro JSON.
    static let formatName = "cenit-respaldo"
    /// La versión del formato que escribe esta app. Una app solo lee hasta su versión. 2: agrega `bodyWeights`, tu peso
    /// anotado a mano. Un archivo de la versión 1 se lee igual (sin pesos); una app con la versión 1 ya no lee uno de la 2
    /// (pide actualizar) en lugar de perder tus pesos sin decir nada. 3: agrega `routineNotes`, lo escrito sobre cada
    /// rutina. Los archivos de la 1 y la 2 se leen igual, sin notas.
    static let currentFormatVersion = 3
    /// Las fotos más pesadas no entran (el archivo se haría enorme): se cuentan en `omittedPhotos`.
    static let photoLimitBytes = 2_000_000

    var format = Self.formatName
    var formatVersion = Self.currentFormatVersion
    var createdAt: Date
    /// La versión de la app que lo creó ("1.4 (37)").
    var appVersion: String
    var omittedPhotos = 0

    var exercises: [ExerciseRecord] = []
    var routines: [RoutineRecord] = []
    var workouts: [WorkoutRecord] = []
    var programs: [ProgramRecord] = []
    var gyms: [GymRecord] = []
    var daySwaps: [DaySwapRecord] = []
    /// Tu peso anotado a mano (formato 2). Nil en los archivos de la versión 1 y cuando no hay ninguno.
    var bodyWeights: [BodyWeightRecord]?
    /// Las semanas ligeras: sin ellas, al restaurar lo ligero contaría como una bajada. Nil en archivos de antes.
    var lightWeeks: [LightWeek]?
    /// Lo escrito sobre cada rutina (formato 3). Nil en los archivos de antes y cuando no hay nada escrito.
    var routineNotes: [RoutineNoteRecord]?
    var agentChanges: [AgentChangeBackupRecord] = []
    var preferences: PreferencesRecord?
    var goals: WeeklyGoalsRecord?
    var profile: ProfileRecord?
    var settings: SettingsRecord?
    var onboarding: OnboardingRecord?

    /// Lo mismo sin la fecha ni la versión de la app (para comparar dos respaldos de los mismos datos).
    var contents: CenitBackup {
        var copy = self
        copy.createdAt = .distantPast
        copy.appVersion = ""
        return copy
    }
}

// MARK: - Registros

struct ExerciseRecord: Codable, Equatable, Sendable {
    var key: String
    var name: String
    var nameEN: String
    var equipment: String
    var equipmentEN: String
    var muscleRaw: String
    var loadKindRaw: String
    var isBodyweight: Bool
    var restSettingData: Data?
    var isCustom: Bool
    var isHidden: Bool
    var nameLanguage: String
    var imageName: String?
    var photoData: Data?
    var secondaryMusclesRaw: String
    var measureRaw: String
    var isUnilateral: Bool
    var progressionData: Data?
    var note: String?
    var createdAt: Date?
}

struct RoutineRecord: Codable, Equatable, Sendable {
    var key: String
    var name: String
    var nameEN: String
    var toneRaw: String
    var estimatedMinutes: Int
    var createdAt: Date
    var imageName: String?
    var weekdaysRaw: String
    var sortOrder: Int
    var items: [RoutineExerciseRecord]
}

struct RoutineExerciseRecord: Codable, Equatable, Sendable {
    var order: Int
    var exerciseKey: String?
    var supersetGroup: Int?
    var pinnedNote: String?
    var pinnedNoteEN: String?
    var progressionData: Data?
    var minReps: Int?
    var maxReps: Int?
    var trainingMax: Double?
    var sets: [RoutineSetRecord]
}

struct RoutineSetRecord: Codable, Equatable, Sendable {
    var order: Int
    var kindRaw: String
    var sideRaw: String
    var weight: Double
    var reps: Int
    var seconds: Int?
    var targetRPE: Double?
    var dropWeightsData: Data?
}

struct WorkoutRecord: Codable, Equatable {
    var startedAt: Date
    var endedAt: Date?
    var routineName: String
    var routineKey: String
    var typeRaw: String
    var effortRaw: String?
    var notes: String?
    var endedEarly: Bool
    var sessionData: Data?
    var activeKilocalories: Double?
    var averageHeartRate: Double?
    var peakHeartRate: Double?
    var estimatedEffortScore: Int?
    var healthWorkoutID: String?
    var programTagData: Data?
    var weightUnitRaw: String?
    var sets: [WorkoutSetRecord]
}

struct WorkoutSetRecord: Codable, Equatable {
    var order: Int
    var exerciseKey: String?
    var slot: String
    var setIndex: Int
    var weight: Double
    var reps: Int
    var seconds: Int?
    var kindRaw: String
    var sideRaw: String
    var rpe: Double?
    var repSourceRaw: String
    var dropSegmentsData: Data?
    var targetWeight: Double
    var targetReps: Int
    var note: String?
    var completedAt: Date
}

struct ProgramRecord: Codable, Equatable {
    var runID: String
    var programID: String
    var programData: Data?
    var startedAt: Date
    var pausedAt: Date?
    var endedAt: Date?
    var trainingMaxesData: Data?
    var closedCyclesData: Data?
    var trainingMaxLogData: Data?
    var weeks: [ProgramWeekRecord]
    var days: [ProgramDayRecord]
}

struct ProgramWeekRecord: Codable, Equatable {
    var index: Int
    var kindRaw: String
    var acceptedDeload: Bool
}

struct ProgramDayRecord: Codable, Equatable {
    var dayID: String
    var order: Int
    var preferredWeekday: Int?
    var routineKey: String
}

struct GymRecord: Codable, Equatable {
    var id: String
    var name: String
    var createdAt: Date
    var isActive: Bool
    var barsData: Data?
    var platesData: Data?
    var dumbbellMinimum: Double
    var dumbbellMaximum: Double
    var dumbbellStep: Double
    var machineStep: Double
    var hasWeightBelt: Bool
    var unitRaw: String
}

struct DaySwapRecord: Codable, Equatable {
    var weekStart: Date
    var fromWeekday: Int
    var toWeekday: Int
    var createdAt: Date
    var routineKey: String
}

struct BodyWeightRecord: Codable, Equatable {
    var date: Date
    var kilograms: Double
}

struct RoutineNoteRecord: Codable, Equatable {
    var routineKey: String
    var explanationData: Data?
    var editedExplanation: String?
    var note: String?
    var updatedAt: Date
}

struct AgentChangeBackupRecord: Codable, Equatable {
    var changeID: String
    var date: Date
    var actorData: Data?
    var actorKind: String
    var tool: String
    var magnitudeRaw: String
    var statusRaw: String
    var changeData: Data?
    var resolvedAt: Date?
}

struct PreferencesRecord: Codable, Equatable {
    var restSettingData: Data?
    var suggestedWarmup: Bool
    var benchMode: Bool
}

struct WeeklyGoalsRecord: Codable, Equatable {
    var workouts: Int
    var minutes: Int
    var kilocalories: Int
    var setsPerMuscle: Int
    var metricRaw: String
    var setByYouAt: Date?
    var pausesJSON: String
    var bodyWeightGoal: Double?
}

struct ProfileRecord: Codable, Equatable {
    var name: String
    var photoData: Data?
    var birthDate: Date?
    var heightCentimeters: Double?
    var bodyMassKilograms: Double?
    var focusRaw: String?
}

struct SettingsRecord: Codable, Equatable {
    var massUnitRaw: String
    var restEndSound: Bool
    var restEndVibration: Bool
    var keepScreenOn: Bool
    var reminderEnabled: Bool
    var reminderMinutes: Int
}

struct OnboardingRecord: Codable, Equatable {
    var daysPerWeek: Int
    var plannedWeekdaysRaw: String
    var remindersEnabled: Bool
    var healthRequestedAt: Date?
    var completedAt: Date?
}

// MARK: - Leer y escribir el archivo

/// Por qué no se puede usar un archivo.
enum BackupReadError: Error, Equatable {
    /// No es un respaldo de Cénit (otro JSON, un CSV, una foto).
    case notABackup
    /// Lo hizo una versión más nueva de Cénit: hay que actualizar la app.
    case newerFormat(Int)
    /// Es un respaldo, pero está dañado o incompleto.
    case damaged
}

extension CenitBackup {
    private struct Header: Decodable {
        var format: String?
        var formatVersion: Int?
    }

    static func encoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        encoder.dateEncodingStrategy = .deferredToDate
        encoder.dataEncodingStrategy = .base64
        return encoder
    }

    static func decoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .deferredToDate
        decoder.dataDecodingStrategy = .base64
        return decoder
    }

    func encoded() throws -> Data { try Self.encoder().encode(self) }

    /// Lee un archivo sin tocar nada: primero la marca y la versión, después todo.
    static func read(_ data: Data) throws(BackupReadError) -> CenitBackup {
        guard let header = try? decoder().decode(Header.self, from: data) else {
            if looksCut(data) { throw .damaged }
            throw .notABackup
        }
        guard header.format == formatName, let version = header.formatVersion else { throw .notABackup }
        guard version <= currentFormatVersion else { throw .newerFormat(version) }
        do {
            return try decoder().decode(CenitBackup.self, from: data)
        } catch {
            throw .damaged
        }
    }

    /// Un respaldo que se quedó a medias (la descarga o la copia se cortó) ya no es un JSON válido, pero se reconoce por cómo
    /// empieza: las claves van en orden y la primera siempre es `agentChanges`.
    private static func looksCut(_ data: Data) -> Bool {
        data.starts(with: Data(#"{"agentChanges":"#.utf8))
    }

    /// "curlift-respaldo-2026-11-10.json". Solo cambió el nombre del archivo: la marca de adentro (`formatName`) sigue igual, para
    /// que los respaldos de cuando la app se llamaba Cénit se abran, y al revés.
    static func fileName(_ date: Date) -> String {
        "curlift-respaldo-\(date.formatted(Date.ISO8601FormatStyle(timeZone: .current).year().month().day())).json"
    }

    static var appVersion: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(version) (\(build))"
    }
}

// MARK: - Lo que trae

extension CenitBackup {
    /// Lo que se cuenta en el resumen ("214 sesiones, 5 rutinas y 21 ejercicios propios").
    struct Summary: Equatable {
        var workouts: Int
        var routines: Int
        var customExercises: Int
        var programs: Int
        var openSession: Bool
    }

    var summary: Summary {
        Summary(workouts: workouts.filter { $0.endedAt != nil }.count, routines: routines.count,
                customExercises: exercises.filter(\.isCustom).count, programs: programs.count,
                openSession: workouts.contains { $0.endedAt == nil })
    }

    /// No trae nada de la persona (un respaldo de una app recién instalada).
    var isEmpty: Bool {
        workouts.isEmpty && routines.isEmpty && programs.isEmpty && !exercises.contains(where: \.isCustom)
    }
}

// MARK: - Crear

@MainActor
enum BackupExport {
    /// Toma todo lo del almacén. No cambia nada.
    /// `photoLimit` nil lleva todas las fotos (la copia de lo de antes que usa la restauración si falla).
    static func make(from context: ModelContext, now: Date, appVersion: String = CenitBackup.appVersion,
                     photoLimit: Int? = CenitBackup.photoLimitBytes) throws -> CenitBackup {
        var backup = CenitBackup(createdAt: now, appVersion: appVersion)
        var omitted = 0
        func photo(_ data: Data?) -> Data? {
            guard let data else { return nil }
            guard data.count <= photoLimit ?? .max else {
                omitted += 1
                return nil
            }
            return data
        }

        backup.exercises = try context.fetch(FetchDescriptor<Exercise>()).map { e in
            ExerciseRecord(key: e.key, name: e.name, nameEN: e.nameEN, equipment: e.equipment, equipmentEN: e.equipmentEN,
                           muscleRaw: e.muscleRaw, loadKindRaw: e.loadKindRaw, isBodyweight: e.isBodyweight,
                           restSettingData: e.restSettingData, isCustom: e.isCustom, isHidden: e.isHidden,
                           nameLanguage: e.nameLanguage, imageName: e.imageName, photoData: photo(e.photoData),
                           secondaryMusclesRaw: e.secondaryMusclesRaw, measureRaw: e.measureRaw, isUnilateral: e.isUnilateral,
                           progressionData: e.progressionData, note: e.note, createdAt: e.createdAt)
        }
        .sorted { ($0.key, $0.name) < ($1.key, $1.name) }

        backup.routines = try context.fetch(FetchDescriptor<Routine>()).map { r in
            RoutineRecord(key: r.key, name: r.name, nameEN: r.nameEN, toneRaw: r.toneRaw, estimatedMinutes: r.estimatedMinutes,
                          createdAt: r.createdAt, imageName: r.imageName, weekdaysRaw: r.weekdaysRaw, sortOrder: r.sortOrder,
                          items: r.sortedItems.map { i in
                              RoutineExerciseRecord(order: i.order, exerciseKey: i.exercise?.key, supersetGroup: i.supersetGroup,
                                                    pinnedNote: i.pinnedNote, pinnedNoteEN: i.pinnedNoteEN,
                                                    progressionData: i.progressionData, minReps: i.minReps, maxReps: i.maxReps,
                                                    trainingMax: i.trainingMax, sets: i.sortedSets.map { s in
                                                        RoutineSetRecord(order: s.order, kindRaw: s.kindRaw, sideRaw: s.sideRaw,
                                                                         weight: s.weight, reps: s.reps, seconds: s.seconds,
                                                                         targetRPE: s.targetRPE, dropWeightsData: s.dropWeightsData)
                                                    })
                          })
        }
        .sorted { ($0.createdAt, $0.key) < ($1.createdAt, $1.key) }

        backup.workouts = try context.fetch(FetchDescriptor<Workout>()).map { w in
            WorkoutRecord(startedAt: w.startedAt, endedAt: w.endedAt, routineName: w.routineName, routineKey: w.routineKey,
                          typeRaw: w.typeRaw, effortRaw: w.effortRaw, notes: w.notes, endedEarly: w.endedEarly,
                          sessionData: w.sessionData, activeKilocalories: w.activeKilocalories,
                          averageHeartRate: w.averageHeartRate, peakHeartRate: w.peakHeartRate,
                          estimatedEffortScore: w.estimatedEffortScore, healthWorkoutID: w.healthWorkoutID,
                          programTagData: w.programTagData, weightUnitRaw: w.weightUnitRaw,
                          sets: (w.sets ?? []).sorted { ($0.order, $0.setIndex, $0.slot) < ($1.order, $1.setIndex, $1.slot) }.map { s in
                              WorkoutSetRecord(order: s.order, exerciseKey: s.exercise?.key, slot: s.slot, setIndex: s.setIndex,
                                               weight: s.weight, reps: s.reps, seconds: s.seconds, kindRaw: s.kindRaw,
                                               sideRaw: s.sideRaw, rpe: s.rpe, repSourceRaw: s.repSourceRaw,
                                               dropSegmentsData: s.dropSegmentsData, targetWeight: s.targetWeight,
                                               targetReps: s.targetReps, note: s.note, completedAt: s.completedAt)
                          })
        }
        .sorted { ($0.startedAt, $0.routineKey) < ($1.startedAt, $1.routineKey) }

        backup.programs = try context.fetch(FetchDescriptor<EnrolledProgram>()).map { p in
            ProgramRecord(runID: p.runID, programID: p.programID, programData: p.programData, startedAt: p.startedAt,
                          pausedAt: p.pausedAt, endedAt: p.endedAt, trainingMaxesData: p.trainingMaxesData,
                          closedCyclesData: p.closedCyclesData, trainingMaxLogData: p.trainingMaxLogData,
                          weeks: p.sortedWeeks.map { ProgramWeekRecord(index: $0.index, kindRaw: $0.kindRaw, acceptedDeload: $0.acceptedDeload) },
                          days: p.sortedDays.map {
                              ProgramDayRecord(dayID: $0.dayID, order: $0.order, preferredWeekday: $0.preferredWeekday,
                                               routineKey: $0.routineKey)
                          })
        }
        .sorted { ($0.startedAt, $0.runID) < ($1.startedAt, $1.runID) }

        backup.gyms = try context.fetch(FetchDescriptor<Gym>()).map { g in
            GymRecord(id: g.id, name: g.name, createdAt: g.createdAt, isActive: g.isActive, barsData: g.barsData,
                      platesData: g.platesData, dumbbellMinimum: g.dumbbellMinimum, dumbbellMaximum: g.dumbbellMaximum,
                      dumbbellStep: g.dumbbellStep, machineStep: g.machineStep, hasWeightBelt: g.hasWeightBelt, unitRaw: g.unitRaw)
        }
        .sorted { ($0.createdAt, $0.id) < ($1.createdAt, $1.id) }

        backup.daySwaps = try context.fetch(FetchDescriptor<DaySwap>()).map { d in
            DaySwapRecord(weekStart: d.weekStart, fromWeekday: d.fromWeekday, toWeekday: d.toWeekday, createdAt: d.createdAt,
                          routineKey: d.routineKey)
        }
        .sorted { ($0.createdAt, $0.weekStart, $0.toWeekday) < ($1.createdAt, $1.weekStart, $1.toWeekday) }

        let weights = try context.fetch(FetchDescriptor<BodyWeightEntry>()).map { BodyWeightRecord(date: $0.date, kilograms: $0.kilograms) }
            .sorted { ($0.date, $0.kilograms) < ($1.date, $1.kilograms) }
        backup.bodyWeights = weights.isEmpty ? nil : weights
        let light = LightWeek.stored()
        backup.lightWeeks = light.isEmpty ? nil : light

        let notes = try context.fetch(FetchDescriptor<RoutineNote>()).map { n in
            RoutineNoteRecord(routineKey: n.routineKey, explanationData: n.explanationData, editedExplanation: n.editedExplanation,
                              note: n.note, updatedAt: n.updatedAt)
        }
        .sorted { ($0.routineKey, $0.updatedAt) < ($1.routineKey, $1.updatedAt) }
        backup.routineNotes = notes.isEmpty ? nil : notes

        backup.agentChanges = try context.fetch(FetchDescriptor<AgentChangeRecord>()).map { a in
            AgentChangeBackupRecord(changeID: a.changeID, date: a.date, actorData: a.actorData, actorKind: a.actorKind, tool: a.tool,
                                    magnitudeRaw: a.magnitudeRaw, statusRaw: a.statusRaw, changeData: a.changeData,
                                    resolvedAt: a.resolvedAt)
        }
        .sorted { ($0.date, $0.changeID) < ($1.date, $1.changeID) }

        if let p = try context.fetch(FetchDescriptor<Preferences>()).first {
            backup.preferences = PreferencesRecord(restSettingData: p.restSettingData, suggestedWarmup: p.suggestedWarmup,
                                                   benchMode: p.benchMode)
        }
        if let g = try context.fetch(FetchDescriptor<WeeklyGoals>()).first {
            backup.goals = WeeklyGoalsRecord(workouts: g.workouts, minutes: g.minutes, kilocalories: g.kilocalories,
                                             setsPerMuscle: g.setsPerMuscle, metricRaw: g.metricRaw, setByYouAt: g.setByYouAt,
                                             pausesJSON: g.pausesJSON, bodyWeightGoal: g.bodyWeightGoal)
        }
        if let u = try context.fetch(FetchDescriptor<UserProfile>()).first {
            backup.profile = ProfileRecord(name: u.name, photoData: photo(u.photoData), birthDate: u.birthDate,
                                           heightCentimeters: u.heightCentimeters, bodyMassKilograms: u.bodyMassKilograms,
                                           focusRaw: u.focusRaw)
        }
        if let s = try context.fetch(FetchDescriptor<AppSettings>()).first {
            backup.settings = SettingsRecord(massUnitRaw: s.massUnitRaw, restEndSound: s.restEndSound,
                                             restEndVibration: s.restEndVibration, keepScreenOn: s.keepScreenOn,
                                             reminderEnabled: s.reminderEnabled, reminderMinutes: s.reminderMinutes)
        }
        if let o = try context.fetch(FetchDescriptor<OnboardingState>()).first {
            backup.onboarding = OnboardingRecord(daysPerWeek: o.daysPerWeek, plannedWeekdaysRaw: o.plannedWeekdaysRaw,
                                                 remindersEnabled: o.remindersEnabled, healthRequestedAt: o.healthRequestedAt,
                                                 completedAt: o.completedAt)
        }
        backup.omittedPhotos = omitted
        return backup
    }

    /// Escribe el respaldo en un archivo temporal (para guardarlo en Archivos).
    static func file(from context: ModelContext, now: Date) throws -> URL {
        let data = try make(from: context, now: now).encoded()
        let url = FileManager.default.temporaryDirectory.appending(path: CenitBackup.fileName(now))
        try data.write(to: url, options: .atomic)
        return url
    }
}

// MARK: - Cuándo fue el último

/// Cuándo se guardó el último respaldo (en este iPhone, fuera del almacén: restaurar no lo cambia).
enum BackupLog {
    static let key = "cenitUltimoRespaldo"

    static func last(_ defaults: UserDefaults = .standard) -> Date? { defaults.object(forKey: key) as? Date }

    static func record(_ date: Date, defaults: UserDefaults = .standard) { defaults.set(date, forKey: key) }
}

// MARK: - Restaurar

@MainActor
enum BackupRestore {
    /// Reemplaza todo el almacén con el respaldo, en un solo guardado y en el mismo contexto (así las pantallas, que
    /// tienen objetos de ese contexto, ven los borrados como siempre). Si el guardado falla, el contexto vuelve a lo de
    /// antes con la misma receta: antes de empezar se toma una copia completa (con todas las fotos) y se vuelve a poner.
    /// No se usa `rollback()`: con cientos de borrados e inserciones, SwiftData a veces truena en una aserción al
    /// deshacerlos. El almacén nunca recibe nada del respaldo; a lo más, una copia igual de lo que ya tenía.
    /// Los ejercicios del catálogo no se borran: quedan como están en el archivo.
    static func apply(_ backup: CenitBackup, to context: ModelContext,
                      save: (ModelContext) throws -> Void = { try $0.save() }) throws {
        let autosave = context.autosaveEnabled
        context.autosaveEnabled = false
        defer { context.autosaveEnabled = autosave }
        // Lo pendiente va primero: así la copia de antes es igual a lo que hay en el almacén.
        if context.hasChanges { try context.save() }
        let before = try BackupExport.make(from: context, now: backup.createdAt, photoLimit: nil)
        do {
            try replace(with: LibraryCatalog.upgrade(backup), in: context)
            try save(context)
        } catch {
            do {
                try replace(with: before, in: context)
                context.saveOrReport()
            } catch {
                BackupRestore.log.error("No se pudo volver a lo de antes: \(error.localizedDescription, privacy: .public)")
            }
            throw error
        }
    }

    static let log = Logger(subsystem: "com.cenit.app", category: "respaldo")

    private static func replace(with backup: CenitBackup, in context: ModelContext) throws {
        // 1. Fuera lo de ahora (menos el catálogo).
        let existing = try context.fetch(FetchDescriptor<Exercise>())
        var catalog: [String: Exercise] = [:]
        for exercise in existing {
            if exercise.isCustom {
                context.delete(exercise)
            } else {
                catalog[exercise.key] = catalog[exercise.key] ?? exercise
            }
        }
        for model in CenitSchema.models where ObjectIdentifier(model) != ObjectIdentifier(Exercise.self) {
            try deleteAll(model, in: context)
        }

        // 2. Los ejercicios, enteros: los del catálogo sobre el que ya está; los propios (y los que el catálogo ya no trae), nuevos.
        var byKey: [String: Exercise] = [:]
        for record in backup.exercises {
            if !record.isCustom, let found = catalog[record.key] {
                fill(found, from: record)
                byKey[record.key] = found
                continue
            }
            let exercise = Exercise(key: record.key, name: record.name, nameEN: record.nameEN, equipment: record.equipment,
                                    equipmentEN: record.equipmentEN, muscle: .chest, load: .barbell)
            exercise.isCustom = record.isCustom
            fill(exercise, from: record)
            context.insert(exercise)
            byKey[record.key] = byKey[record.key] ?? exercise
        }
        // Lo que queda igual al archivo: los del catálogo que el respaldo no trae se van (la app vuelve a poner el
        // catálogo de hoy con `LibraryCatalog.ensure` al terminar).
        for (key, found) in catalog where byKey[key] == nil { context.delete(found) }
        func exercise(_ key: String?) -> Exercise? { key.flatMap { byKey[$0] } }

        // 3. Rutinas con sus ejercicios y series.
        for record in backup.routines {
            let routine = Routine(key: record.key, name: record.name, nameEN: record.nameEN, type: .empuje,
                                  estimatedMinutes: record.estimatedMinutes)
            routine.toneRaw = record.toneRaw
            routine.createdAt = record.createdAt
            routine.imageName = record.imageName
            routine.weekdaysRaw = record.weekdaysRaw
            routine.sortOrder = record.sortOrder
            context.insert(routine)
            for itemRecord in record.items {
                let item = RoutineExercise()
                item.order = itemRecord.order
                item.supersetGroup = itemRecord.supersetGroup
                item.pinnedNote = itemRecord.pinnedNote
                item.pinnedNoteEN = itemRecord.pinnedNoteEN
                item.progressionData = itemRecord.progressionData
                item.minReps = itemRecord.minReps
                item.maxReps = itemRecord.maxReps
                item.trainingMax = itemRecord.trainingMax
                context.insert(item)
                item.exercise = exercise(itemRecord.exerciseKey)
                item.routine = routine
                for setRecord in itemRecord.sets {
                    let set = RoutineSet()
                    set.order = setRecord.order
                    set.kindRaw = setRecord.kindRaw
                    set.sideRaw = setRecord.sideRaw
                    set.weight = setRecord.weight
                    set.reps = setRecord.reps
                    set.seconds = setRecord.seconds
                    set.targetRPE = setRecord.targetRPE
                    set.dropWeightsData = setRecord.dropWeightsData
                    context.insert(set)
                    set.item = item
                }
            }
        }

        // 4. Sesiones con sus series (la que estaba en curso también).
        for record in backup.workouts {
            let workout = Workout(startedAt: record.startedAt, routineName: record.routineName, routineKey: record.routineKey,
                                  type: .empuje)
            workout.endedAt = record.endedAt
            workout.typeRaw = record.typeRaw
            workout.effortRaw = record.effortRaw
            workout.notes = record.notes
            workout.endedEarly = record.endedEarly
            workout.sessionData = record.sessionData
            workout.activeKilocalories = record.activeKilocalories
            workout.averageHeartRate = record.averageHeartRate
            workout.peakHeartRate = record.peakHeartRate
            workout.estimatedEffortScore = record.estimatedEffortScore
            workout.healthWorkoutID = record.healthWorkoutID
            workout.programTagData = record.programTagData
            workout.weightUnitRaw = record.weightUnitRaw
            context.insert(workout)
            for setRecord in record.sets {
                let set = WorkoutSet()
                set.order = setRecord.order
                set.slot = setRecord.slot
                set.setIndex = setRecord.setIndex
                set.weight = setRecord.weight
                set.reps = setRecord.reps
                set.seconds = setRecord.seconds
                set.rpe = setRecord.rpe
                set.completedAt = setRecord.completedAt
                set.kindRaw = setRecord.kindRaw
                set.sideRaw = setRecord.sideRaw
                set.repSourceRaw = setRecord.repSourceRaw
                set.dropSegmentsData = setRecord.dropSegmentsData
                set.targetWeight = setRecord.targetWeight
                set.targetReps = setRecord.targetReps
                set.note = setRecord.note
                context.insert(set)
                set.exercise = exercise(setRecord.exerciseKey)
                set.workout = workout
            }
        }

        // 5. Programa y su avance.
        for record in backup.programs {
            let program = EnrolledProgram()
            program.runID = record.runID
            program.programID = record.programID
            program.programData = record.programData
            program.startedAt = record.startedAt
            program.pausedAt = record.pausedAt
            program.endedAt = record.endedAt
            program.trainingMaxesData = record.trainingMaxesData
            program.closedCyclesData = record.closedCyclesData
            program.trainingMaxLogData = record.trainingMaxLogData
            context.insert(program)
            for weekRecord in record.weeks {
                let week = EnrolledProgramWeek(index: weekRecord.index, kind: .normal)
                week.kindRaw = weekRecord.kindRaw
                week.acceptedDeload = weekRecord.acceptedDeload
                context.insert(week)
                week.program = program
            }
            for dayRecord in record.days {
                let day = EnrolledProgramDay(dayID: dayRecord.dayID, order: dayRecord.order,
                                             preferredWeekday: dayRecord.preferredWeekday, routineKey: dayRecord.routineKey)
                context.insert(day)
                day.program = program
            }
        }

        // 6. Gimnasios, días movidos, el registro del asistente y lo que hay uno solo.
        for record in backup.gyms {
            let gym = Gym(name: record.name)
            gym.id = record.id
            gym.createdAt = record.createdAt
            gym.isActive = record.isActive
            gym.barsData = record.barsData
            gym.platesData = record.platesData
            gym.dumbbellMinimum = record.dumbbellMinimum
            gym.dumbbellMaximum = record.dumbbellMaximum
            gym.dumbbellStep = record.dumbbellStep
            gym.machineStep = record.machineStep
            gym.hasWeightBelt = record.hasWeightBelt
            gym.unitRaw = record.unitRaw
            context.insert(gym)
        }
        for record in backup.daySwaps {
            context.insert(DaySwap(weekStart: record.weekStart, from: record.fromWeekday, to: record.toWeekday,
                                   routineKey: record.routineKey, createdAt: record.createdAt))
        }
        for record in backup.bodyWeights ?? [] {
            context.insert(BodyWeightEntry(date: record.date, kilograms: record.kilograms))
        }
        for record in backup.routineNotes ?? [] {
            let note = RoutineNote(routineKey: record.routineKey)
            note.explanationData = record.explanationData
            note.editedExplanation = record.editedExplanation
            note.note = record.note
            note.updatedAt = record.updatedAt
            context.insert(note)
        }
        for record in backup.agentChanges {
            let change = AgentChangeRecord()
            change.changeID = record.changeID
            change.date = record.date
            change.actorData = record.actorData
            change.actorKind = record.actorKind
            change.tool = record.tool
            change.magnitudeRaw = record.magnitudeRaw
            change.statusRaw = record.statusRaw
            change.changeData = record.changeData
            change.resolvedAt = record.resolvedAt
            context.insert(change)
        }
        if let record = backup.preferences {
            let preferences = Preferences()
            preferences.restSettingData = record.restSettingData
            preferences.suggestedWarmup = record.suggestedWarmup
            preferences.benchMode = record.benchMode
            context.insert(preferences)
        }
        if let record = backup.goals {
            let goals = WeeklyGoals()
            goals.workouts = record.workouts
            goals.minutes = record.minutes
            goals.kilocalories = record.kilocalories
            goals.setsPerMuscle = record.setsPerMuscle
            goals.metricRaw = record.metricRaw
            goals.setByYouAt = record.setByYouAt
            goals.pausesJSON = record.pausesJSON
            goals.bodyWeightGoal = record.bodyWeightGoal
            context.insert(goals)
        }
        if let record = backup.profile {
            let profile = UserProfile()
            profile.name = record.name
            profile.photoData = record.photoData
            profile.birthDate = record.birthDate
            profile.heightCentimeters = record.heightCentimeters
            profile.bodyMassKilograms = record.bodyMassKilograms
            profile.focusRaw = record.focusRaw
            context.insert(profile)
        }
        if let record = backup.settings {
            let settings = AppSettings()
            settings.massUnitRaw = record.massUnitRaw
            settings.restEndSound = record.restEndSound
            settings.restEndVibration = record.restEndVibration
            settings.keepScreenOn = record.keepScreenOn
            settings.reminderEnabled = record.reminderEnabled
            settings.reminderMinutes = record.reminderMinutes
            context.insert(settings)
        }
        if let record = backup.onboarding {
            let onboarding = OnboardingState()
            onboarding.daysPerWeek = record.daysPerWeek
            onboarding.plannedWeekdaysRaw = record.plannedWeekdaysRaw
            onboarding.remindersEnabled = record.remindersEnabled
            onboarding.healthRequestedAt = record.healthRequestedAt
            onboarding.completedAt = record.completedAt
            context.insert(onboarding)
        }
    }

    private static func fill(_ exercise: Exercise, from record: ExerciseRecord) {
        exercise.name = record.name
        exercise.nameEN = record.nameEN
        exercise.equipment = record.equipment
        exercise.equipmentEN = record.equipmentEN
        exercise.muscleRaw = record.muscleRaw
        exercise.loadKindRaw = record.loadKindRaw
        exercise.isBodyweight = record.isBodyweight
        exercise.restSettingData = record.restSettingData
        exercise.isHidden = record.isHidden
        exercise.nameLanguage = record.nameLanguage
        exercise.imageName = record.imageName
        exercise.photoData = record.photoData
        exercise.secondaryMusclesRaw = record.secondaryMusclesRaw
        exercise.measureRaw = record.measureRaw
        exercise.isUnilateral = record.isUnilateral
        exercise.progressionData = record.progressionData
        exercise.note = record.note
        exercise.createdAt = record.createdAt
    }

    private static func deleteAll<T: PersistentModel>(_ type: T.Type, in context: ModelContext) throws {
        for item in try context.fetch(FetchDescriptor<T>()) { context.delete(item) }
    }
}

/// Archivo independiente de plantillas. No se construye a partir del respaldo personal.
/// La agenda, las notas y las preferencias no forman parte de una plantilla.
struct PlanArchive: Codable, Equatable, Sendable {
    var createdAt: Date
    var routines: [RoutineRecord]
    var exercises: [ExerciseRecord]

    private enum Field: CodingKey { case format, version, createdAt, routines, exercises }
    private static let format = "cenit-plantillas"
    private static let limit = 16 * 1024 * 1024
    enum Failure: Error { case invalid, unsavedChanges }

    init(createdAt: Date, routines: [RoutineRecord], exercises: [ExerciseRecord]) {
        self.createdAt = createdAt
        self.routines = routines
        self.exercises = exercises
    }

    init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: Field.self)
        guard try box.decode(String.self, forKey: .format) == Self.format,
              try box.decode(Int.self, forKey: .version) == 1 else { throw Failure.invalid }
        createdAt = try box.decode(Date.self, forKey: .createdAt)
        routines = try box.decode([RoutineRecord].self, forKey: .routines)
        exercises = try box.decode([ExerciseRecord].self, forKey: .exercises)
        try validate()
    }

    func encode(to encoder: Encoder) throws {
        try validate()
        var box = encoder.container(keyedBy: Field.self)
        try box.encode(Self.format, forKey: .format)
        try box.encode(1, forKey: .version)
        try box.encode(createdAt, forKey: .createdAt)
        try box.encode(routines, forKey: .routines)
        try box.encode(exercises, forKey: .exercises)
    }

    func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(self)
        guard data.count <= Self.limit else { throw Failure.invalid }
        return data
    }

    static func readFile(_ url: URL) throws -> PlanArchive {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var result = Data()
        while let bytes = try handle.read(upToCount: min(64 * 1024, limit + 1 - result.count)), !bytes.isEmpty {
            result.append(bytes)
            guard result.count <= limit else { throw Failure.invalid }
        }
        return try read(result)
    }

    static func read(_ data: Data) throws -> PlanArchive {
        guard data.count <= limit else { throw Failure.invalid }
        return try JSONDecoder().decode(Self.self, from: data)
    }

    @MainActor
    static func make(from context: ModelContext, now: Date) throws -> PlanArchive {
        let plans = try context.fetch(FetchDescriptor<Routine>(sortBy: [SortDescriptor(\.key)]))
        var definitions: [String: ExerciseRecord] = [:]
        for plan in plans {
            for item in plan.sortedItems {
                guard let exercise = item.exercise else { throw Failure.invalid }
                let record = definition(exercise)
                if let previous = definitions[record.key], previous != record { throw Failure.invalid }
                definitions[record.key] = record
            }
        }
        let archive = PlanArchive(createdAt: now, routines: plans.map { template($0) },
                                  exercises: definitions.values.sorted { $0.key < $1.key })
        try archive.validate()
        return archive
    }

    @MainActor
    private static func definition(_ e: Exercise) -> ExerciseRecord {
        ExerciseRecord(key: e.key, name: e.name, nameEN: e.nameEN, equipment: e.equipment, equipmentEN: e.equipmentEN,
                       muscleRaw: e.muscleRaw, loadKindRaw: e.loadKindRaw, isBodyweight: e.isBodyweight,
                       restSettingData: nil, isCustom: e.isCustom, isHidden: false, nameLanguage: e.nameLanguage,
                       imageName: nil, photoData: nil, secondaryMusclesRaw: e.secondaryMusclesRaw,
                       measureRaw: e.measureRaw, isUnilateral: e.isUnilateral, progressionData: nil, note: nil, createdAt: nil)
    }

    @MainActor
    private static func template(_ r: Routine) -> RoutineRecord {
        RoutineRecord(key: r.key, name: r.name, nameEN: r.nameEN, toneRaw: r.toneRaw, estimatedMinutes: r.estimatedMinutes,
                      createdAt: r.createdAt, imageName: nil, weekdaysRaw: "", sortOrder: 0,
                      items: r.sortedItems.map { item in
                          RoutineExerciseRecord(order: item.order, exerciseKey: item.exercise?.key, supersetGroup: item.supersetGroup,
                                                pinnedNote: nil, pinnedNoteEN: nil, progressionData: nil,
                                                minReps: item.minReps, maxReps: item.maxReps, trainingMax: nil,
                                                sets: item.sortedSets.map { s in
                                                    RoutineSetRecord(order: s.order, kindRaw: s.kindRaw, sideRaw: s.sideRaw,
                                                                     weight: s.weight, reps: s.reps,
                                                                     // Un asistente pudo dejar segundos o tramos en una serie que no los
                                                                     // lleva: antes, con una sola así, ninguna copia se guardaba.
                                                                     seconds: s.kind.isTimed ? max(1, s.seconds ?? 45) : nil,
                                                                     targetRPE: s.targetRPE,
                                                                     dropWeightsData: s.kind == .drop ? s.dropWeightsData : nil)
                                                })
                      })
    }

    private func validate() throws {
        func valid(_ text: String) -> Bool { !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        var keys = Set<String>()
        var used = Set<String>()
        var plans = Set<String>()
        guard createdAt.timeIntervalSinceReferenceDate.isFinite else { throw Failure.invalid }
        for e in exercises {
            guard valid(e.key), valid(e.name), keys.insert(e.key).inserted,
                  MuscleGroup(rawValue: e.muscleRaw) != nil, LoadKind(rawValue: e.loadKindRaw) != nil,
                  ExerciseMeasure(rawValue: e.measureRaw) != nil,
                  e.secondaryMusclesRaw.split(separator: ",").allSatisfy({ MuscleGroup(rawValue: String($0)) != nil }),
                  e.note == nil, e.progressionData == nil, e.restSettingData == nil, e.photoData == nil,
                  e.imageName == nil, e.createdAt == nil, !e.isHidden else { throw Failure.invalid }
        }
        for r in routines {
            guard valid(r.key), valid(r.name), plans.insert(r.key).inserted, TrainingType(rawValue: r.toneRaw) != nil,
                  r.createdAt.timeIntervalSinceReferenceDate.isFinite, (0...1440).contains(r.estimatedMinutes),
                  r.imageName == nil, r.weekdaysRaw.isEmpty, r.sortOrder == 0 else { throw Failure.invalid }
            var order = -1
            for i in r.items {
                guard let key = i.exerciseKey, keys.contains(key), i.order > order, i.order < Int.max,
                      i.pinnedNote == nil, i.pinnedNoteEN == nil, i.progressionData == nil, i.trainingMax == nil,
                      (i.minReps == nil) == (i.maxReps == nil), (i.minReps ?? 1) > 0,
                      (i.minReps ?? 1) <= (i.maxReps ?? 1), (i.maxReps ?? 1) <= 10000,
                      (0...100000).contains(i.supersetGroup ?? 0) else { throw Failure.invalid }
                used.insert(key)
                order = i.order
                var index = -1
                for s in i.sets {
                    guard let kind = SetKind(rawValue: s.kindRaw), SetSide(rawValue: s.sideRaw) != nil,
                          s.order > index, s.order < Int.max, abs(s.weight) <= 100000,
                          (0...10000).contains(s.reps), (0...10).contains(s.targetRPE ?? 0),
                          kind.isTimed ? (1...86400).contains(s.seconds ?? 0) : s.seconds == nil else { throw Failure.invalid }
                    index = s.order
                    if let data = s.dropWeightsData {
                        guard kind == .drop, let drops = try? JSONDecoder().decode([Double].self, from: data),
                              drops.allSatisfy({ abs($0) <= 100000 }) else { throw Failure.invalid }
                    }
                }
            }
        }
        guard used == keys else { throw Failure.invalid }
    }

    /// Un contexto aislado, sin autoguardado. Una sola escritura al final de la transacción.
    /// La clave y el contenido identifican copias previas incluso si el original cambió de nuevo.
    @MainActor
    func restore(into context: ModelContext) throws -> Int {
        try validate()
        guard !context.hasChanges else { throw Failure.unsavedChanges }
        let destination = ModelContext(context.container)
        destination.autosaveEnabled = false
        var added = 0
        try destination.transaction {
            var library: [String: Exercise] = [:]
            for e in try destination.fetch(FetchDescriptor<Exercise>()) {
                guard library.updateValue(e, forKey: e.key) == nil else { throw Failure.invalid }
            }
            var plans: [String: Routine] = [:]
            for r in try destination.fetch(FetchDescriptor<Routine>()) {
                guard plans.updateValue(r, forKey: r.key) == nil else { throw Failure.invalid }
            }
            var resolved: [String: Exercise] = [:]
            for original in exercises {
                var e = original
                var n = 0
                while let existing = library[e.key], Self.definition(existing) != e {
                    n += 1
                    e.key = "propio-copia-\(n)-\(original.key)"
                    e.name = "\(original.name) (copia \(n))"
                    e.nameEN = original.nameEN.isEmpty ? "" : "\(original.nameEN) (copy \(n))"
                    e.isCustom = true
                }
                if let existing = library[e.key] {
                    resolved[original.key] = existing
                    continue
                }
                guard let muscle = MuscleGroup(rawValue: e.muscleRaw), let load = LoadKind(rawValue: e.loadKindRaw)
                else { throw Failure.invalid }
                let exercise = Exercise(key: e.key, name: e.name, nameEN: e.nameEN, equipment: e.equipment,
                                        equipmentEN: e.equipmentEN, muscle: muscle, load: load, isBodyweight: e.isBodyweight)
                exercise.isCustom = e.isCustom
                exercise.nameLanguage = e.nameLanguage
                exercise.secondaryMusclesRaw = e.secondaryMusclesRaw
                exercise.measureRaw = e.measureRaw
                exercise.isUnilateral = e.isUnilateral
                destination.insert(exercise)
                library[e.key] = exercise
                resolved[original.key] = exercise
            }
            for original in routines {
                var r = original
                for i in r.items.indices {
                    guard let key = r.items[i].exerciseKey, let exercise = resolved[key] else { throw Failure.invalid }
                    r.items[i].exerciseKey = exercise.key
                }
                var n = 0
                while let existing = plans[r.key] {
                    var current = Self.template(existing)
                    current.createdAt = r.createdAt
                    if current == r { break }
                    n += 1
                    r.key = "copia-\(n)-\(original.key)"
                    r.name = "\(original.name) (copia \(n))"
                    r.nameEN = original.nameEN.isEmpty ? "" : "\(original.nameEN) (copy \(n))"
                }
                if plans[r.key] != nil { continue }
                guard let type = TrainingType(rawValue: r.toneRaw) else { throw Failure.invalid }
                let routine = Routine(key: r.key, name: r.name, nameEN: r.nameEN, type: type, estimatedMinutes: r.estimatedMinutes)
                routine.createdAt = r.createdAt
                destination.insert(routine)
                plans[r.key] = routine
                added += 1
                for row in r.items {
                    guard let key = row.exerciseKey, let exercise = library[key] else { throw Failure.invalid }
                    let item = RoutineExercise()
                    destination.insert(item)
                    item.order = row.order
                    item.exercise = exercise
                    item.routine = routine
                    item.supersetGroup = row.supersetGroup
                    item.minReps = row.minReps
                    item.maxReps = row.maxReps
                    for s in row.sets {
                        let set = RoutineSet()
                        destination.insert(set)
                        set.order = s.order
                        set.kindRaw = s.kindRaw
                        set.sideRaw = s.sideRaw
                        set.weight = s.weight
                        set.reps = s.reps
                        set.seconds = s.seconds
                        set.targetRPE = s.targetRPE
                        set.dropWeightsData = s.dropWeightsData
                        set.item = item
                    }
                }
            }
        }
        return added
    }
}
